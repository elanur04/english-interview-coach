import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'stickers.dart';

/// Düz renkli, köşesine yıldız yapıştırılmış yüzey.
class Foil extends StatelessWidget {
  const Foil({
    super.key,
    required this.colors,
    required this.child,
    this.radius = 0,
  });

  final List<Color> colors;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final body = CustomPaint(painter: _FoilStars(colors.first), child: child);
    return radius == 0
        ? ColoredBox(color: colors.last, child: body)
        : Chunky(
            color: colors.last,
            edge: edgeOf(colors.last),
            radius: radius,
            child: body,
          );
  }
}

class _FoilStars extends CustomPainter {
  const _FoilStars(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..color = color;
    final r = min(size.height * 0.55, 92.0);
    canvas
      ..drawPath(
        spikyStar(Offset(size.width - r * 0.35, size.height * 0.24), r, 3),
        paint,
      )
      ..drawPath(
        spikyStar(Offset(size.width * 0.52, size.height), r * 0.62, 11),
        paint,
      );
  }

  @override
  bool shouldRepaint(_FoilStars old) => old.color != color;
}

/// Basılınca hafifçe içeri giren yüzey.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (widget.onTap != null) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onTap != null,
    child: MouseRegion(
      cursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    ),
  );
}

/// Ekranın en önemli eylemi. Bir ekranda en fazla bir tane bulunur.
class ShineButton extends StatelessWidget {
  const ShineButton({
    super.key,
    required this.label,
    required this.onTap,
    this.colors = const [sun, sun],
    this.icon = Icons.arrow_forward_rounded,
  });

  final String label;
  final VoidCallback? onTap;
  final List<Color> colors;
  final IconData icon;

  @override
  Widget build(BuildContext context) => PressScale(
    onTap: onTap,
    child: Chunky(
      color: colors.last,
      edge: edgeOf(colors.last),
      radius: 22,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: context.text.titleLarge?.copyWith(color: ink),
                ),
              ),
              const SizedBox(width: 12),
              Icon(icon, color: ink, size: 24),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Ekrana gelen öğeyi sırayla, aşağıdan yukarı belirir hale getirir.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = min(order, 8) * 60;
    final total = 380 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Doğru cevapta ve biten işlerde ekrana yıldız ve fosforlu şerit saçar.
void celebrate(BuildContext context, {bool big = false}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: _Burst(count: big ? 90 : 26, onDone: () => entry.remove()),
      ),
    ),
  );
  overlay.insert(entry);
}

class _Burst extends StatefulWidget {
  const _Burst({required this.count, required this.onDone});
  final int count;
  final VoidCallback onDone;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _time =
      AnimationController(
          vsync: this,
          duration: Duration(milliseconds: widget.count > 50 ? 1900 : 1100),
        )
        ..forward()
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onDone();
        });
  final int _seed = Random().nextInt(1 << 20);

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BurstPainter(_time, widget.count, _seed));
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.time, this.count, this.seed) : super(repaint: time);

  final Animation<double> time;
  final int count;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(seed);
    final t = time.value;
    final origin = Offset(size.width / 2, size.height * 0.62);
    final power = count > 50 ? size.height * 0.75 : size.height * 0.42;
    for (var i = 0; i < count; i++) {
      final angle = -pi / 2 + (random.nextDouble() - 0.5) * 2.3;
      final speed = power * (0.35 + 0.65 * random.nextDouble());
      final position =
          origin +
          Offset(cos(angle), sin(angle)) * speed * Curves.easeOut.transform(t) +
          Offset(0, size.height * 0.42 * t * t);
      final color = Marker.all[random.nextInt(Marker.all.length)];
      final paint = Paint()
        ..color = color.withValues(alpha: (1 - t * t).clamp(0, 1));
      final turn = random.nextDouble() * pi + t * 5;
      final length = 6 + random.nextDouble() * 9;
      if (i.isEven) {
        canvas.drawPath(
          spikyStar(position, length * 1.5, i, turn: turn),
          paint,
        );
      } else {
        canvas
          ..save()
          ..translate(position.dx, position.dy)
          ..rotate(turn)
          ..drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: length * 1.5,
              height: 5,
            ),
            paint,
          )
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}

/// Zeminden bir adım öndeki kart.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Chunky(
      color: color ?? c.card,
      edge: color == null ? c.edge : edgeOf(color!),
      radius: radius,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
