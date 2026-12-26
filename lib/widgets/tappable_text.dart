import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../theme.dart';
import 'word_sheet.dart';

/// Her kelimesine dokunulabilen İngilizce metin. Dokununca anlam kartı açılır,
/// deftere kaydedilmiş kelimeler fosforlu kalemle çizili görünür.
class TappableText extends StatefulWidget {
  const TappableText(
    this.text, {
    super.key,
    this.style,
    this.technical = false,
  });

  final String text;
  final TextStyle? style;

  /// Metin iş ya da mülakatla ilgiliyse kelimelerin teknik anlamı gösterilir.
  final bool technical;

  @override
  State<TappableText> createState() => _TappableTextState();
}

class _TappableTextState extends State<TappableText> {
  static final _word = RegExp(r"[A-Za-zÀ-ÿ]+(?:['’\-][A-Za-zÀ-ÿ]+)*");
  final List<TapGestureRecognizer> _recognizers = [];
  late List<({String text, TapGestureRecognizer? tap})> _tokens;

  @override
  void initState() {
    super.initState();
    _tokenize();
  }

  @override
  void didUpdateWidget(TappableText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _disposeRecognizers();
      _tokenize();
    }
  }

  void _tokenize() {
    _tokens = [];
    var end = 0;
    for (final m in _word.allMatches(widget.text)) {
      if (m.start > end) {
        _tokens.add((text: widget.text.substring(end, m.start), tap: null));
      }
      final word = m[0]!;
      final tap = TapGestureRecognizer()
        ..onTap = () => showWordSheet(
          context,
          word,
          sentence: widget.text,
          technical: widget.technical,
        );
      _recognizers.add(tap);
      _tokens.add((text: word, tap: tap));
      end = m.end;
    }
    if (end < widget.text.length) {
      _tokens.add((text: widget.text.substring(end), tap: null));
    }
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final mark = Marker.of(app.levelId);
    return Text.rich(
      TextSpan(
        children: [
          for (final t in _tokens)
            TextSpan(
              text: t.text,
              recognizer: t.tap,
              style: t.tap != null && app.isSavedForm(t.text)
                  ? TextStyle(backgroundColor: mark, color: ink)
                  : null,
            ),
        ],
      ),
      style: widget.style ?? context.text.bodyLarge,
    );
  }
}
