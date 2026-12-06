import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AvatarData {
  static const List<Color> skins = [
    Color(0xFFFFDBB4), Color(0xFFF1C27D), Color(0xFFE0AC69), Color(0xFFC68642),
    Color(0xFF8D5524), Color(0xFF5C3A1E), Color(0xFF7ED957), Color(0xFF6EC1FF),
  ];
  static const List<String> skinNames = [
    'Light', 'Fair', 'Tan', 'Bronze', 'Brown', 'Dark', 'Alien', 'Ice',
  ];
  static const List<Color> outfitMain = [
    Color(0xFFE63946), Color(0xFF1D3557), Color(0xFF2A9D8F), Color(0xFFF4A261),
    Color(0xFF6A4C93), Color(0xFF151515), Color(0xFFF1F1F1), Color(0xFFFF4FA3),
  ];
  static const List<Color> outfitAlt = [
    Color(0xFFFFFFFF), Color(0xFF457B9D), Color(0xFFE9C46A), Color(0xFF264653),
    Color(0xFFFFD166), Color(0xFFFFFFFF), Color(0xFFE63946), Color(0xFFFFFFFF),
  ];
  static const List<String> outfitNames = [
    'Red Tee', 'Navy Hoodie', 'Teal Jacket', 'Orange Tee',
    'Purple Suit', 'Black Tux', 'White Tee', 'Pink Hoodie',
  ];
  static const List<String> hatNames = [
    'None', 'Cap', 'Golden Crown', 'Cowboy', 'Beanie', 'Top Hat',
  ];
  static const List<String> facialNames = ['None', 'Mustache', 'Beard', 'Goatee'];
  static const List<Color> shoeColors = [
    Color(0xFFFFFFFF), Color(0xFF111111), Color(0xFFE63946), Color(0xFFFFC107), Color(0xFF1E88E5),
  ];
  static const List<String> shoeNames = ['White', 'Black', 'Red', 'Gold', 'Blue'];
  static const List<String> eyewearNames = ['None', 'Sunglasses', 'Round Gold'];
  static const List<String> extraNames = ['None', 'Cigar', 'Cigarette'];
  static const List<String> chainNames = ['None', 'Gold Chain'];
}

class Avatar {
  int skin, outfit, hat, facial, shoes, eyewear, extra, chain;
  Avatar({
    this.skin = 1,
    this.outfit = 0,
    this.hat = 0,
    this.facial = 0,
    this.shoes = 0,
    this.eyewear = 0,
    this.extra = 0,
    this.chain = 0,
  });

  Avatar copy() => Avatar.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'skin': skin,
        'outfit': outfit,
        'hat': hat,
        'facial': facial,
        'shoes': shoes,
        'eyewear': eyewear,
        'extra': extra,
        'chain': chain,
      };

  factory Avatar.fromJson(dynamic j) {
    int g(String k, int count) {
      if (j is Map && j[k] is int) {
        final v = j[k] as int;
        if (v >= 0 && v < count) return v;
      }
      return 0;
    }

    return Avatar(
      skin: g('skin', AvatarData.skins.length),
      outfit: g('outfit', AvatarData.outfitMain.length),
      hat: g('hat', AvatarData.hatNames.length),
      facial: g('facial', AvatarData.facialNames.length),
      shoes: g('shoes', AvatarData.shoeColors.length),
      eyewear: g('eyewear', AvatarData.eyewearNames.length),
      extra: g('extra', AvatarData.extraNames.length),
      chain: g('chain', AvatarData.chainNames.length),
    );
  }
}

class Settings extends ChangeNotifier {
  Settings._();
  static final Settings I = Settings._();

  int fps = 60;
  double music = 0.5;
  double sfx = 0.8;
  String name = 'Player';
  Avatar avatar = Avatar();

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      fps = p.getInt('fps') ?? 60;
      if (fps != 30 && fps != 60 && fps != 120) fps = 60;
      music = p.getDouble('music') ?? 0.5;
      sfx = p.getDouble('sfx') ?? 0.8;
      name = p.getString('name') ?? 'Player';
      final a = p.getString('avatar');
      if (a != null) avatar = Avatar.fromJson(jsonDecode(a));
    } catch (_) {}
  }

  Future<void> save() async {
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('fps', fps);
      await p.setDouble('music', music);
      await p.setDouble('sfx', sfx);
      await p.setString('name', name);
      await p.setString('avatar', jsonEncode(avatar.toJson()));
    } catch (_) {}
  }
}
