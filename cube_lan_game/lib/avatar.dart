import 'dart:math';
import 'package:flutter/material.dart';
import 'models.dart';

class AvatarPainter extends CustomPainter {
  final Avatar a;
  final bool bust;
  final bool trophy;
  final int medal; // 0 none, 1 gold, 2 silver, 3 bronze
  AvatarPainter(this.a, {this.bust = false, this.trophy = false, this.medal = 0});

  static const Color _gold = Color(0xFFFFC107);
  static const Color _hair = Color(0xFF2B1B10);

  Paint _fill(Color c) => Paint()..color = c;
  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final vh = bust ? 90.0 : 160.0;
    canvas.save();
    canvas.scale(size.width / 120, size.height / vh);
    canvas.translate(10, 0);

    final skin = AvatarData.skins[a.skin];
    final main = AvatarData.outfitMain[a.outfit];
    final alt = AvatarData.outfitAlt[a.outfit];
    final pants = Color.lerp(main, Colors.black, 0.55)!;

    // legs + shoes
    canvas.drawRRect(RRect.fromLTRBR(32, 105, 47, 148, const Radius.circular(4)), _fill(pants));
    canvas.drawRRect(RRect.fromLTRBR(53, 105, 68, 148, const Radius.circular(4)), _fill(pants));
    final shoe = AvatarData.shoeColors[a.shoes];
    canvas.drawRRect(RRect.fromLTRBR(27, 145, 49, 158, const Radius.circular(6)), _fill(shoe));
    canvas.drawRRect(RRect.fromLTRBR(51, 145, 73, 158, const Radius.circular(6)), _fill(shoe));
    canvas.drawRect(Rect.fromLTWH(27, 154, 22, 2.5), _fill(const Color(0x33000000)));
    canvas.drawRect(Rect.fromLTWH(51, 154, 22, 2.5), _fill(const Color(0x33000000)));

    // left arm
    canvas.drawRRect(RRect.fromLTRBR(12, 60, 26, 98, const Radius.circular(6)), _fill(main));
    canvas.drawCircle(const Offset(19, 102), 6, _fill(skin));

    // torso
    canvas.drawRRect(RRect.fromLTRBR(25, 58, 75, 112, const Radius.circular(8)), _fill(main));
    if (a.outfit.isOdd) {
      canvas.drawRect(Rect.fromLTWH(48.5, 62, 3, 50), _fill(alt));
      canvas.drawRRect(RRect.fromLTRBR(30, 94, 70, 108, const Radius.circular(4)),
          _fill(Color.lerp(main, Colors.black, 0.15)!));
    } else {
      final v = Path()
        ..moveTo(42, 58)
        ..lineTo(58, 58)
        ..lineTo(50, 70)
        ..close();
      canvas.drawPath(v, _fill(skin));
      canvas.drawRect(Rect.fromLTWH(25, 82, 50, 5), _fill(alt));
    }

    // right arm
    if (trophy) {
      canvas.drawLine(const Offset(78, 66), const Offset(96, 42), _stroke(main, 14));
      canvas.drawCircle(const Offset(96, 38), 7, _fill(skin));
      _drawTrophy(canvas, 96, 36);
    } else {
      canvas.drawRRect(RRect.fromLTRBR(74, 60, 88, 98, const Radius.circular(6)), _fill(main));
      canvas.drawCircle(const Offset(81, 102), 6, _fill(skin));
    }

    // chain
    if (a.chain == 1) {
      final p = Path()
        ..moveTo(38, 60)
        ..quadraticBezierTo(50, 84, 62, 60);
      canvas.drawPath(p, _stroke(_gold, 3.2));
      canvas.drawCircle(const Offset(50, 72), 4.5, _fill(_gold));
      canvas.drawCircle(const Offset(50, 72), 2, _fill(const Color(0xFFFFE082)));
    }

    // medal
    if (medal > 0) {
      final mc = medal == 1
          ? _gold
          : (medal == 2 ? const Color(0xFFC9CED6) : const Color(0xFFCD7F32));
      final rib = Path()
        ..moveTo(40, 58)
        ..lineTo(50, 80)
        ..lineTo(60, 58);
      canvas.drawPath(rib, _stroke(const Color(0xFFE53935), 4));
      canvas.drawCircle(const Offset(50, 88), 9, _fill(mc));
      canvas.drawCircle(const Offset(50, 88), 6, _stroke(const Color(0x55000000), 1.4));
      canvas.drawCircle(const Offset(47, 85), 2, _fill(const Color(0x77FFFFFF)));
    }

    // head
    canvas.drawCircle(const Offset(26, 38), 4.5, _fill(skin));
    canvas.drawCircle(const Offset(74, 38), 4.5, _fill(skin));
    canvas.drawCircle(const Offset(50, 36), 24, _fill(skin));
    // hair band
    canvas.drawArc(Rect.fromCircle(center: const Offset(50, 36), radius: 24.5), pi, pi, true,
        _fill(_hair));
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 40), width: 42, height: 30), _fill(skin));

    // eyes
    if (a.eyewear != 1) {
      canvas.drawCircle(const Offset(41, 37), 2.4, _fill(const Color(0xFF1A1A1A)));
      canvas.drawCircle(const Offset(59, 37), 2.4, _fill(const Color(0xFF1A1A1A)));
    }
    canvas.drawLine(const Offset(37, 31), const Offset(45, 30), _stroke(_hair, 1.6));
    canvas.drawLine(const Offset(55, 30), const Offset(63, 31), _stroke(_hair, 1.6));

    // facial hair
    if (a.facial == 2) {
      final b = Path()
        ..moveTo(27, 40)
        ..cubicTo(28, 68, 72, 68, 73, 40)
        ..lineTo(66, 43)
        ..quadraticBezierTo(50, 52, 34, 43)
        ..close();
      canvas.drawPath(b, _fill(_hair));
    } else if (a.facial == 3) {
      canvas.drawOval(Rect.fromCenter(center: const Offset(50, 54), width: 11, height: 11), _fill(_hair));
    }

    // mouth
    canvas.drawArc(Rect.fromCenter(center: const Offset(50, 46), width: 14, height: 9), 0.2,
        pi - 0.4, false, _stroke(a.facial == 2 ? const Color(0xFFEFEFEF) : const Color(0xFF7A2E2E), 1.8));

    if (a.facial == 1) {
      canvas.drawOval(Rect.fromCenter(center: const Offset(44.5, 43), width: 11, height: 5), _fill(_hair));
      canvas.drawOval(Rect.fromCenter(center: const Offset(55.5, 43), width: 11, height: 5), _fill(_hair));
    }

    // eyewear
    if (a.eyewear == 1) {
      canvas.drawRRect(RRect.fromLTRBR(33, 31, 48, 42, const Radius.circular(3.5)),
          _fill(const Color(0xFF0D0D0D)));
      canvas.drawRRect(RRect.fromLTRBR(52, 31, 67, 42, const Radius.circular(3.5)),
          _fill(const Color(0xFF0D0D0D)));
      canvas.drawLine(const Offset(48, 34), const Offset(52, 34), _stroke(const Color(0xFF0D0D0D), 2));
      canvas.drawLine(const Offset(36, 33.5), const Offset(40, 33.5), _stroke(const Color(0x88FFFFFF), 1.2));
    } else if (a.eyewear == 2) {
      canvas.drawCircle(const Offset(41, 37), 7, _stroke(_gold, 2));
      canvas.drawCircle(const Offset(59, 37), 7, _stroke(_gold, 2));
      canvas.drawLine(const Offset(48, 36), const Offset(52, 36), _stroke(_gold, 2));
    }

    // cigar / cigarette
    if (a.extra == 1) {
      canvas.drawLine(const Offset(52, 48), const Offset(70, 43), _stroke(const Color(0xFF6D4C41), 4));
      canvas.drawCircle(const Offset(71, 42.8), 2.4, _fill(const Color(0xFFFF6D00)));
      canvas.drawCircle(const Offset(75, 36), 2.5, _fill(const Color(0x66CCCCCC)));
      canvas.drawCircle(const Offset(78, 29), 3.6, _fill(const Color(0x44CCCCCC)));
    } else if (a.extra == 2) {
      canvas.drawLine(const Offset(52, 48), const Offset(68, 46), _stroke(Colors.white, 2.2));
      canvas.drawCircle(const Offset(69, 45.8), 1.5, _fill(const Color(0xFFFF6D00)));
      canvas.drawCircle(const Offset(72, 39), 2.2, _fill(const Color(0x66CCCCCC)));
      canvas.drawCircle(const Offset(75, 33), 3.2, _fill(const Color(0x44CCCCCC)));
    }

    // hats
    switch (a.hat) {
      case 1: // cap
        canvas.drawArc(Rect.fromCircle(center: const Offset(50, 34), radius: 25), pi, pi, true,
            _fill(const Color(0xFFE63946)));
        canvas.drawRRect(RRect.fromLTRBR(44, 29, 80, 35, const Radius.circular(3)),
            _fill(const Color(0xFFB71C2B)));
        break;
      case 2: // crown
        final c = Path()
          ..moveTo(30, 22)
          ..lineTo(30, 5)
          ..lineTo(40, 14)
          ..lineTo(50, 1)
          ..lineTo(60, 14)
          ..lineTo(70, 5)
          ..lineTo(70, 22)
          ..close();
        canvas.drawPath(c, _fill(_gold));
        canvas.drawRect(Rect.fromLTWH(30, 17, 40, 6), _fill(const Color(0xFFFFA000)));
        canvas.drawCircle(const Offset(50, 11), 2.4, _fill(const Color(0xFFE53935)));
        canvas.drawCircle(const Offset(38, 20), 1.8, _fill(const Color(0xFF42A5F5)));
        canvas.drawCircle(const Offset(62, 20), 1.8, _fill(const Color(0xFF66BB6A)));
        break;
      case 3: // cowboy
        canvas.drawOval(Rect.fromCenter(center: const Offset(50, 22), width: 80, height: 12),
            _fill(const Color(0xFF8D5524)));
        canvas.drawRRect(RRect.fromLTRBR(35, 3, 65, 22, const Radius.circular(10)),
            _fill(const Color(0xFF8D5524)));
        canvas.drawRect(Rect.fromLTWH(35, 15, 30, 4), _fill(const Color(0xFF4E2F12)));
        break;
      case 4: // beanie
        canvas.drawArc(Rect.fromCircle(center: const Offset(50, 34), radius: 25.5), pi, pi, true,
            _fill(const Color(0xFF2A9D8F)));
        canvas.drawRRect(RRect.fromLTRBR(24, 22, 76, 30, const Radius.circular(4)),
            _fill(const Color(0xFF3CC2B2)));
        canvas.drawCircle(const Offset(50, 9), 5, _fill(Colors.white));
        break;
      case 5: // top hat
        canvas.drawRRect(RRect.fromLTRBR(26, 20, 74, 27, const Radius.circular(3)),
            _fill(const Color(0xFF111111)));
        canvas.drawRRect(RRect.fromLTRBR(36, 0, 64, 22, const Radius.circular(3)),
            _fill(const Color(0xFF1B1B1B)));
        canvas.drawRect(Rect.fromLTWH(36, 14, 28, 5), _fill(const Color(0xFFE63946)));
        break;
      default:
        break;
    }

    canvas.restore();
  }

  void _drawTrophy(Canvas canvas, double hx, double hy) {
    final cup = Path()
      ..moveTo(hx - 12, hy - 34)
      ..lineTo(hx + 12, hy - 34)
      ..quadraticBezierTo(hx + 12, hy - 12, hx, hy - 10)
      ..quadraticBezierTo(hx - 12, hy - 12, hx - 12, hy - 34)
      ..close();
    canvas.drawArc(Rect.fromCenter(center: Offset(hx - 13, hy - 26), width: 12, height: 14),
        pi / 2, pi, false, _stroke(_gold, 2.4));
    canvas.drawArc(Rect.fromCenter(center: Offset(hx + 13, hy - 26), width: 12, height: 14),
        -pi / 2, pi, false, _stroke(_gold, 2.4));
    canvas.drawPath(cup, _fill(_gold));
    canvas.drawPath(
        Path()
          ..moveTo(hx - 8, hy - 31)
          ..lineTo(hx - 5, hy - 31)
          ..quadraticBezierTo(hx - 5, hy - 18, hx - 3, hy - 15)
          ..quadraticBezierTo(hx - 8, hy - 18, hx - 8, hy - 31)
          ..close(),
        _fill(const Color(0x88FFFFFF)));
    canvas.drawRect(Rect.fromLTRB(hx - 2, hy - 10, hx + 2, hy - 3), _fill(const Color(0xFFFFA000)));
  }

  @override
  bool shouldRepaint(covariant AvatarPainter old) => true;
}

class AvatarView extends StatelessWidget {
  final Avatar avatar;
  final double width;
  final bool bust;
  final bool trophy;
  final int medal;
  const AvatarView({
    super.key,
    required this.avatar,
    this.width = 100,
    this.bust = false,
    this.trophy = false,
    this.medal = 0,
  });

  @override
  Widget build(BuildContext context) {
    final h = bust ? width * 90 / 120 : width * 160 / 120;
    return SizedBox(
      width: width,
      height: h,
      child: CustomPaint(painter: AvatarPainter(avatar, bust: bust, trophy: trophy, medal: medal)),
    );
  }
}

class _Cat {
  final String title;
  final List<String> labels;
  final List<Color>? swatches;
  final int Function(Avatar) get;
  final void Function(Avatar, int) set;
  _Cat(this.title, this.labels, this.get, this.set, {this.swatches});
}

class AvatarScreen extends StatefulWidget {
  const AvatarScreen({super.key});
  @override
  State<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<AvatarScreen> {
  late Avatar av;
  late final TextEditingController nameCtl;

  late final List<_Cat> cats = [
    _Cat('Skin', AvatarData.skinNames, (a) => a.skin, (a, v) => a.skin = v,
        swatches: AvatarData.skins),
    _Cat('Outfit', AvatarData.outfitNames, (a) => a.outfit, (a, v) => a.outfit = v,
        swatches: AvatarData.outfitMain),
    _Cat('Hat', AvatarData.hatNames, (a) => a.hat, (a, v) => a.hat = v),
    _Cat('Facial hair', AvatarData.facialNames, (a) => a.facial, (a, v) => a.facial = v),
    _Cat('Shoes', AvatarData.shoeNames, (a) => a.shoes, (a, v) => a.shoes = v,
        swatches: AvatarData.shoeColors),
    _Cat('Eyewear', AvatarData.eyewearNames, (a) => a.eyewear, (a, v) => a.eyewear = v),
    _Cat('Smoke', AvatarData.extraNames, (a) => a.extra, (a, v) => a.extra = v),
    _Cat('Chain', AvatarData.chainNames, (a) => a.chain, (a, v) => a.chain = v),
  ];

  @override
  void initState() {
    super.initState();
    av = Settings.I.avatar.copy();
    nameCtl = TextEditingController(text: Settings.I.name);
  }

  @override
  void dispose() {
    nameCtl.dispose();
    super.dispose();
  }

  void _save() {
    Settings.I.avatar = av.copy();
    final n = nameCtl.text.trim();
    Settings.I.name = n.isEmpty ? 'Player' : (n.length > 12 ? n.substring(0, 12) : n);
    Settings.I.save();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Avatar'), backgroundColor: Colors.transparent),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 210,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFF2B2F6B), Color(0xFF16183A)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Center(child: AvatarView(avatar: av, width: 140)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: nameCtl,
                maxLength: 12,
                decoration: const InputDecoration(
                  labelText: 'Player name',
                  counterText: '',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                children: [for (final c in cats) _catRow(c)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(onPressed: _save, child: const Text('Save', style: TextStyle(fontSize: 18))),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _catRow(_Cat c) {
    final cur = c.get(av);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
          const SizedBox(height: 4),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: c.labels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final sel = i == cur;
                return GestureDetector(
                  onTap: () => setState(() => c.set(av, i)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: sel ? const Color(0xFF5C6BFF) : const Color(0xFF23264F),
                      border: Border.all(color: sel ? Colors.white : Colors.transparent, width: 2),
                    ),
                    child: Row(
                      children: [
                        if (c.swatches != null) ...[
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: c.swatches![i],
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white54),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(c.labels[i]),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
