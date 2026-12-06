import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'avatar.dart';
import 'cube3d.dart';
import 'fx.dart';
import 'game_logic.dart';
import 'game_screen.dart';
import 'lan_screens.dart';
import 'models.dart';
import 'settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Settings.I.load();
  runApp(const CubeApp());
  AudioFx.I.init().then((_) => AudioFx.I.startMusic());
}

class CubeApp extends StatelessWidget {
  const CubeApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cube Race',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0E1030),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5C6BFF),
          brightness: Brightness.dark,
        ),
      ),
      home: const MainMenu(),
    );
  }
}

class MainMenu extends StatefulWidget {
  const MainMenu({super.key});
  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu> {
  final CubeController cube = CubeController();
  final Random rnd = Random();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    cube.reset(rnd, 24);
    _t = Timer.periodic(const Duration(milliseconds: 800), (_) {
      if (cube.solved < cube.scramble.length) {
        cube.solveStep();
      } else if (cube.isSolved) {
        cube.reset(rnd, 24);
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  Widget _btn(String label, IconData icon, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        height: 58,
        child: FilledButton.tonalIcon(
          onPressed: onTap,
          icon: Icon(icon),
          label: Text(label, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              const SizedBox(height: 12),
              const Text('CUBE RACE',
                  style: TextStyle(
                      fontSize: 42, fontWeight: FontWeight.w900, letterSpacing: 4, color: Color(0xFFFFC107))),
              const Text('type fast - solve the cube', style: TextStyle(color: Colors.white60)),
              Expanded(child: CubeView(controller: cube)),
              _btn('Start Game (Solo)', Icons.play_arrow_rounded, () {
                _go(GameScreen(
                  match: MatchController(
                    isHost: true,
                    myId: 0,
                    bo: 1,
                    links: {},
                    players: [PlayerInfo(0, Settings.I.name, Settings.I.avatar)],
                  ),
                ));
              }),
              _btn('Multiplayer (Hotspot)', Icons.wifi_tethering, () => _go(const MultiplayerMenu())),
              _btn('Avatar Customizer', Icons.face_retouching_natural, () => _go(const AvatarScreen())),
              _btn('Settings', Icons.settings, () => _go(const SettingsScreen())),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}
