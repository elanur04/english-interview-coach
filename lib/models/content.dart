/// Ders içeriğinin modelleri. Veriler assets/content/ altındaki JSON'lardan gelir.
library;

class Level {
  const Level({
    required this.id,
    required this.name,
    required this.goal,
    required this.units,
  });

  final String id;
  final String name;
  final String goal;
  final List<Unit> units;

  factory Level.fromJson(Map<String, dynamic> json) => Level(
    id: json['id'] as String,
    name: json['name'] as String,
    goal: json['goal'] as String,
    units: [
      for (final u in json['units'] as List)
        Unit.fromJson(u as Map<String, dynamic>),
    ],
  );
}

class Unit {
  const Unit({
    required this.id,
    required this.title,
    required this.goal,
    required this.words,
    required this.grammar,
    required this.sentences,
    this.listening,
  });

  final String id;
  final String title;
  final String goal;
  final List<Word> words;
  final GrammarNote grammar;
  final List<PracticeSentence> sentences;
  final Passage? listening;

  /// Ünitenin konuşma durumunun kimliği.
  String get situationId => 'unit-$id';

  factory Unit.fromJson(Map<String, dynamic> json) => Unit(
    id: json['id'] as String,
    title: json['title'] as String,
    goal: json['goal'] as String,
    words: [
      for (final w in json['words'] as List)
        Word.fromJson(w as Map<String, dynamic>),
    ],
    grammar: GrammarNote.fromJson(json['grammar'] as Map<String, dynamic>),
    sentences: [
      for (final s in json['sentences'] as List)
        PracticeSentence.fromJson(s as Map<String, dynamic>),
    ],
    listening: json['listening'] == null
        ? null
        : Passage.fromJson(json['listening'] as Map<String, dynamic>),
  );
}

/// Dinleme ya da okuma metni ve soruları.
class Passage {
  const Passage({
    required this.title,
    required this.text,
    required this.questions,
    this.translation = '',
  });

  final String title;
  final String text;
  final String translation;
  final List<TextQuestion> questions;

  factory Passage.fromJson(Map<String, dynamic> json) => Passage(
    title: json['title'] as String,
    text: json['text'] as String,
    translation: json['textTr'] as String? ?? '',
    questions: [
      for (final q in json['questions'] as List)
        TextQuestion.fromJson(q as Map<String, dynamic>),
    ],
  );
}

class TextQuestion {
  const TextQuestion({
    required this.text,
    required this.answer,
    required this.wrong,
  });

  final String text;
  final String answer;
  final List<String> wrong;

  factory TextQuestion.fromJson(Map<String, dynamic> json) => TextQuestion(
    text: json['q'] as String,
    answer: json['answer'] as String,
    wrong: (json['options'] as List).cast<String>(),
  );
}

/// Bir seviyenin sınavında kullanılan metin havuzu.
class ExamContent {
  const ExamContent({
    required this.levelId,
    required this.minutes,
    required this.reading,
    required this.listening,
  });

  final String levelId;
  final int minutes;
  final List<Passage> reading;
  final List<Passage> listening;

  factory ExamContent.fromJson(Map<String, dynamic> json) => ExamContent(
    levelId: json['level'] as String,
    minutes: json['minutes'] as int,
    reading: [
      for (final p in json['reading'] as List)
        Passage.fromJson(p as Map<String, dynamic>),
    ],
    listening: [
      for (final p in json['listening'] as List)
        Passage.fromJson(p as Map<String, dynamic>),
    ],
  );
}

class Word {
  const Word({
    required this.en,
    required this.tr,
    this.pos = '',
    this.example = '',
    this.exampleTr = '',
    this.definition = '',
    this.topic = '',
    this.level = '',
  });

  final String en;
  final String tr;

  /// Basit İngilizce tanım. Yalnızca teknik kelimelerde dolu.
  final String definition;

  /// Teknik konunun kimliği (db, web...). Genel kelimelerde boş.
  final String topic;
  final String level;

  /// Kelime türü: isim, fiil, sıfat...
  final String pos;
  final String example;
  final String exampleTr;

  factory Word.fromJson(Map<String, dynamic> json, {String topic = ''}) => Word(
    en: json['en'] as String,
    tr: json['tr'] as String,
    pos: json['pos'] as String? ?? '',
    example: json['ex'] as String? ?? '',
    exampleTr: json['exTr'] as String? ?? '',
    definition: json['def'] as String? ?? '',
    topic: topic,
    level: json['level'] as String? ?? '',
  );
}

class GrammarNote {
  const GrammarNote({required this.title, required this.body});

  final String title;
  final String body;

  factory GrammarNote.fromJson(Map<String, dynamic> json) =>
      GrammarNote(title: json['title'] as String, body: json['body'] as String);
}

/// Hem boşluk doldurma hem cümle kurma alıştırmasına kaynak olan cümle.
class PracticeSentence {
  const PracticeSentence({
    required this.en,
    required this.tr,
    required this.gap,
    required this.options,
    required this.why,
  });

  final String en;
  final String tr;

  /// Cümlede boş bırakılacak ifade.
  final String gap;

  /// Yanlış seçenekler.
  final List<String> options;

  /// Doğru cevabın kısa açıklaması.
  final String why;

  factory PracticeSentence.fromJson(Map<String, dynamic> json) =>
      PracticeSentence(
        en: json['en'] as String,
        tr: json['tr'] as String,
        gap: json['gap'] as String,
        options: (json['options'] as List).cast<String>(),
        why: json['why'] as String,
      );

  /// Boşluklu hali: "She ___ my teacher."
  String get withBlank {
    final pattern = RegExp("(?<![\\w'])${RegExp.escape(gap)}(?![\\w'])");
    return en.replaceFirst(pattern, '___');
  }
}

class PlacementQuestion {
  const PlacementQuestion({
    required this.level,
    required this.text,
    required this.answer,
    required this.options,
  });

  final String level;
  final String text;
  final String answer;
  final List<String> options;

  factory PlacementQuestion.fromJson(Map<String, dynamic> json) =>
      PlacementQuestion(
        level: json['level'] as String,
        text: json['text'] as String,
        answer: json['answer'] as String,
        options: (json['options'] as List).cast<String>(),
      );
}

/// Bir sohbet senaryosu. [turns] yalnızca çevrimdışı pratik modunda kullanılır;
/// yapay zekâ modunda [role] botun rolünü belirler.
class Scenario {
  const Scenario({
    required this.id,
    required this.level,
    required this.title,
    required this.goal,
    required this.role,
    required this.opening,
    required this.turns,
    this.isWork = false,
  });

  final String id;

  /// İş ve mülakat provası mı, günlük konuşma mı?
  final bool isWork;

  /// Bir üniteye bağlı durum mu?
  bool get isUnit => id.startsWith('unit-');
  final String level;
  final String title;
  final String goal;
  final String role;
  final ScriptLine opening;
  final List<ScriptLine> turns;

  static const String freeTalkId = 'free';
  bool get isFreeTalk => id == freeTalkId;

  /// Botun önce söyleyeceği satır ve ardından gelen bütün yanıtlar.
  List<ScriptLine> get lines => [opening, ...turns];

  static const Scenario freeTalk = Scenario(
    id: freeTalkId,
    level: '',
    title: 'Serbest sohbet',
    goal: 'Aklına ne gelirse onu konuş',
    role: 'a warm, curious English tutor having an open conversation',
    opening: ScriptLine(
      en: 'Hi! I am Stella. What would you like to talk about today?',
      tr: 'Selam! Ben Stella. Bugün ne hakkında konuşmak istersin?',
      suggestions: [
        'Can we talk about my day?',
        'I want to practice for a job interview.',
      ],
    ),
    turns: [],
  );

  factory Scenario.fromJson(Map<String, dynamic> json) {
    final opening = json['opening'] as Map<String, dynamic>;
    return Scenario(
      id: json['id'] as String,
      isWork: json['group'] == 'work',
      level: json['level'] as String,
      title: json['title'] as String,
      goal: json['goal'] as String,
      role: json['role'] as String,
      opening: ScriptLine(
        en: opening['en'] as String,
        tr: opening['tr'] as String,
        suggestions: (json['openingSuggestions'] as List).cast<String>(),
      ),
      turns: [
        for (final t in json['turns'] as List)
          ScriptLine.fromJson(t as Map<String, dynamic>),
      ],
    );
  }
}

class ScriptLine {
  const ScriptLine({
    required this.en,
    required this.tr,
    required this.suggestions,
  });

  final String en;
  final String tr;
  final List<String> suggestions;

  factory ScriptLine.fromJson(Map<String, dynamic> json) => ScriptLine(
    en: json['en'] as String,
    tr: json['tr'] as String,
    suggestions: (json['suggestions'] as List).cast<String>(),
  );
}

/// Teknik kelime konusu: veritabanı, web, git...
class TechTopic {
  const TechTopic({
    required this.id,
    required this.name,
    required this.description,
    required this.words,
  });

  final String id;
  final String name;
  final String description;
  final List<Word> words;

  factory TechTopic.fromJson(Map<String, dynamic> json) => TechTopic(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    words: [
      for (final w in json['words'] as List)
        Word.fromJson(w as Map<String, dynamic>, topic: json['id'] as String),
    ],
  );
}

class InterviewCategory {
  const InterviewCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.questions,
  });

  final String id;
  final String name;
  final String description;
  final List<InterviewQuestion> questions;

  factory InterviewCategory.fromJson(Map<String, dynamic> json) =>
      InterviewCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        questions: [
          for (final q in json['questions'] as List)
            InterviewQuestion.fromJson(q as Map<String, dynamic>),
        ],
      );
}

class InterviewQuestion {
  const InterviewQuestion({
    required this.id,
    required this.level,
    required this.text,
    required this.translation,
    required this.points,
    required this.answer,
    required this.answerTr,
    required this.phrases,
  });

  final String id;
  final String level;
  final String text;
  final String translation;

  /// İyi bir cevapta bulunması beklenenler.
  final List<AnswerPoint> points;

  /// Örnek cevap, iki dilde.
  final String answer;
  final String answerTr;

  /// Cevapta işe yarayacak kalıplar.
  final List<({String en, String tr})> phrases;

  factory InterviewQuestion.fromJson(Map<String, dynamic> json) =>
      InterviewQuestion(
        id: json['id'] as String,
        level: json['level'] as String,
        text: json['q'] as String,
        translation: json['tr'] as String,
        points: [
          for (final p in json['points'] as List)
            AnswerPoint(
              label: (p as Map)['tr'] as String,
              keywords: (p['any'] as List).cast<String>(),
            ),
        ],
        answer: json['answer'] as String,
        answerTr: json['answerTr'] as String,
        phrases: [
          for (final p in json['phrases'] as List)
            (en: (p as Map)['en'] as String, tr: p['tr'] as String),
        ],
      );
}

class AnswerPoint {
  const AnswerPoint({required this.label, required this.keywords});
  final String label;

  /// Çevrimdışı kontrolde, bunlardan biri geçiyorsa nokta var sayılır.
  final List<String> keywords;
}

/// Mülakatın ve notların dili.
enum StudyLanguage {
  english('English', 'en-US'),
  turkish('Türkçe', 'tr-TR');

  const StudyLanguage(this.label, this.code);
  final String label;
  final String code;

  bool get isTurkish => this == turkish;
}

/// Yol haritasındaki bir konu: iki dilde not, terimler, kontrol sorusu ve
/// mülakatta gelebilecek sorular.
class StudyTopic {
  const StudyTopic({
    required this.id,
    required this.title,
    required this.titleEn,
    required this.note,
    required this.noteEn,
    required this.words,
    required this.check,
    required this.questions,
  });

  final String id;
  final String title;
  final String titleEn;
  final String note;
  final String noteEn;
  final List<Word> words;
  final CheckQuestion check;
  final List<InterviewQuestion> questions;

  factory StudyTopic.fromJson(Map<String, dynamic> json) => StudyTopic(
    id: json['id'] as String,
    title: json['title'] as String,
    titleEn: json['titleEn'] as String,
    note: json['note'] as String,
    noteEn: json['noteEn'] as String,
    words: [
      for (final w in json['words'] as List)
        Word.fromJson(w as Map<String, dynamic>, topic: json['id'] as String),
    ],
    check: CheckQuestion.fromJson(json['check'] as Map<String, dynamic>),
    questions: [
      for (final q in json['questions'] as List)
        InterviewQuestion.fromJson(q as Map<String, dynamic>),
    ],
  );
}

class CheckQuestion {
  const CheckQuestion({
    required this.text,
    required this.translation,
    required this.answer,
    required this.wrong,
    required this.why,
  });

  final String text;
  final String translation;
  final String answer;
  final List<String> wrong;
  final String why;

  factory CheckQuestion.fromJson(Map<String, dynamic> json) => CheckQuestion(
    text: json['q'] as String,
    translation: json['tr'] as String,
    answer: json['answer'] as String,
    wrong: (json['options'] as List).cast<String>(),
    why: json['why'] as String,
  );
}

/// Bir mühendislik alanı: üç düzeyde sıralanmış konular.
class Track {
  const Track({
    required this.id,
    required this.name,
    required this.description,
    required this.stages,
  });

  final String id;
  final String name;
  final String description;
  final List<TrackStage> stages;

  Iterable<StudyTopic> get topics => stages.expand((s) => s.topics);

  /// Yapay zekâ ile alana özel, karşılıklı yazışarak mülakat.
  Scenario get liveInterview => Scenario(
    id: 'track-$id',
    level: '',
    isWork: true,
    title: '$name canlı mülakatı',
    goal: 'Yapay zekâ sana özel sorular sorar',
    role:
        'a friendly senior engineer interviewing the learner for a junior '
        '$id position. Ask one question at a time about these subjects: '
        '${topics.map((t) => t.titleEn).join(', ')}. Follow up on weak or '
        'wrong answers, and say so briefly when an answer is technically wrong',
    opening: const ScriptLine(
      en:
          'Welcome! Please introduce yourself first. Then we will talk about '
          'some technical subjects.',
      tr:
          'Hoş geldin! Önce kendini tanıt. Sonra birkaç teknik konu '
          'konuşacağız.',
      suggestions: ['I am a final-year computer engineering student.'],
    ),
    turns: const [],
  );
}

class TrackStage {
  const TrackStage({required this.index, required this.topics});

  final int index;
  final List<StudyTopic> topics;

  static const names = ['Temel', 'Orta', 'İleri'];
  String get name => names[index];
}

/// Hangi kelimeye, üniteye ve duruma hangi çıkartmanın yapıştırılacağı.
class StickerBook {
  const StickerBook({this.words = const {}, this.units = const {}});

  final Map<String, String> words;
  final Map<String, String> units;

  static const _situations = {
    'cafe': 'hot-beverage',
    'meet': 'waving-hand',
    'airport': 'airplane-departure',
    'interview': 'handshake',
    'debate': 'balance-scale',
    'technical': 'laptop',
    'standup': 'alarm-clock',
    'review': 'magnifying-glass-tilted-left',
  };

  String? word(String en) => words[en.toLowerCase()];
  String unit(String id) => units[id] ?? 'star';
  String situation(String id) => id.startsWith('unit-')
      ? unit(id.substring(5))
      : _situations[id] ?? 'robot';
}
