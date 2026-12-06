import 'package:flutter/material.dart';
import 'fx.dart';
import 'models.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = Settings.I;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), backgroundColor: Colors.transparent),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('FPS Cap', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 30, label: Text('30')),
              ButtonSegment(value: 60, label: Text('60')),
              ButtonSegment(value: 120, label: Text('120')),
            ],
            selected: {s.fps},
            onSelectionChanged: (v) {
              setState(() => s.fps = v.first);
              s.save();
            },
          ),
          const SizedBox(height: 28),
          Text('Music volume  ${(s.music * 100).round()}%',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Slider(
            value: s.music,
            onChanged: (v) {
              setState(() => s.music = v);
              AudioFx.I.setMusicVolume(v);
            },
            onChangeEnd: (_) => s.save(),
          ),
          const SizedBox(height: 12),
          Text('SFX volume  ${(s.sfx * 100).round()}%',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Slider(
            value: s.sfx,
            onChanged: (v) => setState(() => s.sfx = v),
            onChangeEnd: (_) {
              s.save();
              AudioFx.I.play('tap');
            },
          ),
        ],
      ),
    );
  }
}
