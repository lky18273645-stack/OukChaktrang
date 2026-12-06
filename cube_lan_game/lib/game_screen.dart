import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'avatar.dart';
import 'cube3d.dart';
import 'fx.dart';
import 'game_logic.dart';
import 'models.dart';

class GameScreen extends StatefulWidget {
  final MatchController match;
  const GameScreen({super.key, required this.match});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final MatchController m;
  Timer? _clock;
  bool _leftDialog = false;

  @override
  void initState() {
    super.initState();
    m = widget.match;
    m.addListener(_onMatch);
    m.begin();
    _clock = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted && m.phase == Phase.playing) setState(() {});
    });
  }

  void _onMatch() {
    if (!mounted) return;
    setState(() {});
    if (m.opponentLeft && !_leftDialog) {
      _leftDialog = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Opponent left'),
          content: const Text('The other player disconnected.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
              child: const Text('Back to menu'),
            ),
          ],
        ),
      );
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    m.removeListener(_onMatch);
    m.dispose();
    super.dispose();
  }

  Future<void> _confirmQuit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quit game?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quit')),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  String _fmt(Duration d) {
    final s = d.inMilliseconds / 1000.0;
    return '${s.toStringAsFixed(1)}s';
  }

  @override
  Widget build(BuildContext context) {
    if (m.phase == Phase.matchOver) {
      final solo = m.isSolo;
      final winnerName = solo ? m.myName : (m.iWonMatch ? m.myName : m.oppName);
      final winnerAvatar = solo ? m.myAvatar : (m.iWonMatch ? m.myAvatar : m.oppAvatar);
      final sub = solo
          ? 'Cube solved in ${_fmt(m.soloTime)}'
          : 'Final score  ${m.myWins} - ${m.oppWins}';
      return VictoryScreen(
        winnerName: winnerName,
        winnerAvatar: winnerAvatar,
        iWon: solo || m.iWonMatch,
        subtitle: sub,
        onExit: () => Navigator.of(context).popUntil((r) => r.isFirst),
      );
    }

    final r = m.round;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1030),
      body: SafeArea(
        child: Stack(
          children: [
            if (r == null)
              const Center(child: Text('Waiting for host...', style: TextStyle(fontSize: 20)))
            else
              Column(
                children: [
                  m.isSolo ? _soloHeader(r) : _scoreboard(r),
                  Expanded(flex: 5, child: CubeView(controller: r.cube)),
                  SizedBox(
                    height: 66,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      transitionBuilder: (child, anim) => SlideTransition(
                        position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                            .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
                        child: child,
                      ),
                      child: _letterRow(r),
                    ),
                  ),
                  const SizedBox(height: 6),
                  LetterKeyboard(onKey: r.tap),
                  const SizedBox(height: 8),
                ],
              ),
            if (m.phase == Phase.countdown) _countdownOverlay(),
            if (m.phase == Phase.roundOver) _roundOverlay(),
            if (m.phase == Phase.playing && r != null && r.finished)
              Positioned(
                top: 90,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xCC000000),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('Finished! Waiting for result...'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _soloHeader(RoundController r) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
      child: Row(
        children: [
          IconButton(onPressed: _confirmQuit, icon: const Icon(Icons.close)),
          Expanded(
            child: Center(
              child: Text(
                '${r.index}/${r.total}',
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, letterSpacing: 2),
              ),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(_fmt(r.sw.elapsed),
                textAlign: TextAlign.right, style: const TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }

  Widget _scoreboard(RoundController r) {
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1D4A),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(child: _panel(m.myName, m.myAvatar, m.myWins, r.index, r.total, const Color(0xFF4CD964))),
          SizedBox(
            width: 54,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('BO${m.bo}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('R${m.roundNo}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                InkWell(
                  onTap: _confirmQuit,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 18, color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _panel(m.oppName, m.oppAvatar, m.oppWins, m.oppProgress, r.total, const Color(0xFFFF6B6B))),
        ],
      ),
    );
  }

  Widget _panel(String name, Avatar av, int wins, int prog, int total, Color col) {
    return Row(
      children: [
        AvatarView(avatar: av, width: 42, bust: true),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text('Wins: $wins', style: const TextStyle(fontSize: 11, color: Colors.white70)),
              const SizedBox(height: 2),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : prog / total,
                  minHeight: 5,
                  color: col,
                  backgroundColor: const Color(0xFF2C3068),
                ),
              ),
              Text('$prog/$total', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _letterRow(RoundController r) {
    final row = r.row;
    final start = row * RoundController.rowSize;
    return Row(
      key: ValueKey('${m.roundNo}-$row'),
      children: List.generate(RoundController.rowSize, (i) {
        final gi = start + i;
        if (gi >= r.total) return const Expanded(child: SizedBox());
        final done = gi < r.index;
        final cur = gi == r.index;
        final bad = cur && r.wrong;
        Color bg = Colors.transparent;
        Color fg = Colors.white;
        if (done) fg = const Color(0xFF4CD964);
        if (cur) bg = bad ? const Color(0xFFE53935) : const Color(0xFFFFC107);
        if (cur && !bad) fg = Colors.black;
        Widget cell = Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: done ? const Color(0x554CD964) : const Color(0x33FFFFFF)),
          ),
          child: Text(
            r.letters[gi],
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              color: fg,
            ),
          ),
        );
        if (bad) {
          cell = TweenAnimationBuilder<double>(
            key: ValueKey('shake${r.shake}'),
            tween: Tween<double>(begin: 1.0, end: 0.0),
            duration: const Duration(milliseconds: 320),
            builder: (c, v, child) =>
                Transform.translate(offset: Offset(sin(v * pi * 8) * 9 * v, 0), child: child),
            child: cell,
          );
        }
        return Expanded(child: cell);
      }),
    );
  }

  Widget _countdownOverlay() {
    return Positioned.fill(
      child: Container(
        color: const Color(0x99000000),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('GET READY', style: TextStyle(fontSize: 22, letterSpacing: 3)),
            Text('${m.countdown}', style: const TextStyle(fontSize: 120, fontWeight: FontWeight.w900)),
            if (!m.isSolo) Text('Round ${m.roundNo}', style: const TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }

  Widget _roundOverlay() {
    final won = m.lastRoundWon == true;
    return Positioned.fill(
      child: Stack(
        children: [
          Container(color: const Color(0x88000000)),
          if (won) const Positioned.fill(child: FireworksOverlay()),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              decoration: BoxDecoration(
                color: const Color(0xDD14163F),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: won ? const Color(0xFFFFC107) : Colors.white24, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(won ? 'ROUND WON!' : 'ROUND LOST',
                      style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: won ? const Color(0xFFFFC107) : Colors.white70)),
                  const SizedBox(height: 6),
                  Text('${m.myName} ${m.myWins} - ${m.oppWins} ${m.oppName}',
                      style: const TextStyle(fontSize: 18)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LetterKeyboard extends StatelessWidget {
  final void Function(String) onKey;
  const LetterKeyboard({super.key, required this.onKey});

  static const List<String> _r1 = ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'];
  static const List<String> _r2 = ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'];
  static const List<String> _r3 = ['z', 'x', 'c', 'v', 'b', 'n', 'm'];

  Widget _row(List<String> keys, int pad) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        children: [
          if (pad > 0) Spacer(flex: pad),
          for (final k in keys) Expanded(flex: 2, child: _Key(label: k, onKey: onKey)),
          if (pad > 0) Spacer(flex: pad),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [_row(_r1, 0), _row(_r2, 1), _row(_r3, 3)],
    );
  }
}

class _Key extends StatefulWidget {
  final String label;
  final void Function(String) onKey;
  const _Key({required this.label, required this.onKey});
  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        setState(() => down = true);
        widget.onKey(widget.label);
      },
      onPointerUp: (_) => setState(() => down = false),
      onPointerCancel: (_) => setState(() => down = false),
      child: Container(
        height: 50,
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: down ? const Color(0xFF5C6BFF) : const Color(0xFF23264F),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(widget.label,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, fontFamily: 'monospace')),
      ),
    );
  }
}

class VictoryScreen extends StatefulWidget {
  final String winnerName;
  final Avatar winnerAvatar;
  final bool iWon;
  final String subtitle;
  final VoidCallback onExit;
  const VictoryScreen({
    super.key,
    required this.winnerName,
    required this.winnerAvatar,
    required this.iWon,
    required this.subtitle,
    required this.onExit,
  });
  @override
  State<VictoryScreen> createState() => _VictoryScreenState();
}

class _VictoryScreenState extends State<VictoryScreen> {
  @override
  void initState() {
    super.initState();
    AudioFx.I.play('fanfare');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFF3B2A7A), Color(0xFF0E1030)],
            radius: 1.1,
            center: Alignment(0, -0.3),
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: FireworksOverlay(interval: 0.4)),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.iWon ? 'VICTORY!' : 'MATCH OVER',
                        style: const TextStyle(
                            fontSize: 44, fontWeight: FontWeight.w900, color: Color(0xFFFFC107))),
                    const SizedBox(height: 10),
                    AvatarView(avatar: widget.winnerAvatar, width: 230, trophy: true),
                    const SizedBox(height: 10),
                    Text(widget.iWon ? widget.winnerName : '${widget.winnerName} wins the match',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(widget.subtitle, style: const TextStyle(fontSize: 18, color: Colors.white70)),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: widget.onExit,
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14)),
                      child: const Text('Back to Menu', style: TextStyle(fontSize: 18)),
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
}
