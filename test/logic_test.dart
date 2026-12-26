import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:parla/data/content_repository.dart';
import 'package:parla/data/storage.dart';
import 'package:parla/logic/app_state.dart';
import 'package:parla/logic/exam.dart';
import 'package:parla/logic/exercises.dart';
import 'package:parla/logic/visemes.dart';
import 'package:parla/logic/grammar_hints.dart';
import 'package:parla/logic/interview.dart';
import 'package:parla/logic/placement.dart';
import 'package:parla/logic/quiz.dart';
import 'package:parla/logic/sm2.dart';
import 'package:parla/models/chat_message.dart';
import 'package:parla/models/content.dart';
import 'package:parla/models/saved_word.dart';
import 'package:parla/services/gemini_tutor.dart';
import 'package:parla/services/live_tutor.dart';
import 'package:parla/services/practice_tutor.dart';
import 'package:parla/services/speech.dart';
import 'package:parla/services/tutor.dart';
import 'package:parla/services/tutor_prompt.dart';

ContentRepository loadContent() {
  dynamic read(String name) =>
      jsonDecode(File('assets/content/$name.json').readAsStringSync());
  List<T> list<T>(dynamic raw, T Function(Map<String, dynamic>) make) => [
    for (final e in raw as List) make(e as Map<String, dynamic>),
  ];
  final (tracks, studyTopics) = ContentRepository.parseRoadmap(
    read('tracks') as Map<String, dynamic>,
  );
  final stickers = read('stickers') as Map<String, dynamic>;
  return ContentRepository(
    stickers: StickerBook(
      words: (stickers['words'] as Map).cast<String, String>(),
      units: (stickers['units'] as Map).cast<String, String>(),
    ),
    tracks: tracks,
    studyTopics: studyTopics,
    phonetics: (read('ipa') as Map<String, dynamic>).cast<String, String>(),
    levels: [
      for (final id in ContentRepository.levelIds)
        Level.fromJson(read(id.toLowerCase()) as Map<String, dynamic>),
    ],
    scenarios: list(read('scenarios'), Scenario.fromJson),
    exams: list(read('exams'), ExamContent.fromJson),
    placement: list(read('placement'), PlacementQuestion.fromJson),
    topics: list(read('topics'), TechTopic.fromJson),
    interview: list(read('interview'), InterviewCategory.fromJson),
    glossary: (read('glossary') as Map<String, dynamic>).cast<String, String>(),
  );
}

/// Sırayla verilen cevapları döndüren sahte model.
class FakeTutor extends LiveTutor {
  FakeTutor(this.answers);
  final List<String> answers;
  int calls = 0;

  @override
  Future<String> complete(String system, List<ChatMessage> turns) async =>
      answers[calls++];
}

void main() {
  final content = loadContent();
  var now = DateTime(2026, 12, 24, 15);
  AppState newState([Storage? storage]) => AppState(
    content: content,
    storage: storage ?? MemoryStorage(),
    clock: () => now,
  );

  group('içerik', () {
    test('beş seviye, her birinde yirmi ünite var', () {
      expect(content.levels, hasLength(5));
      for (final l in content.levels) {
        expect(l.units, hasLength(20), reason: l.id);
      }
    });

    test('her cümlenin boşluğu gerçekten açılıyor', () {
      for (final l in content.levels) {
        for (final u in l.units) {
          for (final s in u.sentences) {
            expect(s.withBlank, contains('___'), reason: s.en);
            expect(s.options.contains(s.gap), isFalse, reason: s.en);
          }
        }
      }
    });

    test('ünite içinde aynı anlam iki kez geçmiyor', () {
      for (final l in content.levels) {
        for (final u in l.units) {
          expect({for (final w in u.words) w.tr}, hasLength(50), reason: u.id);
          expect({for (final w in u.words) w.en}, hasLength(50), reason: u.id);
        }
      }
    });

    test('senaryolardaki her kelimenin sözlükte karşılığı var', () {
      final missing = <String>{};
      final word = RegExp(r"[A-Za-zÀ-ÿ]+(?:['’\-][A-Za-zÀ-ÿ]+)*");
      for (final s in content.scenarios) {
        for (final line in s.lines) {
          for (final m in word.allMatches(line.en)) {
            final hit = content.lookup(m[0]!, technical: s.isWork);
            if (hit == null) missing.add(m[0]!);
          }
        }
      }
      for (final l in content.levels) {
        for (final u in l.units) {
          for (final m in word.allMatches(u.listening?.text ?? '')) {
            if (content.lookup(m[0]!) == null) missing.add(m[0]!);
          }
        }
      }
      expect(missing, isEmpty, reason: missing.join(', '));
    });

    test('mülakat metinlerindeki her kelimenin sözlükte karşılığı var', () {
      final missing = <String>{};
      final word = RegExp(r"[A-Za-zÀ-ÿ]+(?:['’\-][A-Za-zÀ-ÿ]+)*");
      for (final c in content.interview) {
        for (final q in c.questions) {
          for (final m in word.allMatches('${q.text} ${q.answer}')) {
            final hit = content.lookup(m[0]!, technical: true);
            if (hit == null) missing.add(m[0]!.toLowerCase());
          }
        }
      }
      expect(missing, isEmpty, reason: missing.join(', '));
    });

    test('sekiz teknik konuda 25 kelime var, hepsi örneğinde geçiyor', () {
      expect(content.topics, hasLength(8));
      for (final t in content.topics) {
        expect(t.words, hasLength(25), reason: t.id);
        for (final w in t.words) {
          expect(blankOut(w), isNotNull, reason: w.en);
          expect(w.definition, isNotEmpty, reason: w.en);
          expect(w.topic, t.id);
        }
      }
    });

    test('teknik metinde kelimenin teknik anlamı öne geçer', () {
      expect(content.lookup('client', technical: true)?.tr, 'istemci');
      expect(content.lookup('tables')?.tr, contains('masa'));
    });

    test('çekimli haller köküne iner', () {
      expect(content.lookup('visited')?.en, 'visit');
      expect(content.lookup('Opportunities')?.en, 'opportunity');
      expect(content.lookup("don't"), isNotNull);
      expect(content.lookup('used')?.en, 'use');
      expect(content.lookup('thing')?.en, 'thing');
      expect(content.lookup('qwerty'), isNull);
    });
  });

  group('üniteler ve sınav', () {
    test(
      'her seviyede 20 ünite, her ünitede dinleme ve konuşma durumu var',
      () {
        for (final l in content.levels) {
          expect(l.units, hasLength(20), reason: l.id);
          for (final u in l.units) {
            expect(u.listening?.questions, hasLength(3), reason: u.id);
            expect(u.listening?.translation, isNotEmpty, reason: u.id);
            final s = content.scenario(u.situationId);
            expect(s?.turns, hasLength(4), reason: u.id);
            expect(s?.level, l.id);
          }
        }
      },
    );

    test('aynı kelime iki ünitede öğretilmiyor', () {
      final all = [
        for (final l in content.levels)
          for (final u in l.units)
            for (final w in u.words) w.en.toLowerCase(),
      ];
      expect(all.toSet(), hasLength(all.length));
      expect(all, hasLength(5000));
    });

    test('her seviyenin sınavı 30 soru ve dört bölümle kuruluyor', () {
      for (final l in content.levels) {
        final items = buildExam(l, content.exam(l.id)!, random: Random(3));
        expect(items, hasLength(30), reason: l.id);
        for (final s in ExamSection.values) {
          expect(items.where((i) => i.section == s), hasLength(s.count));
        }
        for (final i in items) {
          expect(i.question.options, contains(i.question.answer));
          expect(
            i.question.options.toSet(),
            hasLength(i.question.options.length),
          );
        }
      }
    });

    test('sınav puanı bölümleri eşit sayar, sınır yüzde 70', () {
      final l = content.levels.first;
      final items = buildExam(l, content.exam(l.id)!, random: Random(1));
      final all = {for (final (i, x) in items.indexed) i: x.question.answer};
      expect(ExamResult(items, all).score, 100);
      expect(ExamResult(items, {}).score, 0);
      final noListening = {
        for (final e in all.entries)
          if (items[e.key].section != ExamSection.listening) e.key: e.value,
      };
      final r = ExamResult(items, noListening);
      expect(r.score, 75);
      expect(r.passed, isTrue);
      expect(r.weakest, ExamSection.listening);
    });

    test('sınav sonucu saklanıyor, en iyisi kalıyor', () async {
      final storage = MemoryStorage();
      final app = AppState(content: content, storage: storage);
      app
        ..completeExam('A1', 82)
        ..completeExam('A1', 40);
      expect(app.hasPassed('A1'), isTrue);
      expect(app.hasPassed('A2'), isFalse);
      await Future<void>.delayed(Duration.zero);
      final again = AppState(content: content, storage: storage);
      await again.load();
      expect(again.examScores['A1'], 82);
    });
  });

  group('ağız hareketleri', () {
    test('dudak sesleri kapanıyor, noktalama susturuyor', () {
      final keys = mouthKeysFor('Map. Five', phonetic: content.phonetic);
      expect(keys.first.special, MouthSpecial.closed);
      expect(keys.any((k) => k.special == MouthSpecial.lipBite), isTrue);
      expect(keys.firstWhere((k) => k.at == 3).open, 0);
      expect(keys.any((k) => k.open > 0.6), isTrue);
    });

    test('Türkçe metin ve bilinmeyen kelime de ağzı oynatıyor', () {
      expect(mouthKeysFor('Işık güzel', turkish: true), isNotEmpty);
      expect(mouthKeysFor('zyxoo'), isNotEmpty);
      expect(mouthKeysFor(''), isEmpty);
    });
  });

  group('dersler', () {
    test('bütün dersler kuruluyor ve cevapları seçeneklerde bulunuyor', () {
      for (final l in content.levels) {
        for (final u in l.units) {
          for (final k in LessonKind.values) {
            final lesson = LessonBuilder(u, random: Random(7)).build(k);
            expect(lesson.isEmpty, k == LessonKind.talk, reason: '${u.id} $k');
            for (final e in lesson) {
              if (e is ChoiceExercise) {
                expect(e.options, contains(e.answer), reason: '${u.id} $k');
                expect(e.options.toSet(), hasLength(e.options.length));
              }
              if (e is BuildSentenceExercise) {
                final left = [...e.tiles];
                expect(e.answer.every(left.remove), isTrue);
                expect(e.check(e.answer), isTrue);
                expect(e.check(e.answer.reversed.toList()), isFalse);
              }
            }
          }
        }
      }
    });

    test('yazılan cevapta büyük harf, boşluk ve Türkçe i sorun olmuyor', () {
      const e = TypeWordExercise(Word(en: 'interview', tr: 'görüşme'));
      expect(e.check('  İnterview. '), isTrue);
      expect(e.check('INTERVIEW'), isTrue);
      expect(e.check('interviev'), isFalse);
    });

    test('bitince en iyi puan saklanıyor, sıradaki ders ilerliyor', () {
      final app = newState();
      final unit = content.levels.first.units.first;
      expect(app.nextLesson(app.level)?.kind, LessonKind.words);
      app.completeLesson(unit, LessonKind.words, 90);
      app.completeLesson(unit, LessonKind.words, 60);
      expect(app.scoreOf(unit, LessonKind.words), 90);
      expect(app.nextLesson(app.level)?.kind, LessonKind.grammar);
      expect(app.todayXp, 19 + 16);
    });
  });

  group('yerleştirme testi', () {
    final q = content.placement;
    test('hepsi yanlışsa A1, hepsi doğruysa C1', () {
      expect(placeUser(q, List.filled(q.length, false)), 'A1');
      expect(placeUser(q, List.filled(q.length, true)), 'C1');
    });
    test('ilk hatanın olduğu seviyeden başlar', () {
      final r = List.filled(q.length, true);
      r[5] = false;
      expect(placeUser(q, r), 'B1');
    });
  });

  group('kelime defteri', () {
    const word = Word(en: 'Reliable', tr: 'güvenilir');

    test('aynı kelime iki kez eklenmez, metindeki hali tanınır', () {
      final app = newState()..saveWord(word);
      app.saveWord(const Word(en: 'reliable', tr: 'başka'));
      app.saveWord(const Word(en: 'idea', tr: 'fikir'));
      expect(app.words, hasLength(2));
      expect(app.isSavedForm('ideas'), isTrue);
      expect(app.isSavedForm('evidence'), isFalse);
    });

    test('eski sürümün kutuları aralığa çevrilir', () {
      final old = SavedWord.fromJson({
        'en': 'skill',
        'tr': 'beceri',
        'box': 3,
        'added': '2026-12-01T10:00:00.000',
        'due': '2026-12-24T00:00:00.000',
      });
      expect(old.repetitions, 3);
      expect(old.interval, 9);
      expect(old.ease, 2.5);
    });

    test('tekrardan sonra bugünün listesinden çıkar, silme geri alınır', () {
      final app = newState()..saveWord(word);
      expect(app.dueWords, hasLength(1));
      app.reviewWord(app.dueWords.first, Rating.good);
      expect(app.dueWords, isEmpty);
      final kept = app.words.first;
      app.removeWord('RELIABLE');
      expect(app.words, isEmpty);
      app.restoreWord(kept);
      expect(app.words.first.repetitions, 1);
    });
  });

  group('seri ve kayıt', () {
    test('seri bugün çalışılmadan bozulmaz, bir gün atlanınca sıfırlanır', () {
      now = DateTime(2026, 12, 22, 9);
      final app = newState()..addXp(5);
      now = DateTime(2026, 12, 23, 9);
      app.addXp(5);
      expect(app.streak, 2);
      now = DateTime(2026, 12, 24, 9);
      expect(app.streak, 2);
      now = DateTime(2026, 12, 25, 9);
      expect(app.streak, 0);
      now = DateTime(2026, 12, 24, 15);
    });

    test('durum depoya yazılıp aynen geri okunur', () async {
      final storage = MemoryStorage();
      final app = newState(storage)
        ..completeOnboarding(name: ' Ela ', levelId: 'B1', dailyGoal: 60)
        ..saveWord(const Word(en: 'skill', tr: 'beceri'))
        ..setChat('cafe', const [ChatMessage(fromUser: false, text: 'Hi')])
        ..addXp(12);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final again = newState(storage);
      await again.load();
      expect(jsonEncode(again.toJson()), jsonEncode(app.toJson()));
      expect(again.name, 'Ela');
    });

    test('bozuk kayıt açılışı engellemez', () async {
      final app = newState(MemoryStorage('{bozuk'));
      await app.load();
      expect(app.onboarded, isFalse);
    });
  });

  group('sohbet', () {
    final tutor = PracticeTutor(content, delay: Duration.zero);
    const learner = Learner(levelId: 'B1');

    test('senaryo baştan sona ilerler ve biter', () async {
      for (final s in content.scenarios) {
        final history = [ChatMessage(fromUser: false, text: s.opening.en)];
        for (var i = 0; i < s.turns.length; i++) {
          history.add(const ChatMessage(fromUser: true, text: 'Yes, please.'));
          final r = await tutor.reply(
            scenario: s,
            learner: learner,
            history: history,
          );
          expect(r.message.text, s.turns[i].en);
          expect(r.finished, i == s.turns.length - 1, reason: s.id);
          history.add(r.message);
        }
      }
    });

    test('sık yapılan hatalar düzeltilir', () {
      const cases = {
        'I am agree with you': 'I agree with you',
        "He don't like tea": "He doesn't like tea",
        'I want go home': 'I want to go home',
        "I didn't went there": "I didn't go there",
        'This is more cheap': 'This is cheaper',
        'I have a idea': 'I have an idea',
      };
      for (final e in cases.entries) {
        expect(GrammarHints.check(e.key).single.corrected, e.value);
      }
    });

    test('doğru cümlelere ve önerilen cevaplara dokunulmaz', () {
      for (final s in content.scenarios) {
        for (final line in s.lines) {
          for (final text in [line.en, ...line.suggestions]) {
            expect(GrammarHints.check(text), isEmpty, reason: text);
          }
        }
      }
      for (final text in ['My sister and I are happy.', 'I have work today.']) {
        expect(GrammarHints.check(text), isEmpty, reason: text);
      }
    });

    test('model cevabı doğrulanır: en fazla iki gerçek düzeltme', () {
      const raw =
          '```json\n{"reply":"Nice! Why?","translation":"Güzel! Neden?",'
          '"corrections":['
          '{"original":"I like tea","corrected":"I like tea.","explanation_tr":"x"},'
          '{"original":"he go","corrected":"he goes","explanation_tr":"a"},'
          '{"original":"a apple","corrected":"an apple","explanation_tr":"b"},'
          '{"original":"y","corrected":"z","explanation_tr":"c"}],'
          '"suggestions":["A","B","C"]}\n```';
      final r = TutorPrompt.parseReply(raw);
      expect(
        [for (final c in r.corrections) c.corrected],
        ['he goes', 'an apple'],
      );
      expect(r.message.suggestions, hasLength(2));
    });

    test('bozuk JSON gelirse bir kez daha denenir', () async {
      final history = [
        ChatMessage(fromUser: false, text: 'Hi'),
        ChatMessage(fromUser: true, text: 'Hello'),
      ];
      final ok = FakeTutor(['{"reply":', '{"reply":"Hey! How are you?"}']);
      final r = await ok.reply(
        scenario: Scenario.freeTalk,
        learner: learner,
        history: history,
      );
      expect(r.message.text, 'Hey! How are you?');
      expect(ok.calls, 2);

      final bad = FakeTutor(['bozuk', 'yine bozuk', '{"reply":"geç"}']);
      Object? error;
      try {
        await bad.reply(
          scenario: Scenario.freeTalk,
          learner: learner,
          history: history,
        );
      } catch (e) {
        error = e;
      }
      expect(error, isA<TutorException>());
      expect(bad.calls, 2);
    });

    test('bağlam son 12 mesajla sınırlı ve kullanıcıyla başlar', () {
      final long = [
        for (var i = 0; i < 31; i++)
          ChatMessage(fromUser: i.isOdd, text: 'm$i'),
      ];
      final s = TutorPrompt.split(long);
      expect(s.turns.first.fromUser, isTrue);
      expect(s.turns.length <= 12, isTrue);
      expect(s.turns.last.text, 'm30');
    });

    test('çevrimdışı özet hataları ve kelimeleri toplar', () async {
      final s = content.scenarios.firstWhere((s) => s.id == 'technical');
      final summary = await tutor.summarize(
        scenario: s,
        learner: learner,
        history: [
          ChatMessage(fromUser: false, text: s.turns[1].en),
          const ChatMessage(
            fromUser: true,
            text: 'I want use an index',
            corrections: [
              Correction(original: 'a', corrected: 'b', explanation: 'c'),
            ],
          ),
        ],
      );
      expect(summary.mistakes, hasLength(1));
      expect(summary.words.any((w) => w.en == 'query'), isTrue);
      expect(summary.words.length <= 5, isTrue);
      // A1'de öğretilen "name" gibi kelimeler B1 kullanıcısına önerilmez.
      expect(summary.words.any((w) => content.isBelowLevel(w, 'B1')), isFalse);
    });

    test('eski sohbet kaydındaki tek düzeltme okunur', () {
      final m = ChatMessage.fromJson({
        'u': true,
        't': 'he go',
        'c': 'he goes',
        'n': 'not',
      });
      expect(m.corrections.single.corrected, 'he goes');
    });

    test('bozuk model cevabı anlaşılır bir hataya dönüşür', () {
      expect(
        () => GeminiTutor.extractText('{"candidates":[]}'),
        throwsA(isA<TutorException>()),
      );
    });

    test('Gemini gövdesinden yalnızca cevap metni alınır', () {
      const body =
          '{"candidates":[{"content":{"parts":'
          '[{"text":"düşünce","thought":true},{"text":"{}"}]}}]}';
      expect(GeminiTutor.extractText(body), '{}');
    });

    test('konuşma modele kullanıcı mesajıyla başlayarak gider', () {
      final s = TutorPrompt.split(const [
        ChatMessage(fromUser: false, text: 'Hello'),
        ChatMessage(fromUser: true, text: 'Hi'),
      ]);
      expect(s.opening, 'Hello');
      expect(s.turns.first.text, 'Hi');
    });
  });

  group('SM-2', () {
    final day = DateTime(2026, 12, 24, 15);
    SavedWord word({double ease = 2.5, int reps = 0, int interval = 0}) =>
        SavedWord(
          word: const Word(en: 'a', tr: 'b'),
          addedAt: day,
          dueAt: day,
          ease: ease,
          repetitions: reps,
          interval: interval,
        );

    test('ilk tekrar 1, ikinci 6 gün; sonra aralık katsayıyla çarpılır', () {
      var w = word();
      final intervals = <int>[];
      for (var i = 0; i < 4; i++) {
        w = reviewSm2(w, Rating.good, day);
        intervals.add(w.interval);
      }
      expect(intervals, [1, 6, 15, 38]);
      expect(w.ease, 2.5);
      expect(w.repetitions, 4);
    });

    test('6 günlük kelimede Zor 14, İyi 15, Kolay 16 gün verir', () {
      final w = word(reps: 2, interval: 6);
      expect(reviewSm2(w, Rating.hard, day).interval, 14);
      expect(reviewSm2(w, Rating.good, day).interval, 15);
      expect(reviewSm2(w, Rating.easy, day).interval, 16);
    });

    test('Bilmedim başa döndürür, katsayıya dokunmaz', () {
      final w = reviewSm2(
        word(ease: 2.1, reps: 5, interval: 40),
        Rating.forgot,
        day,
      );
      expect(w.repetitions, 0);
      expect(w.interval, 1);
      expect(w.ease, 2.1);
      expect(w.dueAt, DateTime(2026, 12, 25));
    });

    test('katsayı 1.3 altına inmez', () {
      var w = word(reps: 2, interval: 6);
      for (var i = 0; i < 20; i++) {
        w = reviewSm2(w, Rating.hard, day);
      }
      expect(w.ease, 1.3);
    });
  });

  group('quiz ve istatistik', () {
    test('10 farklı kelime sorar, cevap şıklarda ve tektir', () {
      final app = newState();
      for (final topic in [null, ...content.topics]) {
        final quiz = app.newQuiz(topic: topic, random: Random(3));
        expect(quiz, hasLength(10));
        expect({for (final q in quiz) q.word.en}, hasLength(10));
        for (final q in quiz) {
          expect(q.options, hasLength(4));
          expect(q.options.toSet(), hasLength(4));
          expect(q.options, contains(q.answer));
          if (topic != null) expect(q.word.topic, topic.id);
        }
      }
    });

    test('zamanı gelen kelime önce gelir', () {
      final app = newState()..saveWord(content.topics[1].words[7]);
      final quiz = app.newQuiz(random: Random(1));
      expect(
        quiz.any((q) => q.word.en == content.topics[1].words[7].en),
        isTrue,
      );
    });

    test(
      'zamanı gelmemiş kelimede doğru aralığı uzatmaz, yanlış yarına alır',
      () {
        final w = content.topics.first.words.first;
        final app = newState()..answerQuiz(w, correct: true);
        expect(app.words.single.interval, 1);
        app.answerQuiz(w, correct: true);
        expect(app.words.single.repetitions, 1);
        expect(app.logs, hasLength(2));
        app.answerQuiz(w, correct: false);
        expect(app.words.single.repetitions, 0);
        expect(app.words.single.dueAt, DateTime(2026, 12, 25));
      },
    );

    test('başarı oranı, zor kelimeler ve CSV kayıttan hesaplanır', () {
      final [a, b, ...] = content.topics[1].words;
      final app = newState()
        ..answerQuiz(a, correct: false, responseMs: 900)
        ..answerQuiz(a, correct: false)
        ..answerQuiz(b, correct: true);
      expect(app.topicAccuracy.single.correct, 1);
      expect(app.topicAccuracy.single.total, 3);
      expect(app.hardestWords().single.word, a.en);
      expect(app.hardestWords().single.wrong, 2);
      final csv = app.exportCsv().split('\n');
      expect(csv, hasLength(4));
      expect(csv[1], contains('db,quiz,1,false,900,0,2026-12-24T'));
    });

    test('konu oturumu: zamanı gelenler ve en fazla 10 yeni kelime', () {
      final app = newState();
      final t = content.topics.first;
      final first = app.topicSession(t);
      expect(first, hasLength(10));
      for (final w in first) {
        app.reviewWord(w, Rating.good);
      }
      expect(app.studiedCount(t), 10);
      expect(app.topicSession(t), hasLength(10));
      expect(app.topicSession(t).first.en, t.words[10].en);
    });
  });

  group('mülakat', () {
    test('örnek cevaplar kendi noktalarına değinir ve hatasız sayılır', () {
      for (final c in content.interview) {
        for (final q in c.questions) {
          final check = AnswerCheck(q, q.answer);
          expect(check.found, q.points.length, reason: q.id);
          expect(check.corrections, isEmpty, reason: q.id);
          expect(check.lengthNote, isEmpty, reason: q.id);
        }
      }
    });

    test('eksik nokta ve kısa cevap bildirilir', () {
      final q = content.interview.first.questions.first;
      final check = AnswerCheck(q, 'I am a student. He don\'t know.');
      expect(check.points.first.found, isTrue);
      expect(check.found, 1);
      expect(check.lengthNote, isNotEmpty);
      expect(check.corrections.single.corrected, "He doesn't know.");
    });

    test('örnek cevaplar Türkçede de bütün noktalara değinir', () {
      final all = [
        for (final c in content.interview) ...c.questions,
        for (final t in content.studyTopics) ...t.questions,
      ];
      for (final q in all) {
        final tr = AnswerCheck(q, q.answerTr, language: StudyLanguage.turkish);
        expect(tr.found, q.points.length, reason: '${q.id} tr');
        expect(tr.corrections, isEmpty, reason: q.id);
        expect(tr.lengthNote, isEmpty, reason: '${q.id} tr');
      }
    });

    test('model geri bildirimi çözülür', () {
      final f = TutorPrompt.parseFeedback(
        '{"strengths_tr":["Net"],"improvements_tr":["Örnek ver"],'
        '"corrections":[],"better_answer":"I ..."}',
      );
      expect(f.improvements, ['Örnek ver']);
      expect(f.betterAnswer, 'I ...');
    });
  });

  group('yol haritası', () {
    test('dokuz alan var, her düzeyde en az üç konu', () {
      expect(content.tracks, hasLength(9));
      for (final t in content.tracks) {
        expect(t.stages, hasLength(3), reason: t.id);
        expect({for (final x in t.topics) x.id}, hasLength(t.topics.length));
        for (final s in t.stages) {
          expect(s.topics.length >= 2, isTrue, reason: '${t.id} ${s.name}');
        }
      }
    });

    test('her konu iki dilde not, dört terim ve iki soru içerir', () {
      for (final t in content.studyTopics) {
        expect(t.note, isNotEmpty);
        expect(t.noteEn, isNotEmpty);
        expect(t.words, hasLength(4), reason: t.id);
        expect(t.questions, hasLength(2), reason: t.id);
        expect(t.check.wrong.contains(t.check.answer), isFalse);
        for (final w in t.words) {
          expect(blankOut(w), isNotNull, reason: w.en);
        }
        for (final q in t.questions) {
          final en = AnswerCheck(q, q.answer);
          expect(en.found, q.points.length, reason: q.id);
          expect(en.corrections, isEmpty, reason: q.id);
          expect(en.lengthNote, isEmpty, reason: q.id);
        }
      }
    });

    test('düzey mülakatı tanışmayla başlar, her konudan bir soru sorar', () {
      final opener = content.interview.first.questions.first;
      for (final t in content.tracks) {
        for (final s in t.stages) {
          final m = stageInterview(s, opener, random: Random(2));
          expect(m.first.id, 'intro');
          expect(m, hasLength(s.topics.length + 1));
        }
        final full = trackInterview(
          t,
          opener,
          content.interview[1].questions,
          random: Random(4),
        );
        expect(full, hasLength(8));
        expect({for (final q in full) q.id}, hasLength(8));
      }
    });

    test('konu bitince terimleri deftere girer, hazırlık artar', () {
      final app = newState()..chooseTrack(content.track('backend')!);
      final track = app.track!;
      expect(app.readiness(track), 0);
      final first = app.nextTopic(track)!;
      app
        ..completeTopic(first)
        ..completeTopic(first);
      expect(app.words, hasLength(4));
      expect(app.todayXp, 15);
      expect(app.nextTopic(track)!.id == first.id, isFalse);
      expect(app.readiness(track), 1 / 16);
      app.saveInterviewScore(track, 0, passScore - 1);
      expect(app.readiness(track), 1 / 16);
      app
        ..saveInterviewScore(track, 0, 80)
        ..saveInterviewScore(track, 0, 65);
      expect(app.interviewScoreOf(track, 0), 80);
      expect(app.readiness(track), 2 / 16);
    });

    test('puan beklenen noktaların yüzdesidir', () {
      final q = content.interview.first.questions.first;
      expect(interviewScore([AnswerCheck(q, q.answer)]), 100);
      expect(interviewScore([AnswerCheck(q, '')]), 0);
      expect(
        interviewScore([AnswerCheck(q, q.answer), AnswerCheck(q, '')]),
        50,
      );
    });

    test('her dilin cevabı ayrı saklanır ve geri yüklenir', () async {
      final storage = MemoryStorage();
      final q = content.interview.first.questions.first;
      newState(storage)
        ..chooseTrack(content.track('ai')!)
        ..saveAnswer(q, 'Hello')
        ..saveAnswer(q, 'Merhaba', StudyLanguage.turkish);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final again = newState(storage);
      await again.load();
      expect(again.answerOf(q), 'Hello');
      expect(again.answerOf(q, StudyLanguage.turkish), 'Merhaba');
      expect(again.track?.id, 'ai');
    });
  });

  group('telaffuz', () {
    test('öğretilen her kelimenin Amerikan okunuşu var', () {
      final words = [
        for (final l in content.levels)
          for (final u in l.units) ...u.words,
        for (final t in content.topics) ...t.words,
        for (final t in content.studyTopics) ...t.words,
      ];
      for (final w in words) {
        expect(content.phonetic(w.en), isNotNull, reason: w.en);
      }
      expect({for (final w in words) w.en.toLowerCase()}, hasLength(5228));
      expect(content.phonetic('Query'), 'ˈkwiri');
    });

    test('yalnızca Amerikan sesi, en doğal olanından seçilir', () {
      const voices = [
        {'name': 'Microsoft Tolga', 'locale': 'tr-TR'},
        {'name': 'Google UK English Female', 'locale': 'en-GB'},
        {'name': 'Microsoft David', 'locale': 'en-US'},
        {'name': 'Microsoft Aria Online (Natural)', 'locale': 'en-US'},
      ];
      expect(
        DeviceSpeech.pickVoice(voices, 'en-US')?['name'],
        'Microsoft Aria Online (Natural)',
      );
      expect(DeviceSpeech.pickVoice(voices.sublist(0, 2), 'en-US'), isNull);
      expect(
        DeviceSpeech.pickVoice([
          {'name': 'en-us-x-tpf-network', 'locale': 'en_US'},
        ], 'en-US'),
        isNotNull,
      );
    });
  });
}
