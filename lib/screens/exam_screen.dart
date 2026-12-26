import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/exam.dart';
import '../logic/exercises.dart';
import '../models/content.dart';
import '../services/speech.dart';
import '../theme.dart';
import '../widgets/answers.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/marker_paint.dart';
import '../widgets/stage.dart';
import '../widgets/stella.dart';
import '../widgets/stickers.dart';

void openExam(BuildContext context, Level level) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ExamScreen(level: level),
    ),
  );
}

/// Seviye sonu sınavı: kelime, dil bilgisi, okuma ve dinleme.
/// Sınav sırasında doğru cevap gösterilmez, kayıtlar en çok iki kez çalar.
class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, required this.level});
  final Level level;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  static const _maxPlays = 2;

  List<ExamItem> _items = const [];
  final Map<int, String> _answers = {};
  final Map<Passage, int> _plays = {};
  int _index = 0;
  int _left = 0;
  Timer? _clock;
  ExamResult? _result;

  /// Cihazda ses yoksa dinleme bölümü okunarak cevaplanır.
  bool _mute = false;
  late Speech _speech;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speech = context.speech;
  }

  ExamContent get _content => context.appRead.content.exam(widget.level.id)!;

  void _start() {
    setState(() {
      _items = buildExam(widget.level, _content);
      _answers.clear();
      _plays.clear();
      _index = 0;
      _result = null;
      _left = _content.minutes * 60;
    });
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _finish();
    });
  }

  void _finish() {
    if (_result != null) return;
    _clock?.cancel();
    context.speech.stop().ignore();
    final result = ExamResult(_items, Map.of(_answers));
    context.appRead.completeExam(widget.level.id, result.score);
    setState(() => _result = result);
    if (result.passed) celebrate(context, big: true);
  }

  Future<void> _play(Passage passage) async {
    setState(() => _plays[passage] = (_plays[passage] ?? 0) + 1);
    final ok = await _speech.speak(passage.text);
    if (!mounted) return;
    if (!ok) {
      setState(() => _mute = true);
      return;
    }
    // Hiç ses çıkmadan kesilen okuma dinleme hakkından düşmez.
    final reading = _speech.speaking.value;
    void watch() {
      if (_speech.speaking.value == reading) return;
      _speech.speaking.removeListener(watch);
      if (mounted && reading != null && reading.started == null) {
        setState(() => _plays[passage] = max(0, (_plays[passage] ?? 1) - 1));
      }
    }

    _speech.speaking.addListener(watch);
  }

  void _go(int index) {
    if (_items[index].passage != _items[_index].passage) {
      context.speech.stop().ignore();
    }
    setState(() => _index = index);
  }

  Future<void> _next() async {
    if (_index + 1 < _items.length) {
      _go(_index + 1);
      return;
    }
    final empty = _items.length - _answers.length;
    if (empty > 0) {
      final done = await _confirm(
        'Sınav bitirilsin mi?',
        '$empty soruyu boş bıraktın. Geri dönüp cevaplayabilirsin.',
        'Bitir',
        'Sorulara dön',
      );
      if (!done || !mounted) return;
    }
    _finish();
  }

  Future<bool> _confirm(
    String title,
    String body,
    String yes,
    String no,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(yes),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(no),
            ),
          ],
        ),
      ) ??
      false;

  bool get _running => _items.isNotEmpty && _result == null;

  Future<void> _close() async {
    if (_running) {
      final leave = await _confirm(
        'Sınavdan çıkılsın mı?',
        'Cevapların silinir ve sonuç kaydedilmez.',
        'Çık',
        'Sınava devam et',
      );
      if (!leave || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _speech.stop().ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_running,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: _result != null
        ? _ResultView(level: widget.level, result: _result!, onRetry: _start)
        : _items.isEmpty
        ? _intro(context)
        : _questionView(context),
  );

  Widget _intro(BuildContext context) {
    final c = context.colors;
    final best = context.app.examScores[widget.level.id];
    return StarScaffold(
      body: Column(
        children: [
          Expanded(
            child: StellaStage(
              office: true,
              crop: StellaCrop.bust,
              children: [
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 8,
                  left: 12,
                  child: StageButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Kapat',
                    onTap: _close,
                  ),
                ),
              ],
            ),
          ),
          Container(
            transform: Matrix4.translationValues(0, -22, 0),
            decoration: BoxDecoration(
              color: c.page,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
            child: PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.level.id} sınavı',
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_content.minutes} dakika, 30 soru. Geçmek için '
                      '%$examPassScore gerekiyor. Dinleme kayıtlarını en çok '
                      'iki kez çalabilirsin.',
                      style: context.text.bodyMedium?.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 16),
                    for (final s in ExamSection.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Icon(_sectionIcon(s), size: 20, color: c.muted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                s.title,
                                style: context.text.titleMedium,
                              ),
                            ),
                            Text(
                              '${s.count} soru',
                              style: context.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    if (best != null)
                      Text(
                        'En iyi sonucun: %$best',
                        style: context.text.labelMedium,
                      ),
                    const SizedBox(height: 14),
                    ShineButton(label: 'Sınava başla', onTap: _start),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _questionView(BuildContext context) {
    final c = context.colors;
    final item = _items[_index];
    final q = item.question;
    final passage = item.passage;
    final time =
        '${_left ~/ 60}:${(max(0, _left) % 60).toString().padLeft(2, '0')}';
    return StarScaffold(
      quiz: true,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Sınavdan çık',
          onPressed: _close,
          icon: const Icon(Icons.close_rounded),
        ),
        titleSpacing: 0,
        title: MarkerProgress(
          value: (_index + 1) / _items.length,
          color: c.primary,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Center(
              child: Text(
                time,
                style: context.text.titleMedium?.copyWith(
                  color: _left < 60 ? c.wrong : c.text,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
      body: PageWidth(
        child: SingleChildScrollView(
          key: ValueKey(_index),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.section.title}, soru ${_index + 1} / ${_items.length}',
                style: context.text.bodyMedium?.copyWith(color: c.muted),
              ),
              const SizedBox(height: 12),
              if (_instruction(item.question.kind) case final text?) ...[
                Text(text, style: context.text.titleMedium),
                const SizedBox(height: 10),
              ],
              if (passage != null && item.section == ExamSection.reading) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(passage.title, style: context.text.titleLarge),
                      const SizedBox(height: 8),
                      Text(passage.text, style: context.text.bodyLarge),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              if (passage != null && item.section == ExamSection.listening) ...[
                if (_mute)
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bu cihazda ses yok, metni okuyarak cevapla.',
                          style: context.text.bodyMedium?.copyWith(
                            color: c.muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(passage.text, style: context.text.bodyLarge),
                      ],
                    ),
                  )
                else
                  _Player(
                    text: passage.text,
                    plays: _plays[passage] ?? 0,
                    max: _maxPlays,
                    onPlay: () => _play(passage),
                  ),
                const SizedBox(height: 20),
              ],
              Text(q.prompt, style: context.text.headlineMedium),
              if (q.hint.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  q.hint,
                  style: context.text.bodyMedium?.copyWith(color: c.muted),
                ),
              ],
              const SizedBox(height: 18),
              for (final o in q.options) ...[
                AnswerTile(
                  label: o,
                  selected: _answers[_index] == o,
                  revealed: false,
                  isAnswer: false,
                  onTap: () => setState(() => _answers[_index] = o),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomBar(
        child: Row(
          children: [
            IconButton.outlined(
              tooltip: 'Önceki soru',
              style: IconButton.styleFrom(
                minimumSize: const Size(52, 52),
                side: BorderSide(color: c.edge, width: 2),
              ),
              onPressed: _index == 0 ? null : () => _go(_index - 1),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _next,
                child: Text(
                  _index + 1 == _items.length
                      ? 'Sınavı bitir'
                      : _answers.containsKey(_index)
                      ? 'Sonraki soru'
                      : 'Boş geç',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _sectionIcon(ExamSection s) => switch (s) {
  ExamSection.vocabulary => Icons.style_outlined,
  ExamSection.grammar => Icons.rule_rounded,
  ExamSection.reading => Icons.article_outlined,
  ExamSection.listening => Icons.headphones_rounded,
};

String? _instruction(ChoiceKind kind) => switch (kind) {
  ChoiceKind.trToEn => 'İngilizcesi hangisi?',
  ChoiceKind.enToTr => 'Türkçesi hangisi?',
  ChoiceKind.gap => 'Boşluğa hangisi gelir?',
  _ => null,
};

class _Player extends StatelessWidget {
  const _Player({
    required this.text,
    required this.plays,
    required this.max,
    required this.onPlay,
  });

  final String text;
  final int plays;
  final int max;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) =>
      WhileSpeaking(text: text, builder: _panel);

  Widget _panel(BuildContext context, bool playing) {
    final left = max - plays;
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipOval(
            child: Container(
              width: 62,
              height: 62,
              color: const Color(0xFF7656D0),
              child: const StellaView(
                crop: StellaCrop.face,
                formal: true,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Stella okuyor', style: context.text.titleMedium),
                Text(
                  playing
                      ? 'Dikkatle dinle'
                      : left == 0
                      ? 'Dinleme hakkın bitti'
                      : '$left dinleme hakkın var',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          IconButton.filled(
            tooltip: playing ? 'Kaydı durdur' : 'Kaydı çal',
            style: IconButton.styleFrom(
              backgroundColor: sun,
              foregroundColor: ink,
              minimumSize: const Size(50, 50),
            ),
            onPressed: playing
                ? () => context.speech.stop()
                : left == 0
                ? null
                : onPlay,
            icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
          ),
        ],
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.level,
    required this.result,
    required this.onRetry,
  });

  final Level level;
  final ExamResult result;
  final VoidCallback onRetry;

  static const _advice = {
    ExamSection.vocabulary: 'Ünitelerin kelime derslerini tekrar et.',
    ExamSection.grammar: 'Dil bilgisi derslerinin notlarına geri dön.',
    ExamSection.reading: 'Metni önce soruları okuyarak tara.',
    ExamSection.listening: 'Her gün bir dinleme dersi yap, metnini aç.',
  };

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.colors;
    final levels = app.content.levels;
    final i = levels.indexOf(level);
    final next = i + 1 < levels.length ? levels[i + 1] : null;
    final wrong = [
      for (var k = 0; k < result.items.length; k++)
        if (!result.isCorrect(k)) k,
    ];
    final weak = result.of(result.weakest);
    return StarScaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 300,
            child: StellaStage(
              office: true,
              crop: StellaCrop.bust,
              mood: result.passed ? StellaMood.happy : StellaMood.idle,
            ),
          ),
          PageWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('%${result.score}', style: context.text.displayLarge),
                  const SizedBox(height: 4),
                  Text(
                    result.passed
                        ? '${level.id} sınavını geçtin.'
                        : '${level.id} için %$examPassScore gerekiyor. '
                              'Tekrar girdiğinde sorular değişir.',
                    style: context.text.titleMedium,
                  ),
                  const SizedBox(height: 20),
                  for (final s in ExamSection.values) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(s.title, style: context.text.titleSmall),
                        ),
                        Text(
                          '${result.of(s).correct} / ${result.of(s).total}',
                          style: context.text.labelMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    MarkerProgress(
                      value: result.of(s).correct / max(1, result.of(s).total),
                      color: Marker.of(level.id),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (weak.correct < weak.total)
                    Text(
                      '${result.weakest.title} bölümü en zayıf yanın. '
                      '${_advice[result.weakest]}',
                      style: context.text.bodyMedium?.copyWith(color: c.muted),
                    ),
                  if (wrong.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    Text('Yanlışların', style: context.text.titleLarge),
                    const SizedBox(height: 8),
                    for (final k in wrong) ...[
                      _WrongRow(
                        item: result.items[k],
                        given: result.answers[k],
                      ),
                      const Divider(),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: result.passed && next != null
            ? ShineButton(
                label: '${next.id} seviyesine geç',
                onTap: () {
                  app.updateSettings(levelId: next.id);
                  Navigator.of(context).pop();
                },
              )
            : Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onRetry,
                      child: const Text('Yeniden gir'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Derslere dön'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _WrongRow extends StatelessWidget {
  const _WrongRow({required this.item, required this.given});
  final ExamItem item;
  final String? given;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = item.question;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(q.prompt, style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Doğrusu: ${q.answer}',
            style: context.text.bodyMedium?.copyWith(color: c.correct),
          ),
          Text(
            given == null ? 'Boş bıraktın' : 'Senin cevabın: $given',
            style: context.text.bodyMedium?.copyWith(color: c.muted),
          ),
          if (q.kind == ChoiceKind.gap)
            Text(q.explanation, style: context.text.bodySmall),
        ],
      ),
    );
  }
}
