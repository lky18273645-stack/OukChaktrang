import 'dart:math';
import 'package:flutter/material.dart';
import 'avatar.dart';
import 'fx.dart';
import 'models.dart';

class PodiumEntry {
  final int rank;
  final String name;
  final Avatar avatar;
  final int wins;
  final double lpm;
  final bool left;
  final bool me;
  PodiumEntry(this.rank, this.name, this.avatar, this.wins, this.lpm, this.left, this.me);
}

class PodiumScreen extends StatefulWidget {
  final List<PodiumEntry> entries; // already sorted, rank 1 first
  final VoidCallback onExit;
  const PodiumScreen({super.key, required this.entries, required this.onExit});
  @override
  State<PodiumScreen> createState() => _PodiumScreenState();
}

class _PodiumScreenState extends State<PodiumScreen> with SingleTickerProviderStateMixin {
  late final AnimationController c;

  @override
  void initState() {
    super.initState();
    c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..forward();
    AudioFx.I.play('fanfare');
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  double _t(double a, double b, [Curve curve = Curves.easeOut]) =>
      Interval(a, min(b, 1.0), curve: curve).transform(c.value);

  PodiumEntry? _at(int rank) => widget.entries.length >= rank ? widget.entries[rank - 1] : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFF3B2A7A), Color(0xFF0E1030)],
            radius: 1.2,
            center: Alignment(0, -0.5),
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: FireworksOverlay(interval: 0.5)),
            SafeArea(
              child: AnimatedBuilder(
                animation: c,
                builder: (context, _) => Column(
                  children: [
                    Opacity(
                      opacity: _t(0, 0.1),
                      child: const Padding(
                        padding: EdgeInsets.only(top: 10, bottom: 4),
                        child: Text('FINAL RESULTS',
                            style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 3,
                                color: Color(0xFFFFC107))),
                      ),
                    ),
                    SizedBox(
                      height: 290,
                      child: LayoutBuilder(builder: (context, cons) {
                        final colW = cons.maxWidth / 3;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _col(_at(2), 2, colW, 72, _t(0.10, 0.25), _t(0.36, 0.50, Curves.bounceOut)),
                            _col(_at(1), 1, colW, 100, _t(0.20, 0.35), _t(0.42, 0.64, Curves.bounceOut)),
                            _col(_at(3), 3, colW, 50, _t(0.0, 0.15), _t(0.30, 0.44, Curves.bounceOut)),
                          ],
                        );
                      }),
                    ),
                    Expanded(child: _table()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                      child: Opacity(
                        opacity: _t(0.8, 0.95),
                        child: SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton(
                            onPressed: widget.onExit,
                            child: const Text('Back to Menu', style: TextStyle(fontSize: 18)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _col(PodiumEntry? p, int rank, double colW, double maxH, double plT, double avT) {
    final aw = min(96.0, colW * 0.82);
    final List<Color> colors = rank == 1
        ? const [Color(0xFFFFD54F), Color(0xFFFFA000)]
        : rank == 2
            ? const [Color(0xFFE6E9EF), Color(0xFF9AA3AF)]
            : const [Color(0xFFE0A070), Color(0xFF9A5B2E)];
    return SizedBox(
      width: colW,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (p != null)
            Opacity(
              opacity: min(1.0, avT * 4),
              child: Transform.translate(
                offset: Offset(0, -(1 - avT) * 260),
                child: AvatarView(
                  avatar: p.avatar,
                  width: aw,
                  trophy: rank == 1,
                  medal: rank == 2 ? 2 : (rank == 3 ? 3 : 0),
                ),
              ),
            ),
          SizedBox(
            height: maxH * plT,
            width: colW - 8,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: maxH,
                maxHeight: maxH,
                child: Container(
                  height: maxH,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$rank',
                          style: const TextStyle(
                              fontSize: 34, fontWeight: FontWeight.w900, color: Colors.black87)),
                      if (p != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _table() {
    final e = widget.entries;
    final tt = _t(0.62, 0.8);
    return Opacity(
      opacity: tt,
      child: Transform.translate(
        offset: Offset(0, (1 - tt) * 40),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xDD1A1D4A),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 8, 10, 4),
                child: Row(
                  children: [
                    SizedBox(width: 30, child: Text('#', style: TextStyle(color: Colors.white54))),
                    SizedBox(width: 34),
                    Expanded(child: Text('Player', style: TextStyle(color: Colors.white54))),
                    SizedBox(width: 42, child: Text('Wins', style: TextStyle(color: Colors.white54))),
                    SizedBox(
                        width: 76,
                        child: Text('Speed', textAlign: TextAlign.right, style: TextStyle(color: Colors.white54))),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: e.length,
                  itemBuilder: (_, i) {
                    final rt = _t(0.66 + i * 0.025, 0.76 + i * 0.025);
                    return Opacity(opacity: rt, child: _row(e[i]));
                  },
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('Speed = letters per minute (LPM)',
                    style: TextStyle(fontSize: 11, color: Colors.white38)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(PodiumEntry p) {
    final col = p.rank == 1
        ? const Color(0xFFFFC107)
        : p.rank == 2
            ? const Color(0xFFD5D9E0)
            : p.rank == 3
                ? const Color(0xFFE09A5B)
                : Colors.white;
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: p.me ? const Color(0x335C6BFF) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text('${p.rank}',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: col)),
          ),
          AvatarView(avatar: p.avatar, width: 30, bust: true),
          const SizedBox(width: 4),
          Expanded(
            child: Text(p.left ? '${p.name} (left)' : p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: p.me ? FontWeight.w800 : FontWeight.w500,
                    color: p.left ? Colors.white38 : Colors.white)),
          ),
          SizedBox(
              width: 42,
              child: Text('${p.wins}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          SizedBox(
            width: 76,
            child: Text('${p.lpm.round()} LPM',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 14, color: Color(0xFF8FE3FF))),
          ),
        ],
      ),
    );
  }
}
