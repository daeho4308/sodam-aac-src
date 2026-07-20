import 'dart:convert';

import 'package:http/http.dart' as http;

/// ARASAAC 픽토그램 검색 결과 한 건.
class ArasaacPictogram {
  const ArasaacPictogram({required this.id, required this.keyword});

  final int id;
  final String keyword;
}

/// ARASAAC 공개 API 래퍼.
///
/// 상징: ARASAAC (https://arasaac.org) — 아라곤 정부(스페인),
/// CC BY-NC-SA 라이선스. 비상업적 사용 무료, 출처 표기 필수.
/// API 키 불필요. 편집 시에만 호출하고, 내려받은 이미지는 로컬에 저장해
/// 오프라인으로 사용한다.
class ArasaacService {
  static const _timeout = Duration(seconds: 12);

  static String thumbnailUrl(int id) =>
      'https://static.arasaac.org/pictograms/$id/${id}_300.png';

  /// 한국어로 상징을 검색한다. 결과가 없으면 빈 목록.
  Future<List<ArasaacPictogram>> search(String term) async {
    final query = term.trim();
    if (query.isEmpty) return [];
    final uri = Uri.parse(
        'https://api.arasaac.org/v1/pictograms/ko/search/${Uri.encodeComponent(query)}');
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode == 404) return []; // 결과 없음
    if (response.statusCode != 200) {
      throw Exception('ARASAAC 검색 실패 (HTTP ${response.statusCode})');
    }
    final list = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final id = item['_id'] as int?;
          if (id == null) return null;
          String keyword = '';
          final keywords = item['keywords'] as List<dynamic>?;
          if (keywords != null && keywords.isNotEmpty) {
            keyword =
                (keywords.first as Map<String, dynamic>)['keyword'] as String? ??
                    '';
          }
          return ArasaacPictogram(id: id, keyword: keyword);
        })
        .whereType<ArasaacPictogram>()
        .toList();
  }

  /// 픽토그램 PNG(300px)를 내려받는다.
  Future<List<int>> download(int id) async {
    final response =
        await http.get(Uri.parse(thumbnailUrl(id))).timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('상징 다운로드 실패 (HTTP ${response.statusCode})');
    }
    return response.bodyBytes;
  }
}
