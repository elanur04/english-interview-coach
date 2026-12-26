import 'content.dart';

/// Kullanıcının çalıştığı ya da deftere kaydettiği kelime ve tekrar durumu.
class SavedWord {
  const SavedWord({
    required this.word,
    required this.addedAt,
    required this.dueAt,
    this.ease = initialEase,
    this.repetitions = 0,
    this.interval = 0,
  });

  /// Henüz hiç tekrar edilmemiş kelime; hemen sorulabilir.
  const SavedWord.fresh(this.word, DateTime now)
    : addedAt = now,
      dueAt = now,
      ease = initialEase,
      repetitions = 0,
      interval = 0;

  final Word word;
  final DateTime addedAt;

  /// Bu andan itibaren tekrar listesine girer.
  final DateTime dueAt;

  /// SM-2 alanları: kolaylık katsayısı, üst üste hatırlama sayısı, gün aralığı.
  final double ease;
  final int repetitions;
  final int interval;

  static const initialEase = 2.5;
  static const learnedInterval = 21;

  String get en => word.en;
  String get tr => word.tr;

  /// Aynı kelimeyi büyük/küçük harf farkıyla iki kez kaydetmemek için anahtar.
  static String keyOf(String en) => en.trim().toLowerCase();
  String get key => keyOf(en);

  bool get isNew => repetitions == 0 && interval == 0;
  bool get isLearned => interval >= learnedInterval;
  bool isDue(DateTime now) => !dueAt.isAfter(now);

  SavedWord reviewed({
    required double ease,
    required int repetitions,
    required int interval,
    required DateTime dueAt,
  }) => SavedWord(
    word: word,
    addedAt: addedAt,
    dueAt: dueAt,
    ease: ease,
    repetitions: repetitions,
    interval: interval,
  );

  Map<String, dynamic> toJson() => {
    'en': word.en,
    'tr': word.tr,
    'pos': word.pos,
    'ex': word.example,
    'exTr': word.exampleTr,
    if (word.definition.isNotEmpty) 'def': word.definition,
    if (word.topic.isNotEmpty) 'topic': word.topic,
    'ease': ease,
    'reps': repetitions,
    'interval': interval,
    'added': addedAt.toIso8601String(),
    'due': dueAt.toIso8601String(),
  };

  factory SavedWord.fromJson(Map<String, dynamic> json) {
    // İlk sürüm beş kutulu bir sistem kullanıyordu; kutular aralığa çevrilir.
    const oldIntervals = [0, 2, 4, 9, 21, 45];
    final box = (json['box'] as int? ?? 0).clamp(0, oldIntervals.length - 1);
    return SavedWord(
      word: Word.fromJson(json, topic: json['topic'] as String? ?? ''),
      ease: (json['ease'] as num?)?.toDouble() ?? initialEase,
      repetitions: json['reps'] as int? ?? box,
      interval: json['interval'] as int? ?? oldIntervals[box],
      addedAt: DateTime.parse(json['added'] as String),
      dueAt: DateTime.parse(json['due'] as String),
    );
  }
}
