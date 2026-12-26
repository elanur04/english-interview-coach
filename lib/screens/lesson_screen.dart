import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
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
import '../widgets/tappable_text.dart';
import '../widgets/stickers.dart';

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.unit, required this.kind});

  final Unit unit;
  final LessonKind kind;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

enum _Verdict { correct, wrong }

class _LessonScreenState extends State<LessonScreen> {
  late final List<Exercise> _queue = LessonBuilder(
    widget.unit,
    stickers: context.appRead.content.stickers,
  ).build(widget.kind);
  late final int _graded = _queue.where((e) => e.isGraded).length;

  /// İlk denemede yanlış yapılan alıştırmalar.
  final Set<Exercise> _missed = {};
  int _index = 0;
  double _progress = 0;
  _Verdict? _verdict;
  ({int xp, int accuracy})? _result;

  // Alıştırmaya özel seçimler; her adımda sıfırlanır.
  String? _choice;
  final List<int> _built = [];
  final _typed = TextEditingController();

  Exercise get _exercise => _queue[_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoPlay());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speech = context.speech;
  }

  late Speech _speech;

  @override
  void dispose() {
    _speech.stop().ignore();
    _typed.dispose();
    super.dispose();
  }

  /// Önceki sorunun sesi susar, sonra yeni sorununki başlar. Yoksa eski cümle
  /// yeni sorunun üstünde duyulmaya devam ederdi.
  Future<void> _autoPlay() async {
    final index = _index;
    await _speech.stop();
    if (!mounted || index != _index || _result != null) return;
    final e = _exercise;
    if (e is ChoiceExercise &&
        (e.kind == ChoiceKind.listen || e.kind == ChoiceKind.picture)) {
      await _speech.speak(e.spoken);
    } else if (e is WordCardExercise) {
      await _speech.speak(e.word.en);
    }
  }

  void _grade(bool correct, {String spoken = ''}) {
    setState(() => _verdict = correct ? _Verdict.correct : _Verdict.wrong);
    if (correct) celebrate(context);
    if (!correct) {
      _missed.add(_exercise);
      _queue.add(
        _exercise,
      ); // Doğru yapılana kadar dersin sonunda yeniden gelir.
    }
    if (spoken.isNotEmpty) context.speech.speak(spoken);
  }

  void _check() {
    switch (_exercise) {
      case final ChoiceExercise e:
        _grade(
          _choice == e.answer,
          spoken: e.kind == ChoiceKind.enToTr ? '' : e.spoken,
        );
      case final BuildSentenceExercise e:
        _grade(
          e.check([for (final i in _built) e.tiles[i]]),
          spoken: e.sentence.en,
        );
      case final TypeWordExercise e:
        FocusScope.of(context).unfocus();
        _grade(e.check(_typed.text), spoken: e.word.en);
      case MatchExercise() ||
          WordCardExercise() ||
          GrammarNoteExercise() ||
          ListeningExercise():
        _advance();
    }
  }

  bool get _canCheck => switch (_exercise) {
    ChoiceExercise() => _choice != null,
    BuildSentenceExercise() => _built.isNotEmpty,
    TypeWordExercise() => _typed.text.trim().isNotEmpty,
    MatchExercise() => false,
    WordCardExercise() || GrammarNoteExercise() || ListeningExercise() => true,
  };

  void _advance() {
    if (_index + 1 >= _queue.length) {
      _speech.stop().ignore();
      final accuracy = _graded == 0
          ? 100
          : (100 * (_graded - _missed.length) / _graded).round();
      final xp = context.appRead.completeLesson(
        widget.unit,
        widget.kind,
        accuracy,
      );
      setState(() => _result = (xp: xp, accuracy: accuracy));
      celebrate(context, big: true);
      return;
    }
    setState(() {
      _index++;
      // Yanlışlar kuyruğu uzatsa da çubuk geriye gitmez.
      _progress = max(_progress, _index / _queue.length);
      _verdict = null;
      _choice = null;
      _built.clear();
      _typed.clear();
    });
    _autoPlay();
  }

  Future<void> _close() async {
    if (_index == 0 || _result != null) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dersten çıkılsın mı?'),
        content: const Text('Bu dersteki ilerlemen kaydedilmez.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Çık'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Derse devam et'),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_result case final result?) {
      return _LessonResult(
        unit: widget.unit,
        kind: widget.kind,
        xp: result.xp,
        accuracy: result.accuracy,
      );
    }
    final color = context.colors.primary;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: StarScaffold(
        quiz: true,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Dersi kapat',
            onPressed: _close,
            icon: const Icon(Icons.close_rounded),
          ),
          titleSpacing: 0,
          title: Padding(
            padding: const EdgeInsets.only(right: 20),
            child: MarkerProgress(value: _progress, color: color),
          ),
        ),
        body: PageWidth(
          child: SingleChildScrollView(
            key: ValueKey(_index),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: _body(context),
          ),
        ),
        bottomNavigationBar: _bottom(context),
      ),
    );
  }

  Widget _body(BuildContext context) => switch (_exercise) {
    final WordCardExercise e => _WordCardView(word: e.word),
    final GrammarNoteExercise e => _GrammarView(exercise: e),
    final ListeningExercise e => _ListeningView(passage: e.passage),
    final ChoiceExercise e => _ChoiceView(
      exercise: e,
      selected: _choice,
      revealed: _verdict != null,
      onSelect: (o) => setState(() => _choice = o),
    ),
    final BuildSentenceExercise e => _BuildView(
      exercise: e,
      built: _built,
      locked: _verdict != null,
      onAdd: (i) => setState(() => _built.add(i)),
      onRemove: (i) => setState(() => _built.remove(i)),
    ),
    final TypeWordExercise e => _TypeView(
      exercise: e,
      controller: _typed,
      locked: _verdict != null,
      onChanged: () => setState(() {}),
      onSubmit: () {
        if (_verdict == null && _canCheck) _check();
      },
    ),
    final MatchExercise e => _MatchView(
      exercise: e,
      onDone: (mistakes) {
        if (mistakes > 1) _missed.add(e);
        setState(() => _verdict = _Verdict.correct);
      },
    ),
  };

  Widget _bottom(BuildContext context) {
    final verdict = _verdict;
    if (verdict == null) {
      final passive = !_exercise.isGraded;
      if (_exercise is MatchExercise) return const SizedBox.shrink();
      return BottomBar(
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _canCheck ? _check : null,
            child: Text(passive ? 'Devam et' : 'Kontrol et'),
          ),
        ),
      );
    }
    final ok = verdict == _Verdict.correct;
    final (answer, explanation) = switch (_exercise) {
      final ChoiceExercise e => (
        e.kind == ChoiceKind.gap ? e.spoken : e.answer,
        e.explanation,
      ),
      final BuildSentenceExercise e => (e.sentence.en, e.sentence.why),
      final TypeWordExercise e => (e.word.en, e.word.example),
      _ => ('', ''),
    };
    return VerdictBar(
      correct: ok,
      answer: answer,
      explanation: explanation,
      spoken: switch (_exercise) {
        final ChoiceExercise e => e.spoken,
        final BuildSentenceExercise e => e.sentence.en,
        final TypeWordExercise e => e.word.en,
        _ => '',
      },
      onNext: _advance,
    );
  }
}

class _Instruction extends StatelessWidget {
  const _Instruction(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      text,
      style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
    ),
  );
}

class _WordCardView extends StatelessWidget {
  const _WordCardView({required this.word});
  final Word word;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final saved = app.isSaved(word.en);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Instruction('Yeni kelime'),
        Foil(
          colors: Marker.cardOf(app.levelId),
          radius: 28,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 26, 12, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (app.content.stickers.word(word.en) case final s?) ...[
                  Sticker(s, size: 112, turn: -7),
                  const SizedBox(height: 10),
                ],
                BigWord(word.en),
                Phonetic(word.en, color: ink, size: 20),
                const SizedBox(height: 6),
                Text(
                  word.tr,
                  style: context.text.titleLarge?.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  word.pos,
                  style: context.text.bodyMedium?.copyWith(color: ink),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Transform.translate(
                      offset: const Offset(-12, 0),
                      child: ListenButton(text: word.en, color: ink, size: 28),
                    ),
                    Transform.translate(
                      offset: const Offset(-12, 0),
                      child: ListenButton(
                        text: word.en,
                        color: ink,
                        slow: true,
                        size: 28,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: ink),
                      onPressed: () => app.toggleWord(word),
                      icon: Icon(
                        saved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                      ),
                      label: Text(saved ? 'Defterde' : 'Kaydet'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        TappableText(word.example, style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text(
          word.exampleTr,
          style: context.text.bodyLarge?.copyWith(color: context.colors.muted),
        ),
      ],
    );
  }
}

/// Kayıt: önce dinlenir, metin ve çevirisi istenince açılır.
class _ListeningView extends StatefulWidget {
  const _ListeningView({required this.passage});
  final Passage passage;

  @override
  State<_ListeningView> createState() => _ListeningViewState();
}

class _ListeningViewState extends State<_ListeningView> {
  bool _text = false;
  bool _turkish = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.passage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: const SizedBox(
            height: 260,
            child: StellaStage(crop: StellaCrop.bust),
          ),
        ),
        const SizedBox(height: 18),
        Text(p.title, style: context.text.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Önce metne bakmadan dinle. Ardından üç soru gelecek.',
          style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: 16),
        _ListenPrompt(text: p.text),
        const SizedBox(height: 14),
        Row(
          children: [
            FilterChip(
              label: const Text('Metni göster'),
              selected: _text,
              onSelected: (v) => setState(() => _text = v),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('Türkçesi'),
              selected: _turkish,
              onSelected: (v) => setState(() => _turkish = v),
            ),
          ],
        ),
        if (_text) ...[
          const SizedBox(height: 14),
          TappableText(p.text, style: context.text.bodyLarge),
        ],
        if (_turkish) ...[
          const SizedBox(height: 14),
          Text(
            p.translation,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class _GrammarView extends StatelessWidget {
  const _GrammarView({required this.exercise});
  final GrammarNoteExercise exercise;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(exercise.note.title, style: context.text.headlineLarge),
      const SizedBox(height: 14),
      Text(exercise.note.body, style: context.text.bodyLarge),
      const SizedBox(height: 24),
      for (final s in exercise.examples)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TappableText(s.en, style: context.text.titleLarge),
                    Text(
                      s.tr,
                      style: context.text.bodyMedium?.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              ListenButton(text: s.en),
            ],
          ),
        ),
    ],
  );
}

class _ChoiceView extends StatelessWidget {
  const _ChoiceView({
    required this.exercise,
    required this.selected,
    required this.revealed,
    required this.onSelect,
  });

  final ChoiceExercise exercise;
  final String? selected;
  final bool revealed;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = exercise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Instruction(switch (e.kind) {
          ChoiceKind.enToTr => 'Bu kelime ne demek?',
          ChoiceKind.trToEn => 'İngilizcesi hangisi?',
          ChoiceKind.listen => 'Duyduğun kelimeyi seç',
          ChoiceKind.picture => 'Hangi resim bu kelimeyi anlatıyor?',
          ChoiceKind.gap => 'Boşluğa hangisi gelir?',
          ChoiceKind.question => 'Duyduğuna göre cevapla',
        }),
        if (e.kind == ChoiceKind.listen)
          _ListenPrompt(text: e.spoken)
        else
          Row(
            children: [
              Expanded(
                child: Text(e.prompt, style: context.text.headlineMedium),
              ),
              if (e.kind == ChoiceKind.enToTr || e.kind == ChoiceKind.picture)
                ListenButton(text: e.spoken),
            ],
          ),
        if (e.hint.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(e.hint, style: context.text.bodyLarge?.copyWith(color: c.muted)),
        ],
        const SizedBox(height: 24),
        if (e.kind == ChoiceKind.picture)
          _PictureGrid(
            exercise: e,
            selected: selected,
            revealed: revealed,
            onSelect: onSelect,
          )
        else
          for (final o in e.options) ...[
            AnswerTile(
              label: o,
              selected: o == selected,
              revealed: revealed,
              isAnswer: o == e.answer,
              onTap: () => onSelect(o),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _PictureGrid extends StatelessWidget {
  const _PictureGrid({
    required this.exercise,
    required this.selected,
    required this.revealed,
    required this.onSelect,
  });

  final ChoiceExercise exercise;
  final String? selected;
  final bool revealed;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final book = context.app.content.stickers;
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.06,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        for (final (i, o) in exercise.options.indexed)
          Semantics(
            button: true,
            selected: o == selected,
            label: revealed ? o : '${i + 1}. resim, ${_meaning(context, o)}',
            excludeSemantics: true,
            onTap: revealed ? null : () => onSelect(o),
            child: Builder(
              builder: (context) {
                final right = revealed && o == exercise.answer;
                final wrong = revealed && o == selected && !right;
                final tone = right
                    ? c.correct
                    : wrong
                    ? c.wrong
                    : o == selected
                    ? c.primary
                    : null;
                return Chunky(
                  color: right
                      ? c.correctPanel
                      : wrong
                      ? c.wrongPanel
                      : c.card,
                  edge: tone ?? c.edge,
                  border: tone,
                  child: InkWell(
                    onTap: revealed ? null : () => onSelect(o),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: FittedBox(
                            child: Sticker(
                              book.word(o)!,
                              size: 104,
                              turn: i.isEven ? -5 : 5,
                            ),
                          ),
                        ),
                        if (revealed)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                            child: Text(
                              o,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  /// Ekran okuyucu resmi göremeyen kullanıcıya Türkçesini söyler.
  String _meaning(BuildContext context, String en) =>
      context.app.content.lookup(en)?.tr ?? en;
}

class _ListenPrompt extends StatelessWidget {
  const _ListenPrompt({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: WhileSpeaking(
          text: text,
          slow: false,
          builder: (context, on) => FilledButton.icon(
            onPressed: () =>
                on ? context.speech.stop() : speakOrExplain(context, text),
            icon: Icon(on ? Icons.stop_rounded : Icons.volume_up_rounded),
            label: Text(on ? 'Durdur' : 'Dinle'),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: WhileSpeaking(
          text: text,
          slow: true,
          builder: (context, on) => OutlinedButton.icon(
            onPressed: () => on
                ? context.speech.stop()
                : speakOrExplain(context, text, slow: true),
            icon: Icon(
              on ? Icons.stop_rounded : Icons.slow_motion_video_rounded,
            ),
            label: Text(on ? 'Durdur' : 'Yavaş'),
          ),
        ),
      ),
    ],
  );
}

class _WordTile extends StatelessWidget {
  const _WordTile({
    required this.text,
    required this.onTap,
    this.ghost = false,
  });
  final String text;
  final VoidCallback? onTap;

  /// Cümleye taşınan kelimenin yerinde kalan boşluk.
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Chunky(
      color: ghost ? c.panel : c.card,
      edge: ghost ? c.panel : c.edge,
      radius: 14,
      depth: 4,
      child: InkWell(
        onTap: ghost ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Text(
            text,
            style: context.text.titleMedium?.copyWith(
              color: ghost ? Colors.transparent : c.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _BuildView extends StatelessWidget {
  const _BuildView({
    required this.exercise,
    required this.built,
    required this.locked,
    required this.onAdd,
    required this.onRemove,
  });

  final BuildSentenceExercise exercise;
  final List<int> built;
  final bool locked;
  final ValueChanged<int> onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Instruction('Cümleyi kur. Bütün kelimeler gerekmeyebilir.'),
      Text(exercise.sentence.tr, style: context.text.headlineMedium),
      const SizedBox(height: 20),
      Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 116),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.colors.card.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: context.colors.edge, width: 2),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in built)
              _WordTile(
                text: exercise.tiles[i],
                onTap: locked ? null : () => onRemove(i),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < exercise.tiles.length; i++)
            _WordTile(
              text: exercise.tiles[i],
              ghost: built.contains(i),
              onTap: locked ? null : () => onAdd(i),
            ),
        ],
      ),
    ],
  );
}

class _TypeView extends StatelessWidget {
  const _TypeView({
    required this.exercise,
    required this.controller,
    required this.locked,
    required this.onChanged,
    required this.onSubmit,
  });

  final TypeWordExercise exercise;
  final TextEditingController controller;
  final bool locked;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Instruction('İngilizcesini yaz'),
      Text(exercise.word.tr, style: context.text.headlineLarge),
      Text(
        '${exercise.word.pos}, ${exercise.word.en[0]} ile başlıyor',
        style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
      ),
      const SizedBox(height: 24),
      TextField(
        controller: controller,
        enabled: !locked,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        style: context.text.titleLarge,
        decoration: const InputDecoration(hintText: 'Kelimeyi yaz'),
        onChanged: (_) => onChanged(),
        onSubmitted: (_) => onSubmit(),
      ),
    ],
  );
}

class _MatchView extends StatefulWidget {
  const _MatchView({required this.exercise, required this.onDone});
  final MatchExercise exercise;
  final ValueChanged<int> onDone;

  @override
  State<_MatchView> createState() => _MatchViewState();
}

class _MatchViewState extends State<_MatchView> {
  final Set<int> _solved = {};
  int? _left;
  int? _right;
  ({int left, int right})? _wrong;
  int _mistakes = 0;

  void _pick({int? left, int? right}) {
    setState(() {
      _wrong = null;
      _left = left ?? _left;
      _right = right ?? _right;
    });
    final l = _left, r = _right;
    if (left != null) {
      context.speech.speak(widget.exercise.pairs[left].en);
    }
    if (l == null || r == null) return;
    setState(() {
      if (l == r) {
        _solved.add(l);
      } else {
        _mistakes++;
        _wrong = (left: l, right: r);
      }
      _left = null;
      _right = null;
    });
    if (_solved.length == widget.exercise.pairs.length) {
      widget.onDone(_mistakes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairs = widget.exercise.pairs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Instruction('Kelimeleri anlamlarıyla eşleştir'),
        for (var row = 0; row < pairs.length; row++) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _tile(
                    context,
                    pairs[row].en,
                    solved: _solved.contains(row),
                    selected: _left == row,
                    wrong: _wrong?.left == row,
                    onTap: () => _pick(left: row),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _rightTile(context, row)),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _rightTile(BuildContext context, int row) {
    final i = widget.exercise.rightOrder[row];
    return _tile(
      context,
      widget.exercise.pairs[i].tr,
      solved: _solved.contains(i),
      selected: _right == i,
      wrong: _wrong?.right == i,
      onTap: () => _pick(right: i),
    );
  }

  Widget _tile(
    BuildContext context,
    String label, {
    required bool solved,
    required bool selected,
    required bool wrong,
    required VoidCallback onTap,
  }) {
    final c = context.colors;
    return ChoiceTile(
      label: label,
      selected: selected,
      fill: solved
          ? c.correctPanel
          : wrong
          ? c.wrongPanel
          : selected
          ? c.primary
          : null,
      foreground: selected && !solved ? c.onPrimary : null,
      border: wrong ? c.wrong : null,
      onTap: solved ? null : onTap,
    );
  }
}

class _LessonResult extends StatelessWidget {
  const _LessonResult({
    required this.unit,
    required this.kind,
    required this.xp,
    required this.accuracy,
  });

  final Unit unit;
  final LessonKind kind;
  final int xp;
  final int accuracy;

  List<Word> get _lessonWords =>
      kind.teachesWords ? LessonBuilder.wordsOf(unit, kind) : unit.words;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final unsaved = [
      for (final w in _lessonWords)
        if (!app.isSaved(w.en)) w,
    ];
    return StarScaffold(
      quiz: true,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SafeArea(
              bottom: false,
              child: PageWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                  child: Column(
                    children: [
                      Text(
                        accuracy >= 90
                            ? 'Harika iş!'
                            : accuracy >= 60
                            ? 'Güzel gidiyorsun!'
                            : 'Bitirdin, tekrar pekiştirir',
                        textAlign: TextAlign.center,
                        style: context.text.headlineLarge,
                      ),
                      const SizedBox(height: 6),
                      ScoreStar(accuracy),
                      const SizedBox(height: 6),
                      Text(
                        '${unit.title}, ${kind.title}',
                        textAlign: TextAlign.center,
                        style: context.text.titleMedium,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: _Tally('$xp', 'puan kazandın')),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _Tally(
                              '${app.todayXp} / ${app.dailyGoal}',
                              'bugünkü hedef',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            kind.teachesWords
                                ? 'Bu dersin kelimeleri'
                                : 'Bu ünitenin kelimeleri',
                            style: context.text.titleLarge,
                          ),
                        ),
                        if (unsaved.isNotEmpty)
                          TextButton(
                            onPressed: () => unsaved.forEach(app.saveWord),
                            child: const Text('Hepsini kaydet'),
                          ),
                      ],
                    ),
                    for (final w in _lessonWords) SaveableWordRow(word: w),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Bitir'),
          ),
        ),
      ),
    );
  }
}

class _Tally extends StatelessWidget {
  const _Tally(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
    child: Column(
      children: [
        FittedBox(child: Text(value, style: context.text.headlineLarge)),
        Text(label, textAlign: TextAlign.center, style: context.text.bodySmall),
      ],
    ),
  );
}
