import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle;

import '../models/content.dart';

/// Uygulamayla gelen bütün içerik: seviyeler, senaryolar, yerleştirme testi, sözlük.
class ContentRepository {
  ContentRepository({
    required this.levels,
    required this.scenarios,
    required this.placement,
    required this.topics,
    required this.interview,
    required this.tracks,
    required this.studyTopics,
    this.exams = const [],
    this.phonetics = const {},
    this.stickers = const StickerBook(),
    required Map<String, String> glossary,
  }) : _dictionary = _buildDictionary(levels, glossary),
       _technical = {
         for (final t in studyTopics)
           for (final w in t.words) w.en.toLowerCase(): w,
         for (final t in topics)
           for (final w in t.words) w.en.toLowerCase(): w,
       };

  final List<Level> levels;
  final List<Scenario> scenarios;
  final List<PlacementQuestion> placement;
  final List<TechTopic> topics;
  final List<InterviewCategory> interview;
  final List<Track> tracks;
  final List<StudyTopic> studyTopics;

  final List<ExamContent> exams;

  /// Kelime -> Amerikan İngilizcesi telaffuzu (IPA).
  final Map<String, String> phonetics;
  final StickerBook stickers;
  final Map<String, Word> _dictionary;
  final Map<String, Word> _technical;

  static const levelIds = ['A1', 'A2', 'B1', 'B2', 'C1'];

  static Future<ContentRepository> load(AssetBundle bundle) async {
    Future<dynamic> read(String name) async =>
        jsonDecode(await bundle.loadString('assets/content/$name.json'));

    final levels = await Future.wait(
      levelIds.map((id) => read(id.toLowerCase())),
    );
    final scenarios = await read('scenarios') as List;
    final placement = await read('placement') as List;
    final topics = await read('topics') as List;
    final interview = await read('interview') as List;
    final roadmap = await read('tracks') as Map<String, dynamic>;
    final ipa = await read('ipa') as Map<String, dynamic>;
    final (tracks, studyTopics) = parseRoadmap(roadmap);
    final exams = await read('exams') as List;
    final glossary = await read('glossary') as Map<String, dynamic>;
    final stickers = await read('stickers') as Map<String, dynamic>;

    return ContentRepository(
      levels: [
        for (final l in levels) Level.fromJson(l as Map<String, dynamic>),
      ],
      scenarios: [
        for (final s in scenarios) Scenario.fromJson(s as Map<String, dynamic>),
      ],
      placement: [
        for (final q in placement)
          PlacementQuestion.fromJson(q as Map<String, dynamic>),
      ],
      topics: [
        for (final t in topics) TechTopic.fromJson(t as Map<String, dynamic>),
      ],
      interview: [
        for (final c in interview)
          InterviewCategory.fromJson(c as Map<String, dynamic>),
      ],
      tracks: tracks,
      studyTopics: studyTopics,
      exams: [
        for (final e in exams) ExamContent.fromJson(e as Map<String, dynamic>),
      ],
      phonetics: ipa.cast<String, String>(),
      stickers: StickerBook(
        words: (stickers['words'] as Map).cast<String, String>(),
        units: (stickers['units'] as Map).cast<String, String>(),
      ),
      glossary: glossary.cast<String, String>(),
    );
  }

  /// Konular ortak bir havuzda durur; "Git" gibi bir konu birkaç alanda geçer.
  static (List<Track>, List<StudyTopic>) parseRoadmap(
    Map<String, dynamic> json,
  ) {
    final topics = {
      for (final t in json['topics'] as List)
        (t as Map)['id'] as String: StudyTopic.fromJson(
          t as Map<String, dynamic>,
        ),
    };
    final tracks = [
      for (final t in json['tracks'] as List)
        Track(
          id: (t as Map)['id'] as String,
          name: t['name'] as String,
          description: t['description'] as String,
          stages: [
            for (final (i, ids) in (t['stages'] as List).indexed)
              TrackStage(
                index: i,
                topics: [for (final id in ids as List) topics[id]!],
              ),
          ],
        ),
    ];
    return (tracks, topics.values.toList());
  }

  static Map<String, Word> _buildDictionary(
    List<Level> levels,
    Map<String, String> glossary,
  ) => {
    for (final e in glossary.entries) e.key: Word(en: e.key, tr: e.value),
    // Ders kelimeleri örnek cümle taşıdığı için sözlükteki karşılığın önüne geçer.
    for (final level in levels)
      for (final unit in level.units)
        for (final word in unit.words) word.en.toLowerCase(): word,
  };

  Level level(String id) =>
      levels.firstWhere((l) => l.id == id, orElse: () => levels.first);

  ExamContent? exam(String levelId) {
    for (final e in exams) {
      if (e.levelId == levelId) return e;
    }
    return null;
  }

  Scenario? scenario(String id) {
    for (final s in scenarios) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Metinde geçen haliyle verilen kelimeyi sözlükte arar.
  /// "visited", "ideas", "working" gibi çekimli halleri de köküne indirir.
  ///
  /// [technical] ise "table", "branch" gibi kelimelerin teknik anlamı öne geçer.
  Word? lookup(String raw, {bool technical = false}) {
    final forms = baseForms(raw);
    for (final source in [
      if (technical) _technical,
      _dictionary,
      if (!technical) _technical,
    ]) {
      for (final form in forms) {
        if (source[form] case final hit?) return hit;
      }
    }
    return null;
  }

  /// Kelime, kullanıcının geride bıraktığı bir seviyede mi öğretiliyor?
  bool isBelowLevel(Word word, String levelId) => levels
      .takeWhile((l) => l.id != levelId)
      .any((l) => l.units.any((u) => u.words.any((w) => w.en == word.en)));

  TechTopic? topic(String id) {
    for (final t in topics) {
      if (t.id == id) return t;
    }
    return null;
  }

  Track? track(String id) {
    for (final t in tracks) {
      if (t.id == id) return t;
    }
    return null;
  }

  String? phonetic(String word) => phonetics[word.trim().toLowerCase()];

  /// Kelime istatistiklerinde ve başlıklarda gösterilecek konu adı.
  String topicName(String id) {
    if (id.isEmpty) return 'Genel kelimeler';
    for (final t in studyTopics) {
      if (t.id == id) return t.title;
    }
    return topic(id)?.name ?? id;
  }

  /// Sorunun ait olduğu kategori ya da yol haritası konusu.
  String sectionOf(InterviewQuestion question) {
    for (final c in interview) {
      if (c.questions.contains(question)) return c.name;
    }
    for (final t in studyTopics) {
      if (t.questions.contains(question)) return t.title;
    }
    return 'Mülakat sorusu';
  }

  /// Bir kelimenin denenecek yalın halleri, en olası olandan başlayarak.
  static List<String> baseForms(String raw) {
    var w = raw.toLowerCase().replaceAll('’', "'").trim();
    w = w.replaceAll(RegExp(r"^[^a-z]+|[^a-zé]+$"), '');
    if (w.isEmpty) return const [];
    final forms = <String>[w];
    const contractions = {
      "don't": 'do',
      "doesn't": 'does',
      "didn't": 'did',
      "can't": 'can',
      "won't": 'will',
      "isn't": 'is',
      "aren't": 'are',
      "wasn't": 'was',
      "i'm": 'i',
    };
    if (contractions[w] case final base?) forms.add(base);
    if (w.contains("'")) forms.add(w.substring(0, w.indexOf("'")));

    void stem(String suffix, List<String> replacements) {
      if (!w.endsWith(suffix)) return;
      final cut = w.substring(0, w.length - suffix.length);
      // "used" -> "us" gibi yanlış kökleri elemek için en az üç harf istenir.
      forms.addAll([
        for (final r in replacements)
          if (cut.length > 1 && cut.length + r.length > 2) '$cut$r',
      ]);
      final verbEnding = suffix == 'ed' || suffix == 'ing';
      if (verbEnding &&
          cut.length > 3 &&
          cut[cut.length - 1] == cut[cut.length - 2]) {
        forms.add(cut.substring(0, cut.length - 1)); // stopped -> stop
      }
    }

    stem('ies', ['y']);
    stem('ied', ['y']);
    stem('es', ['', 'e']);
    stem('s', ['']);
    stem('ed', ['', 'e']);
    stem('ing', ['', 'e']);
    stem('er', ['', 'e']);
    stem('est', ['', 'e']);
    stem('ly', ['']);
    return forms;
  }
}
