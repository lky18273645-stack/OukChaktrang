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

  /// Deterministic: same seed + count => same letters on every phone.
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

class PlayerInfo {
  final int id;
  String name;
  Avatar avatar;
  int wins = 0;
  int progress = 0;
  int letters = 0;
  bool left = false;
  PlayerInfo(this.id, this.name, this.avatar);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'avatar': avatar.toJson()};

  static PlayerInfo fromJson(dynamic j) {
    final m = j as Map;
    return PlayerInfo(m['id'] as int, (m['name'] ?? 'Player').toString(), Avatar.fromJson(m['avatar']));
  }
}

/// Star network: the host (id 0) is connected to every guest (id 1..9) and
/// acts as referee + relay. Guests only talk to the host (links = {0: session}).
class MatchController extends ChangeNotifier {
  final bool isHost;
  final int myId;
  final int bo;
  final Map<int, NetSession> links;
  final List<PlayerInfo> players;

  Phase phase = Phase.waiting;
  RoundController? round;
  int roundNo = 0, countdown = 3, totalMs = 0;
  int? roundWinnerId;
  bool matchOverFlag = false;
  bool connectionLost = false;
  Duration soloTime = Duration.zero;

  bool _disposed = false;
  Timer? _cd;
  Timer? _next;
  final Stopwatch _roundSw = Stopwatch();
  final Random _rnd = Random();

  MatchController({
    required this.isHost,
    required this.myId,
    required this.bo,
    required this.links,
    required this.players,
  });

  bool get isSolo => players.length == 1 && links.isEmpty;
  int get need => (bo + 1) ~/ 2;

  PlayerInfo? byId(int id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  PlayerInfo get me => byId(myId) ?? players.first;

  double speedOf(PlayerInfo p) => totalMs <= 0 ? 0 : p.letters * 60000.0 / totalMs;

  /// Most wins first, then faster typing speed.
  List<PlayerInfo> ranking() {
    final l = List<PlayerInfo>.from(players);
    l.sort((a, b) {
      final w = b.wins.compareTo(a.wins);
      if (w != 0) return w;
      final s = speedOf(b).compareTo(speedOf(a));
      if (s != 0) return s;
      return a.id.compareTo(b.id);
    });
    return l;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  void _broadcast(Map<String, dynamic> m, {int? except}) {
    links.forEach((id, s) {
      if (id != except) s.send(m);
    });
  }

  void begin() {
    links.forEach((id, s) {
      s.onClosed = () => _onLinkClosed(id);
      s.handler = (m) => _onMsg(id, m);
    });
    if (isSolo) {
      _startRound(1, _rnd.nextInt(1 << 30), 25 + _rnd.nextInt(26));
    } else if (isHost) {
      _next = Timer(const Duration(milliseconds: 1800), _hostNewRound);
    }
  }

  void _hostNewRound() {
    final seed = _rnd.nextInt(1 << 30);
    final count = 25 + _rnd.nextInt(26);
    final no = roundNo + 1;
    _broadcast({'t': 'round', 'no': no, 'seed': seed, 'count': count});
    _startRound(no, seed, count);
  }

  void _startRound(int no, int seed, int count) {
    _cd?.cancel();
    _next?.cancel();
    roundNo = no;
    roundWinnerId = null;
    for (final p in players) {
      p.progress = 0;
    }
    final r = RoundController(seed, count);
    r.onProgress = _onMyProgress;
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
        _roundSw
          ..reset()
          ..start();
        r.start();
      } else {
        AudioFx.I.play('count');
      }
      notifyListeners();
    });
  }

  void _onMyProgress(int i) {
    me.progress = i;
    if (isSolo) return;
    if (isHost) {
      _broadcast({'t': 'prog', 'id': myId, 'i': i, 'no': roundNo});
    } else {
      links[0]?.send({'t': 'prog', 'i': i, 'no': roundNo});
    }
  }

  void _onLocalFinish() {
    if (isSolo) {
      soloTime = round!.sw.elapsed;
      me.wins = 1;
      phase = Phase.matchOver;
      notifyListeners();
      return;
    }
    if (isHost) {
      _declare(myId);
    } else {
      links[0]?.send({'t': 'finish', 'no': roundNo});
    }
    notifyListeners();
  }

  // Host is the referee: the first finish processed wins the round.
  void _declare(int winnerId) {
    if (phase != Phase.playing) return;
    final ms = _roundSw.elapsedMilliseconds;
    _roundSw.stop();
    final w = byId(winnerId);
    if (w == null) return;
    w.progress = round!.total;
    for (final p in players) {
      p.letters += p.progress;
    }
    totalMs += ms;
    w.wins++;
    final over = w.wins >= need;
    _broadcast({
      't': 'result',
      'no': roundNo,
      'w': winnerId,
      'over': over,
      'ms': totalMs,
      'st': {
        for (final p in players) '${p.id}': {'w': p.wins, 'l': p.letters, 'p': p.progress}
      },
    });
    _applyResult(winnerId, over);
  }

  void _applyResult(int winnerId, bool over) {
    round?.stop();
    phase = Phase.roundOver;
    roundWinnerId = winnerId;
    matchOverFlag = over;
    AudioFx.I.play(winnerId == myId ? 'roundwin' : 'roundlose');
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

  void _onMsg(int fromId, Map<String, dynamic> m) {
    switch (m['t']) {
      case 'round':
        if (!isHost) _startRound(m['no'] as int, m['seed'] as int, m['count'] as int);
        break;
      case 'prog':
        if (m['no'] != roundNo) break;
        if (isHost) {
          final p = byId(fromId);
          if (p != null) {
            p.progress = m['i'] as int;
            _broadcast({'t': 'prog', 'id': fromId, 'i': p.progress, 'no': roundNo}, except: fromId);
            notifyListeners();
          }
        } else {
          final id = m['id'] as int;
          if (id != myId) {
            final p = byId(id);
            if (p != null) {
              p.progress = m['i'] as int;
              notifyListeners();
            }
          }
        }
        break;
      case 'finish':
        if (isHost && m['no'] == roundNo) _declare(fromId);
        break;
      case 'result':
        if (!isHost && m['no'] == roundNo && phase != Phase.roundOver) {
          totalMs = m['ms'] as int;
          final st = m['st'] as Map;
          st.forEach((k, v) {
            final p = byId(int.parse(k.toString()));
            if (p != null && v is Map) {
              p.wins = v['w'] as int;
              p.letters = v['l'] as int;
              p.progress = v['p'] as int;
            }
          });
          _applyResult(m['w'] as int, m['over'] == true);
        }
        break;
      case 'left':
        final p = byId(m['id'] as int);
        if (p != null) {
          p.left = true;
          notifyListeners();
        }
        break;
    }
  }

  void _onLinkClosed(int id) {
    if (phase == Phase.matchOver) return;
    if (isHost) {
      final p = byId(id);
      if (p != null) p.left = true;
      _broadcast({'t': 'left', 'id': id}, except: id);
      final anyoneLeft = players.any((x) => x.id != myId && !x.left);
      if (!anyoneLeft) {
        connectionLost = true;
        _cd?.cancel();
        _next?.cancel();
      }
    } else {
      connectionLost = true;
      _cd?.cancel();
      _next?.cancel();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cd?.cancel();
    _next?.cancel();
    for (final s in links.values) {
      s.close();
    }
    super.dispose();
  }
}
