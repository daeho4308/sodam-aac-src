import 'dart:io';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path_provider/path_provider.dart';

/// Drive에 올라가 있는 백업 파일 하나.
class DriveBackupFile {
  DriveBackupFile({
    required this.id,
    required this.name,
    this.size,
    this.modifiedTime,
  });

  final String id;
  final String name;
  final int? size;
  final DateTime? modifiedTime;
}

/// Google Drive 백업/복원 (Android 전용, 옵트인).
///
/// drive.file 스코프만 쓴다 — 이 앱이 만든 파일에만 접근할 수 있고,
/// 백업은 사용자 Drive의 [folderName] 폴더에 일반 파일로 보인다.
/// 앱을 삭제해도 백업은 남고, 새 기기에서 같은 계정으로 로그인하면
/// 목록을 받아 복원할 수 있다. Drive 앱 설치는 필요 없다.
class DriveBackupService {
  static const _scopes = [drive.DriveApi.driveFileScope];
  static const folderName = '소담AAC';

  /// Cloud Console의 "웹 애플리케이션" OAuth 클라이언트 ID.
  /// Android의 Credential Manager 로그인에 필수다 (비밀 값 아님 —
  /// SHA-1 검증은 별도의 Android 클라이언트가 담당한다).
  static const _serverClientId =
      '956941067650-4uj9i14kkh8o0oa5qbqv5qn4dcfvm5l7'
      '.apps.googleusercontent.com';

  static bool get isSupported => Platform.isAndroid;

  static bool _initialized = false;

  /// 마지막으로 연결된 계정 이메일 (표시용).
  String? connectedEmail;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);
    _initialized = true;
  }

  /// 로그인과 drive.file 권한 승인을 마친 Drive API 클라이언트.
  /// 이미 로그인돼 있으면 화면 없이 조용히 재사용한다.
  Future<drive.DriveApi> _api() async {
    await _ensureInitialized();
    final signIn = GoogleSignIn.instance;
    GoogleSignInAccount? account;
    try {
      account = await signIn.attemptLightweightAuthentication();
    } catch (_) {
      // 조용한 재로그인 실패는 무시하고 화면 로그인으로 넘어간다.
    }
    account ??= await signIn.authenticate();
    connectedEmail = account.email;
    final authorization = await account.authorizationClient
            .authorizationForScopes(_scopes) ??
        await account.authorizationClient.authorizeScopes(_scopes);
    return drive.DriveApi(authorization.authClient(scopes: _scopes));
  }

  /// 백업 폴더 id. 없으면 만든다.
  Future<String> _ensureFolder(drive.DriveApi api) async {
    final result = await api.files.list(
      q: "name = '$folderName' and "
          "mimeType = 'application/vnd.google-apps.folder' and "
          'trashed = false',
      spaces: 'drive',
      $fields: 'files(id)',
    );
    final found = result.files;
    if (found != null && found.isNotEmpty) return found.first.id!;
    final folder = await api.files.create(
      drive.File()
        ..name = folderName
        ..mimeType = 'application/vnd.google-apps.folder',
    );
    return folder.id!;
  }

  /// 백업 파일을 스트림으로 올린다 — 파일 크기와 무관하게 메모리를 거의
  /// 쓰지 않는다.
  Future<void> upload({
    required String name,
    required File file,
  }) async {
    final api = await _api();
    final folderId = await _ensureFolder(api);
    await api.files.create(
      drive.File()
        ..name = name
        ..parents = [folderId],
      uploadMedia: drive.Media(
        file.openRead(),
        await file.length(),
        contentType: 'application/zip',
      ),
    );
  }

  /// 백업 폴더의 파일 목록 (최신순).
  Future<List<DriveBackupFile>> list() async {
    final api = await _api();
    final folderId = await _ensureFolder(api);
    final result = await api.files.list(
      q: "'$folderId' in parents and trashed = false",
      orderBy: 'modifiedTime desc',
      $fields: 'files(id, name, size, modifiedTime)',
      pageSize: 100,
    );
    return [
      for (final f in result.files ?? <drive.File>[])
        DriveBackupFile(
          id: f.id!,
          name: f.name ?? '(이름 없음)',
          size: int.tryParse(f.size ?? ''),
          modifiedTime: f.modifiedTime?.toLocal(),
        ),
    ];
  }

  /// 백업을 임시 파일로 스트리밍 다운로드한다. 다 쓴 뒤에는 호출자가 지운다.
  Future<File> downloadToFile(String fileId) async {
    final api = await _api();
    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final tempDir = await getTemporaryDirectory();
    final file = File(
        '${tempDir.path}${Platform.pathSeparator}sodam_drive_restore.zip');
    final sink = file.openWrite();
    try {
      await sink.addStream(media.stream);
    } finally {
      await sink.close();
    }
    return file;
  }

  Future<void> delete(String fileId) async {
    final api = await _api();
    await api.files.delete(fileId);
  }

  /// 계정 연결 해제. 다음 Drive 작업 때 계정을 다시 고를 수 있다.
  Future<void> disconnect() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.disconnect();
    connectedEmail = null;
  }
}
