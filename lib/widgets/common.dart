import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../services/speech.dart';
import '../theme.dart';
import 'stickers.dart';

/// Alt çubuk sayfanın üstünde yüzdüğü için sekmelerin sonunda kalan boşluk.
double tabInset(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom + 24;

/// Tablet ve geniş ekranda içeriğin aşırı yayılmasını önler.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child, this.shrink = false});
  final Widget child;

  /// Yüksekliği içerik kadar tutar; alt panellerde kullanılır.
  final bool shrink;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: shrink ? 1 : null,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Seslendirir; cihazda uygun ses yoksa nasıl yükleneceğini söyler.
Future<void> speakOrExplain(
  BuildContext context,
  String text, {
  bool slow = false,
  String language = Speech.american,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final ok = await context.speech.speak(text, slow: slow, language: language);
  if (ok || messenger == null || !messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          language == Speech.american
              ? 'Bu cihazda Amerikan İngilizcesi sesi yok. Telefonun metin '
                    'okuma ayarlarından English (United States) sesini indir.'
              : 'Bu cihazda Türkçe ses yok.',
        ),
      ),
    );
}

/// Kelimenin Amerikan İngilizcesindeki okunuşu, ör. /ˈkwɪri/.
class Phonetic extends StatelessWidget {
  const Phonetic(this.word, {super.key, this.color, this.size = 17});
  final String word;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ipa = context.app.content.phonetic(word);
    if (ipa == null) return const SizedBox.shrink();
    return Text(
      '/$ipa/',
      semanticsLabel: 'Okunuşu $ipa',
      style: TextStyle(
        fontFamily: 'ParlaPhonetic',
        fontSize: size,
        height: 1.4,
        color: color ?? context.colors.muted,
      ),
    );
  }
}

/// [text] o anda okunuyorsa [builder] true alır.
class WhileSpeaking extends StatelessWidget {
  const WhileSpeaking({
    super.key,
    required this.text,
    this.slow,
    required this.builder,
  });

  final String text;

  /// Verilirse yalnızca bu hızdaki okumaya bakar.
  final bool? slow;
  final Widget Function(BuildContext context, bool speaking) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: context.speech.speaking,
    builder: (context, u, _) => builder(
      context,
      // Mülakatta sorunun önüne bir geçiş cümlesi eklenir.
      u != null && u.text.endsWith(text) && (slow == null || u.slow == slow),
    ),
  );
}

class ListenButton extends StatelessWidget {
  const ListenButton({
    super.key,
    required this.text,
    this.color,
    this.slow = false,
    this.size = 24,
    this.language = Speech.american,
  });

  final String text;
  final Color? color;
  final bool slow;
  final double size;
  final String language;

  @override
  Widget build(BuildContext context) => WhileSpeaking(
    text: text,
    slow: slow,
    builder: (context, speaking) => IconButton(
      tooltip: speaking
          ? 'Durdur'
          : slow
          ? 'Yavaş dinle'
          : 'Dinle',
      onPressed: () => speaking
          ? context.speech.stop()
          : speakOrExplain(context, text, slow: slow, language: language),
      iconSize: size,
      icon: Icon(
        speaking
            ? Icons.stop_rounded
            : slow
            ? Icons.slow_motion_video_rounded
            : Icons.volume_up_rounded,
        color: color ?? context.colors.text,
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.sticker,
    this.action,
  });

  final String title;
  final String body;
  final String? sticker;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sticker != null) ...[
          Sticker(sticker!, size: 104, turn: -6),
          const SizedBox(height: 16),
        ],
        Text(
          title,
          style: context.text.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
          textAlign: TextAlign.center,
        ),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}

/// Seçilebilir, büyük dokunma alanlı satır.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.selected = false,
    this.fill,
    this.foreground,
    this.border,
    this.trailing,
  });

  final String label;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final Color? fill;
  final Color? foreground;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = foreground ?? c.text;
    return Semantics(
      selected: selected,
      button: true,
      child: Chunky(
        color: fill ?? c.card,
        edge: border ?? (selected ? c.primary : c.edge),
        border: border ?? (selected ? c.primary : null),
        radius: 20,
        depth: 4,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 14)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: context.text.titleMedium?.copyWith(color: fg),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: context.text.bodySmall?.copyWith(
                              color: foreground ?? c.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 12),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Altta sabit duran ana eylem alanı.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color ?? Colors.transparent,
    child: SafeArea(
      top: false,
      // heightFactor olmadan Align bütün ekranı kaplardı.
      child: Align(
        heightFactor: 1,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 620),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: child,
        ),
      ),
    ),
  );
}

/// Etiketi üstünde sabit duran metin alanı.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.autofocus = false,
    this.obscure = false,
    this.autocorrect = true,
    this.action = TextInputAction.next,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool autofocus;
  final bool obscure;
  final bool autocorrect;
  final TextInputAction action;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(child: Text(label, style: context.text.labelMedium)),
      const SizedBox(height: 4),
      Semantics(
        label: label,
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          obscureText: obscure,
          autocorrect: autocorrect,
          enableSuggestions: autocorrect,
          textInputAction: action,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
        ),
      ),
    ],
  );
}

/// Kelime, anlamı ve deftere ekleme düğmesi.
class SaveableWordRow extends StatelessWidget {
  const SaveableWordRow({super.key, required this.word});
  final Word word;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final saved = app.isSaved(word.en);
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: word.en, style: context.text.titleMedium),
                TextSpan(
                  text: '  ${word.tr}',
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: saved ? 'Defterden çıkar' : 'Deftere kaydet',
          onPressed: () => app.toggleWord(word),
          icon: Icon(
            saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          ),
        ),
      ],
    );
  }
}

/// İki üç seçenek arasında geçiş yapan yuvarlak anahtar.
class SegmentedPill<T> extends StatelessWidget {
  const SegmentedPill({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.panel,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          for (final o in options.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: o.key == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(o.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: o.key == value ? c.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      o.value,
                      textAlign: TextAlign.center,
                      style: context.text.titleSmall?.copyWith(
                        color: o.key == value ? c.onPrimary : c.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
