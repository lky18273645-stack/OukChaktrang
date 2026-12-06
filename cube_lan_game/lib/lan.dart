import 'dart:async';
import 'dart:convert';
import 'dart:io';

const int kGamePort = 45454;
const int kDiscoveryPort = 45455;

class LanUtil {
  static bool _is172(String s) {
    if (!s.startsWith('172.')) return false;
    final p = s.split('.');
    final b = int.tryParse(p[1]) ?? 0;
    return b >= 16 && b <= 31;
  }

  /// Best guess of this phone's IPv4 on the hotspot / Wi-Fi network.
  static Future<String> localIp() async {
    final ifs = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    String best = '';
    int bestScore = -100;
    for (final i in ifs) {
      final n = i.name.toLowerCase();
      for (final a in i.addresses) {
        final s = a.address;
        int score = 0;
        if (s.startsWith('192.168.')) {
          score = 3;
        } else if (s.startsWith('10.') || _is172(s)) {
          score = 2;
        } else if (s.startsWith('169.254.')) {
          score = -20;
        } else {
          score = 1;
        }
        if (n.contains('wlan') || n.contains('ap') || n.contains('swlan') || n.contains('eth')) {
          score += 5;
        }
        if (n.contains('rmnet') || n.contains('ccmni') || n.contains('tun') || n.contains('dummy')) {
          score -= 8;
        }
        if (score > bestScore) {
          bestScore = score;
          best = s;
        }
      }
    }
    return best;
  }

  static String encode(String ip) {
    final p = ip.split('.');
    if (p.length != 4) return '';
    int v = 0;
    for (final x in p) {
      v = (v << 8) | ((int.tryParse(x) ?? 0) & 255);
    }
    return v.toRadixString(36).toUpperCase();
  }

  static String? decode(String code) {
    final c = code.trim().toLowerCase();
    if (c.isEmpty) return null;
    final v = int.tryParse(c, radix: 36);
    if (v == null || v <= 0 || v > 0xFFFFFFFF) return null;
    return '${(v >> 24) & 255}.${(v >> 16) & 255}.${(v >> 8) & 255}.${v & 255}';
  }

  static Future<NetSession> connect(String ip) async {
    final s = await Socket.connect(ip, kGamePort, timeout: const Duration(seconds: 5));
    return NetSession(s);
  }
}

/// Newline-delimited JSON over a TCP socket.
class NetSession {
  final Socket socket;
  void Function(Map<String, dynamic>)? _handler;
  final List<Map<String, dynamic>> _queue = [];
  void Function()? onClosed;
  bool closed = false;
  String _buf = '';

  NetSession(this.socket) {
    try {
      socket.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    socket.cast<List<int>>().transform(utf8.decoder).listen(
          _onData,
          onDone: _onDone,
          onError: (_) => _onDone(),
          cancelOnError: true,
        );
  }

  /// Setting a handler flushes messages that arrived before it existed.
  set handler(void Function(Map<String, dynamic>)? h) {
    _handler = h;
    if (h != null && _queue.isNotEmpty) {
      final q = List<Map<String, dynamic>>.from(_queue);
      _queue.clear();
      for (final m in q) {
        h(m);
      }
    }
  }

  void _onData(String s) {
    _buf += s;
    int i;
    while ((i = _buf.indexOf('\n')) >= 0) {
      final line = _buf.substring(0, i);
      _buf = _buf.substring(i + 1);
      if (line.trim().isEmpty) continue;
      try {
        final m = jsonDecode(line);
        if (m is Map<String, dynamic>) {
          final h = _handler;
          if (h == null) {
            _queue.add(m);
          } else {
            h(m);
          }
        }
      } catch (_) {}
    }
  }

  void send(Map<String, dynamic> m) {
    if (closed) return;
    try {
      socket.write('${jsonEncode(m)}\n');
    } catch (_) {
      _onDone();
    }
  }

  void _onDone() {
    if (closed) return;
    closed = true;
    onClosed?.call();
  }

  void close() {
    closed = true;
    _handler = null;
    onClosed = null;
    try {
      socket.destroy();
    } catch (_) {}
  }
}

class HostServer {
  ServerSocket? _server;
  RawDatagramSocket? _udp;
  Timer? _beacon;
  String ip = '';
  String code = '';
  String hostName = 'Host';
  final List<NetSession> sessions = [];
  void Function(NetSession s)? onClient;

  Future<void> start(String name) async {
    hostName = name;
    ip = await LanUtil.localIp();
    if (ip.isEmpty) {
      throw const SocketException('No local network found. Turn on your hotspot first.');
    }
    code = LanUtil.encode(ip);
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, kGamePort, shared: true);
    _server!.listen(_onSocket, onError: (_) {});
    try {
      _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _udp!.broadcastEnabled = true;
      _beacon = Timer.periodic(const Duration(milliseconds: 900), (_) => _announce());
      _announce();
    } catch (_) {}
  }

  void _onSocket(Socket s) {
    sessions.removeWhere((x) => x.closed);
    if (sessions.length >= 9) {
      s.destroy();
      return;
    }
    final ns = NetSession(s);
    sessions.add(ns);
    onClient?.call(ns);
  }

  void _announce() {
    final u = _udp;
    if (u == null) return;
    final data = utf8.encode('OUKCUBE|$code|$hostName|$ip');
    final parts = ip.split('.');
    final targets = <String>['255.255.255.255'];
    if (parts.length == 4) targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
    for (final t in targets) {
      try {
        u.send(data, InternetAddress(t), kDiscoveryPort);
      } catch (_) {}
    }
  }

  /// Stop accepting / announcing but keep the connected session alive.
  void stopListening() {
    _beacon?.cancel();
    _beacon = null;
    try {
      _udp?.close();
    } catch (_) {}
    _udp = null;
    try {
      _server?.close();
    } catch (_) {}
    _server = null;
  }

  void dispose({bool closeSession = true}) {
    stopListening();
    if (closeSession) {
      for (final x in sessions) {
        x.close();
      }
    }
  }
}

class RoomInfo {
  final String code, name, ip;
  DateTime seen;
  RoomInfo(this.code, this.name, this.ip, this.seen);
}

class DiscoveryListener {
  RawDatagramSocket? _s;
  Timer? _gc;
  final Map<String, RoomInfo> rooms = {};
  void Function()? onChange;

  Future<void> start() async {
    try {
      _s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kDiscoveryPort);
      _s!.broadcastEnabled = true;
      _s!.listen((e) {
        if (e != RawSocketEvent.read) return;
        final d = _s?.receive();
        if (d == null) return;
        final msg = utf8.decode(d.data, allowMalformed: true);
        final p = msg.split('|');
        if (p.length >= 4 && p[0] == 'OUKCUBE') {
          rooms[p[1]] = RoomInfo(p[1], p[2], p[3].isNotEmpty ? p[3] : d.address.address, DateTime.now());
          onChange?.call();
        }
      });
      _gc = Timer.periodic(const Duration(seconds: 2), (_) {
        final now = DateTime.now();
        final before = rooms.length;
        rooms.removeWhere((_, r) => now.difference(r.seen).inSeconds > 5);
        if (rooms.length != before) onChange?.call();
      });
    } catch (_) {}
  }

  void stop() {
    _gc?.cancel();
    try {
      _s?.close();
    } catch (_) {}
    _s = null;
  }
}
