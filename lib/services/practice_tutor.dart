import '../data/content_repository.dart';
import '../logic/grammar_hints.dart';
import '../models/chat_message.dart';
import '../models/content.dart';
import 'tutor.dart';

/// İnternet ya da API anahtarı olmadan çalışan hazır senaryolar.
/// Bot sıradaki repliği söyler, sık yapılan hataları kurallarla yakalar.
class PracticeTutor implements Tutor {
  const PracticeTutor(
    this.content, {
    this.delay = const Duration(milliseconds: 700),
  });

  final ContentRepository content;
  final Duration delay;

  @override
  bool get isLive => false;

  @override
  Future<TutorReply> reply({
    required Scenario scenario,
    required Learner learner,
    required List<ChatMessage> history,
  }) async {
    await Future<void>.delayed(delay);
    if (scenario.turns.isEmpty) {
      throw const TutorException('Serbest sohbet için API anahtarı gerekiyor.');
    }
    final said = history.where((m) => !m.fromUser).length;
    final index = (said - 1).clamp(0, scenario.turns.length - 1);
    final line = scenario.turns[index];
    return TutorReply(
      message: ChatMessage(
        fromUser: false,
        text: line.en,
        translation: line.tr,
        suggestions: line.suggestions,
      ),
      corrections: GrammarHints.check(history.last.text),
      finished: index == scenario.turns.length - 1,
    );
  }

  @override
  Future<Word?> define(String word, String sentence) async => null;

  @override
  Future<ChatSummary> summarize({
    required Scenario scenario,
    required Learner learner,
    required List<ChatMessage> history,
  }) async {
    final mine = history.where((m) => m.fromUser).toList();
    final clean = mine.where((m) => m.corrections.isEmpty).length;
    final known = learner.recentWords.toSet();
    final words = <String, Word>{};
    for (final m in history) {
      for (final match in RegExp(r"[A-Za-z']+").allMatches(m.text)) {
        final w = content.lookup(match[0]!, technical: scenario.isWork);
        // Yalnızca derslerde ve teknik listelerde öğretilen kelimeler önerilir;
        // "the", "and" gibi sözlük kelimelerinin örnek cümlesi yoktur.
        if (w == null || w.example.isEmpty || known.contains(w.en)) continue;
        if (content.isBelowLevel(w, learner.levelId)) continue;
        words[w.en] = w;
      }
    }
    // Teknik ve ileri seviye kelimeler öne alınır.
    final ranked = words.values.toList()
      ..sort((a, b) => (b.topic.isEmpty ? 0 : 1) - (a.topic.isEmpty ? 0 : 1));
    return ChatSummary(
      strengths: [
        if (mine.isNotEmpty)
          clean == mine.length
              ? '${mine.length} mesajında da sık yapılan hatalardan birine rastlanmadı.'
              : '${mine.length} mesajının $clean tanesinde sık yapılan hatalar yok.',
      ],
      mistakes: [for (final m in mine) ...m.corrections].take(3).toList(),
      words: ranked.take(5).toList(),
    );
  }

  @override
  Future<AnswerFeedback?> reviewAnswer({
    required InterviewQuestion question,
    required String answer,
    required Learner learner,
    StudyLanguage language = StudyLanguage.english,
  }) async => null;
}
