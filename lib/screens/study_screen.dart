import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../services/speech.dart';
import '../theme.dart';
import '../widgets/answers.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/tappable_text.dart';
import 'question_screen.dart';
import '../widgets/stickers.dart';

void openStudy(BuildContext context, StudyTopic topic, List<Color> colors) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => StudyScreen(topic: topic, colors: colors),
    ),
  );
}

enum _NoteView { both, turkish, english }

/// Mülakattan önceki çalışma: iki dilde not, terimler, kontrol sorusu.
class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key, required this.topic, required this.colors});

  final StudyTopic topic;
  final List<Color> colors;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  _NoteView _view = _NoteView.both;
  late final List<String> _options = [
    widget.topic.check.answer,
    ...widget.topic.check.wrong,
  ]..shuffle(Random());
  String? _choice;

  bool get _solved => _choice == widget.topic.check.answer;

  void _answer(String option) {
    setState(() => _choice = option);
    if (_solved) celebrate(context);
  }

  void _finish() {
    context.appRead.completeTopic(widget.topic);
    celebrate(context, big: true);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final t = widget.topic;
    final done = app.isStudied(t);
    return StarScaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header(context, t)),
          SliverToBoxAdapter(
            child: PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SegmentedPill<_NoteView>(
                      value: _view,
                      options: const {
                        _NoteView.both: 'İkisi',
                        _NoteView.turkish: 'Türkçe',
                        _NoteView.english: 'English',
                      },
                      onChanged: (v) => setState(() => _view = v),
                    ),
                    const SizedBox(height: 20),
                    if (_view != _NoteView.english)
                      Text(t.note, style: context.text.bodyLarge),
                    if (_view == _NoteView.both) const SizedBox(height: 18),
                    if (_view != _NoteView.turkish) _englishNote(context, t),
                    const SizedBox(height: 30),
                    Text(
                      'Bilmen gereken terimler',
                      style: context.text.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    for (final w in t.words) _TermRow(word: w),
                    const SizedBox(height: 30),
                    Text('Kendini dene', style: context.text.titleLarge),
                    const SizedBox(height: 8),
                    Text(t.check.text, style: context.text.titleMedium),
                    Text(t.check.translation, style: context.text.bodySmall),
                    const SizedBox(height: 14),
                    for (final o in _options) ...[
                      AnswerTile(
                        label: o,
                        selected: o == _choice,
                        // Yanlışta doğru gösterilmez; yeniden denenebilir.
                        revealed: _solved,
                        isAnswer: o == t.check.answer,
                        onTap: () => _answer(o),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_choice != null)
                      Text(
                        _solved
                            ? t.check.why
                            : 'Bu değil. Notu bir daha oku ve yeniden dene.',
                        style: context.text.bodyMedium?.copyWith(
                          color: _solved
                              ? context.colors.correct
                              : context.colors.wrong,
                        ),
                      ),
                    const SizedBox(height: 30),
                    Text('Mülakatta gelebilir', style: context.text.titleLarge),
                    for (final q in t.questions) QuestionRow(question: q),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: done
            ? OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Bu konuyu bitirdin, haritaya dön'),
              )
            : _solved
            ? ShineButton(
                label: 'Konuyu tamamla',
                icon: Icons.check_rounded,
                colors: widget.colors,
                onTap: _finish,
              )
            : const FilledButton(
                onPressed: null,
                child: Text('Bitirmek için soruyu çöz'),
              ),
      ),
    );
  }

  Widget _header(BuildContext context, StudyTopic t) => ClipRRect(
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
    child: Foil(
      colors: widget.colors,
      child: SafeArea(
        bottom: false,
        child: PageWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.translate(
                  offset: const Offset(-12, 0),
                  child: IconButton(
                    tooltip: 'Geri',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: ink),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  t.title,
                  style: context.text.headlineLarge?.copyWith(
                    color: ink,
                    fontSize: 36,
                  ),
                ),
                if (t.titleEn != t.title)
                  Text(
                    t.titleEn,
                    style: context.text.bodyLarge?.copyWith(color: ink),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _englishNote(BuildContext context, StudyTopic t) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 8, 8, 18),
    decoration: BoxDecoration(
      color: context.colors.panel,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('In English', style: context.text.titleSmall)),
            ListenButton(text: t.noteEn, slow: true),
            ListenButton(text: t.noteEn, language: Speech.american),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: TappableText(t.noteEn, technical: true),
        ),
      ],
    ),
  );
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.word});
  final Word word;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final saved = app.isSaved(word.en);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.colors.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(word.en, style: context.text.titleMedium),
                    Phonetic(word.en, size: 15),
                  ],
                ),
                Text(word.tr, style: context.text.bodyMedium),
                Text(word.definition, style: context.text.bodySmall),
              ],
            ),
          ),
          ListenButton(text: word.en),
          IconButton(
            tooltip: saved ? 'Defterden çıkar' : 'Deftere kaydet',
            onPressed: () => app.toggleWord(word),
            icon: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
        ],
      ),
    );
  }
}
