import 'dart:math';

import '../models/content.dart';

enum LessonKind {
  words('Kelimeler 1', 'Yeni kelimeleri gör, dinle, eşleştir'),
  grammar('Dil bilgisi', 'Kuralı oku, cümlede kullan'),
  moreWords('Kelimeler 2', 'Kelime hazneni büyüt'),
  listening('Dinleme', 'Kısa bir kaydı dinle, soruları cevapla'),
  extraWords('Kelimeler 3', 'Konuya yakından bak'),
  wordsFour('Kelimeler 4', 'Konunun ayrıntılarına in'),
  talk('Stella ile konuş', 'Öğrendiklerini bir durumda kullan'),
  wordsFive('Kelimeler 5', 'Daha az bilinen kelimeler'),
  wordsSix('Kelimeler 6', 'Ünitenin son kelimeleri'),
  mixed('Ünite testi', 'Ünitedeki her şeyi tekrar et');

  const LessonKind(this.title, this.description);
  final String title;
  final String description;

  bool get teachesWords => switch (this) {
    words ||
    moreWords ||
    extraWords ||
    wordsFour ||
    wordsFive ||
    wordsSix => true,
    _ => false,
  };
}

String lessonId(Unit unit, LessonKind kind) => '${unit.id}-${kind.name}';

/// Ünitenin kaydı: dinle, istersen metnini ve Türkçesini aç.
class ListeningExercise extends Exercise {
  const ListeningExercise(this.passage);
  final Passage passage;
  @override
  bool get isGraded => false;
}

sealed class Exercise {
  const Exercise();

  /// Puanlanan alıştırmalar yanlış yapılırsa dersin sonunda yeniden gelir.
  bool get isGraded => true;
}

class WordCardExercise extends Exercise {
  const WordCardExercise(this.word);
  final Word word;
  @override
  bool get isGraded => false;
}

class GrammarNoteExercise extends Exercise {
  const GrammarNoteExercise(this.note, this.examples);
  final GrammarNote note;
  final List<PracticeSentence> examples;
  @override
  bool get isGraded => false;
}

enum ChoiceKind { enToTr, trToEn, listen, picture, gap, question }

class ChoiceExercise extends Exercise {
  const ChoiceExercise({
    required this.kind,
    required this.prompt,
    required this.options,
    required this.answer,
    this.hint = '',
    this.spoken = '',
    this.explanation = '',
  });

  final ChoiceKind kind;
  final String prompt;
  final List<String> options;
  final String answer;
  final String hint;

  /// Cevaptan sonra (dinlemede en başta) seslendirilecek İngilizce metin.
  final String spoken;
  final String explanation;
}

class BuildSentenceExercise extends Exercise {
  const BuildSentenceExercise({
    required this.sentence,
    required this.tiles,
    required this.answer,
  });

  final PracticeSentence sentence;

  /// Karıştırılmış kelimeler (şaşırtıcılar dahil).
  final List<String> tiles;
  final List<String> answer;

  bool check(List<String> built) {
    String normalize(List<String> t) => t.join(' ').toLowerCase();
    return normalize(built) == normalize(answer);
  }
}

class MatchExercise extends Exercise {
  const MatchExercise(this.pairs, this.rightOrder);
  final List<Word> pairs;

  /// Sağ sütunda Türkçelerin karışık sırası ([pairs] içindeki indeksler).
  final List<int> rightOrder;
}

class TypeWordExercise extends Exercise {
  const TypeWordExercise(this.word);
  final Word word;

  bool check(String typed) =>
      normalizeAnswer(typed) == normalizeAnswer(word.en);
}

/// Yazım farklarını (boşluk, büyük harf, son noktalama) hata saymamak için.
/// Türkçe klavyeden gelen "İ" ve "ı" harfleri de "i" kabul edilir.
String normalizeAnswer(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'i')
    .replaceAll('ı', 'i')
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll(RegExp(r'[.!?,]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Ünitenin içeriğinden ders üretir. Sıralama rastgele olduğu için aynı ders
/// ikinci açılışta farklı görünür; testlerde sabit tohumlu [Random] verilir.
class LessonBuilder {
  LessonBuilder(
    this.unit, {
    this.stickers = const StickerBook(),
    Random? random,
  }) : _random = random ?? Random();

  final Unit unit;

  /// Resmi olan kelimeler; resimli sorular bunlardan kurulur.
  final StickerBook stickers;
  final Random _random;

  /// Ünitenin 50 kelimesi altı derse bölünür.
  static List<Word> wordsOf(Unit unit, LessonKind kind) {
    final (from, to) = switch (kind) {
      LessonKind.words => (0, 8),
      LessonKind.moreWords => (8, 16),
      LessonKind.extraWords => (16, 25),
      LessonKind.wordsFour => (25, 33),
      LessonKind.wordsFive => (33, 41),
      LessonKind.wordsSix => (41, 50),
      _ => (0, 0),
    };
    return unit.words.sublist(from, to);
  }

  List<Exercise> build(LessonKind kind) => switch (kind) {
    LessonKind.listening => _listening(unit.listening!),
    // Konuşma dersi kendi ekranında açılır.
    LessonKind.talk => const [],
    LessonKind.grammar => _grammar(),
    LessonKind.mixed => _mixed(),
    _ => _words(wordsOf(unit, kind)),
  };

  List<T> _shuffled<T>(Iterable<T> items) => items.toList()..shuffle(_random);

  List<Exercise> _words(List<Word> words) {
    final half = words.length ~/ 2;
    return [
      for (final part in [words.sublist(0, half), words.sublist(half)]) ...[
        for (final w in part) WordCardExercise(w),
        ?picture(part),
        choice(part[0], ChoiceKind.enToTr),
        choice(part[1], ChoiceKind.listen),
        choice(part[2], ChoiceKind.trToEn),
        match(part),
      ],
    ];
  }

  List<Exercise> _listening(Passage p) => [
    ListeningExercise(p),
    for (final q in p.questions) question(q),
  ];

  ChoiceExercise question(TextQuestion q) => ChoiceExercise(
    kind: ChoiceKind.question,
    prompt: q.text,
    answer: q.answer,
    options: _shuffled([q.answer, ...q.wrong]),
  );

  List<Exercise> _grammar() {
    final s = unit.sentences;
    return [
      GrammarNoteExercise(unit.grammar, s.take(2).toList()),
      gap(s[0]),
      gap(s[1]),
      gap(s[2]),
      buildSentence(s[3]),
      gap(s[4]),
      buildSentence(s[0]),
    ];
  }

  List<Exercise> _mixed() {
    final words = _shuffled(unit.words);
    final sentences = _shuffled(unit.sentences);
    return [
      choice(words[0], ChoiceKind.trToEn),
      gap(sentences[0]),
      TypeWordExercise(words[1]),
      buildSentence(sentences[1]),
      choice(words[2], ChoiceKind.listen),
      match(words.sublist(4, 8)),
      gap(sentences[2]),
      TypeWordExercise(words[3]),
      choice(words[8], ChoiceKind.enToTr),
      gap(sentences[3]),
      choice(words[9], ChoiceKind.trToEn),
    ];
  }

  ChoiceExercise choice(Word word, ChoiceKind kind) {
    final others = _shuffled(
      unit.words.where((w) => w.en != word.en && w.tr != word.tr),
    ).take(3);
    final toTurkish = kind == ChoiceKind.enToTr;
    return ChoiceExercise(
      kind: kind,
      prompt: toTurkish ? word.en : (kind == ChoiceKind.listen ? '' : word.tr),
      answer: toTurkish ? word.tr : word.en,
      options: _shuffled([
        toTurkish ? word.tr : word.en,
        for (final o in others) toTurkish ? o.tr : o.en,
      ]),
      spoken: word.en,
      explanation: '${word.example}\n${word.exampleTr}',
    );
  }

  /// "Hangisi apple?" sorusu. Dört ayrı resim çıkmazsa soru kurulmaz.
  ChoiceExercise? picture(List<Word> words) {
    final own = _shuffled(words.where((w) => stickers.word(w.en) != null));
    if (own.isEmpty) return null;
    final word = own.first;
    final seen = {stickers.word(word.en)};
    final others = [
      for (final w in _shuffled(unit.words))
        if (stickers.word(w.en) case final s? when seen.add(s)) w.en,
    ];
    if (others.length < 3) return null;
    return ChoiceExercise(
      kind: ChoiceKind.picture,
      prompt: word.en,
      answer: word.en,
      options: _shuffled([word.en, ...others.take(3)]),
      spoken: word.en,
      explanation: '${word.tr}\n${word.example}',
    );
  }

  ChoiceExercise gap(PracticeSentence s) => ChoiceExercise(
    kind: ChoiceKind.gap,
    prompt: s.withBlank,
    answer: s.gap,
    options: _shuffled([s.gap, ...s.options]),
    hint: s.tr,
    spoken: s.en,
    explanation: s.why,
  );

  MatchExercise match(List<Word> words) =>
      MatchExercise(words, _shuffled(List.generate(words.length, (i) => i)));

  BuildSentenceExercise buildSentence(PracticeSentence s) {
    final answer = s.en
        .replaceAll(RegExp(r'[.!?,;]'), '')
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList();
    final lower = {for (final t in answer) t.toLowerCase()};
    // Şaşırtıcı olarak yalnızca tek kelimelik ve cümlede geçmeyen yanlışlar.
    final decoys = [
      for (final o in s.options)
        if (!o.contains(' ') && !lower.contains(o.toLowerCase())) o,
    ];
    return BuildSentenceExercise(
      sentence: s,
      answer: answer,
      tiles: _shuffled([...answer, ...decoys]),
    );
  }
}
