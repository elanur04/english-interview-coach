import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/app_state.dart';
import '../logic/exercises.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/stage.dart';
import '../widgets/stella.dart';
import 'chat_list_screen.dart';
import 'exam_screen.dart';
import 'learn_screen.dart';
import 'progress_screen.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import '../widgets/stickers.dart';

/// Bugün ne yapacağını tek bakışta gösteren açılış sayfası.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onTab});

  /// Alt bardaki bir sekmeye geçer.
  final ValueChanged<int> onTab;

  static String greeting(DateTime now) => switch (now.hour) {
    >= 5 && < 12 => 'Günaydın',
    >= 12 && < 18 => 'İyi günler',
    _ => 'İyi akşamlar',
  };

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.colors;
    final next = app.nextLesson(app.level);
    final due = app.dueWords.length;
    final track = app.track;
    final hello = greeting(app.now);
    void push(Widget page) => Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => page));

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Hero(
          title: app.name.isEmpty ? hello : '$hello, ${app.name}',
          onSettings: () => push(const SettingsScreen()),
        ),
        PageWidth(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, tabInset(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Week(onTap: () => push(const ProgressPage())),
                const SizedBox(height: 26),
                Text('Sıradaki', style: context.text.titleLarge),
                const SizedBox(height: 10),
                if (next != null)
                  _NextLesson(unit: next.unit, kind: next.kind)
                else
                  _RowCard(
                    sticker: 'trophy',
                    title: '${app.levelId} sınavına gir',
                    body: 'Bu seviyenin bütün derslerini bitirdin.',
                    onTap: () => openExam(context, app.level),
                  ),
                const SizedBox(height: 10),
                if (due > 0) ...[
                  _RowCard(
                    sticker: 'pencil',
                    title: '$due kelimeyi tekrar et',
                    body: 'Unutmaya başlamadan önce kartlara bak.',
                    onTap: () => push(ReviewScreen(words: app.dueWords)),
                  ),
                  const SizedBox(height: 10),
                ],
                _RowCard(
                  sticker: track == null
                      ? 'briefcase'
                      : trackStyle(track.id).sticker,
                  title: track == null
                      ? 'Mülakat alanını seç'
                      : '${track.name} mülakatı',
                  body: track == null
                      ? 'Backend, veri, mobil ve altı alan daha.'
                      : '%${(app.readiness(track) * 100).round()} hazırsın',
                  onTap: () => onTab(3),
                ),
                const SizedBox(height: 10),
                if (next != null)
                  _RowCard(
                    sticker: 'trophy',
                    title: '${app.levelId} sınavı',
                    body: switch (app.examScores[app.levelId]) {
                      final s? when app.hasPassed(app.levelId) =>
                        'Geçtin, en iyi sonucun %$s',
                      final s? => 'Son en iyi sonucun %$s, tekrar dene',
                      null =>
                        'Seviyeni ölç: kelime, dil bilgisi, okuma, dinleme',
                    },
                    onTap: () => openExam(context, app.level),
                  ),
                const SizedBox(height: 18),
                Center(
                  child: TextButton(
                    onPressed: () => push(const ProgressPage()),
                    style: TextButton.styleFrom(foregroundColor: c.muted),
                    child: const Text('Bütün gelişimini gör'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.title, required this.onSettings});
  final String title;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final live = AppScope.of(context).tutor.isLive;
    final unit = app.nextLesson(app.level)?.unit ?? app.level.units.first;
    final situation = app.content.scenario(unit.situationId);
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: 430 + top,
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
                      colors: [
                        Color(0x662A1850),
                        Color(0x002A1850),
                        Color(0xF22A1850),
                      ],
                      stops: [0, 0.45, 0.94],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: top + 10,
              left: 20,
              right: 12,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                  StageButton(
                    icon: Icons.settings_outlined,
                    tooltip: 'Ayarlar',
                    onTap: onSettings,
                  ),
                ],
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
                        situation?.title ?? 'Bugün ne konuşalım?',
                        style: context.text.headlineLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        situation?.goal ?? 'Stella ile serbestçe konuş.',
                        style: context.text.bodyMedium?.copyWith(
                          color: const Color(0xFFEFE6FF),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ShineButton(
                        label: 'Stella ile konuş',
                        icon: Icons.mic_rounded,
                        onTap: () => situation == null
                            ? ChatListScreen.open(
                                context,
                                live
                                    ? Scenario.freeTalk
                                    : app.content.scenarios.first,
                              )
                            : openLesson(context, unit, LessonKind.talk),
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

/// Son yedi gün ve bugünkü hedef.
class _Week extends StatelessWidget {
  const _Week({required this.onTap});
  final VoidCallback onTap;

  static const _names = ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pz'];

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.colors;
    final days = app.lastThirtyDays.sublist(23);
    final left = app.dailyGoal - app.todayXp;
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  left <= 0
                      ? 'Bugünkü hedefin tamam'
                      : 'Hedefe $left puan kaldı',
                  style: context.text.titleMedium,
                ),
              ),
              Text(
                app.streak == 0 ? 'Seri başlat' : '${app.streak} gün seri',
                style: context.text.labelMedium?.copyWith(color: c.muted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final d in days)
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        width: 30,
                        height: 30,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: (d.xp / app.dailyGoal).clamp(0, 1),
                              strokeWidth: 4,
                              strokeCap: StrokeCap.round,
                              backgroundColor: c.panel,
                              color: sun,
                            ),
                            if (d.xp >= app.dailyGoal)
                              Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: c.text,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _names[d.day.weekday - 1],
                        style: context.text.labelSmall?.copyWith(
                          color:
                              AppState.dayKey(d.day) == AppState.dayKey(app.now)
                              ? c.text
                              : c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NextLesson extends StatelessWidget {
  const _NextLesson({required this.unit, required this.kind});
  final Unit unit;
  final LessonKind kind;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final number = app.level.units.indexOf(unit) + 1;
    return PressScale(
      onTap: () => openLesson(context, unit, kind),
      child: Foil(
        colors: Marker.foilOf(app.levelId),
        radius: 28,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${app.levelId}, $number. ünite',
                          style: context.text.labelMedium?.copyWith(color: ink),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          unit.title,
                          style: context.text.headlineLarge?.copyWith(
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Sticker(
                    app.content.stickers.unit(unit.id),
                    size: 96,
                    turn: 7,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(lessonIcon(kind), color: ink, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      kind.title,
                      style: context.text.labelLarge?.copyWith(color: ink),
                    ),
                  ),
                  const CircleAvatar(
                    radius: 21,
                    backgroundColor: ink,
                    child: Icon(Icons.play_arrow_rounded, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.sticker,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final String sticker;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        Sticker(sticker, size: 58, turn: -6),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleMedium),
              Text(body, style: context.text.bodySmall),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: context.colors.muted),
      ],
    ),
  );
}

/// Ayrı sayfa olarak açılan gelişim ekranı.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) => StarScaffold(
    appBar: AppBar(title: const Text('Gelişimin')),
    body: const ProgressScreen(),
  );
}
