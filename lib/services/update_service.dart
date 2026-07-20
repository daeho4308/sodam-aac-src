import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// 업데이트 확인 결과.
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    this.apkUrl,
    this.apkSize,
  });

  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;

  /// 이 기기에 맞는 APK 다운로드 주소 (없으면 null).
  final String? apkUrl;
  final int? apkSize;
}

/// 공개 배포 저장소(GitHub Releases)에서 새 버전을 확인하고 내려받는다.
class UpdateService {
  static const _latestReleaseApi =
      'https://api.github.com/repos/daeho4308/sodam-aac/releases/latest';

  /// "1.2.3" 형식 버전 비교: latest가 current보다 새 버전이면 true.
  static bool isNewer(String current, String latest) {
    List<int> parse(String v) => v
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'\D'), '')) ?? 0)
        .toList();
    final a = parse(current);
    final b = parse(latest);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (y != x) return y > x;
    }
    return false;
  }

  /// 최신 릴리스를 확인한다. 네트워크 오류 시 예외.
  Future<UpdateCheckResult> check() async {
    final info = await PackageInfo.fromPlatform();
    final current = info.version;

    final response = await http.get(
      Uri.parse(_latestReleaseApi),
      headers: {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('업데이트 확인 실패 (HTTP ${response.statusCode})');
    }
    final json =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final tag = (json['tag_name'] as String? ?? '').trim();
    final latest = tag.startsWith('v') ? tag.substring(1) : tag;

    // 기기 ABI에 맞는 APK 자산 선택.
    String? apkUrl;
    int? apkSize;
    final assets = (json['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    for (final abi in await _preferredAbis()) {
      for (final asset in assets) {
        final name = asset['name'] as String? ?? '';
        if (name.endsWith('.apk') && name.contains(abi)) {
          apkUrl = asset['browser_download_url'] as String?;
          apkSize = asset['size'] as int?;
          break;
        }
      }
      if (apkUrl != null) break;
    }

    return UpdateCheckResult(
      currentVersion: current,
      latestVersion: latest,
      hasUpdate: latest.isNotEmpty && isNewer(current, latest),
      apkUrl: apkUrl,
      apkSize: apkSize,
    );
  }

  /// 기기가 지원하는 ABI를 선호 순서대로.
  Future<List<String>> _preferredAbis() async {
    if (!Platform.isAndroid) return ['arm64-v8a', 'armeabi-v7a', 'x86_64'];
    try {
      final android = await DeviceInfoPlugin().androidInfo;
      final supported = android.supportedAbis;
      // 지원 목록 순서(성능 우선)를 그대로 쓰되, 이름을 자산 이름과 맞춘다.
      return [
        ...supported,
        'arm64-v8a',
        'armeabi-v7a',
        'x86_64',
      ];
    } catch (_) {
      return ['arm64-v8a', 'armeabi-v7a', 'x86_64'];
    }
  }

  /// APK를 내려받아 파일로 저장한다. [onProgress]는 0.0~1.0.
  Future<File> downloadApk(
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    final request = http.Request('GET', Uri.parse(url));
    final response =
        await request.send().timeout(const Duration(minutes: 5));
    if (response.statusCode != 200) {
      throw Exception('다운로드 실패 (HTTP ${response.statusCode})');
    }
    final total = response.contentLength ?? 0;

    final dir = await getTemporaryDirectory();
    final file =
        File('${dir.path}${Platform.pathSeparator}sodam-update.apk');
    final sink = file.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call(received / total);
      }
    } finally {
      await sink.close();
    }
    return file;
  }
}
