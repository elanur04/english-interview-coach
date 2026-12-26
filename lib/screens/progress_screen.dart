import 'dart:math';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/marker_paint.dart';
import '../widgets/word_sheet.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  Future<void> _copyCsv(BuildContext context) async {
    final app = context.appRead;
    final messenger = ScaffoldMessenger.of(context);
    var message = '${app.logs.length} cevap CSV olarak panoya kopyalandı';
    try {
      await Clipboard.setData(ClipboardData(text: app.exportCsv()));
    } catch (_) {
      message = 'Panoya kopyalanamadı';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final color = Marker.of(app.levelId);
    final accuracy = app.topicAccuracy;
    final hardest = app.hardestWords();
    final learned = app.words.where((w) => w.isLearned).length;
    final muted = context.text.bodyMedium?.copyWith(
      color: context.colors.muted,
    );
    return SafeArea(
      bottom: false,
      child: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Stat(value: '${app.streak}', label: 'günlük seri'),
                _Stat(value: '${app.words.length}', label: 'çalışılan kelime'),
                _Stat(value: '$learned', label: 'öğrenilen kelime'),
                _Stat(
                  value: '${app.readyQuestions.length}',
                  label: 'hazır soru',
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text('Son 30 gün', style: context.text.titleLarge),
            const SizedBox(height: 12),
            _MonthChart(
              days: app.lastThirtyDays,
              goal: app.dailyGoal,
              color: color,
            ),
            const SizedBox(height: 30),
            Text('Düzey düzey gelişimin', style: context.text.titleLarge),
            const SizedBox(height: 12),
            if (app.track case final track?) ...[
              for (final s in track.stages)
                _LevelRow(
                  label: '${track.name}, ${s.name}',
                  value: app.studiedIn(s) / s.topics.length,
                  detail: switch (app.interviewScoreOf(track, s.index)) {
                    final score? => 'mülakat %$score',
                    null => '${app.studiedIn(s)} / ${s.topics.length} konu',
                  },
                  colors: trackStyle(track.id).colors,
                ),
              const SizedBox(height: 8),
            ],
            for (final l in app.content.levels)
              _LevelRow(
                label: 'İngilizce ${l.id}, ${l.name}',
                value: app.levelProgress(l),
                detail: switch (app.examScores[l.id]) {
                  final s? => 'sınav %$s',
                  null => '%${(app.levelProgress(l) * 100).round()}',
                },
                colors: Marker.foilOf(l.id),
              ),
            const SizedBox(height: 24),
            Text('Konulara göre başarı', style: context.text.titleLarge),
            const SizedBox(height: 10),
            if (accuracy.isEmpty)
              Text(
                'Kelime kartı ya da quiz çözünce burada görünür.',
                style: muted,
              ),
            for (final a in accuracy) ...[
              Row(
                children: [
                  Expanded(child: Text(a.name, style: context.text.titleSmall)),
                  Text(
                    '%${(100 * a.correct / a.total).round()}  '
                    '(${a.total} cevap)',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              MarkerProgress(value: a.correct / a.total, color: color),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 16),
            Text('En çok zorlandıkların', style: context.text.titleLarge),
            const SizedBox(height: 4),
            if (hardest.isEmpty)
              Text('Henüz yanlış yaptığın kelime yok.', style: muted),
            for (final h in hardest)
              InkWell(
                onTap: () => showWordSheet(context, h.word, technical: true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: h.word,
                                style: context.text.titleMedium,
                              ),
                              TextSpan(text: '  ${h.meaning}', style: muted),
                            ],
                          ),
                        ),
                      ),
                      Text(
                        '${h.total} denemede ${h.wrong} yanlış',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            if (app.logs.isNotEmpty) ...[
              const SizedBox(height: 26),
              OutlinedButton.icon(
                onPressed: () => _copyCsv(context),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Cevaplarımı CSV olarak kopyala'),
              ),
              const SizedBox(height: 6),
              Text(
                'Excel, Power BI ya da Python ile kendi verini inceleyebilirsin.',
                style: context.text.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: context.text.headlineMedium),
        Text(label, style: context.text.bodySmall),
      ],
    ),
  );
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.label,
    required this.value,
    required this.detail,
    required this.colors,
  });

  final String label;
  final double value;
  final String detail;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: context.text.titleSmall)),
            Text(detail, style: context.text.bodySmall),
          ],
        ),
        const SizedBox(height: 5),
        MarkerProgress(value: value, color: colors.first, colors: colors),
      ],
    ),
  );
}

class _MonthChart extends StatelessWidget {
  const _MonthChart({
    required this.days,
    required this.goal,
    required this.color,
  });

  final List<({DateTime day, int xp})> days;
  final int goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final top = max(goal, days.map((d) => d.xp).reduce(max));
    final active = days.where((d) => d.xp > 0).length;
    final first = days.first.day;
    final label = context.text.labelSmall?.copyWith(
      color: context.colors.muted,
    );
    return Semantics(
      label: 'Son 30 günün $active gününde çalıştın',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final d in days)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        color: context.colors.panel,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: FractionallySizedBox(
                        heightFactor: d.xp / top,
                        widthFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: Marker.foilOf(context.app.levelId),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${first.day}.${first.month.toString().padLeft(2, '0')}',
                style: label,
              ),
              Text('$active gün çalıştın', style: label),
              Text('Bugün', style: label),
            ],
          ),
        ],
      ),
    );
  }
}
