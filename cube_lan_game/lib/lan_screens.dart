import 'dart:async';
import 'package:flutter/material.dart';
import 'avatar.dart';
import 'game_logic.dart';
import 'game_screen.dart';
import 'lan.dart';
import 'models.dart';

class MultiplayerMenu extends StatelessWidget {
  const MultiplayerMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Multiplayer (Hotspot)'), backgroundColor: Colors.transparent),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'No internet needed. Up to 10 players.\nPhone 1 turns on Mobile Hotspot.\nOthers join that Wi-Fi.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.white70),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 62,
              child: FilledButton.icon(
                icon: const Icon(Icons.wifi_tethering),
                label: const Text('Create Room', style: TextStyle(fontSize: 20)),
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const HostLobby())),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 62,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.login),
                label: const Text('Enter Code', style: TextStyle(fontSize: 20)),
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const JoinScreen())),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Guest {
  final NetSession s;
  final int id;
  String name = '';
  Avatar avatar = Avatar();
  bool hello = false;
  _Guest(this.s, this.id);
}

class HostLobby extends StatefulWidget {
  const HostLobby({super.key});
  @override
  State<HostLobby> createState() => _HostLobbyState();
}

class _HostLobbyState extends State<HostLobby> {
  final HostServer server = HostServer();
  final List<_Guest> gs = [];
  int bo = 3;
  String? error;
  bool ready = false;
  bool started = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    server.onClient = (s) {
      gs.removeWhere((g) => g.s.closed);
      int id = 1;
      while (gs.any((g) => g.id == id)) {
        id++;
      }
      final g = _Guest(s, id);
      gs.add(g);
      s.onClosed = () => _left(g);
      s.handler = (m) => _onMsg(g, m);
      if (mounted) setState(() {});
    };
    try {
      await server.start(Settings.I.name);
      if (mounted) setState(() => ready = true);
    } catch (e) {
      if (mounted) {
        setState(() => error = 'Could not open the room.\nTurn on Mobile Hotspot (or join a Wi-Fi) and try again.');
      }
    }
  }

  List<Map<String, dynamic>> _rosterJson() => [
        PlayerInfo(0, Settings.I.name, Settings.I.avatar).toJson(),
        for (final g in gs)
          if (g.hello && !g.s.closed) PlayerInfo(g.id, g.name, g.avatar).toJson(),
      ];

  void _broadcastRoster() {
    final msg = {'t': 'roster', 'players': _rosterJson()};
    for (final g in gs) {
      if (g.hello && !g.s.closed) g.s.send(msg);
    }
  }

  void _onMsg(_Guest g, Map<String, dynamic> m) {
    if (m['t'] == 'hello') {
      g.name = (m['name'] ?? 'Guest').toString();
      g.avatar = Avatar.fromJson(m['avatar']);
      g.hello = true;
      g.s.send({'t': 'welcome', 'id': g.id, 'bo': bo});
      _broadcastRoster();
      if (mounted) setState(() {});
    }
  }

  void _left(_Guest g) {
    gs.remove(g);
    _broadcastRoster();
    if (mounted) setState(() {});
  }

  void _setBo(int v) {
    setState(() => bo = v);
    for (final g in gs) {
      if (g.hello) g.s.send({'t': 'cfg', 'bo': bo});
    }
  }

  List<_Guest> get _ready => gs.where((g) => g.hello && !g.s.closed).toList();

  void _start() {
    final ok = _ready;
    if (ok.isEmpty) return;
    started = true;
    final roster = _rosterJson();
    final players = [for (final j in roster) PlayerInfo.fromJson(j)];
    final links = <int, NetSession>{for (final g in ok) g.id: g.s};
    for (final g in gs) {
      if (!ok.contains(g)) g.s.close();
    }
    for (final g in ok) {
      g.s.send({'t': 'start', 'bo': bo, 'players': roster});
    }
    server.stopListening();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          match: MatchController(
            isHost: true,
            myId: 0,
            bo: bo,
            links: links,
            players: players,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (!started) server.dispose();
    super.dispose();
  }

  Widget _playerTile(String name, Avatar av, String tag) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1D4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          AvatarView(avatar: av, width: 40, bust: true),
          const SizedBox(width: 10),
          Expanded(child: Text(name, style: const TextStyle(fontSize: 17))),
          Text(tag, style: const TextStyle(color: Colors.white54)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rd = _ready;
    return Scaffold(
      appBar: AppBar(title: const Text('Room'), backgroundColor: Colors.transparent),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: error != null
            ? Center(child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)))
            : !ready
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      const Text('ROOM CODE', style: TextStyle(color: Colors.white60, letterSpacing: 3)),
                      SelectableText(
                        server.code,
                        style: const TextStyle(
                            fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: 6, color: Color(0xFFFFC107)),
                      ),
                      Text('(${server.ip})', style: const TextStyle(color: Colors.white38)),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Players ${rd.length + 1}/10',
                            style: const TextStyle(color: Colors.white70)),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: ListView(
                          children: [
                            _playerTile(Settings.I.name, Settings.I.avatar, 'HOST'),
                            for (final g in rd) _playerTile(g.name, g.avatar, 'READY'),
                            if (rd.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                                    SizedBox(width: 12),
                                    Text('Waiting for players...'),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Match length', style: TextStyle(color: Colors.white70)),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final v in const [3, 5, 7, 9, 11, 13])
                            ChoiceChip(
                              label: Text('BO$v'),
                              selected: bo == v,
                              onSelected: (_) => _setBo(v),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          onPressed: rd.isNotEmpty ? _start : null,
                          child: const Text('Start Match', style: TextStyle(fontSize: 20)),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});
  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final DiscoveryListener disc = DiscoveryListener();
  final TextEditingController codeCtl = TextEditingController();
  NetSession? session;
  int myId = -1;
  List<PlayerInfo> roster = [];
  int bo = 3;
  String? status;
  bool connecting = false;
  bool started = false;

  @override
  void initState() {
    super.initState();
    disc.onChange = () {
      if (mounted) setState(() {});
    };
    disc.start();
  }

  Future<void> _connect(String ip) async {
    if (connecting) return;
    setState(() {
      connecting = true;
      status = 'Connecting...';
    });
    try {
      final s = await LanUtil.connect(ip);
      session = s;
      s.onClosed = () {
        session = null;
        if (mounted) {
          setState(() {
            status = 'Host disconnected.';
            roster = [];
            myId = -1;
          });
        }
      };
      s.handler = _onMsg;
      s.send({'t': 'hello', 'name': Settings.I.name, 'avatar': Settings.I.avatar.toJson()});
      disc.stop();
      if (mounted) setState(() => status = null);
    } catch (e) {
      if (mounted) {
        setState(() => status = 'Could not connect. Check the code and that you are on the host\'s hotspot.');
      }
    }
    if (mounted) setState(() => connecting = false);
  }

  List<PlayerInfo> _parse(dynamic l) {
    if (l is! List) return [];
    return [for (final j in l) PlayerInfo.fromJson(j)];
  }

  void _onMsg(Map<String, dynamic> m) {
    switch (m['t']) {
      case 'welcome':
        if (m['id'] is int) myId = m['id'] as int;
        if (m['bo'] is int) bo = m['bo'] as int;
        if (mounted) setState(() {});
        break;
      case 'roster':
        roster = _parse(m['players']);
        if (mounted) setState(() {});
        break;
      case 'cfg':
        if (m['bo'] is int) bo = m['bo'] as int;
        if (mounted) setState(() {});
        break;
      case 'start':
        if (m['bo'] is int) bo = m['bo'] as int;
        final players = _parse(m['players']);
        final s = session;
        if (s == null || !mounted || players.isEmpty || myId < 0) return;
        started = true;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => GameScreen(
              match: MatchController(
                isHost: false,
                myId: myId,
                bo: bo,
                links: {0: s},
                players: players,
              ),
            ),
          ),
        );
        break;
    }
  }

  void _enterCode() {
    final ip = LanUtil.decode(codeCtl.text);
    if (ip == null) {
      setState(() => status = 'That code is not valid.');
      return;
    }
    _connect(ip);
  }

  @override
  void dispose() {
    disc.stop();
    codeCtl.dispose();
    if (!started) session?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inRoom = session != null && roster.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Join Room'), backgroundColor: Colors.transparent),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: inRoom
            ? Column(
                children: [
                  Text('Best of $bo',
                      style: const TextStyle(fontSize: 22, color: Color(0xFFFFC107), fontWeight: FontWeight.bold)),
                  Text('Players ${roster.length}/10', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final p in roster)
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A1D4A),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: p.id == myId ? const Color(0xFF4CD964) : Colors.transparent),
                            ),
                            child: Row(
                              children: [
                                AvatarView(avatar: p.avatar, width: 40, bust: true),
                                const SizedBox(width: 10),
                                Expanded(child: Text(p.name, style: const TextStyle(fontSize: 17))),
                                Text(p.id == 0 ? 'HOST' : (p.id == myId ? 'YOU' : ''),
                                    style: const TextStyle(color: Colors.white54)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('Waiting for host to start...'),
                    ],
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: codeCtl,
                    textCapitalization: TextCapitalization.characters,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 34, letterSpacing: 6, fontWeight: FontWeight.w800),
                    decoration: const InputDecoration(
                      hintText: 'ROOM CODE',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: connecting ? null : _enterCode,
                      child: Text(connecting ? 'Connecting...' : 'Join', style: const TextStyle(fontSize: 20)),
                    ),
                  ),
                  if (status != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(status!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF8A80))),
                    ),
                  const SizedBox(height: 24),
                  const Text('Rooms found nearby', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Expanded(
                    child: disc.rooms.isEmpty
                        ? const Center(child: Text('Searching...', style: TextStyle(color: Colors.white38)))
                        : ListView(
                            children: [
                              for (final r in disc.rooms.values)
                                Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.wifi_tethering),
                                    title: Text(r.name),
                                    subtitle: Text('Code ${r.code}'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => _connect(r.ip),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
