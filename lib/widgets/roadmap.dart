import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/app_state.dart';
import '../logic/interview.dart';
import '../models/content.dart';
import '../screens/study_screen.dart';
import '../screens/track_interview_screen.dart';
import '../theme.dart';
import 'foil.dart';
import 'stickers.dart';

enum _StopState { done, next, later }

/// Alanın yol haritası, bir metro hattı gibi: her konu bir istasyon, her
/// düzeyin sonundaki mülakat bir aktarma istasyonu. Geçilen yol renklenir.
class Roadmap extends StatelessWidget {
  const Roadmap({super.key, required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final next = app.nextTopic(track);
    final colors = trackStyle(track.id).colors;
    final stops = <Widget>[];
    var lane = 0;

    void add({
      required bool done,
      required Widget Function(int lane, int nextLane) build,
    }) {
      final following = lane == 0 ? 1 : 0;
      stops.add(build(lane, following));
      lane = following;
    }

    for (final stage in track.stages) {
      final studied = app.studiedIn(stage);
      final passed = _passed(app, stage.index);
      stops.add(
        _StageTitle(
          lane: lane,
          first: stage.index == 0,
          reached: stage.index == 0 || _passed(app, stage.index - 1),
          title: stage.name,
          detail: '$studied / ${stage.topics.length} konu',
          colors: colors,
        ),
      );
      for (final t in stage.topics) {
        final done = app.isStudied(t);
        add(
          done: done,
          build: (l, n) => _TopicStop(
            topic: t,
            lane: l,
            nextLane: n,
            colors: colors,
            state: done
                ? _StopState.done
                : t == next
                ? _StopState.next
                : _StopState.later,
          ),
        );
      }
      final ready = studied == stage.topics.length;
      add(
        done: passed,
        build: (l, n) => _InterviewStop(
          track: track,
          stage: stage.index,
          title: '${stage.name} mülakatı',
          detail: _detail(
            app.interviewScoreOf(track, stage.index),
            ready
                ? '${stage.topics.length + 1} soru, hazırsın'
                : 'Önce konuları çalış',
          ),
          ready: ready,
          passed: passed,
          lane: l,
          nextLane: n,
          colors: colors,
        ),
      );
    }

    final allPassed = [0, 1, 2].every((s) => _passed(app, s));
    stops.add(
      _InterviewStop(
        track: track,
        stage: AppState.fullInterview,
        title: 'Tam ${track.name} mülakatı',
        detail: _detail(
          app.interviewScoreOf(track, AppState.fullInterview),
          'Bütün düzeylerden 8 soru',
        ),
        ready: allPassed,
        passed: _passed(app, AppState.fullInterview),
        lane: lane,
        nextLane: null,
        colors: colors,
      ),
    );
    return Column(children: stops);
  }

  bool _passed(AppState app, int stage) =>
      (app.interviewScoreOf(track, stage) ?? 0) >= passScore;

  static String _detail(int? score, String fallback) => score == null
      ? fallback
      : score >= passScore
      ? 'Geçtin, en iyi %$score'
      : 'En iyi %$score, geçmek için %$passScore';
}

const _laneX = [22.0, 22.0];
const _railWidth = 50.0;

class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.lane,
    required this.nextLane,
    required this.above,
    required this.below,
    required this.colors,
    required this.idle,
    this.start = false,
  });

  final int lane;

  /// Hattın bir sonraki satırda geçeceği şerit; son durakta null.
  final int? nextLane;

  /// Durağın üstündeki ve altındaki hat geçildi mi?
  final bool above;
  final bool below;
  final bool start;
  final List<Color> colors;
  final Color idle;

  @override
  void paint(Canvas canvas, Size size) {
    final x = _laneX[lane];
    final middle = size.height / 2;
    Paint line(bool lit) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeJoin = StrokeJoin.round
      ..shader = lit
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [colors[1], colors[1]],
            ).createShader(Offset.zero & size)
          : null
      ..color = lit ? colors.first : idle;

    if (nextLane case final next?) {
      final nx = _laneX[next];
      // Metro haritalarındaki gibi 45 derecelik geçiş.
      final bend = size.height - (nx - x).abs();
      canvas.drawPath(
        Path()
          ..moveTo(x, middle)
          ..lineTo(x, bend)
          ..lineTo(nx, size.height)
          ..lineTo(nx, size.height + 1),
        line(below),
      );
    }
    if (!start) {
      canvas.drawLine(Offset(x, -1), Offset(x, middle), line(above));
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.above != above ||
      old.below != below ||
      old.colors != colors ||
      old.idle != idle ||
      old.lane != lane;
}

class _RailRow extends StatelessWidget {
  const _RailRow({
    required this.lane,
    required this.nextLane,
    required this.above,
    required this.below,
    required this.colors,
    required this.station,
    required this.child,
    this.start = false,
  });

  final int lane;
  final int? nextLane;
  final bool above;
  final bool below;
  final bool start;
  final List<Color> colors;
  final Widget station;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RailPainter(
      lane: lane,
      nextLane: nextLane,
      above: above,
      below: below,
      start: start,
      colors: colors,
      idle: Color.alphaBlend(
        context.colors.line.withValues(alpha: 0.7),
        context.colors.panel,
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          left: _laneX[lane] - 24,
          top: 0,
          bottom: 0,
          width: 48,
          child: Center(child: station),
        ),
        Padding(
          padding: const EdgeInsets.only(left: _railWidth + 6),
          child: child,
        ),
      ],
    ),
  );
}

class _StageTitle extends StatelessWidget {
  const _StageTitle({
    required this.lane,
    required this.first,
    required this.reached,
    required this.title,
    required this.detail,
    required this.colors,
  });

  final int lane;
  final bool first;
  final bool reached;
  final String title;
  final String detail;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => _RailRow(
    lane: lane,
    nextLane: lane,
    above: reached,
    below: reached,
    start: first,
    colors: colors,
    station: const SizedBox.shrink(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(title, style: context.text.headlineMedium)),
          Text(detail, style: context.text.bodySmall),
        ],
      ),
    ),
  );
}

class _TopicStop extends StatelessWidget {
  const _TopicStop({
    required this.topic,
    required this.lane,
    required this.nextLane,
    required this.colors,
    required this.state,
  });

  final StudyTopic topic;
  final int lane;
  final int nextLane;
  final List<Color> colors;
  final _StopState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = state == _StopState.done;
    final isNext = state == _StopState.next;
    final station = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: isNext ? 36 : 30,
      height: isNext ? 36 : 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? ink : Colors.white,
        border: Border.all(
          color: state == _StopState.later ? c.muted : ink,
          width: isNext ? 6 : 4,
        ),
      ),
      child: done
          ? Icon(Icons.check_rounded, size: 18, color: colors.first)
          : null,
    );
    final text = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  topic.title,
                  style: context.text.titleMedium?.copyWith(
                    color: isNext ? ink : null,
                  ),
                ),
                Text(
                  isNext ? 'Sıradaki konu, 5 dakika' : topic.titleEn,
                  style: context.text.bodySmall?.copyWith(
                    color: isNext ? ink : null,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            isNext ? Icons.play_arrow_rounded : Icons.chevron_right_rounded,
            color: isNext ? ink : c.muted,
          ),
        ],
      ),
    );
    return _RailRow(
      lane: lane,
      nextLane: nextLane,
      above: done || isNext,
      below: done,
      colors: colors,
      station: station,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: PressScale(
          onTap: () => openStudy(context, topic, colors),
          child: isNext
              ? Foil(colors: colors, radius: 20, child: text)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border(
                      bottom: BorderSide(
                        color: done ? edgeOf(colors.last) : c.edge,
                        width: 4,
                      ),
                    ),
                  ),
                  child: text,
                ),
        ),
      ),
    );
  }
}

class _InterviewStop extends StatelessWidget {
  const _InterviewStop({
    required this.track,
    required this.stage,
    required this.title,
    required this.detail,
    required this.ready,
    required this.passed,
    required this.lane,
    required this.nextLane,
    required this.colors,
  });

  final Track track;
  final int stage;
  final String title;
  final String detail;
  final bool ready;
  final bool passed;
  final int lane;
  final int? nextLane;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lively = ready && !passed;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleLarge?.copyWith(
                    color: lively ? ink : Colors.white,
                  ),
                ),
                Text(
                  detail,
                  style: context.text.bodySmall?.copyWith(
                    color: lively ? ink : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            passed
                ? Icons.emoji_events_outlined
                : ready
                ? Icons.arrow_forward_rounded
                : Icons.lock_open_rounded,
            color: passed
                ? colors.first
                : lively
                ? ink
                : Colors.white70,
          ),
        ],
      ),
    );
    return _RailRow(
      lane: lane,
      nextLane: nextLane,
      above: ready,
      below: passed,
      colors: colors,
      // Aktarma istasyonu: hattan daha geniş, iki halkalı.
      station: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: ink, width: 5),
        ),
        child: Icon(
          passed ? Icons.star_rounded : Icons.record_voice_over_outlined,
          size: 20,
          color: ink,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: PressScale(
          onTap: () => openTrackInterview(context, track, stage),
          child: lively
              ? Foil(colors: colors, radius: 22, child: content)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? c.panel
                        : ink,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }
}
