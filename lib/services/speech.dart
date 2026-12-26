import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// O anda seslendirilen metin. Karakterin ağzı bunu izler.
class Utterance {
  Utterance(this.text, {this.slow = false, this.language = Speech.american});

  final String text;
  final bool slow;
  final String language;

  /// Sesin başladığı an; motor henüz başlamadıysa null.
  DateTime? started;

  /// Sonuna kadar okundu; kullanıcı durdurduysa ya da ses kesildiyse false.
  bool completed = false;

  /// Okunmakta olan kelimenin [text] içindeki yeri; motor bildirmiyorsa -1.
  final ValueNotifier<int> position = ValueNotifier(-1);
}

/// Metni sesli okur. İngilizce her zaman Amerikan sesiyle okunur.
abstract class Speech {
  static const american = 'en-US';

  /// Konuşma sürerken dolu, susunca null.
  final ValueNotifier<Utterance?> speaking = ValueNotifier(null);

  /// Uygun ses yoksa false döner; ekran kullanıcıya bunu söyler.
  Future<bool> speak(
    String text, {
    bool slow = false,
    String language = american,
  });

  Future<void> stop();
}

/// Telefonun ses motoru. Cihazdaki sesler arasından en doğal olanı seçer.
class DeviceSpeech extends Speech {
  final FlutterTts _tts = FlutterTts();
  final Map<String, Map<String, String>?> _voices = {};
  bool _ready = false;

  Utterance? _current;

  void _end(Utterance? u) {
    if (u != null && speaking.value == u) speaking.value = null;
  }

  @override
  Future<bool> speak(
    String text, {
    bool slow = false,
    String language = Speech.american,
  }) async {
    final u = Utterance(text, slow: slow, language: language);
    final turn = ++_turn;
    try {
      await _prepare();
      final voice = _voices[language] ??= await _findVoice(language);
      // Türkçe bir sesin İngilizceyi okuması telaffuzu bozar; susmak daha iyi.
      if (voice == null) return false;
      if (turn != _turn) return true;
      await _tts.stop();
      await _tts.setVoice(voice);
      // Web'de normal hız 1.0, telefonda 0.5'tir.
      const normal = kIsWeb ? 0.95 : 0.48;
      await _tts.setSpeechRate(slow ? normal * 0.6 : normal);
      // Bu arada susturulduysa ya da yenisi istendiyse eski cümle okunmaz.
      if (turn != _turn) return true;
      _current = u;
      speaking.value = u;
      await _tts.speak(text);
      return true;
    } catch (e) {
      _end(u);
      debugPrint('Seslendirme çalışmadı: $e');
      return false;
    }
  }

  /// Her okuma ve susturma isteğinde artar.
  int _turn = 0;

  Future<void> _prepare() async {
    if (_ready) return;
    _ready = true;
    _tts
      ..setStartHandler(() => _current?.started ??= DateTime.now())
      ..setProgressHandler((_, start, _, _) {
        _current?.started ??= DateTime.now();
        _current?.position.value = start;
      })
      ..setCompletionHandler(() {
        _current?.completed = true;
        _end(_current);
      })
      ..setCancelHandler(() {})
      ..setErrorHandler((_) => _end(_current));
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    // Google'ın motoru, telefon üreticilerinin motorlarından daha doğaldır.
    const google = 'com.google.android.tts';
    final engines = await _tts.getEngines;
    if (engines is List && engines.contains(google)) {
      await _tts.setEngine(google);
    }
  }

  Future<Map<String, String>?> _findVoice(String language) async {
    // Tarayıcı ses listesini geç yükleyebilir.
    for (var attempt = 0; attempt < 6; attempt++) {
      final raw = await _tts.getVoices;
      final voice = pickVoice([
        if (raw is List)
          for (final v in raw)
            if (v is Map) {for (final e in v.entries) '${e.key}': '${e.value}'},
      ], language);
      if (voice != null) return voice;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  /// Dile tam uyan sesler arasından en kalitelisini seçer. "en-GB" gibi başka
  /// bir aksan ya da başka bir dil asla seçilmez.
  static Map<String, String>? pickVoice(
    List<Map<String, String>> voices,
    String language,
  ) {
    String code(Map<String, String> v) =>
        (v['locale'] ?? '').replaceAll('_', '-').toLowerCase();
    final fits = voices
        .where((v) => code(v).startsWith(language.toLowerCase()))
        .toList();
    if (fits.isEmpty) return null;

    int score(Map<String, String> v) {
      final name = (v['name'] ?? '').toLowerCase();
      final quality = (v['quality'] ?? '').toLowerCase();
      var s = 0;
      for (final good in ['natural', 'neural', 'premium', 'enhanced', 'siri']) {
        if (name.contains(good) || quality.contains(good)) s += 8;
      }
      for (final good in ['google', 'aria', 'jenny', 'ava', 'samantha']) {
        if (name.contains(good)) s += 5;
      }
      if (quality.contains('very')) s += 3;
      if (quality.contains('high')) s += 3;
      if (name.contains('network') || v['network_required'] == '1') s += 2;
      if (name.contains('espeak') || quality.contains('low')) s -= 10;
      return s;
    }

    fits.sort((a, b) => score(b).compareTo(score(a)));
    final best = fits.first;
    return {'name': best['name'] ?? '', 'locale': best['locale'] ?? ''};
  }

  @override
  Future<void> stop() async {
    _turn++;
    speaking.value = null;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
