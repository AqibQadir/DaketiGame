import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../../core/widgets/game_button.dart';
import '../../../../core/widgets/game_close_button.dart';
import '../../../../core/widgets/glass_panel.dart';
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
  int opponents = 2;
  String difficulty = 'master';

  Future<void> startGame() async {
    if (widget.multiplayerStake != null) {
      Navigator.pop(context, opponents);
      return;
    }
    final success =
        await ref.read(gameControllerProvider.notifier).createSoloGame(
              playerName: widget.playerName,
              aiCount: 2,
              city: widget.tableSelection?.room.artwork,
              stage: widget.tableSelection?.tier.name,
              difficulty: widget.tableSelection?.difficulty ?? difficulty,
            );
    if (!mounted) return;
    if (success) {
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
