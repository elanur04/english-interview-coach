import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'quiz_screen.dart';
import 'review_screen.dart';
import '../widgets/stickers.dart';

/// Bir teknik konunun kelimeleri; kart ve quiz buradan açılır.
class TopicScreen extends StatelessWidget {
  const TopicScreen({super.key, required this.topic});
  final TechTopic topic;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final session = app.topicSession(topic);
    return StarScaffold(
      appBar: AppBar(title: Text(topic.name)),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              '${topic.description}. '
              '${app.studiedCount(topic)} / ${topic.words.length} kelime çalışıldı.',
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.muted,
              ),
            ),
            const SizedBox(height: 12),
            for (final w in topic.words) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(w.en, style: context.text.titleMedium),
                          Phonetic(w.en, size: 14),
                          Text(w.tr, style: context.text.bodyMedium),
                          Text(w.definition, style: context.text.bodySmall),
                        ],
                      ),
                    ),
                    if (app.isSaved(w.en))
                      Icon(
                        Icons.check_rounded,
                        color: context.colors.correct,
                        semanticLabel: 'Çalışıldı',
                      ),
                    ListenButton(text: w.en),
                  ],
                ),
              ),
              const Divider(),
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => openQuiz(context, topic: topic),
                child: const Text('Quiz çöz'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: session.isEmpty
                    ? null
                    : () => openReview(context, session),
                child: Text(
                  session.isEmpty
                      ? 'Bugünlük bitti'
                      : '${session.length} kart çalış',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
