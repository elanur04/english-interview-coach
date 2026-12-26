import 'dart:math';

import '../models/chat_message.dart';
import '../models/content.dart';
import 'grammar_hints.dart';

/// İnternet olmadan yapılan basit cevap kontrolü. Anlamı değil, beklenen
/// noktalara dair kelimelerin geçip geçmediğini ölçer.
class AnswerCheck {
  AnswerCheck(
    InterviewQuestion question,
    String answer, {
    StudyLanguage language = StudyLanguage.english,
  }) : wordCount = RegExp(r"[A-Za-zÇĞİÖŞÜçğıöşü']+").allMatches(answer).length,
       points = [
         for (final p in question.points)
           (label: p.label, found: _mentions(answer, p.keywords)),
       ],
       corrections = language.isTurkish ? const [] : GrammarHints.check(answer);

  final int wordCount;
  final List<({String label, bool found})> points;
  final List<Correction> corrections;

  static const minWords = 25;
  static const maxWords = 150;

  int get found => points.where((p) => p.found).length;

  /// Uzunluk uygunsa boş metin döner.
  String get lengthNote => wordCount < minWords
      ? 'Cevabın $wordCount kelime. Mülakatta kısa kalır, bir örnek ekle.'
      : wordCount > maxWords
      ? 'Cevabın $wordCount kelime. Bir buçuk dakikaya sığması için kısalt.'
      : '';

  static bool _mentions(String answer, List<String> keywords) {
    final text = answer.replaceAll('’', "'").replaceAll('İ', 'i');
    // "I" İngilizcede i, Türkçede ı olur; iki okunuş da denenir.
    final forms = [text.toLowerCase(), text.replaceAll('I', 'ı').toLowerCase()];
    return keywords.any((k) {
      // Kelime başından eşleşir: "learn", "learning"i bulur, "earn" bulmaz.
      final pattern = RegExp(
        '(?<![a-zçğıöşü])${RegExp.escape(k.toLowerCase())}',
      );
      return forms.any(pattern.hasMatch);
    });
  }
}

/// Bir düzeyin mülakatı: tanışma sorusu ve her konudan bir soru.
List<InterviewQuestion> stageInterview(
  TrackStage stage,
  InterviewQuestion opener, {
  Random? random,
}) {
  final rng = random ?? Random();
  return [
    opener,
    for (final t in stage.topics) t.questions[rng.nextInt(t.questions.length)],
  ];
}

/// Alanın tam mülakatı: tanışma, bir proje sorusu, her düzeyden iki konu.
List<InterviewQuestion> trackInterview(
  Track track,
  InterviewQuestion opener,
  List<InterviewQuestion> projectQuestions, {
  Random? random,
}) {
  final rng = random ?? Random();
  return [
    opener,
    projectQuestions[rng.nextInt(projectQuestions.length)],
    for (final s in track.stages)
      for (final t in (s.topics.toList()..shuffle(rng)).take(2))
        t.questions[rng.nextInt(t.questions.length)],
  ];
}

/// Beklenen noktaların yüzde kaçına değinildi?
int interviewScore(Iterable<AnswerCheck> checks) {
  final total = checks.fold(0, (n, c) => n + c.points.length);
  final found = checks.fold(0, (n, c) => n + c.found);
  return total == 0 ? 0 : (100 * found / total).round();
}

const passScore = 60;
