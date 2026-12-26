import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/exercises.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/foil.dart';
import '../widgets/marker_paint.dart';
import '../widgets/stickers.dart';
import 'exam_screen.dart';
import 'lesson_screen.dart';
import 'talk_screen.dart';

void openLesson(BuildContext context, Unit unit, LessonKind kind) {
  final situation = context.appRead.content.scenario(unit.situationId);
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => kind == LessonKind.talk && situation != null
          ? TalkScreen(scenario: situation, unit: unit)
          : LessonScreen(unit: unit, kind: kind),
    ),
  );
}

IconData lessonIcon(LessonKind kind) => switch (kind) {
  LessonKind.grammar => Icons.rule_rounded,
  LessonKind.listening => Icons.headphones_rounded,
  LessonKind.talk => Icons.mic_none_rounded,
  LessonKind.mixed => Icons.checklist_rounded,
  _ => Icons.style_outlined,
};

/// Seviyenin kıvrılan ders yolu ve sonundaki sınav.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final level = app.level;
    final next = app.nextLesson(level);
    final units = level.units;
    return SafeArea(
      bottom: false,
      child: PageWidth(
        child: ListView(
          // Seviye değişince liste baştan başlar.
          key: ValueKey(level.id),
          padding: EdgeInsets.fromLTRB(20, 18, 20, tabInset(context)),
          children: [
            Text('Dersler', style: context.text.headlineLarge),
            const SizedBox(height: 14),
            const _LevelPicker(),
            const SizedBox(height: 18),
            _LevelCard(level: level),
            const SizedBox(height: 6),
            for (final (i, unit) in units.indexed)
              _RoadStop(
                index: i,
                last: i == units.length - 1,
                unit: unit,
                isNext: unit == next?.unit,
              ),
            const SizedBox(height: 18),
            _ExamCard(level: level),
          ],
        ),
      ),
    );
  }
}

class _LevelPicker extends StatelessWidget {
  const _LevelPicker();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.colors;
    return Row(
      children: [
        for (final l in app.content.levels) ...[
          if (l != app.content.levels.first) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: l.id == app.levelId,
              label: '${l.id}, ${l.name}',
              excludeSemantics: true,
              onTap: () => _pick(context, l),
              child: GestureDetector(
                onTap: () => _pick(context, l),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 58,
                  decoration: BoxDecoration(
                    color: l.id == app.levelId ? Marker.of(l.id) : c.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border(
                      bottom: BorderSide(
                        color: l.id == app.levelId
                            ? edgeOf(Marker.of(l.id))
                            : c.edge,
                        width: 5,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        l.id,
                        style: context.text.titleLarge?.copyWith(
                          color: l.id == app.levelId ? ink : c.muted,
                          height: 1.1,
                        ),
                      ),
                      if (app.hasPassed(l.id))
                        Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: l.id == app.levelId ? ink : c.correct,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _pick(BuildContext context, Level level) {
    context.appRead.updateSettings(levelId: level.id);
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level});
  final Level level;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final progress = app.levelProgress(level);
    final words = level.units.fold(0, (n, u) => n + u.words.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(level.name, style: context.text.headlineMedium),
            ),
            Text(
              '%${(progress * 100).round()}',
              style: context.text.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '${level.units.length} ünite, $words kelime. ${level.goal}.',
          style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: 12),
        MarkerProgress(value: progress, color: Marker.of(level.id)),
      ],
    );
  }
}

/// Yoldaki bir durak: ünitenin çıkartması ve adı. Yol bir sola bir sağa döner.
class _RoadStop extends StatelessWidget {
  const _RoadStop({
    required this.index,
    required this.last,
    required this.unit,
    required this.isNext,
  });

  final int index;
  final bool last;
  final Unit unit;
  final bool isNext;

  static const _height = 138.0;
  static const _node = 104.0;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.colors;
    final color = Marker.of(app.levelId);
    final left = index.isEven;
    final all = LessonKind.values.length;
    final done = LessonKind.values
        .where((k) => app.scoreOf(unit, k) != null)
        .length;
    final finished = done == all;
    return Semantics(
      button: true,
      label:
          '${index + 1}. ünite, ${unit.title}, $all dersin $done tanesi bitti',
      excludeSemantics: true,
      onTap: () => openUnit(context, unit),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openUnit(context, unit),
        child: SizedBox(
          height: _height,
          child: CustomPaint(
            painter: _RoadPainter(
              left: left,
              first: index == 0,
              last: last,
              inset: _node / 2,
              road: c.panel,
              edge: c.edge,
              dash: c.card,
            ),
            child: Row(
              textDirection: left ? TextDirection.ltr : TextDirection.rtl,
              children: [
                SizedBox.square(
                  dimension: _node,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (isNext)
                        CustomPaint(
                          size: const Size.square(_node),
                          painter: _StopStar(sun, edgeOf(sun)),
                        )
                      else
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: finished ? color : c.card,
                            border: Border(
                              bottom: BorderSide(
                                color: finished ? edgeOf(color) : c.edge,
                                width: 5,
                              ),
                            ),
                          ),
                        ),
                      Sticker(
                        app.content.stickers.unit(unit.id),
                        size: isNext ? 72 : 62,
                        turn: left ? -7 : 7,
                      ),
                      if (finished)
                        Positioned(
                          right: 6,
                          bottom: 8,
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: c.primary,
                            child: Icon(
                              Icons.check_rounded,
                              size: 17,
                              color: c.onPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: left
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${index + 1}. ${unit.title}',
                          textAlign: left ? TextAlign.left : TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleLarge?.copyWith(
                            height: 1.12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          finished
                              ? 'Tamamlandı'
                              : done == 0
                              ? '${unit.words.length} kelime, $all ders'
                              : '$all dersin $done tanesi bitti',
                          textAlign: left ? TextAlign.left : TextAlign.right,
                          style: context.text.labelMedium?.copyWith(
                            color: c.muted,
                          ),
                        ),
                      ],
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

class _StopStar extends CustomPainter {
  const _StopStar(this.color, this.edge);
  final Color color;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final star = spikyStar(size.center(Offset.zero), size.width * 0.62, 5);
    canvas
      ..drawPath(star.shift(const Offset(0, 5)), Paint()..color = edge)
      ..drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StopStar old) => old.color != color;
}

/// Durağın içinden geçen yol parçası. Satır sınırında yatay ilerlediği için
/// komşu satırların parçaları birleşip tek bir yılan gibi görünür.
class _RoadPainter extends CustomPainter {
  const _RoadPainter({
    required this.left,
    required this.first,
    required this.last,
    required this.inset,
    required this.road,
    required this.edge,
    required this.dash,
  });

  final bool left;
  final bool first;
  final bool last;
  final double inset;
  final Color road;
  final Color edge;
  final Color dash;

  @override
  void paint(Canvas canvas, Size size) {
    final x = left ? inset : size.width - inset;
    final middle = size.width / 2;
    final h = size.height / 2;
    final corner = left ? 1.0 : -1.0;
    final path = Path();
    if (first) {
      path.moveTo(x, h);
    } else {
      path
        ..moveTo(middle, 0)
        ..lineTo(x + corner * h, 0)
        ..quadraticBezierTo(x, 0, x, h);
    }
    if (!last) {
      path
        ..quadraticBezierTo(x, h * 2, x + corner * h, h * 2)
        ..lineTo(middle, h * 2);
    }
    Paint stroke(Color c, double width) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt
      ..strokeWidth = width;
    canvas
      ..drawPath(path.shift(const Offset(0, 4)), stroke(edge, 34))
      ..drawPath(path, stroke(road, 34));
    final dashes = stroke(dash, 4)..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      for (var d = 8.0; d < m.length; d += 22) {
        canvas.drawPath(m.extractPath(d, d + 9), dashes);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.road != road || old.dash != dash || old.left != left;
}

/// Ünitenin derslerini alttan açılan sayfada gösterir.
void openUnit(BuildContext context, Unit unit) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _UnitSheet(unit: unit),
  );
}

class _UnitSheet extends StatelessWidget {
  const _UnitSheet({required this.unit});
  final Unit unit;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final next = app.nextLesson(app.level);
    final here = next?.unit == unit ? next!.kind : null;
    return SingleChildScrollView(
      child: PageWidth(
        shrink: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Sticker(
                    app.content.stickers.unit(unit.id),
                    size: 84,
                    turn: -7,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(unit.title, style: context.text.headlineMedium),
                        const SizedBox(height: 2),
                        Text(unit.goal, style: context.text.bodyMedium),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kapat',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (final k in LessonKind.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _LessonRow(
                    kind: k,
                    score: app.scoreOf(unit, k),
                    isNext: k == here,
                    color: Marker.of(app.levelId),
                    onTap: () {
                      Navigator.of(context).pop();
                      openLesson(context, unit, k);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.kind,
    required this.score,
    required this.isNext,
    required this.color,
    required this.onTap,
  });

  final LessonKind kind;
  final int? score;
  final bool isNext;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = isNext ? ink : c.text;
    return Chunky(
      color: isNext ? color : c.card,
      edge: isNext ? edgeOf(color) : c.edge,
      radius: 18,
      depth: 4,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              Icon(lessonIcon(kind), size: 22, color: isNext ? ink : c.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  kind.title,
                  style: context.text.titleSmall?.copyWith(color: fg),
                ),
              ),
              if (score != null) ...[
                Text(
                  '%$score',
                  style: context.text.labelMedium?.copyWith(color: c.muted),
                ),
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, size: 20, color: c.correct),
              ] else
                Icon(
                  isNext
                      ? Icons.play_arrow_rounded
                      : Icons.chevron_right_rounded,
                  size: 22,
                  color: isNext ? ink : c.muted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.level});
  final Level level;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final best = app.examScores[level.id];
    return Foil(
      colors: Marker.foilOf(level.id),
      radius: 28,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Sticker('trophy', size: 84, turn: -6),
            const SizedBox(height: 6),
            Text(
              '${level.id} sınavı',
              style: context.text.headlineLarge?.copyWith(color: ink),
            ),
            const SizedBox(height: 4),
            Text(
              best == null
                  ? 'Kelime, dil bilgisi, okuma ve dinleme. Hazır '
                        'hissettiğinde gir, dersleri bitirmen gerekmez.'
                  : app.hasPassed(level.id)
                  ? 'Geçtin. En iyi sonucun %$best.'
                  : 'En iyi sonucun %$best. Geçmek için %70 gerekiyor.',
              style: context.text.bodyMedium?.copyWith(color: ink),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ink,
                foregroundColor: Colors.white,
              ),
              onPressed: () => openExam(context, level),
              child: Text(best == null ? 'Sınava gir' : 'Yeniden gir'),
            ),
          ],
        ),
      ),
    );
  }
}
