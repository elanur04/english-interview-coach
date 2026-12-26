import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Kullanıcının söylediklerini yazıya çevirir.
abstract class Hearing {
  /// Dinlemeyi başlatır. [onText] o ana kadar duyulan bütün metni verir,
  /// [onDone] dinleme bittiğinde bir kez çağrılır.
  /// Mikrofon ya da izin yoksa false döner; ekran yazıyla devam eder.
  Future<bool> start({
    required String language,
    required ValueChanged<String> onText,
    required VoidCallback onDone,
  });

  Future<void> stop();
}

class DeviceHearing implements Hearing {
  final SpeechToText _engine = SpeechToText();
  VoidCallback? _onDone;

  void _finish() {
    final done = _onDone;
    _onDone = null;
    done?.call();
  }

  @override
  Future<bool> start({
    required String language,
    required ValueChanged<String> onText,
    required VoidCallback onDone,
  }) async {
    try {
      final ready = await _engine.initialize(
        onStatus: (s) {
          if (s == SpeechToText.doneStatus) _finish();
        },
        onError: (_) => _finish(),
      );
      if (!ready) return false;
      _onDone = onDone;
      await _engine.listen(
        onResult: (r) => onText(r.recognizedWords),
        // Eski ve yeni sürümlerde ortak olan parametreler.
        // ignore: deprecated_member_use
        localeId: language.replaceAll('-', '_'),
        // ignore: deprecated_member_use
        listenFor: const Duration(minutes: 2),
        // ignore: deprecated_member_use
        pauseFor: const Duration(seconds: 4),
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          cancelOnError: true,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Mikrofon açılamadı: $e');
      _onDone = null;
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _engine.stop();
    } catch (_) {}
    _finish();
  }
}
