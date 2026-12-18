import 'package:flutter/material.dart';

import '../game/cast.dart';
import '../game/levels.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/sound_service.dart';
import '../ui/controls.dart';
import '../ui/mascots.dart';
import '../ui/theme.dart';

/// The collection album: buy a character with coins, then wear her everywhere
/// the game shows an avatar.
class CastScreen extends StatefulWidget {
  const CastScreen({super.key});

  @override
  State<CastScreen> createState() => _CastScreenState();
}

class _CastScreenState extends State<CastScreen> {
  AppState get _state => AppState.instance;

  @override
  void initState() {
    super.initState();
    Analytics.screen('cast');
    _state.load();
  }

  Future<void> _tapMember(CastMember member) async {
    final state = _state;
    if (state.ownsCast(member.id)) {
      await state.equipCast(member.id);
      FeedbackService.tap();
      SoundService.play(Sfx.tap);
      return;
    }
    if (!state.castGateMet(member)) {
      Analytics.capture('character_locked_tapped', {
        'cast_id': member.id,
        'name': member.name,
        'reason': 'gate',
        'gate': member.gateLabel,
        'cost': member.cost,
        'coins': state.coins,
      });
      _toast(member.gateLabel);
      return;
    }
    if (state.coins < member.cost) {
      Analytics.capture('character_locked_tapped', {
        'cast_id': member.id,
        'name': member.name,
        'reason': 'coins',
        'cost': member.cost,
        'coins': state.coins,
        'short_by': member.cost - state.coins,
      });
      _toast('Not enough coins — you need ${member.cost}.');
      return;
    }
    final ok = await state.unlockCast(member.id);
    if (!ok || !mounted) return;
    FeedbackService.win();
    SoundService.play(Sfx.coin);
    await state.equipCast(member.id);
    if (!mounted) return;
    _toast('${member.name} joined the cast.');
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _state,
          builder: (context, _) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleIconButton(
                                  icon: Icons.chevron_left_rounded,
                                  onTap: () => Navigator.of(context).pop(),
                                ),
                                const Spacer(),
                                CoinPill(coins: _state.coins),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const Text('THE CAST', style: kLabelStyle),
                            const SizedBox(height: 6),
                            Text(
                              'Collect them all',
                              style: kTitleStyle.copyWith(fontSize: 30),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_state.castOwnedCount} of ${Cast.count} '
                              'collected · buy with coins, then equip her',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.muted,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 190,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: 0.72,
                            ),
                        delegate: SliverChildListDelegate([
                          _AutoTile(
                            equipped: _state.equippedCast < 0,
                            world: LevelSpec.worldOf(_state.nextLevel),
                            onTap: () async {
                              await _state.equipCast(-1);
                              FeedbackService.tap();
                              SoundService.play(Sfx.tap);
                            },
                          ),
                          for (final member in Cast.members)
                            _CastTile(
                              member: member,
                              owned: _state.ownsCast(member.id),
                              equipped:
                                  _state.ownsCast(member.id) &&
                                  _state.equippedCast == member.id,
                              gateMet: _state.castGateMet(member),
                              affordable: _state.coins >= member.cost,
                              onTap: () => _tapMember(member),
                            ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CastTile extends StatelessWidget {
  const _CastTile({
    required this.member,
    required this.owned,
    required this.equipped,
    required this.gateMet,
    required this.affordable,
    required this.onTap,
  });

  final CastMember member;
  final bool owned;
  final bool equipped;
  final bool gateMet;
  final bool affordable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locked = !owned;
    final dim = locked && !gateMet;
    final accent = member.accent;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: equipped ? accent : AppColors.line,
              width: equipped ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: Color.lerp(accent, Colors.white, 0.88)!),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          Mascots.cast(member.portrait),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          filterQuality: FilterQuality.medium,
                          color: dim ? Colors.grey : null,
                          colorBlendMode: dim ? BlendMode.saturation : null,
                        ),
                      ),
                    ),
                    if (locked)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppColors.ink.withValues(alpha: 0.72),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            gateMet
                                ? Icons.lock_open_rounded
                                : Icons.lock_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (equipped)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'WORN',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (owned)
                      Text(
                        equipped ? 'Equipped' : 'Tap to equip',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: equipped ? accent : AppColors.muted,
                        ),
                      )
                    else if (!gateMet)
                      Text(
                        member.gateLabel,
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 10.5,
                          height: 1.25,
                          color: AppColors.muted,
                        ),
                      )
                    else
                      Row(
                        children: [
                          Icon(
                            Icons.monetization_on_rounded,
                            size: 13,
                            color: affordable
                                ? AppColors.gold
                                : AppColors.muted,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${member.cost}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: affordable
                                  ? AppColors.ink
                                  : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AutoTile extends StatelessWidget {
  const _AutoTile({
    required this.equipped,
    required this.world,
    required this.onTap,
  });

  final bool equipped;
  final World world;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: equipped ? world.accent : AppColors.line,
              width: equipped ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: Color.lerp(world.accent, Colors.white, 0.88)!,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          Mascots.portrait(world.index),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                    if (equipped)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: world.accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'WORN',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'World mascot',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Follows the world',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
