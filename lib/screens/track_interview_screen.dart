import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/app_state.dart';
import '../logic/interview.dart';
import '../models/content.dart';
import '../services/speech.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/correction_box.dart';
import '../widgets/foil.dart';
import '../widgets/stage.dart';
import '../widgets/stella.dart';
import 'question_screen.dart';
import 'study_screen.dart';
import '../widgets/stickers.dart';

void openTrackInterview(BuildContext context, Track track, int stage) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => TrackInterviewScreen(track: track, stage: stage),
    ),
  );
}

/// Alana özel mülakat: giriş, ipucusuz sorular ve rapor.
/// [stage] 0-2 bir düzeyi, [AppState.fullInterview] bütün alanı kapsar.
class TrackInterviewScreen extends StatefulWidget {
  const TrackInterviewScreen({
    super.key,
    required this.track,
    required this.stage,
  });

  final Track track;
  final int stage;

  @override
  State<TrackInterviewScreen> createState() => _TrackInterviewScreenState();
}

class _TrackInterviewScreenState extends State<TrackInterviewScreen> {
  late List<InterviewQuestion> _questions = _pick();
  final List<String> _answers = [];
  final _input = TextEditingController();
  bool _started = false;

  Track get _track => widget.track;
  bool get _isFull => widget.stage == AppState.fullInterview;
  bool get _done => _started && _answers.length == _questions.length;
  List<Color> get _colors => trackStyle(_track.id).colors;
  StudyLanguage get _language => context.appRead.interviewLanguage;

  String get _title => _isFull
      ? 'Tam ${_track.name} mülakatı'
      : '${_track.name}, ${TrackStage.names[widget.stage]}';

  List<InterviewQuestion> _pick() {
    final bank = context.appRead.content.interview;
    final opener = bank.first.questions.first;
    return _isFull
        ? trackInterview(_track, opener, bank[1].questions)
        : stageInterview(_track.stages[widget.stage], opener);
  }

  late Speech _speech;
  bool _listening = false;
  bool _moving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speech = context.speech;
  }

  @override
  void dispose() {
    _speech.stop().ignore();
    _input.dispose();
    super.dispose();
  }

  String _text(InterviewQuestion q) =>
      _language.isTurkish ? q.translation : q.text;

  void _ask() {
    if (!mounted || _done) return;
    final i = _answers.length;
    final question = _text(_questions[i]);
    final tr = _language.isTurkish;
    // Karşısında biri varmış gibi: selam, geçiş cümlesi, sonra soru.
    final lead = i == 0
        ? (tr ? 'Merhaba, hoş geldin.' : 'Hello, and welcome.')
        : _answers.last.isEmpty
        ? (tr ? 'Sorun değil, devam edelim.' : "No problem, let's move on.")
        : (tr
              ? const ['Teşekkürler.', 'Anladım.', 'Peki, sıradaki soru.']
              : const ['Thank you.', 'I see.', 'All right, next question.'])[i %
              3];
    context.speech.speak('$lead $question', language: _language.code);
  }

  void _start() {
    setState(() => _started = true);
    _ask();
  }

  Future<void> _next() async {
    if (_moving) return;
    if (_listening) {
      // Mikrofon açıkken basılırsa önce son kelimeler yazıya geçer.
      _moving = true;
      await context.hearing.stop();
      _moving = false;
      if (!mounted) return;
      _listening = false;
    }
    final app = context.appRead;
    final text = _input.text.trim();
    // Boş geçilen soru, daha önce yazılmış cevabı silmesin.
    if (text.isNotEmpty) {
      app.saveAnswer(_questions[_answers.length], text, _language);
    }
    setState(() => _answers.add(text));
    _input.clear();
    if (!_done) {
      _ask();
      return;
    }
    _speech.stop().ignore();
    final score = interviewScore(_checks());
    app
      ..saveInterviewScore(_track, widget.stage, score)
      ..addXp(5 * _answers.where((a) => a.isNotEmpty).length);
    if (score >= passScore) celebrate(context, big: true);
  }

  void _retry() => setState(() {
    _questions = _pick();
    _answers.clear();
    _started = false;
  });

  List<AnswerCheck> _checks() => [
    for (final (i, q) in _questions.indexed)
      AnswerCheck(q, _answers[i], language: _language),
  ];

  Future<void> _close() async {
    final busy =
        _started &&
        !_done &&
        (_answers.isNotEmpty || _input.text.trim().isNotEmpty);
    if (!busy) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mülakat bitirilsin mi?'),
        content: const Text(
          'Geçtiğin soruların cevapları saklanır, rapor çıkmaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Çık'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Devam et'),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_started || _done,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: !_started
        ? _intro(context)
        : _done
        ? _report(context)
        : _question(context),
  );

  // --- Giriş ---

  Widget _intro(BuildContext context) {
    final app = context.app;
    final missing = _isFull
        ? _track.topics.where((t) => !app.isStudied(t)).toList()
        : _track.stages[widget.stage].topics
              .where((t) => !app.isStudied(t))
              .toList();
    final c = context.colors;
    return StarScaffold(
      body: Column(
        children: [
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * 0.36).clamp(180, 340),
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
          Expanded(
            child: PageWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      children: [
                        Text(_title, style: context.text.headlineLarge),
                        const SizedBox(height: 6),
                        Text(
                          'Soruları Stella sorar, konuşarak ya da yazarak '
                          'cevaplarsın. ${_questions.length} soru var. Geçmek '
                          'için beklenen noktaların en az %$passScore kadarına '
                          'değin.',
                          style: context.text.bodyMedium?.copyWith(
                            color: c.muted,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text('Mülakat dili', style: context.text.titleMedium),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final l in StudyLanguage.values) ...[
                              if (l.index > 0) const SizedBox(width: 10),
                              Expanded(
                                child: _LanguageCard(
                                  language: l,
                                  selected: app.interviewLanguage == l,
                                  onTap: () => app.setInterviewLanguage(l),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (missing.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Text(
                            'Önce şunları çalışırsan daha rahat edersin',
                            style: context.text.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final t in missing.take(6))
                                PressScale(
                                  onTap: () => openStudy(context, t, _colors),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.card,
                                      border: Border.all(color: c.line),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      t.title,
                                      style: context.text.labelMedium,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Column(
                      children: [
                        if (missing.isNotEmpty) ...[
                          _inkButton(
                            'Önce çalış: ${missing.first.title}',
                            () => openStudy(context, missing.first, _colors),
                          ),
                          TextButton(
                            onPressed: _start,
                            child: const Text('Yine de mülakata gir'),
                          ),
                        ] else
                          _inkButton('Mülakatı başlat', _start),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inkButton(String label, VoidCallback onTap) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onTap,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );

  // --- Soru ---

  Widget _question(BuildContext context) {
    final q = _questions[_answers.length];
    final c = context.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return StarScaffold(
      body: Column(
        children: [
          Expanded(
            child: StellaStage(
              office: true,
              mood: _listening ? StellaMood.listening : StellaMood.idle,
              children: [
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 8,
                  left: 12,
                  right: 16,
                  child: Row(
                    children: [
                      StageButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Mülakatı kapat',
                        onTap: _close,
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: ink.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Soru ${_answers.length + 1} / ${_questions.length}',
                          style: context.text.labelMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            transform: Matrix4.translationValues(0, -22, 0),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            decoration: BoxDecoration(
              color: c.page,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
            child: PageWidth(
              shrink: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height * 0.34,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        key: ValueKey(_answers.length),
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    _text(q),
                                    style: context.text.headlineMedium,
                                  ),
                                ),
                                ListenButton(
                                  text: _text(q),
                                  language: _language.code,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SpeakField(
                              controller: _input,
                              language: _language,
                              hint: _language.isTurkish
                                  ? 'Konuş ya da Türkçe yaz'
                                  : 'Konuş ya da İngilizce yaz',
                              minLines: 3,
                              maxLines: keyboard ? 4 : 6,
                              maxLength: maxAnswerLength,
                              onListening: (on) =>
                                  setState(() => _listening = on),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      child: ListenableBuilder(
                        listenable: _input,
                        builder: (context, _) => SizedBox(
                          width: double.infinity,
                          child: _input.text.trim().isEmpty
                              ? OutlinedButton(
                                  onPressed: _next,
                                  child: const Text('Bu soruyu geç'),
                                )
                              : FilledButton(
                                  onPressed: _next,
                                  child: Text(
                                    _answers.length + 1 == _questions.length
                                        ? 'Raporu gör'
                                        : 'Sonraki soru',
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Rapor ---

  Widget _report(BuildContext context) {
    final checks = _checks();
    final score = interviewScore(checks);
    final passed = score >= passScore;
    final dark = context.text.bodyLarge?.copyWith(color: ink);
    return StarScaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(36),
              ),
              child: Foil(
                colors: _colors,
                child: Stack(
                  children: [
                    Positioned(
                      right: 4,
                      bottom: 0,
                      width: 174,
                      height: 229,
                      child: StellaView(
                        formal: true,
                        crop: StellaCrop.full,
                        mood: passed ? StellaMood.happy : StellaMood.idle,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomCenter,
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: PageWidth(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 32, 184, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_title, style: dark),
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: score.toDouble()),
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 900),
                                curve: Curves.easeOutCubic,
                                builder: (context, v, _) => Text(
                                  '%${v.round()}',
                                  style: context.text.displayLarge?.copyWith(
                                    color: ink,
                                    fontSize: 72,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                passed
                                    ? 'Bu mülakatı geçtin. Sıradaki aşamaya geçebilirsin.'
                                    : 'Geçmek için %$passScore gerekiyor. Eksik '
                                          'noktalara bakıp yeniden dene.',
                                style: dark,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Puan, beklenen noktaların geçip geçmediğine bakar. '
                      'Ayrıntılı değerlendirme için soruyu aç.',
                      style: context.text.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    for (final (i, q) in _questions.indexed) ...[
                      _ReportRow(
                        title: _text(q),
                        answered: _answers[i].isNotEmpty,
                        check: checks[i],
                        onTap: () => openQuestion(context, q),
                      ),
                      const Divider(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _retry,
                child: const Text('Yeniden dene'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Haritaya dön'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final StudyLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: selected ? sun : context.colors.card,
          border: Border.all(color: selected ? sun : context.colors.line),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                language.label,
                style: context.text.titleMedium?.copyWith(
                  color: selected ? ink : null,
                ),
              ),
            ),
            if (selected) const Icon(Icons.check_rounded, color: ink, size: 20),
          ],
        ),
      ),
    ),
  );
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.title,
    required this.answered,
    required this.check,
    required this.onTap,
  });

  final String title;
  final bool answered;
  final AnswerCheck check;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final missing = [
      for (final p in check.points)
        if (!p.found) p.label,
    ];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: context.text.titleMedium)),
                const SizedBox(width: 8),
                Text(
                  '${check.found} / ${check.points.length}',
                  style: context.text.labelMedium,
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              !answered
                  ? 'Bu soruyu geçtin.'
                  : [
                      missing.isEmpty
                          ? 'Bütün noktalara değindin.'
                          : 'Eksik: ${missing.join(', ')}.',
                      check.lengthNote,
                    ].join(' ').trim(),
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.muted,
              ),
            ),
            if (check.corrections.isNotEmpty) ...[
              const SizedBox(height: 8),
              CorrectionBox(corrections: check.corrections, showOriginal: true),
            ],
          ],
        ),
      ),
    );
  }
}
