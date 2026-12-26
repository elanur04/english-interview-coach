import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/stage.dart';
import '../widgets/stella.dart';
import 'settings_screen.dart';
import 'talk_screen.dart';
import '../widgets/stickers.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  static void open(BuildContext context, Scenario scenario) {
    final scope = AppScope.read(context);
    // Hazır repliği olmayan sohbetler yalnızca yapay zekâ ile çalışır.
    if (scenario.turns.isEmpty && !scope.tutor.isLive) {
      showApiKeySheet(context);
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => TalkScreen(scenario: scenario)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final live = AppScope.of(context).tutor.isLive;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _FreeTalkCard(
          live: live,
          started: app.chat(Scenario.freeTalkId).isNotEmpty,
          onTap: () => open(context, Scenario.freeTalk),
        ),
        PageWidth(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, tabInset(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('İş ve mülakat', style: context.text.titleLarge),
                const SizedBox(height: 4),
                if (app.track case final track?)
                  ScenarioRow(scenario: track.liveInterview),
                for (final s in app.content.scenarios)
                  if (s.isWork) ScenarioRow(scenario: s),
                const SizedBox(height: 28),
                Text(
                  '${app.levelId} durumları',
                  style: context.text.titleLarge,
                ),
                const SizedBox(height: 4),
                for (final u in app.level.units)
                  if (app.content.scenario(u.situationId) case final s?)
                    ScenarioRow(scenario: s),
                for (final s in app.content.scenarios)
                  if (!s.isWork && !s.isUnit && s.level == app.levelId)
                    ScenarioRow(scenario: s),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FreeTalkCard extends StatelessWidget {
  const _FreeTalkCard({
    required this.live,
    required this.started,
    required this.onTap,
  });

  final bool live;
  final bool started;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: 440 + top,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
        child: StellaStage(
          crop: StellaCrop.bust,
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x002A1850), Color(0xF22A1850)],
                      stops: [0.42, 0.92],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: PageWidth(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stella',
                        style: context.text.headlineLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        live
                            ? 'Yapay zekâ öğretmenin. Seviyene göre konuşur, '
                                  'hatalarını Türkçe açıklar.'
                            : 'Yapay zekâ öğretmenin. Şimdilik hazır durumlarda '
                                  'konuşur; serbest sohbet için ücretsiz bir '
                                  'Gemini anahtarı ekle.',
                        style: context.text.bodyMedium?.copyWith(
                          color: const Color(0xFFEFE6FF),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ShineButton(
                        label: live
                            ? (started
                                  ? 'Sohbete dön'
                                  : 'Serbest sohbete başla')
                            : 'Anahtar ekle',
                        icon: live
                            ? Icons.mic_rounded
                            : Icons.arrow_forward_rounded,
                        onTap: onTap,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ScenarioRow extends StatelessWidget {
  const ScenarioRow({super.key, required this.scenario});
  final Scenario scenario;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Panel(
      onTap: () => ChatListScreen.open(context, scenario),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      child: Row(
        children: [
          Sticker(
            context.app.content.stickers.situation(scenario.id),
            size: 56,
            turn: scenario.title.length.isEven ? -6 : 5,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(scenario.title, style: context.text.titleMedium),
                Text(scenario.goal, style: context.text.bodySmall),
              ],
            ),
          ),
          if (context.app.chat(scenario.id).isNotEmpty)
            Text('Devam et', style: context.text.labelMedium),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    ),
  );
}
