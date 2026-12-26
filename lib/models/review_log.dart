enum ReviewSource { flashcard, quiz }

/// Tek bir cevabın kaydı. Silinmeden birikir; istatistikler bundan hesaplanır.
class ReviewLog {
  const ReviewLog({
    required this.word,
    required this.meaning,
    required this.topic,
    required this.source,
    required this.rating,
    required this.responseMs,
    required this.intervalBefore,
    required this.at,
  });

  final String word;
  final String meaning;
  final String topic;
  final ReviewSource source;
  final int rating;
  final int responseMs;

  /// Cevaptan önceki aralık. "Aralık uzadıkça hatırlama nasıl değişiyor?"
  /// sorusu bu değer olmadan yanıtlanamaz.
  final int intervalBefore;
  final DateTime at;

  bool get isCorrect => rating >= 3;

  Map<String, dynamic> toJson() => {
    'w': word,
    'm': meaning,
    't': topic,
    's': source.name,
    'r': rating,
    'ms': responseMs,
    'i': intervalBefore,
    'at': at.toIso8601String(),
  };

  factory ReviewLog.fromJson(Map<String, dynamic> json) => ReviewLog(
    word: json['w'] as String,
    meaning: json['m'] as String? ?? '',
    topic: json['t'] as String? ?? '',
    source: json['s'] == 'quiz' ? ReviewSource.quiz : ReviewSource.flashcard,
    rating: json['r'] as int,
    responseMs: json['ms'] as int? ?? 0,
    intervalBefore: json['i'] as int? ?? 0,
    at: DateTime.parse(json['at'] as String),
  );

  static const csvHeader =
      'term,topic,source,rating,is_correct,response_ms,interval_before,created_at_utc';

  String toCsv() {
    final term = '"${word.replaceAll('"', '""')}"';
    return [
      term,
      topic,
      source.name,
      rating,
      isCorrect,
      responseMs,
      intervalBefore,
      at.toUtc().toIso8601String(),
    ].join(',');
  }
}
