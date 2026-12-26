import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../models/saved_word.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import 'review_screen.dart';
import '../widgets/stickers.dart';

enum _Filter {
  all('Hepsi'),
  technical('Teknik'),
  learning('Öğreniyorum'),
  learned('Öğrendim');

  const _Filter(this.label);
  final String label;
}

class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  _Filter _filter = _Filter.all;
  String _query = '';

  void _delete(BuildContext context, SavedWord word) {
    final app = context.appRead..removeWord(word.en);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${word.en}" silindi'),
          duration: const Duration(seconds: 4),
          persist: false,
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () => app.restoreWord(word),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final all = app.words;
    final due = app.dueWords;
    final q = _query.trim().toLowerCase();
    final visible = [
      for (final w in all)
        if (switch (_filter) {
              _Filter.all => true,
              _Filter.technical => w.word.topic.isNotEmpty,
              _Filter.learning => !w.isLearned,
              _Filter.learned => w.isLearned,
            } &&
            (q.isEmpty ||
                w.en.toLowerCase().contains(q) ||
                w.tr.toLowerCase().contains(q)))
          w,
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: Padding(
        // Yüzen alt çubuğun üstünde dursun.
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: FilledButton.icon(
          onPressed: () => showAddWordSheet(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Kelime ekle'),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: PageWidth(
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 18, 20, tabInset(context) + 72),
            children: [
              Text('Kelime defterim', style: context.text.headlineLarge),
              const SizedBox(height: 16),
              if (all.isEmpty)
                const EmptyState(
                  sticker: 'notebook',
                  title: 'Defterin henüz boş',
                  body:
                      'Derste ya da sohbette bilmediğin bir kelimeye dokunup '
                      'kaydet. Burada birikir ve zamanı gelince sana sorulur.',
                )
              else ...[
                _ReviewCard(
                  due: due.length,
                  onTap: due.isEmpty ? null : () => openReview(context, due),
                  onPracticeAll: () => openReview(context, all),
                ),
                const SizedBox(height: 20),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Defterde ara',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in _Filter.values)
                      ChoiceChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        showCheckmark: false,
                        selectedColor: context.colors.primary,
                        backgroundColor: context.colors.card,
                        shape: const StadiumBorder(),
                        side: BorderSide(
                          color: context.colors.edge,
                          width: 1.5,
                        ),
                        labelStyle: context.text.labelMedium?.copyWith(
                          color: _filter == f
                              ? context.colors.onPrimary
                              : context.colors.text,
                        ),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (visible.isEmpty)
                  EmptyState(
                    title: 'Kelime bulunamadı',
                    body: q.isEmpty
                        ? 'Bu grupta henüz kelime yok.'
                        : 'Aramanı ya da filtreyi değiştir.',
                  )
                else
                  for (final w in visible) ...[
                    _WordRow(
                      key: ValueKey(w.key),
                      word: w,
                      onDelete: () => _delete(context, w),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.due,
    required this.onTap,
    required this.onPracticeAll,
  });

  final int due;
  final VoidCallback? onTap;
  final VoidCallback onPracticeAll;

  @override
  Widget build(BuildContext context) => due > 0
      ? Foil(
          colors: Marker.foilOf(context.app.levelId),
          radius: 26,
          child: _content(context),
        )
      : Panel(padding: EdgeInsets.zero, radius: 26, child: _content(context));

  Widget _content(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          due > 0 ? 'Bugün $due kelime var' : 'Bugünkü tekrarlar bitti',
          style: context.text.headlineMedium?.copyWith(
            color: due > 0 ? ink : null,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          due > 0
              ? 'Unutmaya başladığın kelimeleri şimdi tekrar et.'
              : 'Kelimeler zamanı gelince yeniden burada olacak.',
          style: context.text.bodyMedium?.copyWith(color: due > 0 ? ink : null),
        ),
        const SizedBox(height: 16),
        if (due > 0)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ink,
              foregroundColor: Colors.white,
            ),
            onPressed: onTap,
            child: const Text('Tekrara başla'),
          )
        else
          OutlinedButton(
            onPressed: onPracticeAll,
            child: const Text('Yine de çalış'),
          ),
      ],
    ),
  );
}

class _WordRow extends StatelessWidget {
  const _WordRow({super.key, required this.word, required this.onDelete});

  final SavedWord word;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: Panel(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        leading: switch (context.app.content.stickers.word(word.en)) {
          final s? => Sticker(s, size: 48, turn: -5),
          null => null,
        },
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        shape: const Border(),
        iconColor: context.colors.text,
        collapsedIconColor: context.colors.muted,
        title: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(word.en, style: context.text.titleMedium),
            Phonetic(word.en, size: 14),
          ],
        ),
        subtitle: Text(
          word.tr,
          style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
        ),
        children: [
          if (word.word.definition.isNotEmpty) ...[
            Text(word.word.definition, style: context.text.bodyMedium),
            const SizedBox(height: 8),
          ],
          if (word.word.example.isNotEmpty)
            Text(word.word.example, style: context.text.bodyLarge),
          if (word.word.exampleTr.isNotEmpty)
            Text(
              word.word.exampleTr,
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.muted,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: 'Öğrenme aşaması ${word.repetitions.clamp(0, 5)} / 5',
                  child: Row(
                    children: [
                      for (var i = 0; i < 5; i++)
                        Container(
                          width: 18,
                          height: 8,
                          margin: const EdgeInsets.only(right: 4),
                          color: i < word.repetitions
                              ? Marker.of(context.app.levelId)
                              : context.colors.panel,
                        ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          word.isLearned
                              ? 'Öğrenildi'
                              : word.isNew
                              ? 'Yeni'
                              : '${word.interval} günde bir',
                          style: context.text.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ListenButton(text: word.en),
              IconButton(
                tooltip: 'Sil',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Kullanıcının dışarıda karşılaştığı bir kelimeyi elle eklemesi için.
Future<void> showAddWordSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (_) => const _AddWordSheet(),
    );

class _AddWordSheet extends StatefulWidget {
  const _AddWordSheet();

  @override
  State<_AddWordSheet> createState() => _AddWordSheetState();
}

class _AddWordSheetState extends State<_AddWordSheet> {
  final _en = TextEditingController();
  final _tr = TextEditingController();
  final _example = TextEditingController();
  String? _error;
  String _suggested = '';

  @override
  void dispose() {
    _en.dispose();
    _tr.dispose();
    _example.dispose();
    super.dispose();
  }

  /// Kelime sözlükte varsa anlamını hazır getirir, yazılmış anlamı ezmez.
  void _suggest(String value) {
    setState(() => _error = null);
    if (_tr.text.isNotEmpty && _tr.text != _suggested) return;
    _suggested = context.appRead.content.lookup(value)?.tr ?? '';
    _tr.text = _suggested;
  }

  void _save() {
    final app = context.appRead;
    final en = _en.text.trim(), tr = _tr.text.trim();
    if (en.isEmpty || tr.isEmpty) {
      setState(() => _error = 'Kelimeyi ve anlamını yaz.');
      return;
    }
    if (app.isSaved(en)) {
      setState(() => _error = 'Bu kelime zaten defterinde.');
      return;
    }
    app.saveWord(Word(en: en, tr: tr, example: _example.text.trim()));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Kelime ekle', style: context.text.headlineMedium),
          const SizedBox(height: 16),
          LabeledField(
            label: 'İngilizce',
            controller: _en,
            autofocus: true,
            autocorrect: false,
            onChanged: _suggest,
          ),
          const SizedBox(height: 12),
          LabeledField(label: 'Türkçe anlamı', controller: _tr),
          const SizedBox(height: 12),
          LabeledField(
            label: 'Örnek cümle (isteğe bağlı)',
            controller: _example,
            action: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.wrong,
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('Kaydet')),
        ],
      ),
    ),
  );
}
