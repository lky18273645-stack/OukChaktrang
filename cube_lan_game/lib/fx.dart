import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'models.dart';

/// Tiny synthesizer so the game needs no audio asset files.
class Synth {
  static const int rate = 22050;

  static Uint8List wav(List<double> samples) {
    final n = samples.length;
    final data = ByteData(44 + n * 2);
    void str(int off, String s) {
      for (int i = 0; i < s.length; i++) {
        data.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    data.setUint32(4, 36 + n * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, rate, Endian.little);
    data.setUint32(28, rate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    str(36, 'data');
    data.setUint32(40, n * 2, Endian.little);
    for (int i = 0; i < n; i++) {
      final v = samples[i].clamp(-1.0, 1.0).toDouble();
      data.setInt16(44 + i * 2, (v * 32767).round(), Endian.little);
    }
    return data.buffer.asUint8List();
  }

  /// shape 0 = soft sine, 1 = saw
  static List<double> tone(double f, double dur, {double vol = 0.5, int shape = 0}) {
    final n = (rate * dur).round();
    final out = List<double>.filled(n, 0.0);
    for (int i = 0; i < n; i++) {
      final t = i / rate;
      double v;
      if (shape == 1) {
        v = 2 * ((t * f) % 1.0) - 1;
      } else {
        v = sin(2 * pi * f * t) + 0.25 * sin(4 * pi * f * t);
      }
      final attack = min(1.0, i / (rate * 0.008));
      final release = pow(1 - i / n, 1.4).toDouble();
      out[i] = v * attack * release * vol;
    }
    return out;
  }

  static List<double> noise(double dur, {double vol = 0.5}) {
    final r = Random(7);
    final n = (rate * dur).round();
    final out = List<double>.filled(n, 0.0);
    double prev = 0;
    for (int i = 0; i < n; i++) {
      final raw = r.nextDouble() * 2 - 1;
      prev = prev * 0.6 + raw * 0.4;
      out[i] = prev * pow(1 - i / n, 2.2).toDouble() * vol;
    }
    return out;
  }

  static List<double> seq(List<List<double>> parts) {
    final out = <double>[];
    for (final p in parts) {
      out.addAll(p);
    }
    return out;
  }

  static void addAt(List<double> dst, List<double> src, int off) {
    for (int i = 0; i < src.length && off + i < dst.length; i++) {
      dst[off + i] += src[i];
    }
  }

  static List<double> music() {
    const beat = 0.22;
    const a = [
      523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 698.46,
      523.25, 659.25, 783.99, 1046.5, 880.0, 783.99, 659.25, 587.33,
    ];
    final mel = <double>[...a, ...a.reversed];
    const bass = [130.81, 130.81, 146.83, 174.61, 130.81, 164.81, 146.83, 196.0];
    final n = (mel.length * beat * rate).round();
    final out = List<double>.filled(n, 0.0);
    for (int i = 0; i < mel.length; i++) {
      addAt(out, tone(mel[i], beat * 0.9, vol: 0.16), (i * beat * rate).round());
      if (i % 4 == 0) {
        addAt(out, tone(bass[(i ~/ 4) % bass.length], beat * 3.8, vol: 0.22),
            (i * beat * rate).round());
      }
    }
    return out;
  }
}

class AudioFx {
  AudioFx._();
  static final AudioFx I = AudioFx._();

  final Map<String, Uint8List> _bank = {};
  final List<AudioPlayer> _pool = [];
  int _next = 0;
  AudioPlayer? _music;
  bool ready = false;

  Future<void> init() async {
    try {
      _bank['tap'] = Synth.wav(Synth.tone(988, 0.05, vol: 0.35));
      _bank['wrong'] = Synth.wav(Synth.tone(140, 0.22, vol: 0.45, shape: 1));
      _bank['count'] = Synth.wav(Synth.tone(660, 0.12, vol: 0.4));
      _bank['go'] = Synth.wav(Synth.tone(990, 0.35, vol: 0.45));
      _bank['pop'] = Synth.wav(Synth.noise(0.38, vol: 0.55));
      _bank['roundwin'] = Synth.wav(Synth.seq([
        Synth.tone(523.25, 0.12, vol: 0.4),
        Synth.tone(659.25, 0.12, vol: 0.4),
        Synth.tone(783.99, 0.12, vol: 0.4),
        Synth.tone(1046.5, 0.45, vol: 0.45),
      ]));
      _bank['roundlose'] = Synth.wav(Synth.seq([
        Synth.tone(392.0, 0.15, vol: 0.35),
        Synth.tone(329.63, 0.15, vol: 0.35),
        Synth.tone(261.63, 0.4, vol: 0.35),
      ]));
      _bank['fanfare'] = Synth.wav(Synth.seq([
        Synth.tone(392.0, 0.14, vol: 0.45),
        Synth.tone(392.0, 0.14, vol: 0.45),
        Synth.tone(392.0, 0.14, vol: 0.45),
        Synth.tone(523.25, 0.5, vol: 0.5),
        Synth.tone(440.0, 0.14, vol: 0.45),
        Synth.tone(523.25, 0.14, vol: 0.45),
        Synth.tone(659.25, 0.9, vol: 0.5),
      ]));
      _bank['music'] = Synth.wav(Synth.music());

      final ctx = AudioContext(
        android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
      );
      for (int i = 0; i < 5; i++) {
        final p = AudioPlayer();
        await p.setReleaseMode(ReleaseMode.stop);
        try {
          await p.setAudioContext(ctx);
        } catch (_) {}
        _pool.add(p);
      }
      ready = true;
    } catch (_) {
      ready = false;
    }
  }

  void play(String name) {
    if (!ready) return;
    final v = Settings.I.sfx;
    if (v <= 0.01) return;
    final b = _bank[name];
    if (b == null || _pool.isEmpty) return;
    final p = _pool[_next];
    _next = (_next + 1) % _pool.length;
    _go(p, b, v);
  }

  Future<void> _go(AudioPlayer p, Uint8List b, double v) async {
    try {
      await p.setVolume(v);
      await p.play(BytesSource(b));
    } catch (_) {}
  }

  Future<void> startMusic() async {
    if (!ready || _music != null) return;
    try {
      final m = AudioPlayer();
      _music = m;
      try {
        await m.setAudioContext(AudioContext(
          android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
        ));
      } catch (_) {}
      await m.setReleaseMode(ReleaseMode.loop);
      await m.setVolume(Settings.I.music);
      await m.play(BytesSource(_bank['music']!));
    } catch (_) {}
  }

  Future<void> setMusicVolume(double v) async {
    try {
      await _music?.setVolume(v);
    } catch (_) {}
  }
}

class _Particle {
  double x, y, vx, vy, life, maxLife, size;
  Color color;
  _Particle(this.x, this.y, this.vx, this.vy, this.maxLife, this.color, this.size)
      : life = maxLife;
}

/// Colorful fireworks particle overlay. Never intercepts touches.
class FireworksOverlay extends StatefulWidget {
  final double interval;
  final bool sound;
  const FireworksOverlay({super.key, this.interval = 0.55, this.sound = true});

  @override
  State<FireworksOverlay> createState() => _FireworksOverlayState();
}

class _FireworksOverlayState extends State<FireworksOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<_Particle> _ps = [];
  final Random _r = Random();
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);
  Duration _last = Duration.zero;
  double _acc = 10;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _burst() {
    if (_size.width < 10) return;
    final cx = _size.width * (0.15 + _r.nextDouble() * 0.7);
    final cy = _size.height * (0.12 + _r.nextDouble() * 0.38);
    final hue = _r.nextDouble() * 360;
    for (int i = 0; i < 42; i++) {
      final ang = _r.nextDouble() * 2 * pi;
      final sp = 60 + _r.nextDouble() * 170;
      final col = HSVColor.fromAHSV(1, (hue + _r.nextDouble() * 60) % 360, 0.85, 1).toColor();
      _ps.add(_Particle(cx, cy, cos(ang) * sp, sin(ang) * sp, 0.9 + _r.nextDouble() * 0.7,
          col, 2 + _r.nextDouble() * 2.2));
    }
    if (widget.sound) AudioFx.I.play('pop');
  }

  void _onTick(Duration d) {
    var dt = (d - _last).inMicroseconds / 1e6;
    _last = d;
    if (dt > 0.05) dt = 0.05;
    _acc += dt;
    if (_acc >= widget.interval && _ps.length < 500) {
      _acc = 0;
      _burst();
    }
    for (final p in _ps) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 130 * dt;
      p.vx *= 0.992;
      p.life -= dt;
    }
    _ps.removeWhere((p) => p.life <= 0);
    _tick.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        _size = Size(c.maxWidth, c.maxHeight);
        return CustomPaint(
          size: _size,
          painter: _FwPainter(_ps, _tick),
        );
      }),
    );
  }
}

class _FwPainter extends CustomPainter {
  final List<_Particle> ps;
  _FwPainter(this.ps, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in ps) {
      final a = (p.life / p.maxLife).clamp(0.0, 1.0).toDouble();
      paint.color = p.color.withAlpha((a * 255).round());
      canvas.drawCircle(Offset(p.x, p.y), p.size * (0.5 + a * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FwPainter old) => true;
}
