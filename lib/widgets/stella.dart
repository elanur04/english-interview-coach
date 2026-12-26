import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../logic/visemes.dart';
import '../services/speech.dart';

/// Stella'nın o anki hali. Konuşurken ağzı ayrıca sesi izler.
enum StellaMood { idle, listening, thinking, happy }

/// Hangi kadraj: göğüsten yukarısı, omuzlar ya da yalnızca yüz.
enum StellaCrop {
  full(Rect.fromLTRB(0, 20, 1056, 1392)),
  bust(Rect.fromLTRB(60, 40, 1000, 1000)),
  face(Rect.fromLTRB(290, 170, 780, 660));

  const StellaCrop(this.source);
  final Rect source;
}

/// Resimler ve hareket verisi. Bir kez yüklenir, her ekranda paylaşılır.
class _Rig {
  _Rig(this.base, this.suit, this.halo, this.atlas, Map<String, dynamic> j)
    : gx = j['gx'] as int,
      gy = j['gy'] as int,
      w = (j['w'] as int).toDouble(),
      h = (j['h'] as int).toDouble(),
      pivot = Offset(
        ((j['pivot'] as List)[0] as num).toDouble(),
        ((j['pivot'] as List)[1] as num).toDouble(),
      ),
      focal = (j['focal'] as num).toDouble(),
      dist = (j['dist'] as num).toDouble(),
      depth = [for (final v in j['depth'] as List) (v as num).toDouble()],
      head = [for (final v in j['head'] as List) (v as num).toDouble()],
      mouth = _rect(j['mouth'] as List),
      eyes = _rect(j['eyes'] as List);

  static Rect _rect(List<dynamic> r) => Rect.fromLTRB(
    (r[0] as num).toDouble(),
    (r[1] as num).toDouble(),
    (r[2] as num).toDouble(),
    (r[3] as num).toDouble(),
  );

  final ui.Image base;
  final ui.Image suit;

  /// Karakteri çıkartmaya çeviren beyaz kenar.
  final ui.Image halo;
  final ui.Image atlas;
  final int gx, gy;
  final double w, h, focal, dist;
  final Offset pivot;
  final List<double> depth, head;
  final Rect mouth, eyes;

  static Future<_Rig>? _shared;
  static _Rig? ready;

  static Future<_Rig> load() => _shared ??= () async {
    Future<ui.Image> image(String name) async {
      final data = await rootBundle.load('assets/stella/$name.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    }

    final images = await Future.wait([
      image('base'),
      image('suit'),
      image('halo'),
      image('atlas'),
    ]);
    final json = await rootBundle.loadString('assets/stella/rig.json');
    return ready = _Rig(
      images[0],
      images[1],
      images[2],
      images[3],
      jsonDecode(json) as Map<String, dynamic>,
    );
  }();
}

/// Atlastaki ağız hücreleri (altında gözler: yarı, kapalı, yukarı, aşağı); sıra, görselleri birleştiren betikle aynıdır.
const _mouthCells = [
  'pp', 'ff', 'grin', 'w1', //
  'w2', 'w3', 'w4', 'n1', //
  'n2', 'n3', 'n4', 'r1', //
  'r2', 'r3', 'r4',
];

/// Ağız ızgarasının açıklık basamakları (0 dinlenme hali).
const _openSteps = [0.0, 0.16, 0.38, 0.66, 1.0];

/// Parla'nın öğretmeni. Nefes alır, göz kırpar, başını oynatır; ekranda
/// seslendirilen metin varsa dudaklarını ona göre kımıldatır.
class StellaView extends StatefulWidget {
  const StellaView({
    super.key,
    this.mood = StellaMood.idle,
    this.crop = StellaCrop.bust,
    this.formal = false,
    this.alignment = Alignment.bottomCenter,
    this.fit = BoxFit.contain,
  });

  final StellaMood mood;
  final StellaCrop crop;

  /// Mülakat kıyafeti.
  final bool formal;
  final Alignment alignment;
  final BoxFit fit;

  @override
  State<StellaView> createState() => _StellaViewState();
}

class _StellaViewState extends State<StellaView>
    with SingleTickerProviderStateMixin {
  _Rig? _rig = _Rig.ready;
  late final Ticker _ticker = createTicker(_tick);
  final _pose = _Pose();
  ValueNotifier<Utterance?>? _speaking;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    if (_rig == null) {
      _Rig.load().then((r) {
        if (mounted) setState(() => _rig = r);
      }).ignore();
    }
    _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    final speaking = context.speech.speaking;
    if (speaking != _speaking) {
      _speaking?.removeListener(_onSpeech);
      _speaking = speaking..addListener(_onSpeech);
      _onSpeech();
    }
  }

  void _onSpeech() {
    final u = _speaking?.value;
    if (!mounted || u == null) {
      _pose.speech?.finish(DateTime.now());
      _pose.speech = null;
      return;
    }
    final content = context.appRead.content;
    _pose.speech = _LipSync(
      u,
      mouthKeysFor(
        u.text,
        phonetic: content.phonetic,
        turkish: u.language.startsWith('tr'),
        tempo: u.slow ? 1.5 : 1,
      ),
    );
  }

  void _tick(Duration elapsed) =>
      _pose.advance(elapsed, widget.mood, still: _still);

  @override
  void dispose() {
    _speaking?.removeListener(_onSpeech);
    _ticker.dispose();
    _pose.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Stella, İngilizce öğretmenin',
    image: true,
    child: AnimatedOpacity(
      opacity: _rig == null ? 0 : 1,
      duration: const Duration(milliseconds: 350),
      child: _rig == null
          ? const SizedBox.expand()
          : ClipRect(
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _StellaPainter(
                    _rig!,
                    _pose,
                    widget.crop,
                    widget.formal,
                    widget.alignment,
                    widget.fit,
                  ),
                ),
              ),
            ),
    ),
  );
}

/// Bir metnin ağız anahtarlarını sesle eşler. Motorun gerçek hızı hesaptan
/// farklıysa cümleler ilerledikçe ölçülür ve sonraki metinlerde de kullanılır.
class _LipSync {
  _LipSync(this.utterance, this.keys) {
    var t = 0;
    for (final k in keys) {
      _starts.add(t);
      t += k.ms;
    }
    _total = t;
  }

  final Utterance utterance;
  final List<MouthKey> keys;
  final List<int> _starts = [];
  late final int _total;

  static final _paces = <(String, bool), double>{};
  (String, bool) get _kind => (utterance.language, utterance.slow);
  double get _pace => _paces[_kind] ?? 1;

  int _position = -1;

  /// Sesle en son buluşulan an ve o anın hesaptaki yeri.
  DateTime? _anchor;
  int _anchorMs = 0;

  /// İlk buluşma; hız buradan itibaren ölçülür.
  DateTime? _first;
  int _firstMs = 0;

  void _measure(DateTime now, int plannedMs) {
    final first = _first;
    final plan = plannedMs - _firstMs;
    if (first == null || plan < 1200) return;
    final pace = now.difference(first).inMilliseconds / plan;
    // Bu aralığın dışı hız farkı değil, duraklama ya da takılmadır.
    if (pace > 0.6 && pace < 1.7) _paces[_kind] = (_pace + pace) / 2;
  }

  MouthKey? at(DateTime now) {
    final started = utterance.started;
    if (started == null || keys.isEmpty) return null;
    _anchor ??= started;
    // Motor bir kelimeye geçtiğini bildirdiyse zaman çizelgesi oraya kurulur.
    final p = utterance.position.value;
    if (p != _position) {
      _position = p;
      final i = keys.indexWhere((k) => k.at >= p);
      if (i >= 0) {
        _measure(now, _starts[i]);
        _anchor = now;
        _anchorMs = _starts[i];
        if (_first == null) {
          _first = now;
          _firstMs = _anchorMs;
        }
      }
    }
    var t =
        _anchorMs + (now.difference(_anchor!).inMilliseconds / _pace).round();
    // Ses hesaptan uzun sürdüyse son bölüm üzerinden konuşmaya devam eder.
    if (t >= _total) t = _total ~/ 2 + (t - _total) % max(1, _total ~/ 2);
    var lo = 0, hi = _starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      _starts[mid] <= t ? lo = mid : hi = mid - 1;
    }
    return keys[lo];
  }

  /// Metin sonuna kadar okunduysa toplam süreden de hız ölçülür.
  void finish(DateTime now) {
    if (!utterance.completed || keys.isEmpty) return;
    final last = keys.last;
    final pause = last.open == 0 && last.special == null ? last.ms : 0;
    _measure(now, _total - pause);
  }
}

/// Zamanla değişen duruş; hedefe yumuşakça yaklaşır.
class _Pose extends ChangeNotifier {
  _LipSync? speech;
  double _last = 0;
  double t = 0;
  double yaw = 0, pitch = 0, roll = 0, breath = 0;
  double open = 0, width = 0, closed = 0, bite = 0, grin = 0;
  double lid = 0, up = 0;
  double _nextBlink = 1.6;
  double _blinkAt = -1;
  final _random = Random();

  void advance(Duration elapsed, StellaMood mood, {required bool still}) {
    final now = elapsed.inMicroseconds / 1e6;
    final dt = (now - _last).clamp(0.0, 0.1);
    _last = now;
    t = now;
    double ease(double from, double to, double tau) =>
        from + (to - from) * (1 - exp(-dt / tau));

    final key = speech?.at(DateTime.now());
    final talking = key != null;
    open = ease(open, key?.open ?? 0, talking ? 0.04 : 0.09);
    width = ease(width, key?.width ?? 0, 0.06);
    closed = ease(closed, key?.special == MouthSpecial.closed ? 1 : 0, 0.028);
    bite = ease(bite, key?.special == MouthSpecial.lipBite ? 1 : 0, 0.03);
    grin = ease(grin, mood == StellaMood.happy && !talking ? 1 : 0, 0.16);

    // Göz kırpma: 0 → 1 → 0, toplam 220 ms.
    if (t > _nextBlink) {
      _blinkAt = t;
      _nextBlink = t + 2.2 + _random.nextDouble() * 3.4;
    }
    final b = (t - _blinkAt) / 0.22;
    lid = _blinkAt >= 0 && b < 1 ? sin(b * pi) : 0;

    final thinking = mood == StellaMood.thinking && !talking;
    up = ease(up, thinking ? 1 : 0, 0.07);

    if (still) {
      yaw = pitch = roll = breath = 0;
    } else {
      final listening = mood == StellaMood.listening;
      final lively = talking ? 1.5 : 1.0;
      // Dinlerken ara sıra başını sallar.
      final nod = listening ? pow(max(0, sin(t * 0.9)), 14) * sin(t * 9) : 0.0;
      yaw = ease(
        yaw,
        lively * (2.0 * sin(t * 0.55) + 1.1 * sin(t * 1.37 + 1)) +
            (thinking ? 4 : 0),
        0.12,
      );
      pitch = ease(
        pitch,
        lively * 1.0 * sin(t * 0.83 + 2) +
            (talking ? 1.3 * sin(t * 4.1) * open : 0) +
            nod * 2.6 -
            (thinking ? 2 : 0),
        0.1,
      );
      roll = ease(
        roll,
        lively * 1.1 * sin(t * 0.47 + 0.5) + (listening ? 2.4 : 0),
        0.2,
      );
      breath = sin(t * 1.55);
    }
    notifyListeners();
  }
}

class _StellaPainter extends CustomPainter {
  _StellaPainter(
    this.rig,
    this.pose,
    this.crop,
    this.formal,
    this.alignment,
    this.fit,
  ) : super(repaint: pose);

  final _Rig rig;
  final _Pose pose;
  final StellaCrop crop;
  final bool formal;
  final Alignment alignment;
  final BoxFit fit;

  static const _white = 0xFFFFFFFF;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final src = crop.source;
    final sized = applyBoxFit(fit, src.size, size);
    final scale = sized.destination.width / sized.source.width;
    final dest = alignment.inscribe(sized.destination, Offset.zero & size);
    final from = alignment.inscribe(sized.source, src);
    canvas
      ..translate(dest.left - from.left * scale, dest.top - from.top * scale)
      ..scale(scale);

    final warped = _warp();
    _mesh(canvas, rig.halo, warped);
    _mesh(canvas, formal ? rig.suit : rig.base, warped);

    void patch(int row0, int cell, Rect at, double alpha) =>
        _patch(canvas, warped, row0, cell, at, alpha);

    // Ağız: önce ızgaranın dört komşusu, sonra özel şekiller.
    final o = pose.open.clamp(0.0, 1.0);
    var i = 0;
    while (i < _openSteps.length - 2 && o > _openSteps[i + 1]) {
      i++;
    }
    final fo = ((o - _openSteps[i]) / (_openSteps[i + 1] - _openSteps[i]))
        .clamp(0.0, 1.0);
    final side = pose.width >= 0 ? 'w' : 'r';
    final fw = pose.width.abs().clamp(0.0, 1.0);
    var base = 1.0;
    final layers = <(String, double)>[];
    void add(String name, int step, double weight) {
      if (step == 0 || weight < 0.01) return;
      layers.add(('$name$step', weight));
      base -= weight;
    }

    add('n', i, (1 - fo) * (1 - fw));
    add(side, i, (1 - fo) * fw);
    add('n', i + 1, fo * (1 - fw));
    add(side, i + 1, fo * fw);
    var sum = max(base, 0.0);
    for (final (name, weight) in layers) {
      sum += weight;
      patch(0, _mouthCells.indexOf(name), rig.mouth, weight / sum);
    }
    patch(0, 2, rig.mouth, pose.grin);
    patch(0, 1, rig.mouth, pose.bite);
    patch(0, 0, rig.mouth, pose.closed);

    patch(1, 4, rig.eyes, pose.up);
    // Göz kapağı dört ara kareden geçer. Karelerde yalnızca kapağın değişen
    // yeri dolu, gerisi saydam olduğu için kırparken yüz ve saç oynamaz.
    final lid = pose.lid * 4;
    if (lid > 0.02) {
      final k = min(lid.floor(), 3);
      if (k > 0) patch(1, k - 1, rig.eyes, 1);
      patch(1, k, rig.eyes, lid - k);
    }
  }

  Float32List _warp() {
    final n = rig.depth.length;
    final out = Float32List(n * 2);
    const rad = pi / 180;
    final ay = pose.yaw * rad, ax = pose.pitch * rad, az = pose.roll * rad;
    var k = 0;
    for (var gy = 0; gy <= rig.gy; gy++) {
      for (var gx = 0; gx <= rig.gx; gx++, k++) {
        final px = rig.w * gx / rig.gx, py = rig.h * gy / rig.gy;
        final z = rig.depth[k], w = rig.head[k];
        final near = rig.dist - z;
        var x = (px - rig.pivot.dx) / rig.focal * near;
        var y = (py - rig.pivot.dy) / rig.focal * near;
        // Boyundan uzaklaştıkça artan küçük açılar.
        final cy = cos(ay * w), sy = sin(ay * w);
        var zz = z;
        final x1 = x * cy + zz * sy;
        zz = -x * sy + zz * cy;
        x = x1;
        final cx = cos(ax * w), sx = sin(ax * w);
        final y1 = y * cx + zz * sx;
        zz = -y * sx + zz * cx;
        y = y1;
        final cz = cos(az * w), sz = sin(az * w);
        final x2 = x * cz - y * sz;
        y = x * sz + y * cz;
        x = x2;
        y -= pose.breath * (0.10 + 0.05 * w);
        final f = rig.focal / (rig.dist - zz);
        out[k * 2] = rig.pivot.dx + x * f;
        out[k * 2 + 1] = rig.pivot.dy + y * f;
      }
    }
    return out;
  }

  static final _indexCache = <int, Uint16List>{};
  static Uint16List _indices(int gx, int gy) =>
      _indexCache[gx * 1000 + gy] ??= Uint16List.fromList([
        for (var y = 0; y < gy; y++)
          for (var x = 0; x < gx; x++) ...[
            y * (gx + 1) + x,
            y * (gx + 1) + x + 1,
            (y + 1) * (gx + 1) + x,
            y * (gx + 1) + x + 1,
            (y + 1) * (gx + 1) + x + 1,
            (y + 1) * (gx + 1) + x,
          ],
      ]);

  void _draw(
    Canvas canvas,
    ui.Image image,
    Float32List positions,
    Float32List texture,
    int gx,
    int gy,
    double alpha,
  ) {
    final color = ((alpha * 255).round() << 24) | (_white & 0x00FFFFFF);
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      colors: Int32List(positions.length ~/ 2)
        ..fillRange(0, positions.length ~/ 2, color),
      indices: _indices(gx, gy),
    );
    canvas.drawVertices(
      vertices,
      BlendMode.modulate,
      Paint()
        ..shader = ui.ImageShader(
          image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        ),
    );
    vertices.dispose();
  }

  void _mesh(Canvas canvas, ui.Image image, Float32List warped) {
    final texture = Float32List(warped.length);
    final sx = image.width / rig.gx, sy = image.height / rig.gy;
    var k = 0;
    for (var y = 0; y <= rig.gy; y++) {
      for (var x = 0; x <= rig.gx; x++, k += 2) {
        texture[k] = x * sx;
        texture[k + 1] = y * sy;
      }
    }
    _draw(canvas, image, warped, texture, rig.gx, rig.gy, 1);
  }

  /// Portredeki bir noktanın bükülmüş ızgaradaki yeri.
  Offset _place(Float32List warped, double px, double py) {
    final fx = px / rig.w * rig.gx, fy = py / rig.h * rig.gy;
    final x = min(fx.floor(), rig.gx - 1), y = min(fy.floor(), rig.gy - 1);
    final u = fx - x, v = fy - y;
    Offset p(int ix, int iy) {
      final k = (iy * (rig.gx + 1) + ix) * 2;
      return Offset(warped[k], warped[k + 1]);
    }

    // Üçgen bölünmesi _indices ile aynı olmalı, yoksa kenarlar oynar.
    return u + v <= 1
        ? p(x, y) * (1 - u - v) + p(x + 1, y) * u + p(x, y + 1) * v
        : p(x + 1, y + 1) * (u + v - 1) +
              p(x + 1, y) * (1 - v) +
              p(x, y + 1) * (1 - u);
  }

  /// Atlasın üst bölümünde 4 sütunlu ağızlar, altında gözler durur.
  void _patch(
    Canvas canvas,
    Float32List warped,
    int section,
    int cell,
    Rect at,
    double alpha,
  ) {
    if (alpha < 0.01) return;
    const gx = 18, gy = 14;
    final column = cell % 4, row = cell ~/ 4;
    // Göz hücreleri de ağız hücrelerinin sütunlarına yerleştirilmiştir.
    final left = column * rig.mouth.width;
    final top = (section == 0 ? 0 : 4 * rig.mouth.height) + row * at.height;
    final positions = Float32List((gx + 1) * (gy + 1) * 2);
    final texture = Float32List(positions.length);
    var k = 0;
    for (var y = 0; y <= gy; y++) {
      for (var x = 0; x <= gx; x++, k += 2) {
        final dx = at.width * x / gx, dy = at.height * y / gy;
        final p = _place(warped, at.left + dx, at.top + dy);
        positions[k] = p.dx;
        positions[k + 1] = p.dy;
        texture[k] = left + dx;
        texture[k + 1] = top + dy;
      }
    }
    _draw(canvas, rig.atlas, positions, texture, gx, gy, alpha.clamp(0, 1));
  }

  @override
  bool shouldRepaint(_StellaPainter old) =>
      old.crop != crop || old.formal != formal || old.rig != rig;
}
