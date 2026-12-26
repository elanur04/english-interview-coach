import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../theme.dart';
import 'chat_list_screen.dart';
import 'home_screen.dart';
import 'interview_screen.dart';
import 'learn_screen.dart';
import 'words_screen.dart';
import '../widgets/stickers.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _tabs = [
    (Icons.wb_sunny_outlined, 'Bugün'),
    (Icons.auto_stories_outlined, 'Dersler'),
    (Icons.mic_none_rounded, 'Stella'),
    (Icons.route_rounded, 'Mülakat'),
    (Icons.bookmarks_outlined, 'Kelimeler'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final due = app.dueWords.length;
    return StarScaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (final (i, screen) in [
            HomeScreen(onTab: (tab) => setState(() => _index = tab)),
            const LearnScreen(),
            const ChatListScreen(),
            const InterviewScreen(),
            const WordsScreen(),
          ].indexed)
            // Görünmeyen sekmelerin animasyonları durur, pil harcamaz.
            TickerMode(enabled: i == _index, child: screen),
        ],
      ),
      extendBody: true,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.card,
                  borderRadius: BorderRadius.circular(34),
                  border: Border(
                    bottom: BorderSide(color: context.colors.edge, width: 5),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: ink.withValues(alpha: 0.22),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      for (final (i, (icon, label)) in _tabs.indexed)
                        Expanded(
                          child: _Tab(
                            icon: icon,
                            label: label,
                            selected: i == _index,
                            badge: i == 4 ? due : 0,
                            onTap: () => setState(() => _index = i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Yalnızca simge; seçili sekmenin adı altında belirir.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = MediaQuery.disableAnimationsOf(context);
    final time = still ? Duration.zero : const Duration(milliseconds: 220);
    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '$label, $badge kelime bekliyor' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 36,
          child: SizedBox(
            height: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Seçili sekmenin simgesi bir yıldızın üstünde durur.
                AnimatedScale(
                  duration: time,
                  curve: Curves.easeOutBack,
                  scale: selected ? 1 : 0,
                  child: Align(
                    alignment: const Alignment(0, -0.9),
                    child: CustomPaint(
                      size: const Size.square(46),
                      painter: const _TabStar(),
                    ),
                  ),
                ),
                AnimatedAlign(
                  duration: time,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(0, selected ? -0.48 : 0),
                  child: Badge(
                    isLabelVisible: badge > 0,
                    smallSize: 8,
                    backgroundColor: Marker.pink,
                    child: Icon(
                      icon,
                      size: 24,
                      color: selected ? ink : c.muted,
                    ),
                  ),
                ),
                Positioned(
                  left: 2,
                  right: 2,
                  bottom: 8,
                  child: AnimatedOpacity(
                    duration: time,
                    opacity: selected ? 1 : 0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 12.5,
                          color: c.text,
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
    );
  }
}

class _TabStar extends CustomPainter {
  const _TabStar();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    spikyStar(size.center(Offset.zero), size.width * 0.62, 5),
    Paint()..color = sun,
  );

  @override
  bool shouldRepaint(_TabStar old) => false;
}
