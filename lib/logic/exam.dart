import 'dart:math';

import '../models/content.dart';
import 'exercises.dart';

/// Seviye sınavını geçmek için gereken yüzde.
const examPassScore = 70;

enum ExamSection {
  vocabulary('Kelime', 10),
  grammar('Dil bilgisi', 10),
  reading('Okuma', 4),
  listening('Dinleme', 6);

  const ExamSection(this.title, this.count);
  final String title;
  final int count;
}

class ExamItem {
  const ExamItem(this.section, this.question, {this.passage});

  final ExamSection section;
  final ChoiceExercise question;

  /// Sorunun ait olduğu okuma ya da dinleme metni.
  final Passage? passage;
}

/// Bir seviyenin sınavı. Sorular ünitelerden ve metin havuzundan her seferinde
/// yeniden seçilir, bu yüzden tekrar girişte aynı sınav gelmez.
List<ExamItem> buildExam(Level level, ExamContent content, {Random? random}) {
  final r = random ?? Random();
  List<T> mix<T>(Iterable<T> items) => items.toList()..shuffle(r);
  final builders = {
    for (final u in level.units) u: LessonBuilder(u, random: r),
  };

  final words = mix([
    for (final u in level.units)
      for (final w in u.words) (unit: u, word: w),
  ]).take(ExamSection.vocabulary.count);
  final sentences = mix([
    for (final u in level.units)
      for (final s in u.sentences) (unit: u, sentence: s),
  ]).take(ExamSection.grammar.count);
  final reading = mix(content.reading).first;

  ChoiceExercise ask(TextQuestion q) => builders.values.first.question(q);

  return [
    for (final (i, w) in words.indexed)
      ExamItem(
        ExamSection.vocabulary,
        builders[w.unit]!.choice(
          w.word,
          i.isEven ? ChoiceKind.trToEn : ChoiceKind.enToTr,
        ),
      ),
    for (final s in sentences)
      ExamItem(ExamSection.grammar, builders[s.unit]!.gap(s.sentence)),
    for (final q in reading.questions)
      ExamItem(ExamSection.reading, ask(q), passage: reading),
    for (final p in content.listening)
      for (final q in p.questions)
        ExamItem(ExamSection.listening, ask(q), passage: p),
  ];
}

class ExamResult {
  ExamResult(this.items, this.answers);

  final List<ExamItem> items;

  /// Sorunun sırası -> verilen cevap. Boş bırakılanlar yer almaz.
  final Map<int, String> answers;

  bool isCorrect(int i) => answers[i] == items[i].question.answer;

  ({int correct, int total}) of(ExamSection s) => (
    correct: [
      for (var i = 0; i < items.length; i++)
        if (items[i].section == s && isCorrect(i)) i,
    ].length,
    total: items.where((x) => x.section == s).length,
  );

  /// Dört bölüm eşit ağırlıktadır; soru sayısı çok olan bölüm baskın çıkmaz.
  int get score {
    var sum = 0.0;
    for (final s in ExamSection.values) {
      final r = of(s);
      if (r.total > 0) sum += r.correct / r.total;
    }
    return (100 * sum / ExamSection.values.length).round();
  }

  bool get passed => score >= examPassScore;

  /// Yüzdesi en düşük bölüm; öneri buna göre yazılır.
  ExamSection get weakest => ExamSection.values.reduce((a, b) {
    double p(ExamSection s) => of(s).correct / max(1, of(s).total);
    return p(b) < p(a) ? b : a;
  });
}
