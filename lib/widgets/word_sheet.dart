import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/app_state.dart';
import '../models/content.dart';
import '../services/tutor.dart';
import '../theme.dart';
import 'common.dart';
import 'marker_paint.dart';

/// Kelimenin anlamını gösterir ve deftere kaydetmeyi sağlar.
Future<void> showWordSheet(
  BuildContext context,
  String raw, {
  String sentence = '',
  bool technical = false,
}) {
  final scope = AppScope.read(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 620),
    builder: (_) => WordSheet(
      raw: raw,
      sentence: sentence,
      technical: technical,
      state: scope.notifier!,
      tutor: scope.tutor,
    ),
  );
}

class WordSheet extends StatefulWidget {
  const WordSheet({
    super.key,
    required this.raw,
    required this.sentence,
    required this.technical,
    required this.state,
    required this.tutor,
  });

  final String raw;
  final String sentence;
  final bool technical;
  final AppState state;
  final Tutor tutor;

  @override
  State<WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<WordSheet> {
  final _meaning = TextEditingController();
  Word? _word;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _word = _savedOrKnown();
    if (_word == null && widget.tutor.isLive) _askTutor();
  }

  Word? _savedOrKnown() {
    // Kullanıcının kendi yazdığı anlam sözlükten önce gelir.
    for (final w in widget.state.words) {
      if (w.key == widget.raw.toLowerCase()) {
        return w.word;
      }
    }
    return widget.state.content.lookup(widget.raw, technical: widget.technical);
  }

  Future<void> _askTutor() async {
    setState(() => _loading = true);
    Word? found;
    try {
      found = await widget.tutor.define(widget.raw, widget.sentence);
    } catch (_) {
      // Anlam bulunamazsa kullanıcı kendi anlamını yazabilir.
    }
    if (!mounted) return;
    setState(() {
      _word = found;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _meaning.dispose();
    super.dispose();
  }

  void _saveManual() {
    final tr = _meaning.text.trim();
    if (tr.isEmpty) return;
    final word = Word(
      en: widget.raw.toLowerCase(),
      tr: tr,
      example: widget.sentence,
    );
    widget.state.saveWord(word);
    setState(() => _word = word);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final word = _word;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: MarkerHighlight(
                      color: Marker.of(widget.state.levelId),
                      child: Text(
                        word?.en ?? widget.raw.toLowerCase(),
                        style: context.text.headlineMedium?.copyWith(
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ),
                ListenButton(text: word?.en ?? widget.raw),
              ],
            ),
            const SizedBox(height: 4),
            Phonetic(word?.en ?? widget.raw),
            const SizedBox(height: 10),
            if (_loading) ...[
              Text('Anlamına bakılıyor...', style: context.text.bodyMedium),
              const SizedBox(height: 14),
              LinearProgressIndicator(color: c.text, backgroundColor: c.panel),
              const SizedBox(height: 14),
            ] else if (word == null) ...[
              Text(
                'Bu kelime sözlükte yok. Anlamını yazarsan defterine ekleyebilirsin.',
                style: context.text.bodyMedium?.copyWith(color: c.muted),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _meaning,
                decoration: const InputDecoration(hintText: 'Türkçe anlamı'),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _saveManual(),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saveManual,
                  child: const Text('Deftere kaydet'),
                ),
              ),
            ] else ...[
              Text(word.tr, style: context.text.titleLarge),
              if (word.pos.isNotEmpty)
                Text(word.pos, style: context.text.bodySmall),
              if (word.definition.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(word.definition, style: context.text.bodyMedium),
              ],
              if (word.example.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(word.example, style: context.text.bodyLarge),
                if (word.exampleTr.isNotEmpty)
                  Text(
                    word.exampleTr,
                    style: context.text.bodyMedium?.copyWith(color: c.muted),
                  ),
              ],
              const SizedBox(height: 20),
              ListenableBuilder(
                listenable: widget.state,
                builder: (context, _) {
                  final saved = widget.state.isSaved(word.en);
                  return SizedBox(
                    width: double.infinity,
                    child: saved
                        ? OutlinedButton.icon(
                            onPressed: () => widget.state.removeWord(word.en),
                            icon: const Icon(Icons.bookmark_remove_outlined),
                            label: const Text('Defterden çıkar'),
                          )
                        : FilledButton.icon(
                            onPressed: () => widget.state.saveWord(word),
                            icon: const Icon(Icons.bookmark_add_outlined),
                            label: const Text('Deftere kaydet'),
                          ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
