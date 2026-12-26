import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/content_repository.dart';
import '../data/storage.dart';
import '../models/chat_message.dart';
import '../models/content.dart';
import '../models/review_log.dart';
import '../models/saved_word.dart';
import '../services/tutor.dart' show Learner;
import 'exam.dart' show examPassScore;
import 'exercises.dart';
import 'interview.dart' show passScore;
import 'quiz.dart';
import 'sm2.dart';

enum AppearanceMode { system, light, dark }

/// Uygulamanın tek durum kaynağı. Her değişiklik depoya yazılır.
class AppState extends ChangeNotifier {
  AppState({
    required this.content,
    required this._storage,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const defaultModel = 'gemini-3.5-flash-lite';
  static const _maxStoredMessages = 60;

  final ContentRepository content;
  final Storage _storage;
  final DateTime Function() _clock;

  bool onboarded = false;
  String name = '';
  String levelId = 'A1';
  int dailyGoal = 30;
  AppearanceMode appearance = AppearanceMode.system;
  String apiKey = '';
  String model = defaultModel;

  /// Ders kimliği -> en iyi doğruluk yüzdesi.
  final Map<String, int> lessonScores = {};

  /// Seviye -> sınavda alınan en iyi yüzde.
  final Map<String, int> examScores = {};

  /// Gün (2026-12-24) -> kazanılan puan.
  final Map<String, int> xpByDay = {};
  final Map<String, SavedWord> _words = {};
  final List<ReviewLog> _logs = [];

  /// Seçilen alanın kimliği (backend, frontend...). Seçilmediyse boş.
  String trackId = '';

  /// Çalışılması biten yol haritası konuları.
  final Set<String> _studied = {};

  /// "backend-0" -> o düzeyin mülakatında alınan en iyi yüzde.
  final Map<String, int> interviewScores = {};
  StudyLanguage interviewLanguage = StudyLanguage.english;

  /// Soru kimliği -> kullanıcının son cevabı.
  final Map<String, String> _answers = {};

  /// "Hazırım" denen mülakat soruları.
  final Set<String> _ready = {};
  final Map<String, List<ChatMessage>> _chats = {};

  DateTime get now => _clock();
  Level get level => content.level(levelId);

  // --- Kalıcılık ---

  Future<void> load() async {
    try {
      final raw = await _storage.read();
      if (raw != null) _restore(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      // Bozuk ya da erişilemeyen kayıt uygulamanın açılmasını engellememeli.
      debugPrint('Kayıt okunamadı: $e');
    }
  }

  void _restore(Map<String, dynamic> json) {
    onboarded = json['onboarded'] as bool? ?? false;
    name = json['name'] as String? ?? '';
    levelId = json['level'] as String? ?? 'A1';
    dailyGoal = json['goal'] as int? ?? 30;
    appearance = AppearanceMode.values.firstWhere(
      (m) => m.name == json['appearance'],
      orElse: () => AppearanceMode.system,
    );
    apiKey = json['apiKey'] as String? ?? '';
    model = json['model'] as String? ?? defaultModel;
    lessonScores.addAll((json['lessons'] as Map? ?? {}).cast<String, int>());
    examScores.addAll((json['exams'] as Map? ?? {}).cast<String, int>());
    xpByDay.addAll((json['xp'] as Map? ?? {}).cast<String, int>());
    for (final w in json['words'] as List? ?? const []) {
      final word = SavedWord.fromJson(w as Map<String, dynamic>);
      _words[word.key] = word;
    }
    _logs.addAll([
      for (final l in json['logs'] as List? ?? const [])
        ReviewLog.fromJson(l as Map<String, dynamic>),
    ]);
    _answers.addAll((json['answers'] as Map? ?? {}).cast<String, String>());
    trackId = json['track'] as String? ?? '';
    _studied.addAll((json['studied'] as List? ?? const []).cast<String>());
    interviewScores.addAll(
      (json['interviews'] as Map? ?? {}).cast<String, int>(),
    );
    interviewLanguage = json['interviewLang'] == 'turkish'
        ? StudyLanguage.turkish
        : StudyLanguage.english;
    _ready.addAll((json['ready'] as List? ?? const []).cast<String>());
    for (final e in (json['chats'] as Map? ?? {}).entries) {
      _chats[e.key as String] = [
        for (final m in e.value as List)
          ChatMessage.fromJson(m as Map<String, dynamic>),
      ];
    }
  }

  Map<String, dynamic> toJson() => {
    'onboarded': onboarded,
    'name': name,
    'level': levelId,
    'goal': dailyGoal,
    'appearance': appearance.name,
    'apiKey': apiKey,
    'model': model,
    'lessons': lessonScores,
    'exams': examScores,
    'xp': xpByDay,
    'words': [for (final w in _words.values) w.toJson()],
    'logs': [for (final l in _logs) l.toJson()],
    'track': trackId,
    'studied': _studied.toList(),
    'interviews': interviewScores,
    'interviewLang': interviewLanguage.name,
    'answers': _answers,
    'ready': _ready.toList(),
    'chats': {
      for (final e in _chats.entries)
        e.key: [for (final m in e.value) m.toJson()],
    },
  };

  Future<void> _pendingWrite = Future.value();

  void _changed() {
    notifyListeners();
    final snapshot = jsonEncode(toJson());
    // Yazmalar sıraya girer; eski bir kayıt yenisinin üstüne yazamaz.
    _pendingWrite = _pendingWrite
        .then((_) => _storage.write(snapshot))
        .catchError((Object e) => debugPrint('Kayıt yazılamadı: $e'));
  }

  // --- Profil ---

  void completeOnboarding({
    required String name,
    required String levelId,
    required int dailyGoal,
    String trackId = '',
  }) {
    this.trackId = trackId;
    this.name = name.trim();
    this.levelId = levelId;
    this.dailyGoal = dailyGoal;
    onboarded = true;
    _changed();
  }

  void updateSettings({
    String? name,
    String? levelId,
    int? dailyGoal,
    AppearanceMode? appearance,
    String? apiKey,
    String? model,
  }) {
    this.name = name?.trim() ?? this.name;
    this.levelId = levelId ?? this.levelId;
    this.dailyGoal = dailyGoal ?? this.dailyGoal;
    this.appearance = appearance ?? this.appearance;
    this.apiKey = apiKey?.trim() ?? this.apiKey;
    if (model != null) {
      this.model = model.trim().isEmpty ? defaultModel : model.trim();
    }
    _changed();
  }

  void resetAll() {
    onboarded = false;
    name = '';
    levelId = 'A1';
    dailyGoal = 30;
    apiKey = '';
    model = defaultModel;
    appearance = AppearanceMode.system;
    lessonScores.clear();
    examScores.clear();
    xpByDay.clear();
    _words.clear();
    _logs.clear();
    trackId = '';
    _studied.clear();
    interviewScores.clear();
    interviewLanguage = StudyLanguage.english;
    _answers.clear();
    _ready.clear();
    _chats.clear();
    _changed();
  }

  // --- Puan ve seri ---

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int get todayXp => xpByDay[dayKey(now)] ?? 0;
  int get totalXp => xpByDay.values.fold(0, (a, b) => a + b);

  /// Kesintisiz çalışılan gün sayısı. Bugün henüz çalışılmadıysa seri bozulmaz,
  /// dünden sayılır.
  int get streak {
    final t = now;
    var offset = todayXp > 0 ? 0 : 1;
    var count = 0;
    while ((xpByDay[dayKey(DateTime(t.year, t.month, t.day - offset))] ?? 0) >
        0) {
      count++;
      offset++;
    }
    return count;
  }

  /// Bugünle biten 30 gün, eskiden yeniye.
  List<({DateTime day, int xp})> get lastThirtyDays => [
    for (var i = 29; i >= 0; i--)
      () {
        final day = DateTime(now.year, now.month, now.day - i);
        return (day: day, xp: xpByDay[dayKey(day)] ?? 0);
      }(),
  ];

  void addXp(int amount) {
    final key = dayKey(now);
    xpByDay[key] = (xpByDay[key] ?? 0) + amount;
    _changed();
  }

  // --- Dersler ---

  int? scoreOf(Unit unit, LessonKind kind) =>
      lessonScores[lessonId(unit, kind)];

  double levelProgress(Level level) {
    final total = level.units.length * LessonKind.values.length;
    var done = 0;
    for (final u in level.units) {
      for (final k in LessonKind.values) {
        if (scoreOf(u, k) != null) done++;
      }
    }
    return total == 0 ? 0 : done / total;
  }

  /// Seviyedeki ilk bitmemiş ders; hepsi bittiyse null.
  ({Unit unit, LessonKind kind})? nextLesson(Level level) {
    for (final u in level.units) {
      for (final k in LessonKind.values) {
        if (scoreOf(u, k) == null) return (unit: u, kind: k);
      }
    }
    return null;
  }

  /// Dersi kaydeder, kazanılan puanı döndürür.
  int completeLesson(Unit unit, LessonKind kind, int accuracy) {
    final id = lessonId(unit, kind);
    final best = lessonScores[id] ?? 0;
    lessonScores[id] = accuracy > best ? accuracy : best;
    final xp = 10 + accuracy ~/ 10;
    addXp(xp);
    return xp;
  }

  // --- Seviye sınavı ---

  bool hasPassed(String levelId) => (examScores[levelId] ?? 0) >= examPassScore;

  /// Sınav sonucunu kaydeder, kazanılan puanı döndürür.
  int completeExam(String levelId, int score) {
    final best = examScores[levelId] ?? 0;
    examScores[levelId] = score > best ? score : best;
    final xp = 20 + score ~/ 4;
    addXp(xp);
    return xp;
  }

  // --- Kelime defteri ---

  /// En yeni eklenen başta.
  List<SavedWord> get words =>
      _words.values.toList()..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  List<SavedWord> get dueWords =>
      _words.values.where((w) => w.isDue(now)).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  bool isSaved(String en) => _words.containsKey(SavedWord.keyOf(en));

  /// Metinde geçen hali (ör. "ideas") defterdeki bir kelimeye denk geliyor mu?
  bool isSavedForm(String raw) =>
      ContentRepository.baseForms(raw).any(_words.containsKey);

  void saveWord(Word word) {
    final key = SavedWord.keyOf(word.en);
    if (key.isEmpty || _words.containsKey(key)) return;
    _words[key] = SavedWord.fresh(word, now);
    _changed();
  }

  void removeWord(String en) {
    if (_words.remove(SavedWord.keyOf(en)) != null) _changed();
  }

  /// Silmeyi geri almak için: kelimeyi tekrar durumuyla birlikte yerine koyar.
  void restoreWord(SavedWord word) {
    _words[word.key] = word;
    _changed();
  }

  void toggleWord(Word word) =>
      isSaved(word.en) ? removeWord(word.en) : saveWord(word);

  /// Kart cevabını işler. Defterde olmayan teknik kelime ilk cevapta eklenir.
  void reviewWord(SavedWord word, Rating rating, {int responseMs = 0}) {
    _log(word, rating, ReviewSource.flashcard, responseMs);
    _words[word.key] = reviewSm2(word, rating, now);
    _changed();
  }

  /// Quiz cevabını işler: doğru 4, yanlış 1 puan. Zamanı gelmemiş bir kelimeyi
  /// doğru bilmek aralığı uzatmaz; yoksa arka arkaya quiz çözmek takvimi şişirir.
  void answerQuiz(Word word, {required bool correct, int responseMs = 0}) {
    final current =
        _words[SavedWord.keyOf(word.en)] ?? SavedWord.fresh(word, now);
    final rating = correct ? Rating.good : Rating.forgot;
    _log(current, rating, ReviewSource.quiz, responseMs);
    if (!correct || current.isDue(now)) {
      _words[current.key] = reviewSm2(current, rating, now);
    }
    _changed();
  }

  void _log(SavedWord w, Rating rating, ReviewSource source, int responseMs) =>
      _logs.add(
        ReviewLog(
          word: w.en,
          meaning: w.tr,
          topic: w.word.topic,
          source: source,
          rating: rating.value,
          responseMs: responseMs,
          intervalBefore: w.interval,
          at: now,
        ),
      );

  // --- Teknik kelimeler ---

  static const newWordsPerSession = 10;

  int studiedCount(TechTopic topic) =>
      topic.words.where((w) => isSaved(w.en)).length;

  /// Konunun bugünkü kartları: zamanı gelenler ve en fazla 10 yeni kelime.
  List<SavedWord> topicSession(TechTopic topic) {
    final due = dueWords.where((w) => w.word.topic == topic.id);
    final fresh = topic.words
        .where((w) => !isSaved(w.en))
        .take(newWordsPerSession)
        .map((w) => SavedWord.fresh(w, now));
    return [...due, ...fresh];
  }

  /// Quiz soruları. [topic] verilmezse bütün teknik kelimelerden ve defterden.
  List<QuizQuestion> newQuiz({TechTopic? topic, Random? random}) {
    bool fits(Word w) => topic == null || w.topic == topic.id;
    final all = [
      for (final t in content.topics) ...t.words,
      for (final t in track?.topics ?? const <StudyTopic>[]) ...t.words,
    ];
    final saved = [
      for (final w in dueWords)
        if (fits(w.word)) w.word,
      for (final h in hardestWords(limit: 1 << 30))
        if (_words[SavedWord.keyOf(h.word)] case final w?)
          if (fits(w.word)) w.word,
      for (final w in words)
        if (fits(w.word)) w.word,
    ];
    final rest = all.where(fits).toList()..shuffle(random);
    return buildQuiz(
      candidates: [...saved, ...rest],
      distractors: [...all, for (final w in words) w.word],
      random: random,
    );
  }

  // --- İstatistik ---

  List<ReviewLog> get logs => List.unmodifiable(_logs);

  /// Konuya göre doğru cevap oranı; hiç cevaplanmamış konular yer almaz.
  List<({String name, int correct, int total})> get topicAccuracy => [
    for (final id in {for (final l in _logs) l.topic})
      (
        name: content.topicName(id),
        correct: _logs.where((l) => l.topic == id && l.isCorrect).length,
        total: _logs.where((l) => l.topic == id).length,
      ),
  ];

  /// En çok yanlış yapılan kelimeler; eşitlikte yanlış oranı yüksek olan önde.
  List<({String word, String meaning, int wrong, int total})> hardestWords({
    int limit = 10,
  }) {
    final stats =
        <String, ({String word, String meaning, int wrong, int total})>{};
    for (final l in _logs) {
      final old = stats[l.word];
      stats[l.word] = (
        word: l.word,
        meaning: l.meaning,
        wrong: (old?.wrong ?? 0) + (l.isCorrect ? 0 : 1),
        total: (old?.total ?? 0) + 1,
      );
    }
    final list = stats.values.where((s) => s.wrong > 0).toList()
      ..sort((a, b) {
        final byCount = b.wrong.compareTo(a.wrong);
        return byCount != 0
            ? byCount
            : (b.wrong / b.total).compareTo(a.wrong / a.total);
      });
    return list.take(limit).toList();
  }

  String exportCsv() =>
      [ReviewLog.csvHeader, for (final l in _logs) l.toCsv()].join('\n');

  // --- Mülakat ---

  Set<String> get readyQuestions => Set.unmodifiable(_ready);
  bool isReady(InterviewQuestion q) => _ready.contains(q.id);
  static String _answerKey(InterviewQuestion q, StudyLanguage language) =>
      language.isTurkish ? '${q.id}#tr' : q.id;

  String answerOf(
    InterviewQuestion q, [
    StudyLanguage language = StudyLanguage.english,
  ]) => _answers[_answerKey(q, language)] ?? '';

  int readyCount(InterviewCategory c) => c.questions.where(isReady).length;

  void saveAnswer(
    InterviewQuestion q,
    String answer, [
    StudyLanguage language = StudyLanguage.english,
  ]) {
    final text = answer.trim();
    if (text == answerOf(q, language)) return;
    final key = _answerKey(q, language);
    text.isEmpty ? _answers.remove(key) : _answers[key] = text;
    _changed();
  }

  void setReady(InterviewQuestion q, bool ready) {
    ready ? _ready.add(q.id) : _ready.remove(q.id);
    _changed();
  }

  // --- Yol haritası ---

  Track? get track => content.track(trackId);

  void chooseTrack(Track track) {
    trackId = track.id;
    _changed();
  }

  void setInterviewLanguage(StudyLanguage language) {
    interviewLanguage = language;
    _changed();
  }

  bool isStudied(StudyTopic topic) => _studied.contains(topic.id);

  int studiedIn(TrackStage stage) => stage.topics.where(isStudied).length;

  /// Konuyu bitirir; terimleri de tekrar takvimine ekler.
  void completeTopic(StudyTopic topic) {
    if (!_studied.add(topic.id)) return;
    for (final w in topic.words) {
      _words.putIfAbsent(SavedWord.keyOf(w.en), () => SavedWord.fresh(w, now));
    }
    addXp(15);
  }

  /// Sıradaki çalışılmamış konu; hepsi bittiyse null.
  StudyTopic? nextTopic(Track track) {
    for (final t in track.topics) {
      if (!isStudied(t)) return t;
    }
    return null;
  }

  static const fullInterview = 3;
  static String interviewKey(Track track, int stage) => '${track.id}-$stage';

  int? interviewScoreOf(Track track, int stage) =>
      interviewScores[interviewKey(track, stage)];

  void saveInterviewScore(Track track, int stage, int score) {
    final key = interviewKey(track, stage);
    final best = interviewScores[key] ?? 0;
    interviewScores[key] = score > best ? score : best;
    _changed();
  }

  /// Hazırlık oranı: konuların bitmesi ve üç düzey ile tam mülakatın geçilmesi.
  double readiness(Track track) {
    final topics = track.topics.length;
    final studied = track.topics.where(isStudied).length;
    final passed = [
      for (var s = 0; s <= fullInterview; s++)
        if ((interviewScoreOf(track, s) ?? 0) >= passScore) s,
    ].length;
    return (studied + passed) / (topics + fullInterview + 1);
  }

  /// Bota verilen öğrenci bilgisi.
  Learner get learner => Learner(
    levelId: levelId,
    recentWords: [for (final w in words.take(8)) w.en],
  );

  // --- Sohbetler ---

  List<ChatMessage> chat(String scenarioId) =>
      List.unmodifiable(_chats[scenarioId] ?? const []);

  void setChat(String scenarioId, List<ChatMessage> messages) {
    final start = messages.length > _maxStoredMessages
        ? messages.length - _maxStoredMessages
        : 0;
    _chats[scenarioId] = messages.sublist(start);
    _changed();
  }

  void clearChat(String scenarioId) {
    _chats.remove(scenarioId);
    _changed();
  }
}
