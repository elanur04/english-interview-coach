import '../models/chat_message.dart';

/// Türkçe konuşanların İngilizcede en sık yaptığı hatalar için basit kurallar.
abstract final class GrammarHints {
  static final List<({RegExp pattern, String Function(Match) fix, String note})>
  _rules = [
    (
      pattern: RegExp(r'\bI am agree\b', caseSensitive: false),
      fix: (_) => 'I agree',
      note: 'agree zaten bir fiil, önüne am gelmez.',
    ),
    (
      pattern: RegExp(
        r'\b(he|she|it) (don\x27t|do not)\b',
        caseSensitive: false,
      ),
      fix: (m) => "${m[1]} doesn't",
      note: 'he, she, it ile doesn\'t kullanılır.',
    ),
    (
      pattern: RegExp(
        r'\b(want|need|would like) (go|buy|eat|drink|see|learn|know|pay|ask|order)\b',
        caseSensitive: false,
      ),
      fix: (m) => '${m[1]} to ${m[2]}',
      note: 'Bu fiilden sonra ikinci fiil to ile bağlanır.',
    ),
    (
      pattern: RegExp(r'(?<!and )\bI (is|are)\b', caseSensitive: false),
      fix: (_) => 'I am',
      note: 'I öznesiyle am kullanılır.',
    ),
    (
      pattern: RegExp(r'\b(you|we|they) (is|am)\b', caseSensitive: false),
      fix: (m) => '${m[1]} are',
      note: 'you, we, they ile are kullanılır.',
    ),
    (
      pattern: RegExp(
        r"\b(didn't|did not) (went|saw|ate|bought|came|took|had|made|got|gave|knew|told)\b",
        caseSensitive: false,
      ),
      fix: (m) => '${m[1]} ${_base[m[2]!.toLowerCase()]}',
      note: 'didn\'t geçmişi zaten taşır, ardından fiil yalın gelir.',
    ),
    (
      pattern: RegExp(
        r'\bmore (cheap|big|small|fast|old|young|easy|good)\b',
        caseSensitive: false,
      ),
      fix: (m) => _comparative[m[1]!.toLowerCase()]!,
      note: 'Kısa sıfatlar more almaz, -er eki alır.',
    ),
    (
      pattern: RegExp(
        r'\ba (apple|orange|egg|hour|idea|office|umbrella|email|internship)\b',
        caseSensitive: false,
      ),
      fix: (m) => 'an ${m[1]}',
      note: 'Sesli harf sesiyle başlayan kelimeden önce an gelir.',
    ),
    (
      pattern: RegExp(
        r'\bmany (money|water|sugar|information)\b',
        caseSensitive: false,
      ),
      fix: (m) => 'much ${m[1]}',
      note: 'Sayılamayan isimlerle much kullanılır.',
    ),
    (
      pattern: RegExp(r'\binterested (on|about|at)\b', caseSensitive: false),
      fix: (_) => 'interested in',
      note: 'interested kelimesi in ile kullanılır.',
    ),
  ];

  static const _base = {
    'went': 'go',
    'saw': 'see',
    'ate': 'eat',
    'bought': 'buy',
    'came': 'come',
    'took': 'take',
    'had': 'have',
    'made': 'make',
    'got': 'get',
    'gave': 'give',
    'knew': 'know',
    'told': 'tell',
  };

  static const _comparative = {
    'cheap': 'cheaper',
    'big': 'bigger',
    'small': 'smaller',
    'fast': 'faster',
    'old': 'older',
    'young': 'younger',
    'easy': 'easier',
    'good': 'better',
  };

  /// En fazla [limit] düzeltme döner; düzeltmeler cümle bazındadır.
  static List<Correction> check(String text, {int limit = 2}) {
    final result = <Correction>[];
    for (final sentence in text.split(RegExp(r'(?<=[.!?])\s+|\n+'))) {
      var corrected = sentence;
      final notes = <String>[];
      for (final rule in _rules) {
        final next = corrected.replaceAllMapped(rule.pattern, rule.fix);
        if (next != corrected) {
          corrected = next;
          notes.add(rule.note);
        }
      }
      if (notes.isNotEmpty) {
        result.add(
          Correction(
            original: sentence.trim(),
            corrected: corrected.trim(),
            explanation: notes.join(' '),
          ),
        );
      }
      if (result.length == limit) break;
    }
    return result;
  }
}
