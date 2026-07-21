import 'dart:io';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../data/default_board.dart';
import '../models/models.dart';
import '../services/auto_backup_service.dart';
import '../services/board_store.dart';
import '../services/haptic_service.dart';
import '../services/sound_player.dart';
import '../services/stats_service.dart';
import '../services/tts_service.dart';
import '../utils/korean.dart';

/// 문장 스트립에 놓인 카드 한 장. 같은 카드를 여러 번 넣을 수 있으므로
/// 위치마다 고유 [uid]를 가진다 (드래그 재정렬 키로 사용).
class SentenceEntry {
  SentenceEntry(this.card) : uid = newId();

  final String uid;
  final CardItem card;
}

/// 다음 낱말 제안 한 건: 카드와 소속 카테고리 이름 (통계 기록용).
typedef Suggestion = ({CardItem card, String categoryName});

/// 앱 전역 상태: 어휘판, 문장 스트립, 편집 모드.
class AppState extends ChangeNotifier {
  AppState({
    required this.store,
    required this.tts,
    required this.stats,
    required BoardData board,
  }) : _board = board {
    if (_board.categories.isNotEmpty) {
      _selectedCategoryId = _board.categories.first.id;
    }
  }

  final BoardStore store;
  final TtsService tts;
  final StatsService stats;
  final SoundPlayer sound = SoundPlayer();
  final HapticService haptic = HapticService();
  late final AutoBackupService autoBackup = AutoBackupService(store, stats);

  BoardData _board;
  String? _selectedCategoryId;
  final List<SentenceEntry> _sentence = [];
  bool _editMode = false;

  /// 순차 재생 중단용 세대 카운터.
  int _speechGeneration = 0;

  BoardData get board => _board;
  AppSettings get settings => _board.settings;
  List<SentenceEntry> get sentence => List.unmodifiable(_sentence);
  bool get editMode => _editMode;

  /// 마지막 누른 카드 다음에 자주 이어 누른 카드 제안 (없으면 빈 목록).
  List<Suggestion> _suggestions = [];
  int _suggestionGeneration = 0;
  List<Suggestion> get suggestions => List.unmodifiable(_suggestions);

  Category? get selectedCategory {
    for (final c in _board.categories) {
      if (c.id == _selectedCategoryId) return c;
    }
    return _board.categories.isNotEmpty ? _board.categories.first : null;
  }

  Future<void> _persist() async {
    await store.save(_board);
    // 편집이 잦아들면(디바운스) 문서 폴더에 자동 백업을 남긴다.
    if (settings.autoBackup) autoBackup.schedule(() => _board);
  }

  // ── 말하기 ─────────────────────────────────────────────────

  void _haptic() {
    if (!settings.hapticFeedback) return;
    if (Platform.isAndroid || Platform.isIOS) {
      haptic.tap(); // 결과는 기다리지 않는다
    }
  }

  Future<void> _stopSpeech() async {
    _speechGeneration++;
    await sound.stop();
    await tts.stop();
  }

  /// 카드 하나 말하기: 녹음이 있으면 녹음, 없으면 TTS.
  Future<void> speakCard(CardItem card) async {
    await _stopSpeech();
    if (card.audioFile != null) {
      final file = await store.soundFile(card.audioFile!);
      if (await file.exists()) {
        await sound.play(file);
        return;
      }
    }
    await tts.speak(card.speech);
  }

  /// 카드 목록을 문장으로 말한다.
  /// 녹음 카드가 섞여 있으면 한 장씩 순차 재생하고,
  /// 전부 TTS면 한 문장으로 합쳐 말한다 (자연스러운 문장 설정 반영).
  Future<void> speakCards(List<CardItem> cards) async {
    if (cards.isEmpty) return;
    await _stopSpeech();
    final generation = _speechGeneration;

    final hasRecording = cards.any((c) => c.audioFile != null);
    if (!hasRecording) {
      final tokens = cards.map((c) => c.speech);
      final text = settings.naturalSentence
          ? buildNaturalSentence(tokens)
          : tokens.join(', ');
      await tts.speak(text);
      return;
    }

    for (final card in cards) {
      if (generation != _speechGeneration) return; // 중단됨
      if (card.audioFile != null) {
        final file = await store.soundFile(card.audioFile!);
        if (await file.exists()) {
          await sound.playAndWait(file);
          continue;
        }
      }
      await tts.speakAndWait(card.speech);
    }
  }

  // ── 의사소통 ────────────────────────────────────────────────

  void selectCategory(String id) {
    _selectedCategoryId = id;
    notifyListeners();
  }

  /// 연타 무시용: 마지막으로 누른 카드와 시각.
  String? _lastTapCardId;
  DateTime? _lastTapAt;

  void tapCard(CardItem card, {String categoryName = '핵심낱말'}) {
    // '안 돼요' 표시 카드: 지금은 고를 수 없음 — 문장에 넣지 않고 말하지
    // 않는다. 눌림 애니메이션과 진동으로 터치 자체는 인지시켜 준다.
    if (card.blocked) {
      _haptic();
      return;
    }
    final now = DateTime.now();
    if (settings.repeatTapGuard &&
        card.id == _lastTapCardId &&
        _lastTapAt != null &&
        now.difference(_lastTapAt!) <
            Duration(
                milliseconds: (settings.repeatTapWindow * 1000).round())) {
      return; // 같은 카드 연타 — 무시 (일부러 반복하려면 잠시 기다렸다 누른다)
    }
    _lastTapCardId = card.id;
    _lastTapAt = now;
    _haptic();
    _sentence.add(SentenceEntry(card));
    if (settings.speakOnTap) {
      speakCard(card);
    }
    stats.logTap(card, categoryName); // 실패해도 무시 (내부 처리)
    _syncSuggestions();
    notifyListeners();
  }

  /// 문장 스트립의 마지막 카드에 맞춰 다음 낱말 제안을 갱신한다.
  Future<void> _syncSuggestions() async {
    final generation = ++_suggestionGeneration;
    if (!settings.wordSuggestions || _sentence.isEmpty) {
      if (_suggestions.isNotEmpty) {
        _suggestions = [];
        notifyListeners();
      }
      return;
    }
    final lastId = _sentence.last.card.id;
    final ids = await stats.suggestNext(lastId);
    if (generation != _suggestionGeneration) return; // 그새 또 눌렀다
    _suggestions = [
      for (final id in ids)
        if (_findCard(id) case final found?)
          if (!found.card.hidden &&
              !found.card.blocked &&
              found.card.id != lastId)
            found,
    ];
    notifyListeners();
  }

  /// 어휘판에서 카드를 id로 찾는다 (저장 문장의 복사본은 제외).
  Suggestion? _findCard(String id) {
    for (final c in _board.coreCards) {
      if (c.id == id) return (card: c, categoryName: '핵심낱말');
    }
    for (final cat in _board.categories) {
      for (final c in cat.cards) {
        if (c.id == id) return (card: c, categoryName: cat.name);
      }
    }
    return null;
  }

  void speakSentence() {
    if (_sentence.isEmpty) return;
    speakCards(_sentence.map((e) => e.card).toList());
    stats.logSentence(_sentence.length);
  }

  void backspaceSentence() {
    if (_sentence.isEmpty) return;
    _sentence.removeLast();
    _syncSuggestions();
    notifyListeners();
  }

  void removeSentenceEntry(String uid) {
    _sentence.removeWhere((e) => e.uid == uid);
    _syncSuggestions();
    notifyListeners();
  }

  void reorderSentence(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _sentence.length) return;
    if (newIndex > oldIndex) newIndex--;
    final entry = _sentence.removeAt(oldIndex);
    _sentence.insert(newIndex.clamp(0, _sentence.length), entry);
    _syncSuggestions();
    notifyListeners();
  }

  void clearSentence() {
    if (_sentence.isEmpty) return;
    _sentence.clear();
    _stopSpeech();
    _syncSuggestions();
    notifyListeners();
  }

  // ── 자주 쓰는 문장 ──────────────────────────────────────────

  /// 현재 문장 스트립을 저장한다. 비어 있으면 null.
  Future<SavedSentence?> saveCurrentSentence() async {
    if (_sentence.isEmpty) return null;
    final saved = SavedSentence(
      cards: _sentence.map((e) => e.card.copy()).toList(),
    );
    _board.savedSentences.add(saved);
    await _persist();
    notifyListeners();
    return saved;
  }

  Future<void> deleteSavedSentence(String id) async {
    _board.savedSentences.removeWhere((s) => s.id == id);
    await _persist();
    await store.pruneUnusedImages(_board);
    notifyListeners();
  }

  void speakSavedSentence(SavedSentence saved) {
    speakCards(saved.cards);
    stats.logSentence(saved.cards.length);
  }

  // ── 보호자 게이트 ───────────────────────────────────────────

  /// 게이트 통과 유지 시간. 이 안에 다시 들어가면 확인을 생략한다.
  static const gateGrace = Duration(minutes: 5);

  DateTime? _lastGatePass;

  /// 최근에 게이트를 통과해 재확인이 필요 없는 상태인지.
  bool get gateRecentlyPassed =>
      _lastGatePass != null &&
      DateTime.now().difference(_lastGatePass!) < gateGrace;

  /// 게이트 통과(또는 생략 사용) 시각을 기록한다. 쓸 때마다 갱신되므로
  /// 계속 작업하는 동안에는 다시 묻지 않는다. 앱을 재시작하면 초기화된다.
  void markGatePassed() {
    _lastGatePass = DateTime.now();
  }

  // ── 편집 모드 ───────────────────────────────────────────────

  void setEditMode(bool value) {
    _editMode = value;
    notifyListeners();
  }

  Future<void> upsertCard({
    required CardItem card,
    String? categoryId, // null이면 핵심낱말
  }) async {
    final list = categoryId == null
        ? _board.coreCards
        : _board.categories.firstWhere((c) => c.id == categoryId).cards;
    final index = list.indexWhere((c) => c.id == card.id);
    if (index >= 0) {
      list[index] = card;
    } else {
      list.add(card);
    }
    await _persist();
    // 교체되어 더 이상 참조되지 않는 사진/녹음 정리.
    await store.pruneUnusedImages(_board);
    notifyListeners();
  }

  Future<void> deleteCard({required String cardId, String? categoryId}) async {
    final list = categoryId == null
        ? _board.coreCards
        : _board.categories.firstWhere((c) => c.id == categoryId).cards;
    list.removeWhere((c) => c.id == cardId);
    _sentence.removeWhere((e) => e.card.id == cardId);
    await _persist();
    await store.pruneUnusedImages(_board);
    notifyListeners();
  }

  /// 카드 숨김 상태만 바꾼다 (통계 화면의 "숨기기" 버튼 등).
  Future<bool> setCardHidden({
    required String cardId,
    required bool hidden,
  }) async {
    final found = _findCard(cardId);
    if (found == null) return false;
    found.card.hidden = hidden;
    await _persist();
    notifyListeners();
    return true;
  }

  /// 카드를 핵심낱말 열에 복사한다 (새 id의 독립 카드).
  ///
  /// 원본은 카테고리에 그대로 남는다 — AAC 어휘판에서 흔한 중복 배치.
  Future<void> promoteToCore(CardItem source) async {
    _board.coreCards.add(CardItem(
      label: source.label,
      speakText: source.speakText,
      emoji: source.emoji,
      imageFile: source.imageFile,
      imageSource: source.imageSource,
      imageSourceId: source.imageSourceId,
      audioFile: source.audioFile,
      colorValue: source.colorValue,
    ));
    await _persist();
    notifyListeners();
  }

  Future<void> moveCard({
    required String cardId,
    String? categoryId,
    required int delta,
  }) async {
    final list = categoryId == null
        ? _board.coreCards
        : _board.categories.firstWhere((c) => c.id == categoryId).cards;
    final index = list.indexWhere((c) => c.id == cardId);
    if (index < 0) return;
    final newIndex = (index + delta).clamp(0, list.length - 1);
    if (newIndex == index) return;
    final card = list.removeAt(index);
    list.insert(newIndex, card);
    await _persist();
    notifyListeners();
  }

  /// 드래그 순서 변경: [movedCardId] 카드를 [targetCardId] 카드 위치로 옮긴다.
  Future<void> reorderCard({
    String? categoryId,
    required String movedCardId,
    required String targetCardId,
  }) async {
    final list = categoryId == null
        ? _board.coreCards
        : _board.categories.firstWhere((c) => c.id == categoryId).cards;
    final from = list.indexWhere((c) => c.id == movedCardId);
    final to = list.indexWhere((c) => c.id == targetCardId);
    if (from < 0 || to < 0 || from == to) return;
    final card = list.removeAt(from);
    list.insert(to, card);
    await _persist();
    notifyListeners();
  }

  Future<void> upsertCategory(Category category) async {
    final index =
        _board.categories.indexWhere((c) => c.id == category.id);
    if (index >= 0) {
      _board.categories[index] = category;
    } else {
      _board.categories.add(category);
      _selectedCategoryId = category.id;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> deleteCategory(String categoryId) async {
    _board.categories.removeWhere((c) => c.id == categoryId);
    if (_selectedCategoryId == categoryId) {
      _selectedCategoryId =
          _board.categories.isNotEmpty ? _board.categories.first.id : null;
    }
    await _persist();
    await store.pruneUnusedImages(_board);
    notifyListeners();
  }

  Future<void> updateSettings(void Function(AppSettings) mutate) async {
    mutate(settings);
    await tts.applySettings(settings);
    await _persist();
    notifyListeners();
  }

  /// 어휘판·사진·설정을 모두 지우고 처음 설치 상태의 기본 어휘판으로 되돌린다.
  Future<void> resetToDefault() async {
    _board = buildDefaultBoard();
    _sentence.clear();
    _editMode = false;
    _selectedCategoryId =
        _board.categories.isNotEmpty ? _board.categories.first.id : null;
    await store.save(_board);
    // 기본 어휘판은 사진/녹음을 쓰지 않으므로 사용자 파일이 모두 삭제된다.
    await store.pruneUnusedImages(_board);
    await tts.applySettings(_board.settings);
    notifyListeners();
  }

  /// 백업 복원 후 어휘판 전체 교체.
  void replaceBoard(BoardData board) {
    _board = board;
    _sentence.clear();
    _selectedCategoryId =
        board.categories.isNotEmpty ? board.categories.first.id : null;
    tts.applySettings(board.settings);
    notifyListeners();
  }

  Future<File> imageFile(String name) => store.imageFile(name);
}
