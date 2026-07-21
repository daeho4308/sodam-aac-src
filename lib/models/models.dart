import 'package:uuid/uuid.dart';

const _uuid = Uuid();

String newId() => _uuid.v4();

/// 카드 배경색 팔레트 (Fitzgerald Key 기반 의사소통판 색상 체계)
class AacPalette {
  static const int people = 0xFFFFF59D; // 노랑 — 사람
  static const int action = 0xFFC8E6C9; // 초록 — 행동/동사
  static const int noun = 0xFFFFE0B2; // 주황 — 사물/명사
  static const int feeling = 0xFFBBDEFB; // 파랑 — 기분/형용사
  static const int social = 0xFFF8BBD0; // 분홍 — 사회적 표현/핵심어
  static const int place = 0xFFE1BEE7; // 보라 — 장소
  static const int misc = 0xFFF5F5F5; // 회색 — 기타

  static const List<int> all = [
    social,
    people,
    action,
    noun,
    feeling,
    place,
    misc,
  ];

  static const Map<int, String> names = {
    social: '분홍 (사회적 표현)',
    people: '노랑 (사람)',
    action: '초록 (행동)',
    noun: '주황 (사물)',
    feeling: '파랑 (기분)',
    place: '보라 (장소)',
    misc: '회색 (기타)',
  };
}

/// 의사소통 카드 한 장.
///
/// 표시 우선순위: 사용자 사진([imageFile]) > 이모지([emoji]) > 텍스트만.
class CardItem {
  CardItem({
    String? id,
    required this.label,
    this.speakText,
    this.emoji,
    this.imageFile,
    this.imageSource,
    this.imageSourceId,
    this.audioFile,
    this.hidden = false,
    this.blocked = false,
    this.colorValue = AacPalette.misc,
  }) : id = id ?? newId();

  final String id;
  String label;

  /// 말할 문구. 비어 있으면 [label]을 말한다.
  String? speakText;

  /// 카드에 크게 표시할 이모지.
  String? emoji;

  /// 보호자가 추가한 사진 파일명 (images/ 디렉터리 기준 상대 경로).
  String? imageFile;

  /// 이미지 출처: 'arasaac'이면 ARASAAC 상징 (출처 표기 대상), null이면 직접 사진.
  String? imageSource;

  /// 출처가 ARASAAC일 때 픽토그램 ID.
  int? imageSourceId;

  /// 보호자가 녹음한 음성 파일명 (sounds/ 디렉터리 기준).
  /// 있으면 TTS 대신 이 녹음을 재생한다.
  String? audioFile;

  /// 숨긴 카드: 소통판에는 안 보이고 편집 모드에서만 흐리게 표시.
  bool hidden;

  /// '안 돼요' 표시(PECS의 universal no): 카드는 보이지만 금지 표시가
  /// 덧씌워지고, 눌러도 문장에 들어가지 않는다. 지금은 구할 수 없는
  /// 항목임을 아이에게 미리 알려주는 용도.
  bool blocked;

  int colorValue;

  String get speech =>
      (speakText != null && speakText!.trim().isNotEmpty) ? speakText! : label;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        if (speakText != null) 'speak': speakText,
        if (emoji != null) 'emoji': emoji,
        if (imageFile != null) 'image': imageFile,
        if (imageSource != null) 'imageSource': imageSource,
        if (imageSourceId != null) 'imageSourceId': imageSourceId,
        if (audioFile != null) 'audio': audioFile,
        if (hidden) 'hidden': hidden,
        if (blocked) 'blocked': blocked,
        'color': colorValue,
      };

  factory CardItem.fromJson(Map<String, dynamic> json) => CardItem(
        id: json['id'] as String? ?? newId(),
        label: json['label'] as String? ?? '',
        speakText: json['speak'] as String?,
        emoji: json['emoji'] as String?,
        imageFile: json['image'] as String?,
        imageSource: json['imageSource'] as String?,
        imageSourceId: json['imageSourceId'] as int?,
        audioFile: json['audio'] as String?,
        hidden: json['hidden'] as bool? ?? false,
        blocked: json['blocked'] as bool? ?? false,
        colorValue: json['color'] as int? ?? AacPalette.misc,
      );

  CardItem copy() => CardItem(
        id: id,
        label: label,
        speakText: speakText,
        emoji: emoji,
        imageFile: imageFile,
        imageSource: imageSource,
        imageSourceId: imageSourceId,
        audioFile: audioFile,
        hidden: hidden,
        blocked: blocked,
        colorValue: colorValue,
      );
}

/// 카드 묶음(폴더). 예: 먹을 것, 사람, 기분.
class Category {
  Category({
    String? id,
    required this.name,
    this.emoji,
    this.imageFile,
    this.imageSource,
    this.imageSourceId,
    this.colorValue = AacPalette.misc,
    List<CardItem>? cards,
  })  : id = id ?? newId(),
        cards = cards ?? [];

  final String id;
  String name;
  String? emoji;

  /// 카테고리 표시 이미지 (images/ 기준 파일명). 있으면 이모지 대신 표시.
  String? imageFile;

  /// 이미지 출처: 'arasaac'이면 출처 표기 대상.
  String? imageSource;
  int? imageSourceId;

  int colorValue;
  final List<CardItem> cards;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (emoji != null) 'emoji': emoji,
        if (imageFile != null) 'image': imageFile,
        if (imageSource != null) 'imageSource': imageSource,
        if (imageSourceId != null) 'imageSourceId': imageSourceId,
        'color': colorValue,
        'cards': cards.map((c) => c.toJson()).toList(),
      };

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String? ?? newId(),
        name: json['name'] as String? ?? '',
        emoji: json['emoji'] as String?,
        imageFile: json['image'] as String?,
        imageSource: json['imageSource'] as String?,
        imageSourceId: json['imageSourceId'] as int?,
        colorValue: json['color'] as int? ?? AacPalette.misc,
        cards: (json['cards'] as List<dynamic>? ?? [])
            .map((e) => CardItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// 앱 설정. 어휘판과 함께 저장/백업된다.
class AppSettings {
  AppSettings({
    this.ttsRate = 0.5,
    this.ttsPitch = 1.0,
    this.ttsVoiceName,
    this.ttsVoiceLocale,
    this.gridColumns = 5,
    this.speakOnTap = true,
    this.showCoreColumn = true,
    this.naturalSentence = false,
    this.hapticFeedback = true,
    this.autoBackup = true,
    this.repeatTapGuard = false,
    this.repeatTapWindow = 1.0,
    this.wordSuggestions = true,
    this.parentPin,
  });

  double ttsRate;
  double ttsPitch;

  /// 선택한 TTS 목소리. null이면 기기 기본 목소리.
  String? ttsVoiceName;
  String? ttsVoiceLocale;

  int gridColumns;

  /// 카드를 누르는 즉시 그 낱말을 말할지 여부.
  bool speakOnTap;

  /// 핵심낱말 고정 열 표시 여부.
  bool showCoreColumn;

  /// 문장을 쉼표 없이 잇고 조사 쌍("을/를" 등)을 받침에 맞게 붙일지 여부.
  bool naturalSentence;

  /// 카드를 누를 때 짧은 진동 (모바일 전용).
  bool hapticFeedback;

  /// 어휘판이 바뀌면 기기 문서 폴더에 자동으로 백업할지 여부.
  bool autoBackup;

  /// 같은 카드를 짧은 시간 안에 다시 누르면 무시할지 여부 (오터치 방지).
  bool repeatTapGuard;

  /// 연타 무시 시간(초). [repeatTapGuard]가 켜졌을 때만 쓰인다.
  double repeatTapWindow;

  /// 마지막 누른 카드 다음에 자주 이어 누른 카드를 제안할지 여부.
  bool wordSuggestions;

  /// 보호자 확인용 PIN(4자리). null이면 곱셈 문제로 확인한다.
  /// PIN을 5회 틀리면 곱셈 문제로 대신 확인할 수 있다 (분실 대비).
  String? parentPin;

  Map<String, dynamic> toJson() => {
        'ttsRate': ttsRate,
        'ttsPitch': ttsPitch,
        if (ttsVoiceName != null) 'ttsVoiceName': ttsVoiceName,
        if (ttsVoiceLocale != null) 'ttsVoiceLocale': ttsVoiceLocale,
        'gridColumns': gridColumns,
        'speakOnTap': speakOnTap,
        'showCoreColumn': showCoreColumn,
        'naturalSentence': naturalSentence,
        'hapticFeedback': hapticFeedback,
        'autoBackup': autoBackup,
        'repeatTapGuard': repeatTapGuard,
        'repeatTapWindow': repeatTapWindow,
        'wordSuggestions': wordSuggestions,
        if (parentPin != null) 'parentPin': parentPin,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        ttsRate: (json['ttsRate'] as num?)?.toDouble() ?? 0.5,
        ttsPitch: (json['ttsPitch'] as num?)?.toDouble() ?? 1.0,
        ttsVoiceName: json['ttsVoiceName'] as String?,
        ttsVoiceLocale: json['ttsVoiceLocale'] as String?,
        gridColumns: json['gridColumns'] as int? ?? 5,
        speakOnTap: json['speakOnTap'] as bool? ?? true,
        showCoreColumn: json['showCoreColumn'] as bool? ?? true,
        naturalSentence: json['naturalSentence'] as bool? ?? false,
        hapticFeedback: json['hapticFeedback'] as bool? ?? true,
        autoBackup: json['autoBackup'] as bool? ?? true,
        repeatTapGuard: json['repeatTapGuard'] as bool? ?? false,
        repeatTapWindow:
            (json['repeatTapWindow'] as num?)?.toDouble() ?? 1.0,
        wordSuggestions: json['wordSuggestions'] as bool? ?? true,
        parentPin: json['parentPin'] as String?,
      );
}

/// 저장된 자주 쓰는 문장. 카드 내용을 복사해 보관하므로
/// 원본 카드가 지워져도 유지된다.
class SavedSentence {
  SavedSentence({String? id, List<CardItem>? cards})
      : id = id ?? newId(),
        cards = cards ?? [];

  final String id;
  final List<CardItem> cards;

  String get label => cards.map((c) => c.label).join(' ');

  Map<String, dynamic> toJson() => {
        'id': id,
        'cards': cards.map((c) => c.toJson()).toList(),
      };

  factory SavedSentence.fromJson(Map<String, dynamic> json) => SavedSentence(
        id: json['id'] as String? ?? newId(),
        cards: (json['cards'] as List<dynamic>? ?? [])
            .map((e) => CardItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// 어휘판 전체: 핵심낱말 + 카테고리들 + 저장 문장 + 설정.
class BoardData {
  BoardData({
    this.version = 1,
    List<CardItem>? coreCards,
    List<Category>? categories,
    List<SavedSentence>? savedSentences,
    AppSettings? settings,
  })  : coreCards = coreCards ?? [],
        categories = categories ?? [],
        savedSentences = savedSentences ?? [],
        settings = settings ?? AppSettings();

  final int version;
  final List<CardItem> coreCards;
  final List<Category> categories;
  final List<SavedSentence> savedSentences;
  final AppSettings settings;

  Map<String, dynamic> toJson() => {
        'version': version,
        'coreCards': coreCards.map((c) => c.toJson()).toList(),
        'categories': categories.map((c) => c.toJson()).toList(),
        'savedSentences':
            savedSentences.map((s) => s.toJson()).toList(),
        'settings': settings.toJson(),
      };

  factory BoardData.fromJson(Map<String, dynamic> json) => BoardData(
        version: json['version'] as int? ?? 1,
        coreCards: (json['coreCards'] as List<dynamic>? ?? [])
            .map((e) => CardItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        categories: (json['categories'] as List<dynamic>? ?? [])
            .map((e) => Category.fromJson(e as Map<String, dynamic>))
            .toList(),
        savedSentences: (json['savedSentences'] as List<dynamic>? ?? [])
            .map((e) => SavedSentence.fromJson(e as Map<String, dynamic>))
            .toList(),
        settings: json['settings'] is Map<String, dynamic>
            ? AppSettings.fromJson(json['settings'] as Map<String, dynamic>)
            : AppSettings(),
      );

  /// 모든 카드(저장 문장 포함)를 순회한다.
  Iterable<CardItem> allCards() sync* {
    yield* coreCards;
    for (final category in categories) {
      yield* category.cards;
    }
    for (final sentence in savedSentences) {
      yield* sentence.cards;
    }
  }

  /// 어휘판 안의 모든 카드/카테고리가 참조하는 이미지 파일명 목록.
  Set<String> referencedImages() => {
        for (final c in allCards())
          if (c.imageFile != null) c.imageFile!,
        for (final cat in categories)
          if (cat.imageFile != null) cat.imageFile!,
      };

  /// 어휘판 안의 모든 카드가 참조하는 녹음 파일명 목록.
  Set<String> referencedSounds() => {
        for (final c in allCards())
          if (c.audioFile != null) c.audioFile!,
      };
}
