import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Beyaz kenarlı çıkartma (Fluent Emoji).
class Sticker extends StatelessWidget {
  const Sticker(this.name, {super.key, this.size = 56, this.turn = 0});

  /// `assets/stickers` içindeki dosyanın adı.
  final String name;
  final double size;

  /// Derece olarak eğim; elle yapıştırılmış gibi durur.
  final double turn;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: turn * pi / 180,
      child: Image.asset(
        'assets/stickers/$name.webp',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
      ),
    ),
  );
}

/// Uçları farklı uzunlukta, makasla kesilmiş gibi duran yıldız.
Path spikyStar(Offset center, double radius, int seed, {double turn = 0}) {
  final random = Random(seed);
  final points = 6 + random.nextInt(4);
  final path = Path();
  for (var i = 0; i < points; i++) {
    final a = turn + 2 * pi * i / points + (random.nextDouble() - 0.5) * 0.24;
    final r = radius * (0.68 + 0.32 * random.nextDouble());
    final b = a + pi / points;
    final tip = center + Offset(cos(a), sin(a)) * r;
    final dip = center + Offset(cos(b), sin(b)) * radius * 0.38;
    i == 0 ? path.moveTo(tip.dx, tip.dy) : path.lineTo(tip.dx, tip.dy);
    path.lineTo(dip.dx, dip.dy);
  }
  return path..close();
}

/// Kenarlara serpilmiş yıldızlar; ortadaki yazıya yer bırakır.
class StarField extends CustomPainter {
  const StarField({required this.fill, required this.line, this.seed = 7});

  final Color fill;
  final Color line;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final random = Random(seed);
    final solid = Paint()..color = fill;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    // Yazılar ortada olduğu için dar ekranda yalnızca kenarlar doldurulur.
    final columns = max(2, (size.width / 260).round());
    var row = 0;
    for (var y = 20.0; y < size.height + 80; y += 190, row++) {
      for (var i = 0; i < columns; i++) {
        final radius = 38 + random.nextDouble() * 38;
        final at = Offset(
          size.width * i / (columns - 1) +
              // Kenardakiler biraz dışarı taşar, yazının altına girmez.
              (i == 0
                  ? -14
                  : i == columns - 1
                  ? 14
                  : 0) +
              (random.nextDouble() - 0.5) * 22,
          y + (i.isEven ? 0 : 95) + (random.nextDouble() - 0.5) * 50,
        );
        final star = spikyStar(
          at,
          radius,
          seed + row * 31 + i,
          turn: random.nextDouble() * pi,
        );
        canvas
          ..drawPath(star, solid)
          ..drawPath(star.shift(const Offset(7, 5)), stroke);
      }
    }
  }

  @override
  bool shouldRepaint(StarField old) =>
      old.fill != fill || old.line != line || old.seed != seed;
}

/// Yıldızlı sayfa. [quiz] ise soru ekranlarının sarı kâğıdı kullanılır.
class StarScaffold extends StatelessWidget {
  const StarScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.extendBody = false,
    this.quiz = false,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final bool extendBody;
  final bool quiz;

  @override
  Widget build(BuildContext context) {
    final page = Builder(
      builder: (context) {
        final c = context.colors;
        return ColoredBox(
          color: c.page,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: StarField(fill: c.star, line: c.starLine),
                ),
              ),
              Scaffold(
                backgroundColor: Colors.transparent,
                extendBody: extendBody,
                appBar: appBar,
                body: body,
                bottomNavigationBar: bottomNavigationBar,
              ),
            ],
          ),
        );
      },
    );
    return quiz
        ? Theme(data: quizThemes[Theme.of(context).brightness]!, child: page)
        : page;
  }
}

/// Üst kenarı yıldızlı zeminden ayıran kalın kenarlı yüzey.
class Chunky extends StatelessWidget {
  const Chunky({
    super.key,
    required this.child,
    required this.color,
    required this.edge,
    this.radius = 24,
    this.depth = 5,
    this.border,
  });

  final Widget child;
  final Color color;
  final Color edge;
  final double radius;
  final double depth;
  final Color? border;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: edge,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: Padding(
      padding: EdgeInsets.only(bottom: depth),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: border == null
              ? BorderSide.none
              : BorderSide(color: border!, width: 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    ),
  );
}

/// Rengin kenarda kullanılan koyu tonu.
Color edgeOf(Color c) => Color.lerp(c, ink, 0.26)!;
