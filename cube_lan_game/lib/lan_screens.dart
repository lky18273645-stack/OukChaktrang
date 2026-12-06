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
              'No internet needed.\nPhone 1 turns on Mobile Hotspot.\nPhone 2 joins that Wi-Fi.',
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

class HostLobby extends StatefulWidget {
  const HostLobby({super.key});
  @override
  State<HostLobby> createState() => _HostLobbyState();
}

class _HostLobbyState extends State<HostLobby> {
  final HostServer server = HostServer();
  NetSession? guest;
  String guestName = '';
  Avatar guestAvatar = Avatar();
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
      guest = s;
      s.onClosed = _guestLeft;
      s.handler = _onMsg;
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

  void _onMsg(Map<String, dynamic> m) {
    if (m['t'] == 'hello') {
      guestName = (m['name'] ?? 'Guest').toString();
      guestAvatar = Avatar.fromJson(m['avatar']);
      guest?.send({
        't': 'welcome',
        'name': Settings.I.name,
        'avatar': Settings.I.avatar.toJson(),
        'bo': bo,
      });
      if (mounted) setState(() {});
    }
  }

  void _guestLeft() {
    guest = null;
    guestName = '';
    if (mounted) setState(() {});
  }

  void _setBo(int v) {
    setState(() => bo = v);
    guest?.send({'t': 'cfg', 'bo': bo});
  }

  void _start() {
    final g = guest;
    if (g == null || g.closed) return;
    started = true;
    g.send({'t': 'start', 'bo': bo});
    server.stopListening();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          match: MatchController(
            net: g,
            isHost: true,
            bo: bo,
            myName: Settings.I.name,
            myAvatar: Settings.I.avatar,
            oppName: guestName.isEmpty ? 'Guest' : guestName,
            oppAvatar: guestAvatar,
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

  @override
  Widget build(BuildContext context) {
    final connected = guest != null && !(guest!.closed);
    return Scaffold(
      appBar: AppBar(title: const Text('Room'), backgroundColor: Colors.transparent),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: error != null
            ? Center(child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)))
            : !ready
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      const Text('ROOM CODE', style: TextStyle(color: Colors.white60, letterSpacing: 3)),
                      const SizedBox(height: 6),
                      SelectableText(
                        server.code,
                        style: const TextStyle(
                            fontSize: 52, fontWeight: FontWeight.w900, letterSpacing: 6, color: Color(0xFFFFC107)),
                      ),
                      Text('(${server.ip})', style: const TextStyle(color: Colors.white38)),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1D4A),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            AvatarView(avatar: Settings.I.avatar, width: 52, bust: true),
                            const SizedBox(width: 10),
                            Expanded(child: Text(Settings.I.name, style: const TextStyle(fontSize: 18))),
                            const Text('HOST', style: TextStyle(color: Colors.white54)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1D4A),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: connected
                            ? Row(
                                children: [
                                  AvatarView(avatar: guestAvatar, width: 52, bust: true),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(guestName.isEmpty ? 'Connecting...' : guestName,
                                        style: const TextStyle(fontSize: 18)),
                                  ),
                                  const Icon(Icons.check_circle, color: Color(0xFF4CD964)),
                                ],
                              )
                            : const Row(
                                children: [
                                  SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                                  SizedBox(width: 12),
                                  Text('Waiting for Player 2...', style: TextStyle(fontSize: 16)),
                                ],
                              ),
                      ),
                      const SizedBox(height: 20),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Match length', style: TextStyle(color: Colors.white70)),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final v in const [3, 5, 7, 9, 11, 13])
                            ChoiceChip(
                              label: Text('BO$v'),
                              selected: bo == v,
                              onSelected: (_) => _setBo(v),
                            ),
                        ],
                      ),
                      const Spacer(),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          onPressed: connected && guestName.isNotEmpty ? _start : null,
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
  String hostName = '';
  Avatar hostAvatar = Avatar();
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
            hostName = '';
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

  void _onMsg(Map<String, dynamic> m) {
    switch (m['t']) {
      case 'welcome':
        hostName = (m['name'] ?? 'Host').toString();
        hostAvatar = Avatar.fromJson(m['avatar']);
        bo = (m['bo'] is int) ? m['bo'] as int : bo;
        if (mounted) setState(() {});
        break;
      case 'cfg':
        if (m['bo'] is int) bo = m['bo'] as int;
        if (mounted) setState(() {});
        break;
      case 'start':
        if (m['bo'] is int) bo = m['bo'] as int;
        final s = session;
        if (s == null || !mounted) return;
        started = true;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => GameScreen(
              match: MatchController(
                net: s,
                isHost: false,
                bo: bo,
                myName: Settings.I.name,
                myAvatar: Settings.I.avatar,
                oppName: hostName.isEmpty ? 'Host' : hostName,
                oppAvatar: hostAvatar,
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
    final inRoom = session != null && hostName.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Join Room'), backgroundColor: Colors.transparent),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: inRoom
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AvatarView(avatar: hostAvatar, width: 110, bust: true),
                  const SizedBox(height: 12),
                  Text(hostName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Best of $bo', style: const TextStyle(fontSize: 18, color: Color(0xFFFFC107))),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  const Text('Waiting for host to start...'),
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
