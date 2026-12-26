import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Seviye ya da tür adını renkli bir rozette gösterir.
class MarkerHighlight extends StatelessWidget {
  const MarkerHighlight({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      child: child,
    ),
  );
}

/// Kalemle çizilmiş gibi duran ilerleme çubuğu.
class MarkerProgress extends StatelessWidget {
  const MarkerProgress({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.colors,
  });

  /// Verilirse tek renk yerine bu renklerin geçişi kullanılır.
  final List<Color>? colors;
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'İlerleme',
    value: 'yüzde ${(value * 100).round()}',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: ColoredBox(
        color: context.colors.panel,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: value.clamp(0, 1)),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height),
                  gradient: LinearGradient(colors: colors ?? [color, color]),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Fosforlu kartlardaki büyük İngilizce kelime. Tek kelime dar ekranda
/// bölünmek yerine küçülür, ifadeler ise satıra bölünür.
class BigWord extends StatelessWidget {
  const BigWord(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final phrase = text.contains(' ');
    final label = Text(
      text,
      style: context.text.displayLarge?.copyWith(
        color: ink,
        fontSize: phrase && text.length > 12 ? 34 : 48,
        height: 1.05,
      ),
    );
    return phrase
        ? label
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: label,
          );
  }
}
