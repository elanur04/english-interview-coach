import 'dart:math';

import '../models/content.dart';

enum QuizKind { definition, meaning, gap }

class QuizQuestion {
  const QuizQuestion({
    required this.word,
    required this.kind,
    required this.prompt,
    required this.options,
    required this.answer,
    this.hint = '',
  });

  final Word word;
  final QuizKind kind;
  final String prompt;
  final String hint;
  final List<String> options;
  final String answer;

  /// Cevaptan sonra gösterilen kısa açıklama.
  String get explanation => [
    '${word.en}: ${word.tr}',
    if (word.definition.isNotEmpty) word.definition,
  ].join('\n');
}

/// Öncelik sırasıyla verilen kelimelerden quiz kurar.
///
/// [candidates] en önemli kelimeden başlar (zamanı gelen, sık yanlış yapılan,
/// yeni). [distractors] yanlış seçeneklerin havuzudur.
List<QuizQuestion> buildQuiz({
  required List<Word> candidates,
  required List<Word> distractors,
  int length = 10,
  Random? random,
}) {
  final rng = random ?? Random();
  final seen = <String>{};
  final chosen = [
    for (final w in candidates)
      if (seen.add(w.en.toLowerCase())) w,
  ].take(length).toList()..shuffle(rng);

  return [
    for (var i = 0; i < chosen.length; i++)
      _question(chosen[i], distractors, rng, preferGap: i.isOdd),
  ];
}

QuizQuestion _question(
  Word word,
  List<Word> pool,
  Random rng, {
  required bool preferGap,
}) {
  final others = pool.where((w) => w.en != word.en && w.tr != word.tr).toList()
    ..shuffle(rng);
  // Aynı konudan seçenekler soruyu tahmin edilmesi zor hale getirir.
  final wrong = [
    ...others.where((w) => w.topic == word.topic),
    ...others.where((w) => w.topic != word.topic),
  ].take(3).toList();

  List<String> options(String Function(Word) field) =>
      [field(word), for (final w in wrong) field(w)]..shuffle(rng);

  final gap = preferGap ? blankOut(word) : null;
  if (gap != null) {
    return QuizQuestion(
      word: word,
      kind: QuizKind.gap,
      prompt: gap,
      hint: word.exampleTr,
      options: options((w) => w.en),
      answer: word.en,
    );
  }
  if (word.definition.isNotEmpty) {
    return QuizQuestion(
      word: word,
      kind: QuizKind.definition,
      prompt: word.definition,
      options: options((w) => w.en),
      answer: word.en,
    );
  }
  return QuizQuestion(
    word: word,
    kind: QuizKind.meaning,
    prompt: word.en,
    options: options((w) => w.tr),
    answer: word.tr,
  );
}

/// Örnek cümlede kelimenin yerini boşaltır. Kelime cümlede aynen geçmiyorsa
/// (ör. "visit" yerine "visited") null döner.
String? blankOut(Word word) {
  if (word.example.isEmpty) return null;
  final pattern = RegExp(
    "(?<![\\w'])${RegExp.escape(word.en)}(?![\\w'])",
    caseSensitive: false,
  );
  if (!pattern.hasMatch(word.example)) return null;
  return word.example.replaceFirst(pattern, '___');
}
