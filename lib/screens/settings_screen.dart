import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:open_filex/open_filex.dart';

import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/drive_backup_service.dart';
import '../services/pinning_service.dart';
import '../services/tts_service.dart';
import '../services/update_service.dart';
import '../state/app_state.dart';
import 'stats_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final settings = app.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('설정 (보호자)')),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          SwitchListTile(
            title: const Text('편집 모드'),
            subtitle: const Text('켜면 소통판에서 카드와 카테고리를 추가/수정할 수 있어요'),
            value: app.editMode,
            onChanged: (v) => app.setEditMode(v),
          ),
          const Divider(),
          const _SectionHeader('음성'),
          if (!app.tts.koreanAvailable)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                '⚠️ 기기에서 한국어 음성을 찾지 못했습니다. '
                '기기 설정 > 접근성(또는 일반) > TTS(텍스트 음성 변환)에서 '
                '한국어 음성 데이터를 설치해 주세요.',
                style: TextStyle(color: Colors.red.shade700),
              ),
            ),
          ListTile(
            title: const Text('말하는 속도'),
            subtitle: Slider(
              value: settings.ttsRate,
              min: 0.1,
              max: 1.0,
              divisions: 18,
              label: settings.ttsRate.toStringAsFixed(2),
              onChanged: (v) =>
                  app.updateSettings((s) => s.ttsRate = v),
            ),
          ),
          ListTile(
            title: const Text('목소리 높낮이'),
            subtitle: Slider(
              value: settings.ttsPitch,
              min: 0.5,
              max: 2.0,
              divisions: 15,
              label: settings.ttsPitch.toStringAsFixed(2),
              onChanged: (v) =>
                  app.updateSettings((s) => s.ttsPitch = v),
            ),
          ),
          FutureBuilder<List<TtsVoice>>(
            future: app.tts.koreanVoices(),
            builder: (context, snapshot) {
              final voices = snapshot.data ?? [];
              if (voices.isEmpty) return const SizedBox.shrink();
              final currentName = settings.ttsVoiceName;
              final isKnown =
                  voices.any((v) => v.name == currentName);
              return ListTile(
                title: const Text('목소리 선택'),
                subtitle: DropdownButton<String?>(
                  isExpanded: true,
                  value: isKnown ? currentName : null,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('기기 기본 목소리'),
                    ),
                    for (var i = 0; i < voices.length; i++)
                      DropdownMenuItem<String?>(
                        value: voices[i].name,
                        child: Text(
                          '목소리 ${i + 1} (${voices[i].name})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (name) {
                    final voice = voices
                        .where((v) => v.name == name)
                        .toList();
                    app.updateSettings((s) {
                      s.ttsVoiceName =
                          voice.isEmpty ? null : voice.first.name;
                      s.ttsVoiceLocale =
                          voice.isEmpty ? null : voice.first.locale;
                    });
                  },
                ),
              );
            },
          ),
          ListTile(
            title: OutlinedButton.icon(
              onPressed: () => app.tts.speak('안녕하세요. 만나서 반가워요.'),
              icon: const Icon(Icons.volume_up),
              label: const Text('음성 미리 듣기'),
            ),
          ),
          SwitchListTile(
            title: const Text('카드를 누르면 바로 말하기'),
            subtitle: const Text('끄면 문장 스트립의 재생 버튼을 눌러야 말해요'),
            value: settings.speakOnTap,
            onChanged: (v) =>
                app.updateSettings((s) => s.speakOnTap = v),
          ),
          SwitchListTile(
            title: const Text('자연스러운 문장으로 말하기'),
            subtitle: const Text(
                '켜면 문장을 쉼표 없이 이어 말하고, 자주 쓰는 서술어 앞에는 '
                '조사를 자동으로 붙여요. 예: 사과+주세요 → "사과를 주세요", '
                '집+가고 싶어요 → "집에 가고 싶어요". '
                '끄면 누른 낱말을 그대로 하나씩 말해요.'),
            value: settings.naturalSentence,
            onChanged: (v) =>
                app.updateSettings((s) => s.naturalSentence = v),
          ),
          SwitchListTile(
            title: const Text('진동 피드백'),
            subtitle: const Text('카드를 누를 때 짧게 진동해요 (휴대폰/태블릿)'),
            value: settings.hapticFeedback,
            onChanged: (v) =>
                app.updateSettings((s) => s.hapticFeedback = v),
          ),
          SwitchListTile(
            title: const Text('같은 카드 연타 무시'),
            subtitle: const Text(
                '방금 누른 카드를 짧은 시간 안에 또 누르면 무시해요. '
                '손떨림 등으로 실수로 여러 번 눌리는 것을 막아요. '
                '일부러 반복하려면 잠깐 기다렸다 누르면 돼요.'),
            value: settings.repeatTapGuard,
            onChanged: (v) =>
                app.updateSettings((s) => s.repeatTapGuard = v),
          ),
          if (settings.repeatTapGuard)
            ListTile(
              title: Text(
                  '연타 무시 시간: ${settings.repeatTapWindow.toStringAsFixed(1)}초'),
              subtitle: Slider(
                value: settings.repeatTapWindow,
                min: 0.5,
                max: 3.0,
                divisions: 5,
                label: '${settings.repeatTapWindow.toStringAsFixed(1)}초',
                onChanged: (v) =>
                    app.updateSettings((s) => s.repeatTapWindow = v),
              ),
            ),
          const Divider(),
          const _SectionHeader('화면'),
          SwitchListTile(
            title: const Text('다음 낱말 제안'),
            subtitle: const Text(
                '누른 카드 다음에 자주 이어 눌렀던 카드를 문장 스트립 아래에 '
                '보여줘요. 예: "물"을 누르면 "주세요" 제안. '
                '사용 기록이 쌓이면 저절로 나타나요.'),
            value: settings.wordSuggestions,
            onChanged: (v) =>
                app.updateSettings((s) => s.wordSuggestions = v),
          ),
          SwitchListTile(
            title: const Text('핵심낱말 열 표시'),
            subtitle: const Text('"네, 아니요, 주세요, 더" 같은 자주 쓰는 낱말을 왼쪽에 고정'),
            value: settings.showCoreColumn,
            onChanged: (v) =>
                app.updateSettings((s) => s.showCoreColumn = v),
          ),
          ListTile(
            title: Text('카드 열 수: ${settings.gridColumns}'),
            subtitle: Slider(
              value: settings.gridColumns.toDouble(),
              min: 3,
              max: 8,
              divisions: 5,
              label: '${settings.gridColumns}열',
              onChanged: (v) =>
                  app.updateSettings((s) => s.gridColumns = v.round()),
            ),
          ),
          const _PinningSection(),
          const Divider(),
          const _SectionHeader('보호자 확인'),
          SwitchListTile(
            secondary: const Icon(Icons.pin_outlined),
            title: const Text('보호자 PIN 사용'),
            subtitle: const Text(
                '곱셈 문제 대신 내가 정한 4자리 숫자로 확인해요. '
                'PIN을 5번 틀리면 곱셈 문제로 대신 확인할 수 있어요.'),
            value: settings.parentPin != null,
            onChanged: (v) async {
              if (v) {
                await _setPin(context);
              } else {
                await app.updateSettings((s) => s.parentPin = null);
              }
            },
          ),
          if (settings.parentPin != null)
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('PIN 변경'),
              onTap: () => _setPin(context),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              '한 번 확인을 통과하면 5분 동안은 다시 묻지 않아요.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          const Divider(),
          const _SectionHeader('기록'),
          ListTile(
            leading: const Icon(Icons.bar_chart),
            title: const Text('사용 통계'),
            subtitle: const Text('자주 쓰는 낱말, 문장 길이 추이 등 (기기에만 저장)'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StatsScreen()),
            ),
          ),
          const Divider(),
          const _SectionHeader('백업 / 복원'),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('백업 내보내기'),
            subtitle: const Text('소통판 전체를 zip 파일로 만들어 공유하거나, '
                '스마트폰·Google Drive에 저장해요.'),
            onTap: () => _export(context),
          ),
          ListTile(
            leading: const Icon(Icons.download),
            title: const Text('백업 복원하기'),
            subtitle: const Text(
                'zip 파일이나 Google Drive의 백업으로 소통판을 되돌려요.'),
            onTap: () => _restore(context),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.history),
            title: const Text('자동 백업'),
            subtitle: const Text(
                '소통판을 수정하면 기기 문서(Documents)의 "소담AAC" 폴더에 '
                '자동으로 백업해요. 최근 12개를 보관하고, 앱을 삭제해도 '
                '백업 파일은 남아요. (사용 통계는 포함하지 않아요)'),
            value: settings.autoBackup,
            onChanged: (v) =>
                app.updateSettings((s) => s.autoBackup = v),
          ),
          const Divider(),
          const _SectionHeader('초기화'),
          ListTile(
            leading: Icon(Icons.restart_alt, color: Colors.red.shade600),
            title: Text(
              '전체 초기화',
              style: TextStyle(color: Colors.red.shade600),
            ),
            subtitle: const Text('모든 카드·사진·설정을 지우고 처음 설치 상태로 되돌려요.'),
            onTap: () => _resetAll(context),
          ),
          const _UpdateSection(),
          const Divider(),
          const AboutListTile(
            icon: Icon(Icons.info_outline),
            applicationName: '소담 AAC',
            applicationVersion: '0.1.0',
            aboutBoxChildren: [
              Text('"소통을 담다" — 자폐 스펙트럼 아동을 위한 무료 보완대체의사소통(AAC) 앱입니다.'),
              Text('인터넷 연결 없이 동작합니다.'),
              SizedBox(height: 8),
              Text(
                '그림 상징: ARASAAC (https://arasaac.org)\n'
                '저작권: 아라곤 정부(스페인), 제작: Sergio Palao\n'
                '라이선스: CC BY-NC-SA (비상업적 사용)',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 보호자 PIN 설정/변경 대화상자. 저장하면 설정에 반영한다.
  Future<void> _setPin(BuildContext context) async {
    final app = context.read<AppState>();
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    final pin = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('보호자 PIN 설정'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pinController,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: '새 PIN (숫자 4자리)',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'PIN 다시 입력',
                    counterText: '',
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error!,
                      style: TextStyle(
                          color: Colors.red.shade600, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () {
                final p = pinController.text;
                if (!RegExp(r'^\d{4}$').hasMatch(p)) {
                  setState(() => error = '숫자 4자리를 입력해 주세요.');
                  return;
                }
                if (p != confirmController.text) {
                  setState(() => error = '두 입력이 서로 달라요.');
                  return;
                }
                Navigator.pop(context, p);
              },
              child: const Text('저장'),
            ),
          ],
        ),
      ),
    );
    if (pin == null) return;
    await app.updateSettings((s) => s.parentPin = pin);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('보호자 PIN이 설정되었습니다.')),
      );
    }
  }

  Future<void> _export(BuildContext context) async {
    final app = context.read<AppState>();

    // 사용 통계 포함 여부를 백업 시점에 묻는다.
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('백업 내보내기'),
        content: const Text(
          '사용 통계도 백업에 포함할까요?\n\n'
          '포함하면 다른 기기에 복원할 때 통계도 함께 옮겨져요. '
          '통계에는 누른 카드와 시각 기록이 들어 있어요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'without'),
            child: const Text('통계 제외'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'with'),
            child: const Text('통계 포함'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    final includeStats = choice == 'with';
    final backup = BackupService(app.store, app.stats);

    // 데스크톱: 저장 대화상자 하나로 충분하다.
    if (!Platform.isAndroid) {
      try {
        await backup.exportAndShare(app.board, includeStats: includeStats);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('백업 내보내기에 실패했습니다: $e')),
          );
        }
      }
      return;
    }

    // 2단계: 저장 위치.
    final dest = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('어디에 저장할까요?'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'share'),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.share),
              title: Text('공유하기'),
              subtitle: Text('카카오톡, 이메일 등으로 보내요'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'phone'),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.smartphone),
              title: Text('스마트폰에 저장'),
              subtitle: Text('기기의 Documents/소담AAC 폴더에 저장해요'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'drive'),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.add_to_drive),
              title: Text('Google Drive에 저장'),
              subtitle: Text('내 Google 계정의 Drive에 올려요 (인터넷 필요)'),
            ),
          ),
        ],
      ),
    );
    if (dest == null || !context.mounted) return;

    try {
      if (dest == 'share') {
        await backup.exportAndShare(app.board, includeStats: includeStats);
      } else if (dest == 'phone') {
        final path = await backup.saveToPhone(
          app.board,
          includeStats: includeStats,
          fileName: BackupService.defaultFileName(),
        );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(path != null
                ? '저장했습니다: $path'
                : '저장하지 못했습니다 (Android 10 이상에서 지원돼요).'),
          ),
        );
      } else if (dest == 'drive') {
        await _exportToDrive(context, backup, includeStats);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('백업 내보내기에 실패했습니다: $e')),
        );
      }
    }
  }

  /// Drive 업로드: 파일 이름을 확인/수정한 뒤 올린다.
  Future<void> _exportToDrive(
      BuildContext context, BackupService backup, bool includeStats) async {
    final app = context.read<AppState>();

    final controller =
        TextEditingController(text: BackupService.defaultFileName());
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Google Drive에 저장'),
        // 키보드가 올라오면 높이가 모자랄 수 있어 스크롤로 감싼다.
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('백업 파일 이름을 확인해 주세요.'),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: '파일 이름',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Drive의 "${DriveBackupService.folderName}" 폴더에 저장돼요. '
                '백업 파일은 내 Google 계정에만 올라가요.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('올리기'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final fileName = name.endsWith('.zip') ? name : '$name.zip';

    final drive = DriveBackupService();
    final ok = await _runWithProgress(
      context,
      'Google Drive에 올리는 중...',
      () async {
        final zipFile = await backup.buildZipFile(app.board,
            includeStats: includeStats, fileName: fileName);
        try {
          await drive.upload(name: fileName, file: zipFile);
        } finally {
          try {
            await zipFile.delete();
          } catch (_) {}
        }
      },
    );
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Google Drive의 "${DriveBackupService.folderName}" '
              '폴더에 저장했습니다.'),
        ),
      );
    }
  }

  /// 진행 대화상자를 띄운 채 [task]를 실행한다. 성공하면 true.
  /// 로그인 취소는 조용히 넘어가고, 그 외 오류는 스낵바로 알린다.
  Future<bool> _runWithProgress(
    BuildContext context,
    String message,
    Future<void> Function() task,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
    try {
      await task();
      navigator.pop();
      return true;
    } on GoogleSignInException catch (e) {
      navigator.pop();
      if (e.code != GoogleSignInExceptionCode.canceled) {
        messenger.showSnackBar(
          const SnackBar(
              content: Text('Google 로그인에 실패했습니다. 다시 시도해 주세요.')),
        );
      }
      return false;
    } on FormatException catch (e) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return false;
    } catch (e) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('실패했습니다. 인터넷 연결을 확인해 주세요. ($e)')),
      );
      return false;
    }
  }

  Future<void> _restore(BuildContext context) async {
    final app = context.read<AppState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('백업 복원'),
        content: const Text(
          '지금 사용 중인 소통판이 백업 내용으로 바뀝니다.\n'
          '복원 전에 현재 소통판을 먼저 내보내 두는 것을 권장해요.\n\n'
          '계속할까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('복원'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    // Android에서는 zip 파일과 Google Drive 중에서 고른다.
    if (DriveBackupService.isSupported) {
      final source = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('어디에서 가져올까요?'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'file'),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.folder_open),
                title: Text('zip 파일 선택'),
                subtitle: Text('스마트폰의 다운로드·문서 폴더 등에서 골라요'),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'drive'),
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.add_to_drive),
                title: Text('Google Drive에서 선택'),
                subtitle: Text('Drive에 올려 둔 백업 목록에서 골라요 (인터넷 필요)'),
              ),
            ),
          ],
        ),
      );
      if (source == null || !context.mounted) return;
      if (source == 'drive') {
        await _restoreFromDrive(context);
        return;
      }
    }

    final backup = BackupService(app.store, app.stats);
    try {
      final board = await backup.pickAndRestore();
      if (board == null) return; // 사용자가 취소
      app.replaceBoard(board);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('복원이 완료되었습니다.')),
        );
      }
    } on FormatException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('복원에 실패했습니다: $e')),
        );
      }
    }
  }

  /// Drive 백업 목록을 보여주고, 고른 파일로 복원한다. 목록에서 삭제도 된다.
  Future<void> _restoreFromDrive(BuildContext context) async {
    final app = context.read<AppState>();
    final drive = DriveBackupService();

    List<DriveBackupFile> files = [];
    final ok = await _runWithProgress(
      context,
      'Google Drive에서 백업 목록을 가져오는 중...',
      () async => files = await drive.list(),
    );
    if (!ok || !context.mounted) return;

    final selected = await showModalBottomSheet<DriveBackupFile>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _DriveFileSheet(drive: drive, initialFiles: files),
    );
    if (selected == null || !context.mounted) return;

    BoardData? board;
    final restored = await _runWithProgress(
      context,
      '"${selected.name}"을(를) 내려받아 복원하는 중...',
      () async {
        final zipFile = await drive.downloadToFile(selected.id);
        try {
          board = await BackupService(app.store, app.stats)
              .restoreFromFile(zipFile.path);
        } finally {
          try {
            await zipFile.delete();
          } catch (_) {}
        }
      },
    );
    if (!restored || board == null || !context.mounted) return;
    app.replaceBoard(board!);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('복원이 완료되었습니다.')),
    );
  }

  Future<void> _resetAll(BuildContext context) async {
    final app = context.read<AppState>();

    const detailStyle = TextStyle(fontSize: 14, height: 1.5);
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('전체 초기화'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('전체 초기화를 하면 다음이 진행됩니다:', style: detailStyle),
              SizedBox(height: 12),
              Text(
                '• 지금 사용 중인 모든 카드와 카테고리가 삭제되고, '
                '처음 설치했을 때의 기본 어휘판(핵심낱말 8개, 카테고리 5개)으로 '
                '되돌아갑니다.',
                style: detailStyle,
              ),
              SizedBox(height: 8),
              Text(
                '• 직접 추가한 카드 사진이 기기에서 모두 삭제됩니다.',
                style: detailStyle,
              ),
              SizedBox(height: 8),
              Text(
                '• 음성 속도·높낮이, 카드 열 수 등 설정도 기본값으로 돌아갑니다.',
                style: detailStyle,
              ),
              SizedBox(height: 8),
              Text(
                '• 이 작업은 되돌릴 수 없습니다.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12),
              Text(
                '지금 어휘판을 나중에 다시 쓸 수도 있다면, '
                '초기화 전에 백업을 먼저 내보내 두세요.',
                style: detailStyle,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'backup'),
            child: const Text('백업 먼저 내보내기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(context, 'reset'),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;

    if (choice == 'backup') {
      await _export(context);
      // 백업을 마친 뒤 다시 초기화 여부를 물어본다.
      if (context.mounted) await _resetAll(context);
      return;
    }
    if (choice != 'reset') return;

    await app.resetToDefault();
    if (context.mounted) {
      Navigator.of(context).pop(); // 초기화된 소통판을 바로 보여준다.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('전체 초기화가 완료되었습니다. 기본 어휘판으로 되돌아갔어요.'),
        ),
      );
    }
  }
}

/// 앱 업데이트 섹션 — 공개 배포 저장소에서 새 버전을 확인하고,
/// 사용자가 승인하면 내려받아 설치를 시작한다. (Android 전용)
class _UpdateSection extends StatefulWidget {
  const _UpdateSection();

  @override
  State<_UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends State<_UpdateSection> {
  final _service = UpdateService();
  UpdateCheckResult? _result;
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final result = await _service.check();
      if (!mounted) return;
      setState(() {
        _result = result;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = '업데이트를 확인하지 못했어요. 인터넷 연결을 확인해 주세요.';
      });
    }
  }

  Future<void> _downloadAndInstall() async {
    final result = _result;
    if (result?.apkUrl == null) return;
    final messenger = ScaffoldMessenger.of(context);

    final progress = ValueNotifier<double>(0);
    var cancelled = false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text('새 버전 다운로드 중 (v${result!.latestVersion})'),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: value == 0 ? null : value),
              const SizedBox(height: 12),
              Text('${(value * 100).round()}%'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.of(dialogContext).pop();
            },
            child: const Text('취소'),
          ),
        ],
      ),
    );

    try {
      final file = await _service.downloadApk(
        result!.apkUrl!,
        onProgress: (value) => progress.value = value,
      );
      if (!mounted || cancelled) return;
      Navigator.of(context).pop(); // 진행 다이얼로그 닫기
      // 시스템 설치 화면 열기. 처음이면 "이 출처 허용" 확인이 뜰 수 있다.
      await OpenFilex.open(file.path);
    } catch (_) {
      if (!mounted || cancelled) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('다운로드에 실패했어요. 잠시 후 다시 시도해 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return const SizedBox.shrink();

    final result = _result;
    Widget tile;
    if (_checking) {
      tile = const ListTile(
        leading: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        title: Text('업데이트 확인 중...'),
      );
    } else if (_error != null) {
      tile = ListTile(
        leading: const Icon(Icons.cloud_off),
        title: const Text('업데이트 확인 실패'),
        subtitle: Text('$_error 누르면 다시 확인해요.'),
        onTap: _check,
      );
    } else if (result != null && result.hasUpdate && result.apkUrl != null) {
      tile = ListTile(
        leading: Icon(Icons.system_update,
            color: Theme.of(context).colorScheme.primary),
        title: Text(
          '새 버전 v${result.latestVersion} 업데이트',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text('현재 v${result.currentVersion} · '
            '누르면 내려받은 뒤 설치를 시작해요.'),
        onTap: _downloadAndInstall,
      );
    } else {
      tile = ListTile(
        leading: const Icon(Icons.check_circle_outline),
        title: const Text('최신 버전을 사용 중이에요'),
        subtitle: Text(
            '현재 v${result?.currentVersion ?? ''} · 누르면 다시 확인해요.'),
        onTap: _check,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const _SectionHeader('업데이트'),
        tile,
      ],
    );
  }
}

/// 화면 고정(앱 고정) 섹션 — Android에서만 표시.
class _PinningSection extends StatefulWidget {
  const _PinningSection();

  @override
  State<_PinningSection> createState() => _PinningSectionState();
}

class _PinningSectionState extends State<_PinningSection> {
  final _pinning = PinningService();
  bool _pinned = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final pinned = await _pinning.isPinned();
    if (mounted) setState(() => _pinned = pinned);
  }

  Future<void> _start() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await _pinning.start();
    await _refresh();
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('화면 고정을 시작하지 못했습니다.')),
      );
      return;
    }
    messenger.showSnackBar(
      const SnackBar(
        content: Text('화면이 고정되었습니다. 해제는 설정의 "화면 고정 해제"에서 할 수 있어요.'),
      ),
    );
    // 아이가 바로 쓸 수 있게 소통판으로 돌아간다.
    navigator.popUntil((route) => route.isFirst);
  }

  Future<void> _stop() async {
    final messenger = ScaffoldMessenger.of(context);
    await _pinning.stop();
    await _refresh();
    messenger.showSnackBar(
      const SnackBar(content: Text('화면 고정이 해제되었습니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_pinning.isSupported) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const _SectionHeader('화면 고정'),
        if (!_pinned)
          ListTile(
            leading: const Icon(Icons.push_pin),
            title: const Text('화면 고정 시작'),
            subtitle: const Text(
                '아이가 홈·뒤로 버튼으로 앱을 나갈 수 없게 하고, '
                '화면이 자동으로 꺼지지 않게 해요. '
                '해제는 보호자 확인을 거쳐 이 설정에서만 할 수 있어요.'),
            onTap: _start,
          )
        else
          ListTile(
            leading: Icon(Icons.push_pin_outlined,
                color: Colors.red.shade600),
            title: Text(
              '화면 고정 해제',
              style: TextStyle(color: Colors.red.shade600),
            ),
            subtitle: const Text(
                '고정을 풀고 다른 앱으로 이동할 수 있게 해요. '
                '화면 자동 꺼짐도 원래대로 돌아와요.'),
            onTap: _stop,
          ),
      ],
    );
  }
}

/// Drive 백업 파일 목록 시트. 파일을 고르면 그 파일로 pop, 삭제도 가능.
class _DriveFileSheet extends StatefulWidget {
  const _DriveFileSheet({required this.drive, required this.initialFiles});

  final DriveBackupService drive;
  final List<DriveBackupFile> initialFiles;

  @override
  State<_DriveFileSheet> createState() => _DriveFileSheetState();
}

class _DriveFileSheetState extends State<_DriveFileSheet> {
  late final List<DriveBackupFile> _files = [...widget.initialFiles];

  static String _formatSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()}KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
  }

  static String _formatTime(DateTime? time) {
    if (time == null) return '';
    return '${time.year}-${time.month.toString().padLeft(2, '0')}-'
        '${time.day.toString().padLeft(2, '0')} '
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _delete(DriveBackupFile file) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('백업 삭제'),
        content: Text('Drive에서 "${file.name}"을(를) 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.drive.delete(file.id);
      if (!mounted) return;
      setState(() => _files.removeWhere((f) => f.id == file.id));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('삭제하지 못했습니다. 인터넷 연결을 확인해 주세요.')),
      );
    }
  }

  Future<void> _disconnect() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.drive.disconnect();
    } catch (_) {}
    navigator.pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Google 계정 연결을 해제했습니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.drive.connectedEmail;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.add_to_drive),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Google Drive 백업',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: _disconnect,
                  child: const Text('연결 해제'),
                ),
              ],
            ),
            if (email != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  email,
                  style:
                      TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ),
            const Divider(),
            if (_files.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Drive에 백업 파일이 없어요.\n'
                  '"백업 내보내기 → Google Drive에 저장"으로 먼저 올려 주세요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _files.length,
                  itemBuilder: (context, index) {
                    final file = _files[index];
                    final size = _formatSize(file.size);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.folder_zip_outlined),
                      title: Text(file.name,
                          overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        size.isEmpty
                            ? _formatTime(file.modifiedTime)
                            : '${_formatTime(file.modifiedTime)} · $size',
                      ),
                      trailing: IconButton(
                        tooltip: '삭제',
                        icon: Icon(Icons.delete_outline,
                            color: Colors.red.shade400),
                        onPressed: () => _delete(file),
                      ),
                      onTap: () => Navigator.pop(context, file),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
