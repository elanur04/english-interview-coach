/// Ağzın bir andaki hedefi. [open] 0 kapalı, 1 tam açık; [width] -1 yuvarlak,
/// 0 rahat, 1 yayvan.
class MouthKey {
  const MouthKey(this.at, this.ms, this.open, this.width, [this.special]);

  /// Metindeki karakterin yeri; ses motorunun bildirdiği kelimeyle eşlenir.
  final int at;
  final int ms;
  final double open;
  final double width;

  /// Izgaraya uymayan iki şekil: dudaklar kapalı (m, b, p) ve diş dudakta (f, v).
  final MouthSpecial? special;
}

enum MouthSpecial { closed, lipBite }

typedef _Shape = (double open, double width, int ms, MouthSpecial? special);

const _vowels = <String, _Shape>{
  'i': (0.22, 1, 95, null),
  'ɪ': (0.26, 0.7, 75, null),
  'e': (0.38, 0.8, 90, null),
  'ɛ': (0.5, 0.6, 90, null),
  'æ': (0.72, 0.8, 115, null),
  'a': (0.85, 0.2, 105, null),
  'ɑ': (0.85, 0, 115, null),
  'ʌ': (0.55, 0, 80, null),
  'ə': (0.32, 0, 55, null),
  'ɔ': (0.62, -0.8, 110, null),
  'o': (0.5, -1, 95, null),
  'ʊ': (0.32, -0.9, 70, null),
  'u': (0.24, -1, 95, null),
  'ɝ': (0.3, -0.6, 105, null),
  'ɚ': (0.26, -0.5, 80, null),
};
const _consonants = <String, _Shape>{
  'm': (0, 0, 75, MouthSpecial.closed),
  'b': (0, 0, 65, MouthSpecial.closed),
  'p': (0, 0, 75, MouthSpecial.closed),
  'f': (0.1, 0, 85, MouthSpecial.lipBite),
  'v': (0.1, 0, 65, MouthSpecial.lipBite),
  'w': (0.14, -1, 65, null),
  'r': (0.2, -0.6, 65, null),
  'ʃ': (0.16, -0.7, 95, null),
  'ʒ': (0.16, -0.7, 80, null),
  'θ': (0.2, 0.3, 80, null),
  'ð': (0.2, 0.2, 50, null),
  's': (0.1, 0.7, 90, null),
  'z': (0.1, 0.6, 75, null),
  'l': (0.24, 0.3, 60, null),
  'n': (0.16, 0.3, 60, null),
  't': (0.14, 0.4, 60, null),
  'd': (0.16, 0.4, 55, null),
  'k': (0.24, 0.2, 70, null),
  'ɡ': (0.24, 0.2, 60, null),
  'ŋ': (0.2, 0.2, 75, null),
  'h': (0.34, 0, 55, null),
  'j': (0.18, 0.9, 50, null),
};

/// Sözlükte okunuşu olmayan kelimeler için kabaca yazıdan sese.
const _englishSpelling = {
  'sh': 'ʃ', 'ch': 'ʃ', 'th': 'θ', 'ph': 'f', 'wh': 'w', 'ck': 'k', //
  'ee': 'i', 'ea': 'i', 'oo': 'u', 'ou': 'aʊ', 'ow': 'aʊ', 'ai': 'eɪ', //
  'ay': 'eɪ', 'oa': 'oʊ', 'igh': 'aɪ', 'er': 'ɚ', 'ir': 'ɝ', 'ur': 'ɝ', //
  'a': 'æ', 'e': 'ɛ', 'i': 'ɪ', 'o': 'ɑ', 'u': 'ʌ', 'y': 'i', 'c': 'k', //
  'g': 'ɡ', 'x': 'ks', 'q': 'k', 'j': 'ʒ',
};
const _turkishSpelling = {
  'a': 'a', 'e': 'ɛ', 'ı': 'ə', 'i': 'i', 'o': 'o', 'ö': 'ɔ', 'u': 'u', //
  'ü': 'u', 'ş': 'ʃ', 'ç': 'ʃ', 'c': 'ʒ', 'j': 'ʒ', 'ğ': '', 'g': 'ɡ', //
  'y': 'j', 'â': 'a', 'î': 'i', 'û': 'u',
};

String _spell(String word, Map<String, String> rules) {
  final out = StringBuffer();
  var i = 0;
  while (i < word.length) {
    var step = 1;
    String? hit;
    for (var n = 3; n > 0 && hit == null; n--) {
      if (i + n > word.length) continue;
      hit = rules[word.substring(i, i + n)];
      if (hit != null) step = n;
    }
    out.write(hit ?? word[i]);
    i += step;
  }
  final s = out.toString();
  return rules == _englishSpelling &&
          s.length > 3 &&
          word.endsWith('e') &&
          s.endsWith('ɛ')
      ? s.substring(0, s.length - 1)
      : s;
}

/// Metnin ağız hareketleri, sırayla. [phonetic] kelimenin IPA okunuşunu verir.
List<MouthKey> mouthKeysFor(
  String text, {
  String? Function(String word)? phonetic,
  bool turkish = false,
  double tempo = 1,
}) {
  final keys = <MouthKey>[];
  void add(int at, _Shape s) =>
      keys.add(MouthKey(at, (s.$3 * tempo).round(), s.$1, s.$2, s.$4));

  for (final m in RegExp(
    r"[A-Za-zÀ-ÿğĞşŞıİ0-9'’]+|[.,!?;:]",
  ).allMatches(text)) {
    final raw = m[0]!;
    if (RegExp(r'^[.,!?;:]$').hasMatch(raw)) {
      final long = '.!?'.contains(raw);
      add(m.start, (0, 0.1, long ? 420 : 200, null));
      continue;
    }
    final word = raw
        .replaceAll('İ', 'i')
        .replaceAll('I', turkish ? 'ı' : 'i')
        .toLowerCase()
        .replaceAll('’', "'");
    final sounds = RegExp(r'^\d+$').hasMatch(word)
        ? 'æsɛvənti' * word.length.clamp(1, 3)
        : turkish
        ? _spell(word, _turkishSpelling)
        : phonetic?.call(word) ?? _spell(word, _englishSpelling);
    for (final ch in sounds.split('')) {
      if ((_vowels[ch] ?? _consonants[ch]) case final shape?) {
        add(m.start, shape);
      }
    }
  }
  return keys;
}
