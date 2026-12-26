import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Sesli prova için kronometre. İyi bir mülakat cevabı bir iki dakika sürer.
class SpeakTimer extends StatefulWidget {
  const SpeakTimer({super.key});

  @override
  State<SpeakTimer> createState() => _SpeakTimerState();
}

class _SpeakTimerState extends State<SpeakTimer> {
  final Stopwatch _watch = Stopwatch();
  Timer? _tick;

  void _toggle() {
    setState(() {
      if (_watch.isRunning) {
        _watch.stop();
        _tick?.cancel();
      } else {
        _watch
          ..reset()
          ..start();
        _tick = Timer.periodic(
          const Duration(milliseconds: 500),
          (_) => setState(() {}),
        );
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _watch.elapsed.inSeconds;
    final time = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    final advice = _watch.isRunning || s == 0
        ? ''
        : s < 30
        ? 'Kısa kaldı, bir örnek ekle.'
        : s <= 120
        ? 'Süre tam uygun.'
        : 'Uzun oldu, iki dakikada bitirmeyi dene.';
    return Row(
      children: [
        OutlinedButton.icon(
          onPressed: _toggle,
          icon: Icon(
            _watch.isRunning ? Icons.stop_rounded : Icons.timer_outlined,
          ),
          label: Text(_watch.isRunning ? 'Durdur  $time' : 'Sesli anlat'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            s > 0 && !_watch.isRunning ? '$time. $advice' : '',
            style: context.text.bodySmall,
          ),
        ),
      ],
    );
  }
}
