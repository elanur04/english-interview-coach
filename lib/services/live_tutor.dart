import '../models/chat_message.dart';
import '../models/content.dart';
import 'tutor.dart';
import 'tutor_prompt.dart';

/// Dil modeliyle çalışan motorların ortak kısmı. Yeni bir sağlayıcı eklemek
/// için yalnızca [complete] yazılır.
abstract class LiveTutor implements Tutor {
  /// Yönergeyi ve konuşmayı modele gönderir, ham metni döndürür.
  /// [turns] her zaman kullanıcı mesajıyla başlar ve biter.
  Future<String> complete(String system, List<ChatMessage> turns);

  @override
  bool get isLive => true;

  @override
  Future<TutorReply> reply({
    required Scenario scenario,
    required Learner learner,
    required List<ChatMessage> history,
  }) {
    final (:opening, :turns) = TutorPrompt.split(history);
    return _ask(
      TutorPrompt.chat(scenario, learner, opening: opening),
      turns,
      (raw) => TutorPrompt.parseReply(raw, userText: history.last.text),
    );
  }

  @override
  Future<Word?> define(String word, String sentence) => _ask(
    'You are a careful English-Turkish dictionary.',
    _single(TutorPrompt.define(word, sentence)),
    TutorPrompt.parseWord,
  );

  @override
  Future<ChatSummary> summarize({
    required Scenario scenario,
    required Learner learner,
    required List<ChatMessage> history,
  }) => _ask(
    TutorPrompt.coach,
    _single(TutorPrompt.summary(scenario, learner, history)),
    TutorPrompt.parseSummary,
  );

  @override
  Future<AnswerFeedback?> reviewAnswer({
    required InterviewQuestion question,
    required String answer,
    required Learner learner,
    StudyLanguage language = StudyLanguage.english,
  }) => _ask(
    TutorPrompt.coach,
    _single(TutorPrompt.answer(question, answer, learner, language)),
    TutorPrompt.parseFeedback,
  );

  static List<ChatMessage> _single(String text) => [
    ChatMessage(fromUser: true, text: text),
  ];

  /// Cevap gelmezse ya da JSON bozuksa bir kez daha dener.
  Future<T> _ask<T>(
    String system,
    List<ChatMessage> turns,
    T Function(String raw) parse,
  ) async {
    try {
      return parse(await complete(system, turns));
    } on TutorException catch (e) {
      if (!e.retryable) rethrow;
      return parse(await complete(system, turns));
    }
  }
}
