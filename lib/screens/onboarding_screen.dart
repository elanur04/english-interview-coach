import 'dart:math';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/placement.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/marker_paint.dart';
import '../widgets/stage.dart';
import '../widgets/stella.dart';
import 'track_picker_screen.dart';
import '../widgets/stickers.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  int _step = 0;
  String _track = '';
  String _level = 'A1';
  bool _fromTest = false;
  int _goal = 30;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _takeTest() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PlacementTestScreen()),
    );
    if (result == null || !mounted) return;
    setState(() {
      _level = result;
      _fromTest = true;
    });
  }

  void _finish() => context.appRead.completeOnboarding(
    name: _name.text,
    levelId: _level,
    dailyGoal: _goal,
    trackId: _track,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _step--);
    },
    child: switch (_step) {
      0 => _welcome(context),
      1 => _trackStep(context),
      2 => _levelStep(context),
      _ => _goalStep(context),
    },
  );

  Widget _welcome(BuildContext context) => StarScaffold(
    body: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: StellaStage(
        mood: StellaMood.happy,
        maxDrop: 0.05,
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x002A1850), Color(0xF52A1850)],
                    stops: [0.38, 0.72],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              child: PageWidth(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Parla',
                          style: context.text.displayLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Stella ile konuş, seviyeni yükselt, kendi alanının '
                          'mülakatına hazırlan.',
                          style: context.text.titleMedium?.copyWith(
                            color: const Color(0xFFEFE6FF),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 22),
                        TextField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          style: context.text.bodyLarge?.copyWith(color: ink),
                          cursorColor: ink,
                          decoration: InputDecoration(
                            hintText: 'Sana nasıl seslenelim?',
                            fillColor: Colors.white,
                            hintStyle: context.text.bodyLarge?.copyWith(
                              color: const Color(0xFF65518F),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ShineButton(
                          label: 'Başla',
                          onTap: () => setState(() => _step = 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _trackStep(BuildContext context) => _StepScaffold(
    title: 'Hangi alanda parlayacaksın?',
    subtitle: 'Yol haritan ve mülakatların bu alana göre hazırlanır.',
    onBack: () => setState(() => _step = 0),
    onNext: _track.isEmpty ? null : () => setState(() => _step = 2),
    children: [
      TrackGrid(selected: _track, onPick: (t) => setState(() => _track = t.id)),
    ],
  );

  Widget _levelStep(BuildContext context) {
    final levels = context.app.content.levels;
    return _StepScaffold(
      title: 'İngilizcen hangi düzeyde?',
      subtitle: _fromTest
          ? 'Test sonucuna göre $_level öneriyoruz. İstersen değiştirebilirsin.'
          : 'Emin değilsen 10 soruluk kısa test sana uygun seviyeyi bulur.',
      onBack: () => setState(() => _step = 1),
      onNext: () => setState(() => _step = 3),
      children: [
        for (final l in levels) ...[
          ChoiceTile(
            label: l.name,
            subtitle: l.goal,
            selected: _level == l.id,
            onTap: () => setState(() => _level = l.id),
            leading: SizedBox(
              width: 46,
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: MarkerHighlight(
                  color: Marker.of(l.id),
                  child: Text(
                    l.id,
                    style: context.text.titleLarge?.copyWith(color: ink),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        OutlinedButton(
          onPressed: _takeTest,
          child: Text(_fromTest ? 'Testi yeniden çöz' : 'Seviye testini çöz'),
        ),
      ],
    );
  }

  Widget _goalStep(BuildContext context) => _StepScaffold(
    title: 'Günde ne kadar çalışalım?',
    subtitle:
        'Bir ders yaklaşık 20 puan kazandırır. Bunu sonra değiştirebilirsin.',
    onBack: () => setState(() => _step = 2),
    onNext: _finish,
    nextLabel: 'Öğrenmeye başla',
    children: [
      for (final (xp, label, detail) in dailyGoals) ...[
        ChoiceTile(
          label: label,
          subtitle: detail,
          selected: _goal == xp,
          onTap: () => setState(() => _goal = xp),
          trailing: Text('$xp puan', style: context.text.labelMedium),
        ),
        const SizedBox(height: 10),
      ],
    ],
  );
}

const dailyGoals = [
  (15, 'Rahat', 'Günde bir ders'),
  (30, 'Düzenli', 'Bir ders ve kelime tekrarı'),
  (60, 'Yoğun', 'Günde üç ders'),
];

class _StepScaffold extends StatelessWidget {
  const _StepScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
    required this.onBack,
    required this.onNext,
    this.nextLabel = 'Devam et',
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final VoidCallback onBack;
  final VoidCallback? onNext;
  final String nextLabel;

  @override
  Widget build(BuildContext context) => StarScaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Geri',
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
    ),
    body: PageWidth(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(title, style: context.text.headlineLarge),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.muted,
            ),
          ),
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    ),
    bottomNavigationBar: BottomBar(
      child: FilledButton(onPressed: onNext, child: Text(nextLabel)),
    ),
  );
}

/// 10 soruluk yerleştirme testi. Önerilen seviyeyi döndürür.
class PlacementTestScreen extends StatefulWidget {
  const PlacementTestScreen({super.key});

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  final List<bool> _results = [];
  final _random = Random();
  List<String>? _options;

  void _answer(String? option) {
    final questions = context.appRead.content.placement;
    _results.add(option == questions[_results.length].answer);
    if (_results.length == questions.length) {
      Navigator.of(context).pop(placeUser(questions, _results));
      return;
    }
    setState(() => _options = null);
  }

  @override
  Widget build(BuildContext context) {
    final questions = context.app.content.placement;
    final index = min(_results.length, questions.length - 1);
    final q = questions[index];
    final options = _options ??= [q.answer, ...q.options]..shuffle(_random);
    return StarScaffold(
      quiz: true,
      appBar: AppBar(title: Text('Soru ${index + 1} / ${questions.length}')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            MarkerProgress(
              value: index / questions.length,
              color: context.colors.primary,
            ),
            const SizedBox(height: 32),
            Text('Boşluğa hangisi gelir?', style: context.text.bodySmall),
            const SizedBox(height: 6),
            Text(q.text, style: context.text.headlineMedium),
            const SizedBox(height: 26),
            for (final o in options) ...[
              ChoiceTile(label: o, onTap: () => _answer(o)),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(
        child: TextButton(
          onPressed: () => _answer(null),
          child: const Text('Bilmiyorum'),
        ),
      ),
    );
  }
}
