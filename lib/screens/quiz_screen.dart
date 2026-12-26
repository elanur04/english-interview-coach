import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/quiz.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/answers.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/marker_paint.dart';
import '../widgets/stickers.dart';

void openQuiz(BuildContext context, {TechTopic? topic}) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => QuizScreen(topic: topic),
    ),
  );
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, this.topic});
  final TechTopic? topic;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final List<QuizQuestion> _questions = context.appRead.newQuiz(
    topic: widget.topic,
  );
  final Stopwatch _watch = Stopwatch()..start();
  final List<QuizQuestion> _wrong = [];
  int _index = 0;
  String? _choice;
  bool _revealed = false;

  bool get _done => _index >= _questions.length;
  QuizQuestion get _q => _questions[_index];

  void _check() {
    final correct = _choice == _q.answer;
    correct ? celebrate(context) : _wrong.add(_q);
    context.appRead.answerQuiz(
      _q.word,
      correct: correct,
      responseMs: _watch.elapsedMilliseconds,
    );
    setState(() => _revealed = true);
    context.speech.speak(
      _q.kind == QuizKind.gap ? _q.word.example : _q.word.en,
    );
  }

  void _next() {
    context.speech.stop().ignore(); // Önceki sorunun sesi taşmasın.
    setState(() {
      _index++;
      _choice = null;
      _revealed = false;
    });
    _watch.reset();
    if (_done) {
      context.appRead.addXp(5 + _questions.length - _wrong.length);
      celebrate(context, big: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = context.colors.primary;
    return StarScaffold(
      quiz: true,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Quizi kapat',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 20),
          child: MarkerProgress(
            value: _index / _questions.length,
            color: color,
          ),
        ),
      ),
      body: PageWidth(
        child: ListView(
          key: ValueKey(_index),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: _done ? _result(context) : _question(context),
        ),
      ),
      bottomNavigationBar: _bottom(context),
    );
  }

  List<Widget> _question(BuildContext context) => [
    Text(switch (_q.kind) {
      QuizKind.definition => 'Bu tanım hangi kelimenin?',
      QuizKind.meaning => 'Bu kelime ne demek?',
      QuizKind.gap => 'Boşluğa hangisi gelir?',
    }, style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
    const SizedBox(height: 10),
    Text(_q.prompt, style: context.text.headlineMedium),
    if (_q.hint.isNotEmpty) ...[
      const SizedBox(height: 6),
      Text(
        _q.hint,
        style: context.text.bodyLarge?.copyWith(color: context.colors.muted),
      ),
    ],
    const SizedBox(height: 24),
    for (final o in _q.options) ...[
      AnswerTile(
        label: o,
        selected: o == _choice,
        revealed: _revealed,
        isAnswer: o == _q.answer,
        onTap: () => setState(() => _choice = o),
      ),
      const SizedBox(height: 10),
    ],
  ];

  List<Widget> _result(BuildContext context) => [
    const SizedBox(height: 16),
    Text(
      '${_questions.length} soruda ${_questions.length - _wrong.length} doğru',
      style: context.text.headlineLarge,
    ),
    const SizedBox(height: 8),
    Text(
      _wrong.isEmpty
          ? 'Kelimeler tekrar takvimine eklendi.'
          : 'Yanlış yaptığın kelimeler yarın kart olarak gelecek.',
      style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
    ),
    const SizedBox(height: 20),
    for (final q in _wrong) ...[
      Text(q.word.en, style: context.text.titleMedium),
      Text(q.word.tr, style: context.text.bodyMedium),
      if (q.word.example.isNotEmpty)
        Text(q.word.example, style: context.text.bodySmall),
      const SizedBox(height: 14),
    ],
  ];

  Widget _bottom(BuildContext context) {
    if (_done) {
      return BottomBar(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) => QuizScreen(topic: widget.topic),
                  ),
                ),
                child: const Text('Yeni quiz'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Bitir'),
              ),
            ),
          ],
        ),
      );
    }
    if (!_revealed) {
      return BottomBar(
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _choice == null ? null : _check,
            child: const Text('Kontrol et'),
          ),
        ),
      );
    }
    return VerdictBar(
      correct: _choice == _q.answer,
      explanation: _q.explanation,
      onNext: _next,
    );
  }
}
