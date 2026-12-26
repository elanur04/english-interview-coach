import '../logic/interview.dart';
import '../models/chat_message.dart';
import '../models/content.dart';

/// Botun cevabı hazırlarken bilmesi gerekenler.
class Learner {
  const Learner({required this.levelId, this.recentWords = const []});

  final String levelId;

  /// Son çalışılan kelimeler; bot uygun yerde bunları kullanır.
  final List<String> recentWords;
}

/// Sohbet botunun bir turdaki cevabı.
class TutorReply {
  const TutorReply({
    required this.message,
    this.corrections = const [],
    this.finished = false,
  });

  final ChatMessage message;

  /// Kullanıcının son mesajı için düzeltmeler, en fazla iki tane.
  final List<Correction> corrections;

  /// Senaryonun bittiğini bildirir (yalnızca pratik modu).
  final bool finished;
}

/// Sohbet bitince gösterilen özet.
class ChatSummary {
  const ChatSummary({
    required this.strengths,
    required this.mistakes,
    required this.words,
  });

  final List<String> strengths;

  /// En sık ya da en önemli üç hata.
  final List<Correction> mistakes;

  /// Öğrenmeye değer beş kelime.
  final List<Word> words;
}

/// Mülakat cevabına verilen geri bildirim.
class AnswerFeedback {
  const AnswerFeedback({
    required this.strengths,
    required this.improvements,
    required this.corrections,
    required this.betterAnswer,
  });

  final List<String> strengths;
  final List<String> improvements;
  final List<Correction> corrections;

  /// Kullanıcının kendi cevabının düzeltilmiş ve güçlendirilmiş hali.
  final String betterAnswer;
}

/// Kullanıcıya gösterilecek kadar açık bir hata.
class TutorException implements Exception {
  const TutorException(this.message, {this.retryable = false});
  final String message;

  /// Aynı istek bir kez daha denenmeye değer mi?
  final bool retryable;

  @override
  String toString() => message;
}

/// Botun arkasındaki motor.
abstract class Tutor {
  /// Gerçek bir dil modeli mi, yoksa hazır senaryo mu?
  bool get isLive;

  Future<TutorReply> reply({
    required Scenario scenario,
    required Learner learner,
    required List<ChatMessage> history,
  });

  /// Sözlükte olmayan bir kelimeyi cümledeki anlamıyla çevirir.
  /// Motor bunu yapamıyorsa null döner.
  Future<Word?> define(String word, String sentence);

  Future<ChatSummary> summarize({
    required Scenario scenario,
    required Learner learner,
    required List<ChatMessage> history,
  });

  /// Mülakat cevabını değerlendirir. Motor bunu yapamıyorsa null döner;
  /// ekran o zaman yalnızca [AnswerCheck] sonucunu gösterir.
  Future<AnswerFeedback?> reviewAnswer({
    required InterviewQuestion question,
    required String answer,
    required Learner learner,
    StudyLanguage language = StudyLanguage.english,
  });
}
