import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/marker_paint.dart';
import '../widgets/roadmap.dart';
import 'chat_list_screen.dart';
import 'question_screen.dart';
import 'quiz_screen.dart';
import 'study_screen.dart';
import 'topic_screen.dart';
import 'track_picker_screen.dart';
import '../widgets/stickers.dart';

/// Mülakat hazırlığının ana sayfası: önce alan, sonra o alanın yol haritası.
class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key});

  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  bool _practice = false;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final track = app.track;
    if (track == null) return const _ChooseTrack();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        AnnotatedRegion(
          value: SystemUiOverlayStyle.dark,
          child: _TrackHeader(track: track),
        ),
        PageWidth(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, tabInset(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedPill<bool>(
                  value: _practice,
                  options: const {
                    false: 'Yol haritası',
                    true: 'Soru ve kelimeler',
                  },
                  onChanged: (v) => setState(() => _practice = v),
                ),
                const SizedBox(height: 8),
                if (_practice)
                  _Practice(track: track)
                else
                  Roadmap(key: ValueKey(track.id), track: track),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChooseTrack extends StatelessWidget {
  const _ChooseTrack();

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: PageWidth(
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 24, 20, tabInset(context)),
        children: [
          Text(
            'Hangi alanda parlayacaksın?',
            style: context.text.headlineLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Alanını seç, yol haritan ve mülakatların ona göre hazırlansın.',
            style: context.text.bodyLarge?.copyWith(
              color: context.colors.muted,
            ),
          ),
          const SizedBox(height: 20),
          TrackGrid(onPick: context.appRead.chooseTrack),
        ],
      ),
    ),
  );
}

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final style = trackStyle(track.id);
    final next = app.nextTopic(track);
    final percent = (app.readiness(track) * 100).round();
    final dark = context.text.bodyLarge?.copyWith(color: ink);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Foil(
        colors: style.colors,
        child: SafeArea(
          bottom: false,
          child: PageWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Sticker(style.sticker, size: 72, turn: -8),
                      const Spacer(),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: ink),
                        onPressed: () =>
                            Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const TrackPickerScreen(),
                              ),
                            ),
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: const Text('Alan değiştir'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      track.name,
                      style: context.text.displayLarge?.copyWith(
                        color: ink,
                        fontSize: 54,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    percent == 0
                        ? 'Önce konuları çalış, sonra mülakata gir.'
                        : 'Mülakata %$percent hazırsın',
                    style: dark,
                  ),
                  const SizedBox(height: 14),
                  _ReadinessBar(value: percent / 100),
                  if (next != null) ...[
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ink,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => openStudy(context, next, style.colors),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text('Çalış: ${next.title}'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadinessBar extends StatelessWidget {
  const _ReadinessBar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: 14,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          widthFactor: value.clamp(0.02, 1),
          child: Container(
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Alandan bağımsız alıştırmalar: soru bankası, teknik kelimeler, sohbet.
class _Practice extends StatelessWidget {
  const _Practice({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final content = context.app.content;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text('Karşılıklı prova', style: context.text.titleLarge),
        ScenarioRow(scenario: track.liveInterview),
        for (final s in content.scenarios)
          if (s.isWork) ScenarioRow(scenario: s),
        const SizedBox(height: 30),
        Text('Genel soru bankası', style: context.text.titleLarge),
        for (final c in content.interview) _CategoryRow(category: c),
        const SizedBox(height: 30),
        Row(
          children: [
            Expanded(
              child: Text('Teknik kelimeler', style: context.text.titleLarge),
            ),
            TextButton(
              onPressed: () => openQuiz(context),
              child: const Text('10 soruluk quiz'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < content.topics.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _TopicTile(content.topics[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < content.topics.length
                        ? _TopicTile(content.topics[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category});
  final InterviewCategory category;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final ready = app.readyCount(category);
    final total = category.questions.length;
    return InkWell(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => QuestionListScreen(category: category),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.colors.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category.name, style: context.text.titleMedium),
                  Text(category.description, style: context.text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text('$ready / $total', style: context.text.labelMedium),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

const _topicSticker = {
  'prog': 'laptop',
  'db': 'card-file-box',
  'web': 'globe-with-meridians',
  'git': 'handshake',
  'data': 'chart-increasing',
  'intv': 'briefcase',
  'meet': 'love-letter',
  'verbs': 'rocket',
};

class _TopicTile extends StatelessWidget {
  const _TopicTile(this.topic);
  final TechTopic topic;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final studied = app.studiedCount(topic);
    return PressScale(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => TopicScreen(topic: topic)),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border(
            bottom: BorderSide(color: context.colors.edge, width: 5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Sticker(_topicSticker[topic.id] ?? 'books', size: 50, turn: -6),
            const SizedBox(height: 8),
            Text(topic.name, style: context.text.titleSmall),
            const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$studied / ${topic.words.length} kelime',
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 4),
                MarkerProgress(
                  value: studied / topic.words.length,
                  color: Marker.of(app.levelId),
                  colors: trackStyle(app.trackId).colors,
                  height: 8,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
