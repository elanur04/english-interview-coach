import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'common.dart';

/// Çoktan seçmeli soruda bir şık. Cevap açılınca doğru ve yanlış renklenir.
class AnswerTile extends StatelessWidget {
  const AnswerTile({
    super.key,
    required this.label,
    required this.selected,
    required this.revealed,
    required this.isAnswer,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool revealed;
  final bool isAnswer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (revealed && (isAnswer || selected)) {
      final color = isAnswer ? c.correct : c.wrong;
      return ChoiceTile(
        label: label,
        onTap: null,
        selected: selected,
        fill: isAnswer ? c.correctPanel : c.wrongPanel,
        border: color,
        trailing: Icon(
          isAnswer ? Icons.check_rounded : Icons.close_rounded,
          color: color,
        ),
      );
    }
    return ChoiceTile(
      label: label,
      selected: selected,
      fill: selected ? c.primary : null,
      foreground: selected ? c.onPrimary : null,
      onTap: revealed ? null : onTap,
    );
  }
}

/// Cevaptan sonra altta açılan sonuç ve açıklama.
class VerdictBar extends StatelessWidget {
  const VerdictBar({
    super.key,
    required this.correct,
    required this.explanation,
    required this.onNext,
    this.answer = '',
    this.spoken = '',
  });

  final bool correct;
  final String answer;
  final String explanation;

  /// Dinleme düğmesinin okuyacağı İngilizce metin.
  final String spoken;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BottomBar(
      color: correct ? c.correctPanel : c.wrongPanel,
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    correct ? 'Doğru!' : 'Doğrusu şöyle',
                    style: context.text.headlineMedium?.copyWith(
                      color: correct ? c.correct : c.wrong,
                    ),
                  ),
                ),
                if (spoken.isNotEmpty) ListenButton(text: spoken),
              ],
            ),
            if (answer.isNotEmpty && (!correct || answer == spoken)) ...[
              const SizedBox(height: 4),
              Text(answer, style: context.text.titleMedium),
            ],
            if (explanation.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(explanation, style: context.text.bodyMedium),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onNext,
                child: const Text('Devam et'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yıldızın içinde büyük yüzde.
class ScoreStar extends StatelessWidget {
  const ScoreStar(this.percent, {super.key, this.size = 250});
  final int percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final quick = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'yüzde $percent doğru',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: quick ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutBack,
        builder: (context, t, child) => Transform.scale(
          scale: 0.6 + 0.4 * t,
          child: Transform.rotate(angle: (1 - t) * -0.7, child: child),
        ),
        child: CustomPaint(
          painter: _ScorePainter(c.primary, c.primaryEdge),
          child: SizedBox(
            width: size,
            height: size * 0.92,
            child: Center(
              child: Text(
                '%$percent',
                style: context.text.displayLarge?.copyWith(
                  color: c.onPrimary,
                  fontSize: percent == 100 ? size * 0.2 : size * 0.24,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScorePainter extends CustomPainter {
  const _ScorePainter(this.fill, this.edge);
  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    const points = 11;
    final center = size.center(Offset.zero);
    for (var i = 0; i < points * 2; i++) {
      final a = -pi / 2 + i * pi / points;
      final long = 0.5 - 0.035 * (i % 3);
      final p =
          center +
          Offset(cos(a), sin(a)) * size.width * (i.isEven ? long : 0.36);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas
      ..drawPath(path.shift(const Offset(0, 7)), Paint()..color = edge)
      ..drawPath(path, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_ScorePainter old) => old.fill != fill;
}
