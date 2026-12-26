/// Tek bir düzeltme: yanlış kısım, doğrusu ve Türkçe nedeni.
class Correction {
  const Correction({
    required this.original,
    required this.corrected,
    required this.explanation,
  });

  final String original;
  final String corrected;
  final String explanation;

  Map<String, dynamic> toJson() => {
    'original': original,
    'corrected': corrected,
    'explanation_tr': explanation,
  };

  factory Correction.fromJson(Map<String, dynamic> json) => Correction(
    original: json['original'] as String? ?? '',
    corrected: json['corrected'] as String? ?? '',
    explanation: json['explanation_tr'] as String? ?? '',
  );
}

class ChatMessage {
  const ChatMessage({
    required this.fromUser,
    required this.text,
    this.translation = '',
    this.corrections = const [],
    this.suggestions = const [],
  });

  static const maxLength = 500;

  final bool fromUser;
  final String text;

  /// Bot mesajının Türkçesi.
  final String translation;

  /// Kullanıcının mesajındaki en önemli hatalar, en fazla iki tane.
  final List<Correction> corrections;

  /// Bot mesajının altında gösterilen hazır cevaplar.
  final List<String> suggestions;

  ChatMessage withCorrections(List<Correction> corrections) => ChatMessage(
    fromUser: fromUser,
    text: text,
    translation: translation,
    corrections: corrections,
    suggestions: suggestions,
  );

  Map<String, dynamic> toJson() => {
    'u': fromUser,
    't': text,
    if (translation.isNotEmpty) 'tr': translation,
    if (corrections.isNotEmpty)
      'corrections': [for (final c in corrections) c.toJson()],
    if (suggestions.isNotEmpty) 's': suggestions,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final text = json['t'] as String;
    return ChatMessage(
      fromUser: json['u'] as bool,
      text: text,
      translation: json['tr'] as String? ?? '',
      corrections: [
        for (final c in json['corrections'] as List? ?? const [])
          Correction.fromJson(c as Map<String, dynamic>),
        // İlk sürümde mesaj başına tek düzeltme tutuluyordu.
        if (json['c'] case final String old)
          Correction(
            original: text,
            corrected: old,
            explanation: json['n'] as String? ?? '',
          ),
      ],
      suggestions: (json['s'] as List?)?.cast<String>() ?? const [],
    );
  }
}
