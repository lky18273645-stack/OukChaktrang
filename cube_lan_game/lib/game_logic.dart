import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'cube3d.dart';
import 'fx.dart';
import 'lan.dart';
import 'models.dart';

class LetterGen {
  static const String pool = 'abcdefghijklmnopqrstuvwxyz';

  /// Deterministic: same seed + count => same letters on both phones.
  /// Never produces the same letter three times in a row.
  static List<String> generate(int seed, int count) {
    final r = Random(seed);
    final out = <String>[];
    while (out.length < count) {
      final ch = pool[r.nextInt(pool.length)];
      final n = out.length;
      if (n >= 2 && out[n - 1] == ch && out[n - 2] == ch) continue;
      out.add(ch);
    }
    return out;
  }
}

class RoundController extends ChangeNotifier {
  static const int rowSize = 8;

  final int seed;
  final List<String> letters;
  final CubeController cube = CubeController();
  final Stopwatch sw = Stopwatch();

  int index = 0;
  bool wrong = false;
  int shake = 0;
  bool active = false;
  bool finished = false;
  void Function(int index)? onProgress;
  void Function()? onFinished;

  RoundController(this.seed, int count) : letters = LetterGen.generate(seed, count) {
    cube.reset(Random(seed ^ 0x5bd1e995), count);
  }

  int get total => letters.length;
  int get row => index >= total ? (total - 1) ~/ rowSize : index ~/ rowSize;
  int get rowCount => (total + rowSize - 1) ~/ rowSize;

  void start() {
    active = true;
    sw.start();
    notifyListeners();
  }

  void stop() {
    active = false;
    sw.stop();
    notifyListeners();
  }

  void tap(String ch) {
    if (!active || finished) return;
    if (ch == letters[index]) {
      index++;
      wrong = false;
      cube.solveStep();
      AudioFx.I.play('tap');
      HapticFeedback.selectionClick();
      onProgress?.call(index);
      if (index >= total) {
        finished = true;
        active = false;
        sw.stop();
        notifyListeners();
        onFinished?.call();
        return;
      }
    } else {
      wrong = true;
      shake++;
      AudioFx.I.play('wrong');
      HapticFeedback.heavyImpact();
    }
    notifyListeners();
  }
}

enum Phase { waiting, countdown, playing, roundOver, matchOver }

class MatchController extends ChangeNotifier {
  final NetSession? net;
  final bool isHost;
  final int bo;
  final String myName;
  final Avatar myAvatar;
  final String oppName;
  final Avatar oppAvatar;

  Phase phase = Phase.waiting;
  RoundController? round;
  int myWins = 0, oppWins = 0, roundNo = 0, oppProgress = 0, countdown = 3;
  bool? lastRoundWon;
  bool matchOverFlag = false;
  bool iWonMatch = false;
  bool opponentLeft = false;
  Duration soloTime = Duration.zero;

  bool _disposed = false;
  Timer? _cd;
  Timer? _next;
  final Random _rnd = Random();

  MatchController({
    this.net,
    this.isHost = true,
    this.bo = 1,
    required this.myName,
    required this.myAvatar,
    this.oppName = '',
    Avatar? oppAvatar,
  }) : oppAvatar = oppAvatar ?? Avatar();

  bool get isSolo => net == null;
  int get need => (bo + 1) ~/ 2;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  void begin() {
    final n = net;
    if (n != null) {
      n.onClosed = _onClosed;
      n.handler = _onMsg;
    }
    if (isSolo) {
      _startRound(1, _rnd.nextInt(1 << 30), 25 + _rnd.nextInt(26));
    } else if (isHost) {
      _next = Timer(const Duration(milliseconds: 1600), _hostNewRound);
    }
  }

  void _hostNewRound() {
    final seed = _rnd.nextInt(1 << 30);
    final count = 25 + _rnd.nextInt(26);
    final no = roundNo + 1;
    net?.send({'t': 'round', 'no': no, 'seed': seed, 'count': count});
    _startRound(no, seed, count);
  }

  void _startRound(int no, int seed, int count) {
    _cd?.cancel();
    _next?.cancel();
    roundNo = no;
    oppProgress = 0;
    lastRoundWon = null;
    final r = RoundController(seed, count);
    r.onProgress = (i) => net?.send({'t': 'prog', 'i': i, 'no': roundNo});
    r.onFinished = _onLocalFinish;
    r.addListener(notifyListeners);
    round = r;
    phase = Phase.countdown;
    countdown = 3;
    AudioFx.I.play('count');
    notifyListeners();
    _cd = Timer.periodic(const Duration(seconds: 1), (t) {
      countdown--;
      if (countdown <= 0) {
        t.cancel();
        phase = Phase.playing;
        AudioFx.I.play('go');
        r.start();
      } else {
        AudioFx.I.play('count');
      }
      notifyListeners();
    });
  }

  void _onLocalFinish() {
    if (isSolo) {
      soloTime = round!.sw.elapsed;
      myWins = 1;
      iWonMatch = true;
      phase = Phase.matchOver;
      notifyListeners();
      return;
    }
    if (isHost) {
      _declare(true);
    } else {
      net?.send({'t': 'finish', 'no': roundNo});
    }
    notifyListeners();
  }

  // Host is the referee: first finish message processed wins the round.
  void _declare(bool hostWon) {
    if (phase != Phase.playing) return;
    if (hostWon) {
      myWins++;
    } else {
      oppWins++;
    }
    final over = myWins >= need || oppWins >= need;
    net?.send({
      't': 'result',
      'no': roundNo,
      'w': hostWon ? 'h' : 'g',
      'hw': myWins,
      'gw': oppWins,
      'over': over,
    });
    _applyResult(hostWon, over);
  }

  void _applyResult(bool iWon, bool over) {
    round?.stop();
    phase = Phase.roundOver;
    lastRoundWon = iWon;
    matchOverFlag = over;
    if (over) iWonMatch = myWins > oppWins;
    AudioFx.I.play(iWon ? 'roundwin' : 'roundlose');
    notifyListeners();
    _next?.cancel();
    _next = Timer(const Duration(milliseconds: 4200), _afterRound);
  }

  void _afterRound() {
    if (matchOverFlag) {
      phase = Phase.matchOver;
      notifyListeners();
    } else if (isHost) {
      _hostNewRound();
    }
  }

  void _onMsg(Map<String, dynamic> m) {
    switch (m['t']) {
      case 'round':
        if (!isHost) {
          _startRound(m['no'] as int, m['seed'] as int, m['count'] as int);
        }
        break;
      case 'prog':
        if (m['no'] == roundNo) {
          oppProgress = m['i'] as int;
          notifyListeners();
        }
        break;
      case 'finish':
        if (isHost && m['no'] == roundNo) _declare(false);
        break;
      case 'result':
        if (!isHost && m['no'] == roundNo && phase != Phase.roundOver) {
          myWins = m['gw'] as int;
          oppWins = m['hw'] as int;
          _applyResult(m['w'] == 'g', m['over'] == true);
        }
        break;
    }
  }

  void _onClosed() {
    if (phase == Phase.matchOver) return;
    opponentLeft = true;
    _cd?.cancel();
    _next?.cancel();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cd?.cancel();
    _next?.cancel();
    net?.close();
    super.dispose();
  }
}
