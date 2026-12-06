import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'models.dart';

class Move {
  final int axis, layer, dir;
  const Move(this.axis, this.layer, this.dir);
  Move get inverse => Move(axis, layer, -dir);
}

const List<double> _ident = [1, 0, 0, 0, 1, 0, 0, 0, 1];

List<double> _mulM(List<double> a, List<double> b) {
  final r = List<double>.filled(9, 0);
  for (int i = 0; i < 3; i++) {
    for (int j = 0; j < 3; j++) {
      double s = 0;
      for (int k = 0; k < 3; k++) {
        s += a[i * 3 + k] * b[k * 3 + j];
      }
      r[i * 3 + j] = s;
    }
  }
  return r;
}

List<double> _mulV(List<double> m, List<double> v) => [
      m[0] * v[0] + m[1] * v[1] + m[2] * v[2],
      m[3] * v[0] + m[4] * v[1] + m[5] * v[2],
      m[6] * v[0] + m[7] * v[1] + m[8] * v[2],
    ];

List<double> _rot(int axis, double ang) {
  final c = cos(ang), s = sin(ang);
  switch (axis) {
    case 0:
      return [1, 0, 0, 0, c, -s, 0, s, c];
    case 1:
      return [c, 0, s, 0, 1, 0, -s, 0, c];
    default:
      return [c, -s, 0, s, c, 0, 0, 0, 1];
  }
}

// Face order: +x, -x, +y, -y, +z, -z
const List<List<int>> _faceRgb = [
  [214, 40, 40], // red
  [255, 128, 20], // orange
  [245, 245, 245], // white
  [255, 214, 10], // yellow
  [30, 170, 70], // green
  [30, 100, 220], // blue
];

class Cubie {
  List<double> pos;
  List<double> rot;
  final List<List<int>?> stickers;
  Cubie(this.pos, this.rot, this.stickers);
}

class CubeModel {
  final List<Cubie> cubies = [];
  CubeModel() {
    reset();
  }

  void reset() {
    cubies.clear();
    for (int x = -1; x <= 1; x++) {
      for (int y = -1; y <= 1; y++) {
        for (int z = -1; z <= 1; z++) {
          final p = [x, y, z];
          final st = <List<int>?>[];
          for (int f = 0; f < 6; f++) {
            final ax = f ~/ 2;
            final sg = f.isEven ? 1 : -1;
            st.add(p[ax] == sg ? _faceRgb[f] : null);
          }
          cubies.add(Cubie(
            [x.toDouble(), y.toDouble(), z.toDouble()],
            List<double>.from(_ident),
            st,
          ));
        }
      }
    }
  }

  void apply(Move m) {
    final r = _rot(m.axis, m.dir * pi / 2);
    for (final c in cubies) {
      if (c.pos[m.axis].round() == m.layer) {
        c.pos = _mulV(r, c.pos).map((e) => e.roundToDouble()).toList();
        c.rot = _mulM(r, c.rot).map((e) => e.roundToDouble()).toList();
      }
    }
  }
}

class CubeController extends ChangeNotifier {
  final CubeModel model = CubeModel();
  final List<Move> scramble = [];
  final List<Move> _queue = [];
  Move? anim;
  double animT = 0;
  int solved = 0;
  double yaw = -0.65;
  double pitch = 0.5;

  bool get isSolved => solved >= scramble.length && anim == null && _queue.isEmpty;

  void reset(Random rnd, int n) {
    model.reset();
    scramble.clear();
    _queue.clear();
    anim = null;
    animT = 0;
    solved = 0;
    Move? last;
    while (scramble.length < n) {
      final m = Move(rnd.nextInt(3), rnd.nextBool() ? 1 : -1, rnd.nextBool() ? 1 : -1);
      if (last != null && last.axis == m.axis && last.layer == m.layer && last.dir == -m.dir) {
        continue;
      }
      scramble.add(m);
      model.apply(m);
      last = m;
    }
    notifyListeners();
  }

  void solveStep() {
    if (solved >= scramble.length) return;
    _queue.add(scramble[scramble.length - 1 - solved].inverse);
    solved++;
  }

  void rotateView(double dx, double dy) {
    yaw += dx * 0.01;
    pitch = (pitch + dy * 0.01).clamp(-1.35, 1.35).toDouble();
    notifyListeners();
  }

  bool tick(double dt) {
    bool changed = false;
    if (anim == null && _queue.isNotEmpty) {
      anim = _queue.removeAt(0);
      animT = 0;
      changed = true;
    }
    if (anim != null) {
      final dur = 0.2 / (1 + _queue.length * 0.8);
      animT += dt / dur;
      changed = true;
      if (animT >= 1) {
        model.apply(anim!);
        anim = null;
        animT = 0;
        if (_queue.isNotEmpty) anim = _queue.removeAt(0);
      }
    }
    if (changed) notifyListeners();
    return changed;
  }
}

class _Face {
  final List<Offset> pts;
  final List<Offset> inner;
  final double depth;
  final List<int>? sticker;
  final double diff;
  _Face(this.pts, this.inner, this.depth, this.sticker, this.diff);
}

class CubePainter extends CustomPainter {
  final CubeController ctrl;
  CubePainter(this.ctrl) : super(repaint: ctrl);

  static const double camD = 10.0;
  static const double _lx = -0.35, _ly = 0.75, _lz = 0.55;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height / 2;
    final s = min(size.width, size.height) / 5.0;
    final f = camD * s;
    Offset proj(List<double> v) {
      final k = f / (camD - v[2]);
      return Offset(cx + v[0] * k, cy - v[1] * k);
    }

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + 2.35 * s), width: 3.8 * s, height: 0.8 * s),
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.3),
    );

    final view = _mulM(_rot(0, ctrl.pitch), _rot(1, ctrl.yaw));
    final anim = ctrl.anim;
    List<double> ra = _ident;
    if (anim != null) {
      final t = ctrl.animT.clamp(0.0, 1.0).toDouble();
      final e = t * t * (3 - 2 * t);
      ra = _rot(anim.axis, anim.dir * pi / 2 * e);
    }

    const h = 0.48;
    const corners = [
      [1.0, 1.0],
      [-1.0, 1.0],
      [-1.0, -1.0],
      [1.0, -1.0],
    ];
    final faces = <_Face>[];

    for (final c in ctrl.model.cubies) {
      final inLayer = anim != null && c.pos[anim.axis].round() == anim.layer;
      List<double> tf(List<double> p) {
        var w = _mulV(c.rot, p);
        w = [w[0] + c.pos[0], w[1] + c.pos[1], w[2] + c.pos[2]];
        if (inLayer) w = _mulV(ra, w);
        return _mulV(view, w);
      }

      for (int fi = 0; fi < 6; fi++) {
        final ax = fi ~/ 2;
        final sg = fi.isEven ? 1.0 : -1.0;
        final nl = [0.0, 0.0, 0.0];
        nl[ax] = sg;
        final cl = [0.0, 0.0, 0.0];
        cl[ax] = sg * h;
        final wc = tf(cl);
        var wn = _mulV(c.rot, nl);
        if (inLayer) wn = _mulV(ra, wn);
        wn = _mulV(view, wn);
        final vis = (-wc[0]) * wn[0] + (-wc[1]) * wn[1] + (camD - wc[2]) * wn[2];
        if (vis <= 0) continue;

        final u = (ax + 1) % 3, v = (ax + 2) % 3;
        final st = c.stickers[fi];
        final pts = <Offset>[];
        final inner = <Offset>[];
        double zsum = 0;
        for (final q in corners) {
          final p = [0.0, 0.0, 0.0];
          p[ax] = sg * h;
          p[u] = q[0] * h;
          p[v] = q[1] * h;
          final w = tf(p);
          zsum += w[2];
          pts.add(proj(w));
          if (st != null) {
            final p2 = [0.0, 0.0, 0.0];
            p2[ax] = sg * h;
            p2[u] = q[0] * h * 0.82;
            p2[v] = q[1] * h * 0.82;
            inner.add(proj(tf(p2)));
          }
        }
        final diff = max(0.0, wn[0] * _lx + wn[1] * _ly + wn[2] * _lz);
        faces.add(_Face(pts, inner, zsum / 4, st, diff));
      }
    }

    faces.sort((a, b) => a.depth.compareTo(b.depth));

    final bodyFill = Paint()..style = PaintingStyle.fill;
    final stFill = Paint()..style = PaintingStyle.fill;
    final stStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = s * 0.07;
    final gloss = Paint()..style = PaintingStyle.fill;

    Path poly(List<Offset> pts) {
      final path = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      return path..close();
    }

    for (final fc in faces) {
      final k = 0.55 + 0.45 * fc.diff;
      final b = (22 * k).round();
      bodyFill.color = Color.fromARGB(255, b, b, b + 4);
      canvas.drawPath(poly(fc.pts), bodyFill);
      final st = fc.sticker;
      if (st != null) {
        final col = Color.fromARGB(
          255,
          (st[0] * k).round().clamp(0, 255),
          (st[1] * k).round().clamp(0, 255),
          (st[2] * k).round().clamp(0, 255),
        );
        stFill.color = col;
        stStroke.color = col;
        final path = poly(fc.inner);
        canvas.drawPath(path, stFill);
        canvas.drawPath(path, stStroke);
        if (fc.diff > 0.55) {
          gloss.color = Color.fromARGB(((fc.diff - 0.55) * 140).round().clamp(0, 90), 255, 255, 255);
          canvas.drawPath(path, gloss);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CubePainter old) => old.ctrl != ctrl;
}

class CubeView extends StatefulWidget {
  final CubeController controller;
  const CubeView({super.key, required this.controller});

  @override
  State<CubeView> createState() => _CubeViewState();
}

class _CubeViewState extends State<CubeView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _acc = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration d) {
    final dt = (d - _last).inMicroseconds / 1e6;
    _last = d;
    _acc += dt.clamp(0.0, 0.1).toDouble();
    final interval = 1.0 / Settings.I.fps;
    if (_acc >= interval - 0.002) {
      widget.controller.tick(_acc);
      _acc = 0;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (d) => widget.controller.rotateView(d.delta.dx, d.delta.dy),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: CubePainter(widget.controller),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
