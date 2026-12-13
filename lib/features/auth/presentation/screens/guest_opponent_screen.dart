import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../game/presentation/widgets/match_player_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../../core/widgets/game_button.dart';
import '../../../../core/widgets/game_close_button.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/player_photo.dart';
import '../controllers/auth_controller.dart';
import '../../../game/presentation/controllers/game_controller.dart';
import '../../../tables/domain/table_match_selection.dart';
import '../../../tables/domain/table_room.dart';

class GuestOpponentScreen extends ConsumerStatefulWidget {
  const GuestOpponentScreen({
    super.key,
    required this.playerName,
    this.tableSelection,
    this.multiplayerStake,
    this.multiplayerTitle,
  });

  final int? multiplayerStake;
  final String? multiplayerTitle;
  final String playerName;
  final TableMatchSelection? tableSelection;

  @override
  ConsumerState<GuestOpponentScreen> createState() =>
      _GuestOpponentScreenState();
}

class _GuestOpponentScreenState extends ConsumerState<GuestOpponentScreen> {
  final int portraitSeed = Random().nextInt(30);
  int opponents = 2;
  String difficulty = 'master';
  bool offline = false;

  Future<void> startGame() async {
    if (widget.multiplayerStake != null) {
      Navigator.pop(context, opponents);
      return;
    }
    final game = ref.read(gameControllerProvider.notifier);
    final success = offline
        ? await game.createOfflineSoloGame(
            playerName: widget.playerName,
            city: widget.tableSelection?.room.artwork,
            stage: widget.tableSelection?.tier.name,
            difficulty: widget.tableSelection?.difficulty ?? difficulty,
          )
        : await game.createSoloGame(
            playerName: widget.playerName,
            aiCount: 2,
            city: widget.tableSelection?.room.artwork,
            stage: widget.tableSelection?.tier.name,
            difficulty: widget.tableSelection?.difficulty ?? difficulty,
          );
    if (!mounted) return;
    if (success) {
      final gameId = ref.read(gameControllerProvider).gameId;
      if (gameId != null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt('solo_portraits_$gameId', portraitSeed);
          ref.invalidate(soloPortraitSeedProvider(gameId));
        } catch (_) {}
      }
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.game,
        (route) =>
            route.settings.name == AppRoutes.tables ||
            route.settings.name == AppRoutes.home,
        arguments: widget.tableSelection,
      );
      return;
    }
    showGameAlert(
      context,
      ref.read(gameControllerProvider).error ?? 'Unable to start the game.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(gameControllerProvider).isLoading;
    if (widget.multiplayerStake == null) return _buildSolo(loading);
    return Scaffold(
      body: GameBackground(
        child: SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.center,
            child: SizedBox(
              width: 844,
              height: 390,
              child: Stack(children: [
                Positioned(
                  left: 20,
                  top: 18,
                  child: GameCloseButton(
                    size: 54,
                    onTap: Navigator.of(context).pop,
                  ),
                ),
                Center(
                  child: GlassPanel(
                    width: 470,
                    height: 330,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 38,
                      vertical: 20,
                    ),
                    child: Column(children: [
                      Text(
                        widget.multiplayerStake != null
                            ? 'CHOOSE YOUR PLAYERS'
                            : 'PLAY AGAINST AI',
                        style: const TextStyle(
                          fontFamily: 'Dirty Brush',
                          fontSize: 24,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Playing as ${widget.playerName}',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.multiplayerStake != null
                            ? '${widget.multiplayerStake} coins per player • $opponents players'
                            : 'You will play against $opponents AI opponents.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      if (widget.multiplayerStake == null)
                        const Column(children: [
                          Icon(Icons.groups, color: AppColors.orange, size: 38),
                          SizedBox(height: 8),
                          Text('YOU + 2 AI PLAYERS',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                        ])
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                              widget.multiplayerStake != null ||
                                      widget.tableSelection == null
                                  ? 3
                                  : 2, (index) {
                            final isCustom = widget.multiplayerStake == null &&
                                widget.tableSelection == null &&
                                index == 0;
                            final count = index +
                                (widget.multiplayerStake != null
                                    ? 2
                                    : widget.tableSelection == null
                                        ? 1
                                        : 2);
                            final selected = !isCustom && opponents == count;
                            return Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: InkWell(
                                onTap: () {
                                  if (isCustom) {
                                    Navigator.pushNamed(
                                      context,
                                      AppRoutes.multiplayer,
                                      arguments: widget.playerName,
                                    );
                                    return;
                                  }
                                  setState(() => opponents = count);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 100,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xAA5A361E)
                                        : const Color(0xA31A1714),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.orange
                                          : AppColors.panelBorder,
                                      width: selected ? 2 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        isCustom
                                            ? Icons.group_add_rounded
                                            : Icons.groups,
                                        color: selected
                                            ? AppColors.orange
                                            : AppColors.cream,
                                        size: 28,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        isCustom
                                            ? 'CUSTOM'
                                            : widget.multiplayerStake != null
                                                ? '$count PLAYERS'
                                                : '$count OPPONENTS',
                                        style: const TextStyle(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      const SizedBox(height: 12),
                      if (widget.multiplayerStake != null)
                        Text('${widget.multiplayerTitle} • COIN MULTIPLAYER',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 10))
                      else if (widget.tableSelection != null)
                        Text(
                          '${widget.tableSelection!.room.title} • FREE AI PRACTICE • NO COIN STAKES',
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 10),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'AI DIFFICULTY',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 12),
                            _DifficultyOption(
                              label: 'BEGINNER',
                              selected: difficulty == 'beginner',
                              onTap: () =>
                                  setState(() => difficulty = 'beginner'),
                            ),
                            const SizedBox(width: 8),
                            _DifficultyOption(
                              label: 'MASTER',
                              selected: difficulty == 'master',
                              onTap: () =>
                                  setState(() => difficulty = 'master'),
                            ),
                          ],
                        ),
                      if (widget.multiplayerStake == null)
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Checkbox(
                                  activeColor: const Color(0xFFFF8500),
                                  value: offline,
                                  onChanged: loading
                                      ? null
                                      : (v) =>
                                          setState(() => offline = v ?? false)),
                              const Flexible(
                                  child: Text(
                                      'OFFLINE PRACTICE • NO COINS OR UNLOCKS',
                                      style: TextStyle(
                                          fontSize: 9, color: Colors.white70))),
                            ]),
                      const Spacer(),
                      GameButton(
                        text: 'Play',
                        isLoading: loading,
                        width: 155,
                        onTap: loading ? null : startGame,
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSolo(bool loading) {
    final tier = widget.tableSelection?.tier;
    final opponentName = tier?.difficultyLabel ??
        (difficulty == 'beginner' ? 'Baccha' : 'Ustaad');
    return Scaffold(
      body: GameBackground(
        child: Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 844,
              height: 390,
              child: Stack(children: [
                Positioned(
                    left: 20,
                    top: 18,
                    child: GameCloseButton(
                        size: 54, onTap: Navigator.of(context).pop)),
                Center(
                    child: GlassPanel(
                  width: 430,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('${opponentName.toUpperCase()} CHALLENGE',
                            style: const TextStyle(
                                color: AppColors.orange,
                                fontSize: 25,
                                fontFamily: 'Dirty Brush')),
                        const SizedBox(height: 4),
                        const Text('DUM HAI TOH KHEL KE DIKHAO!',
                            style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 7),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _playerSeat('You', PlayerPhoto(url: ref.watch(authControllerProvider).user?.imageUrl)),
                              _playerSeat(
                                  '$opponentName 1', Image.asset(soloPortraits(portraitSeed)[0].avatarAsset, fit: BoxFit.cover)),
                              _playerSeat(
                                  '$opponentName 2', Image.asset(soloPortraits(portraitSeed)[1].avatarAsset, fit: BoxFit.cover)),
                            ]),
                        const SizedBox(height: 5),
                        Text(
                            '${(widget.tableSelection?.room.cityName ?? 'Practice').toUpperCase()} • FREE PRACTICE',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        const Text('COINS AT RISK: 0', style: TextStyle(color: Color(0xFFFF8500), fontSize: 12, fontWeight: FontWeight.bold)),
                        if (tier == null)
                          Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _DifficultyOption(
                                    label: 'BEGINNER',
                                    selected: difficulty == 'beginner',
                                    onTap: () => setState(
                                        () => difficulty = 'beginner')),
                                const SizedBox(width: 8),
                                _DifficultyOption(
                                    label: 'MASTER',
                                    selected: difficulty == 'master',
                                    onTap: () =>
                                        setState(() => difficulty = 'master')),
                              ]),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                  value: offline,
                                  onChanged: loading
                                      ? null
                                      : (value) => setState(
                                          () => offline = value ?? false)),
                              const Text('PLAY OFFLINE',
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                              IconButton(
                                  tooltip: 'About offline practice',
                                  iconSize: 18,
                                  onPressed: () => showGameAlert(context,
                                      'Offline games do not earn coins, mission progress, city unlocks, points, or history.',
                                      title: 'OFFLINE PRACTICE'),
                                  icon: const Icon(Icons.info_outline,
                                      color: Colors.white70)),
                            ]),
                        if (offline)
                          const Text('No rewards or progress',
                              style: TextStyle(
                                  color: Color(0xFFFFC16B), fontSize: 10)),
                    const SizedBox(height: 6),
                    GameButton(
                      text: 'Chalo Khelein!',
                      width: 160,
                      fontSize: 18,
                      isLoading: loading,
                      onTap: loading ? null : startGame,
                    ),
                  ]),
                )),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _playerSeat(String label, Widget image) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Column(children: [
          CircleAvatar(
              radius: 23,
              backgroundColor: const Color(0xFF33251C),
              child: ClipOval(child: SizedBox.expand(child: image))),
          const SizedBox(height: 5),
          Text(label.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
        ]),
      );
}

class _DifficultyOption extends StatelessWidget {
  const _DifficultyOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 27,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xAA5A361E) : const Color(0xA31A1714),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.orange : AppColors.panelBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.orange : AppColors.cream,
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
}
