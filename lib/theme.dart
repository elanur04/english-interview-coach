import 'package:material_ui/material_ui.dart';

/// Parla bir çıkartma defteri gibidir: leylak sayfalar, tereyağı sarısı soru
/// kâğıtları, beyaz kenarlı çıkartmalar ve kenara serpilmiş yıldızlar.
abstract final class Marker {
  static const yellow = Color(0xFFFFD84D);
  static const orange = Color(0xFFFF9E80);
  static const pink = Color(0xFFFF9FC4);
  static const lilac = Color(0xFFCB9BFA);
  static const blue = Color(0xFF7CC7F5);
  static const green = Color(0xFF7EDDB0);

  static const all = [yellow, orange, pink, lilac, blue, green];

  static const _byLevel = {
    'A1': orange,
    'A2': yellow,
    'B1': green,
    'B2': blue,
    'C1': lilac,
  };

  static Color of(String levelId) => _byLevel[levelId] ?? yellow;

  /// Düzeyin yüzeyi: rengi ve üstündeki yıldızların açık tonu.
  static List<Color> foilOf(String levelId) => shades(of(levelId));

  /// Sarı soru kâğıdının üstündeki kart; A2'nin sarısı orada kaybolurdu.
  static List<Color> cardOf(String levelId) =>
      shades(levelId == 'A2' ? pink : of(levelId));

  static List<Color> shades(Color c) => [Color.lerp(c, Colors.white, 0.42)!, c];
}

/// Her alanın kendi tonu, simgesi ve çıkartması var.
({List<Color> colors, String sticker}) trackStyle(String id) => switch (id) {
  'backend' => (colors: Marker.shades(Marker.blue), sticker: 'gear'),
  'frontend' => (
    colors: Marker.shades(Marker.orange),
    sticker: 'artist-palette',
  ),
  'fullstack' => (
    colors: Marker.shades(Marker.yellow),
    sticker: 'puzzle-piece',
  ),
  'mobile' => (colors: Marker.shades(Marker.green), sticker: 'mobile-phone'),
  'data-analyst' => (colors: Marker.shades(Marker.pink), sticker: 'bar-chart'),
  'data-engineer' => (colors: Marker.shades(Marker.blue), sticker: 'factory'),
  'devops' => (colors: Marker.shades(Marker.lilac), sticker: 'rocket'),
  'ai' => (colors: Marker.shades(Marker.yellow), sticker: 'robot'),
  _ => (colors: Marker.shades(Marker.green), sticker: 'shield'),
};

/// Açık renkli yüzeylerin üstündeki yazı her iki temada da koyu patlıcandır.
const ink = Color(0xFF2A1850);
const sun = Marker.yellow;

@immutable
class ParlaColors extends ThemeExtension<ParlaColors> {
  const ParlaColors({
    required this.page,
    required this.card,
    required this.panel,
    required this.line,
    required this.edge,
    required this.star,
    required this.starLine,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.primaryEdge,
    required this.correct,
    required this.correctPanel,
    required this.wrong,
    required this.wrongPanel,
  });

  final Color page;

  /// Zeminden bir adım öndeki yüzey.
  final Color card;
  final Color panel;
  final Color line;

  /// Kartların altındaki kalın kenar.
  final Color edge;

  /// Zemindeki yıldızların dolgusu ve çizgisi.
  final Color star;
  final Color starLine;
  final Color text;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color primaryEdge;
  final Color correct;
  final Color correctPanel;
  final Color wrong;
  final Color wrongPanel;

  static const light = ParlaColors(
    page: Color(0xFFE6DAFF),
    card: Color(0xFFFFFDF6),
    panel: Color(0xFFD6C6F9),
    line: Color(0xFFC9B5F3),
    edge: Color(0xFFB49BEB),
    star: Color(0xFFD5C3FB),
    starLine: Color(0xFFFFF0A6),
    text: ink,
    muted: Color(0xFF5E4A8C),
    primary: Color(0xFF6B48D6),
    onPrimary: Colors.white,
    primaryEdge: Color(0xFF4A2CA6),
    correct: Color(0xFF126B3C),
    correctPanel: Color(0xFFC9F4D9),
    wrong: Color(0xFFAE1F3A),
    wrongPanel: Color(0xFFFFD6DB),
  );

  /// Soru sorulan ekranların sarı kâğıdı.
  static const lightQuiz = ParlaColors(
    page: Color(0xFFFFF0A6),
    card: Color(0xFFFFFDF6),
    panel: Color(0xFFF7DF7D),
    line: Color(0xFFEBCF62),
    edge: Color(0xFFDDBB45),
    star: Color(0xFFBFA4F7),
    starLine: Color(0xFFFFFDF0),
    text: ink,
    muted: Color(0xFF5E4A7C),
    primary: Color(0xFF6B48D6),
    onPrimary: Colors.white,
    primaryEdge: Color(0xFF4A2CA6),
    correct: Color(0xFF126B3C),
    correctPanel: Color(0xFFC9F4D9),
    wrong: Color(0xFFAE1F3A),
    wrongPanel: Color(0xFFFFD6DB),
  );

  static const dark = ParlaColors(
    page: Color(0xFF1E1338),
    card: Color(0xFF32235A),
    panel: Color(0xFF402E70),
    line: Color(0xFF4B377F),
    edge: Color(0xFF150C29),
    star: Color(0xFF2A1C4C),
    starLine: Color(0xFF45317A),
    text: Color(0xFFF8F2FF),
    muted: Color(0xFFC3B2E8),
    primary: sun,
    onPrimary: ink,
    primaryEdge: Color(0xFFC49A22),
    correct: Color(0xFF8FEBB5),
    correctPanel: Color(0xFF1D4A3A),
    wrong: Color(0xFFFFB3BD),
    wrongPanel: Color(0xFF5A2040),
  );

  static const darkQuiz = ParlaColors(
    page: Color(0xFF2C1D52),
    card: Color(0xFF43307A),
    panel: Color(0xFF513B90),
    line: Color(0xFF5E469F),
    edge: Color(0xFF1C1138),
    star: Color(0xFF3B2869),
    starLine: Color(0xFF6E58A8),
    text: Color(0xFFF8F2FF),
    muted: Color(0xFFCDBEF0),
    primary: sun,
    onPrimary: ink,
    primaryEdge: Color(0xFFC49A22),
    correct: Color(0xFF8FEBB5),
    correctPanel: Color(0xFF1D4A3A),
    wrong: Color(0xFFFFB3BD),
    wrongPanel: Color(0xFF5A2040),
  );

  @override
  ParlaColors copyWith() => this;

  @override
  ParlaColors lerp(ParlaColors? other, double t) =>
      t < 0.5 ? this : other ?? this;
}

extension ParlaTheme on BuildContext {
  ParlaColors get colors => Theme.of(this).extension<ParlaColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Düğmelerin altındaki kalın kenar; basılınca düğme aşağı iner.
Widget Function(BuildContext, Set<WidgetState>, Widget?) _edged(
  Color edge,
  double radius,
) => (context, states, child) {
  final pressed = states.contains(WidgetState.pressed);
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border(
        bottom: BorderSide(
          color: states.contains(WidgetState.disabled)
              ? Colors.transparent
              : edge,
          width: pressed ? 1 : 4,
        ),
      ),
    ),
    child: child,
  );
};

/// [quiz] ise soru ekranlarının sarı kâğıdı kullanılır.
ThemeData buildTheme(Brightness brightness, {bool quiz = false}) {
  final c = switch ((brightness, quiz)) {
    (Brightness.light, false) => ParlaColors.light,
    (Brightness.light, true) => ParlaColors.lightQuiz,
    (_, false) => ParlaColors.dark,
    (_, true) => ParlaColors.darkQuiz,
  };
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.primary,
    onPrimary: c.onPrimary,
    secondary: Marker.yellow,
    onSecondary: ink,
    error: c.wrong,
    onError: c.page,
    surface: c.page,
    onSurface: c.text,
    onSurfaceVariant: c.muted,
    outline: c.line,
    outlineVariant: c.line,
    surfaceContainerHighest: c.panel,
    surfaceContainer: c.panel,
    surfaceContainerHigh: c.panel,
    surfaceContainerLow: c.page,
  );

  TextStyle display(double size, {double height = 1.16}) => TextStyle(
    fontFamily: 'ParlaDisplay',
    fontWeight: FontWeight.w700,
    fontSize: size,
    height: height,
    letterSpacing: -size * 0.005,
    color: c.text,
  );
  TextStyle body(double size, [FontWeight weight = FontWeight.w400]) =>
      TextStyle(
        fontFamily: 'ParlaText',
        fontWeight: weight,
        fontSize: size,
        height: 1.45,
        letterSpacing: 0,
        color: c.text,
      );

  final text = TextTheme(
    displayLarge: display(60, height: 1),
    headlineLarge: display(28),
    headlineMedium: display(23),
    titleLarge: display(19, height: 1.25),
    titleMedium: body(16, FontWeight.w600),
    titleSmall: body(14.5, FontWeight.w600),
    bodyLarge: body(16),
    bodyMedium: body(15),
    bodySmall: body(13.5).copyWith(color: c.muted),
    labelLarge: body(15.5, FontWeight.w600),
    labelMedium: body(13.5, FontWeight.w600),
    labelSmall: body(12.5, FontWeight.w600),
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(20),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'ParlaText',
    scaffoldBackgroundColor: c.page,
    textTheme: text,
    extensions: [c],
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        disabledBackgroundColor: c.panel,
        disabledForegroundColor: c.muted,
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 4),
        shape: buttonShape,
        textStyle: text.labelLarge,
        backgroundBuilder: _edged(c.primaryEdge, 20),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        backgroundColor: c.card,
        side: BorderSide.none,
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
        shape: buttonShape,
        textStyle: text.labelLarge,
        backgroundBuilder: _edged(c.edge, 20),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.card,
      hintStyle: text.bodyMedium?.copyWith(color: c.muted),
      labelStyle: text.bodyMedium?.copyWith(color: c.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c.edge, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c.edge, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c.primary, width: 2.5),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.page,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.page,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.text,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.page),
      actionTextColor: brightness == Brightness.light ? sun : ink,
      shape: buttonShape,
    ),
  );
}

final quizThemes = {
  for (final b in Brightness.values) b: buildTheme(b, quiz: true),
};
