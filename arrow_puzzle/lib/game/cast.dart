import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'levels.dart';

/// How a cast member is earned beyond coins.
enum CastGate { none, world, crowns }

/// One collectible character from the art set.
///
/// [portrait] is an index into the 20 shared portraits, so the album and the
/// in-game avatar always show the same crop.
@immutable
class CastMember {
  const CastMember({
    required this.id,
    required this.name,
    required this.title,
    required this.accent,
    required this.cost,
    this.gate = CastGate.none,
    this.gateValue = 0,
  });

  final int id;
  final String name;
  final String title;
  final Color accent;
  final int cost;
  final CastGate gate;
  final int gateValue;

  int get portrait => id;

  bool get free => cost == 0;

  /// Human-readable lock, empty when there is none.
  String get gateLabel => switch (gate) {
    CastGate.none => '',
    CastGate.world => 'Reach World ${gateValue + 1}',
    CastGate.crowns => 'Earn $gateValue crowns',
  };

  bool gateMet({required int unlocked, required int crowns}) => switch (gate) {
    CastGate.none => true,
    CastGate.world => unlocked > gateValue * LevelSpec.levelsPerWorld,
    CastGate.crowns => crowns >= gateValue,
  };
}

/// The full album. Ids double as portrait indexes into `assets/mascots/cast`.
class Cast {
  const Cast._();

  static const List<CastMember> members = [
    CastMember(
      id: 0,
      name: 'Navy Vanguard',
      title: 'First Steps',
      accent: Color(0xFF3B4A63),
      cost: 0,
    ),
    CastMember(
      id: 1,
      name: 'Indigo Scout',
      title: 'Paper Garden',
      accent: Color(0xFF4557A0),
      cost: 300,
    ),
    CastMember(
      id: 2,
      name: 'Midnight Envoy',
      title: 'Ink Wells',
      accent: Color(0xFF2F3B57),
      cost: 300,
    ),
    CastMember(
      id: 3,
      name: 'Slate Ranger',
      title: 'Bone Vault',
      accent: Color(0xFF55657A),
      cost: 350,
    ),
    CastMember(
      id: 4,
      name: 'Rose Heart',
      title: 'Heart Chamber',
      accent: Color(0xFFC25B7C),
      cost: 400,
    ),
    CastMember(
      id: 5,
      name: 'Violet Star',
      title: 'Star Atlas',
      accent: Color(0xFF7A5CA8),
      cost: 400,
    ),
    CastMember(
      id: 6,
      name: 'Jade Arrow',
      title: 'Deep Fold',
      accent: Color(0xFF2F8C74),
      cost: 450,
    ),
    CastMember(
      id: 7,
      name: 'Coral Flame',
      title: 'First Steps',
      accent: Color(0xFFD9614E),
      cost: 450,
    ),
    CastMember(
      id: 8,
      name: 'Teal Tide',
      title: 'Deep Fold',
      accent: Color(0xFF2B8E9E),
      cost: 700,
      gate: CastGate.world,
      gateValue: 2,
    ),
    CastMember(
      id: 9,
      name: 'Sage Gardener',
      title: 'Paper Garden',
      accent: Color(0xFF4F8A6D),
      cost: 700,
      gate: CastGate.world,
      gateValue: 1,
    ),
    CastMember(
      id: 10,
      name: 'Ink Scholar',
      title: 'Ink Wells',
      accent: Color(0xFF3E4C7A),
      cost: 750,
      gate: CastGate.world,
      gateValue: 2,
    ),
    CastMember(
      id: 11,
      name: 'Blush Bloom',
      title: 'Heart Chamber',
      accent: Color(0xFFD08A9E),
      cost: 750,
      gate: CastGate.world,
      gateValue: 3,
    ),
    CastMember(
      id: 12,
      name: 'Rose Petal',
      title: 'Heart Chamber',
      accent: Color(0xFFCE6F92),
      cost: 900,
      gate: CastGate.world,
      gateValue: 3,
    ),
    CastMember(
      id: 13,
      name: 'Pearl Rose',
      title: 'Heart Chamber',
      accent: Color(0xFFE08AA6),
      cost: 900,
      gate: CastGate.world,
      gateValue: 3,
    ),
    CastMember(
      id: 14,
      name: 'Royal Navy',
      title: 'Grand Finale',
      accent: Color(0xFF2A3550),
      cost: 1500,
      gate: CastGate.crowns,
      gateValue: 40,
    ),
    CastMember(
      id: 15,
      name: 'Amber Wanderer',
      title: 'Labyrinth',
      accent: Color(0xFFA8763E),
      cost: 900,
      gate: CastGate.world,
      gateValue: 4,
    ),
    CastMember(
      id: 16,
      name: 'Gold Sovereign',
      title: 'Crown Hall',
      accent: Color(0xFFB98825),
      cost: 1500,
      gate: CastGate.crowns,
      gateValue: 60,
    ),
    CastMember(
      id: 17,
      name: 'Gold Herald',
      title: 'Crown Hall',
      accent: Color(0xFFC99A2E),
      cost: 1800,
      gate: CastGate.crowns,
      gateValue: 90,
    ),
    CastMember(
      id: 18,
      name: 'Ivory Crown',
      title: 'Crown Hall',
      accent: Color(0xFFD8B45A),
      cost: 2200,
      gate: CastGate.crowns,
      gateValue: 120,
    ),
    CastMember(
      id: 19,
      name: 'Mint Sentinel',
      title: 'Star Atlas',
      accent: Color(0xFF3FA89B),
      cost: 1200,
      gate: CastGate.world,
      gateValue: 5,
    ),
  ];

  static CastMember? byId(int id) {
    if (id < 0 || id >= members.length) return null;
    return members[id];
  }

  static int get count => members.length;
}
