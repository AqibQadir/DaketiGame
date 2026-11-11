import '../../../../core/routes/game_popup_route.dart';
import '../../../auth/presentation/screens/guest_opponent_screen.dart';
import '../../../../core/widgets/game_icon_button.dart';
import '../../../../core/widgets/game_styled_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/controllers/guest_name_provider.dart';
import '../../../game/presentation/controllers/game_controller.dart';
import '../../domain/city_progression.dart';
import '../../domain/table_room.dart';
import '../../domain/table_match_selection.dart';
import '../widgets/table_card.dart';
import '../widgets/focused_card_carousel.dart';
import '../widgets/table_page_shell.dart';

class TableRoomScreen extends ConsumerStatefulWidget {
  const TableRoomScreen({super.key, required this.room});
  final TableRoom room;
  @override
  ConsumerState<TableRoomScreen> createState() => _TableRoomScreenState();
}

class _TableRoomScreenState extends ConsumerState<TableRoomScreen> {
  bool _creating = false;
  bool _coinMode = false;
  void practice(TableTier tier) {
    final name = ref.read(authControllerProvider).user?.name ??
        ref.read(guestNameProvider);
    final selection = TableMatchSelection(room: widget.room, tier: tier);
    Navigator.pushNamed(
        context, name == null ? AppRoutes.guestName : AppRoutes.guestOpponents,
        arguments: name == null
            ? selection
            : TableMatchArguments(playerName: name, selection: selection));
  }

  void previewLocked(TableTier tier, CityStage? stage) {
    final threshold = stage?.unlockAt ?? int.parse(tier.reward);
    Navigator.of(context).push<void>(GamePopupRoute<void>(
        settings: const RouteSettings(name: '/locked-stage-preview'),
        child: GameStyledDialog(
          showClose: false,
          maxWidth: 370,
          title: Text(stage?.name ?? tier.title),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(tier.imageAsset,
                      width: 76, height: 92, fit: BoxFit.cover)),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('STAGE LOCKED',
                        style: TextStyle(
                            color: Color(0xFFFFC16B),
                            fontSize: 12,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                        'Complete $threshold coin games in ${widget.room.cityName}.'),
                    const SizedBox(height: 8),
                    Text(
                        stage == null
                            ? 'Sign in to track progress.'
                            : '${stage.gamesRemaining} games remaining',
                        style: const TextStyle(color: Colors.white)),
                  ])),
            ]),
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: Colors.white24)),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Expanded(child: Text('Multiplayer stake')),
              Text('${stage?.stake ?? int.parse(tier.buyIn)} coins',
                  style: const TextStyle(color: Color(0xFFFFC16B))),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Expanded(child: Text('Free AI practice')),
              Text(
                  TableMatchSelection(room: widget.room, tier: tier)
                      .difficulty
                      .toUpperCase(),
                  style: const TextStyle(color: Colors.white)),
            ]),
          ]),
        )));
  }

  Future<void> create(CityStage stage) async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final seats = await Navigator.of(context).push<int>(GamePopupRoute<int>(
          settings: const RouteSettings(name: '/table-player-setup'),
          child: GuestOpponentScreen(
              playerName: ref.read(authControllerProvider).user?.name ?? '',
              multiplayerStake: stage.stake,
              multiplayerTitle: '${widget.room.cityName} • ${stage.name}')));
      if (!mounted || seats == null) return;
      final name = ref.read(authControllerProvider).user?.name;
      if (name == null || name.isEmpty) {
        showGameAlert(context, 'Please sign in and load your profile first.');
        return;
      }
      final success = await ref
          .read(gameControllerProvider.notifier)
          .createMultiplayerRoom(
              playerName: name,
              maxPlayers: seats,
              city: widget.room.artwork,
              stage: stage.id);
      if (!mounted) return;
      ref.invalidate(cityProgressionProvider);
      if (success) {
        Navigator.pushNamed(context, AppRoutes.waitingRoom);
      } else {
        showGameAlert(
            context,
            ref.read(gameControllerProvider).error ??
                'Unable to create this table.');
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn =
        ref.watch(authControllerProvider.select((s) => s.isAuthenticated));
    final progress = signedIn ? ref.watch(cityProgressionProvider) : null;
    final room = widget.room;
    Widget cards(CityProgression? all) {
      final city = all?.city(room.artwork);
      if (all != null && city == null) {
        return const Center(
            child: Text('This city is not currently available.'));
      }
      return FocusedCardCarousel(
          pageKey: const ValueKey('table-tier-pages'),
          label: 'Tables',
          itemCount: TableTier.values.length,
          itemBuilder: (context, index) {
            final tier = TableTier.values[index];
            final stage = city?.stage(tier.name);
            final locked = signedIn ? stage?.unlocked != true : tier.locked;
            final affordable =
                stage != null && all != null && all.available >= stage.stake;
            final status = !_coinMode
                ? locked
                    ? signedIn
                        ? '${stage?.gamesRemaining ?? '—'} more coin games in ${room.cityName}'
                        : 'Sign in and complete coin games to unlock'
                    : 'AI opponents • No coin stakes'
                : !signedIn
                    ? 'Sign in to play for coins'
                    : locked
                        ? '${stage?.gamesRemaining ?? '—'} more games in ${room.cityName}'
                        : !affordable
                            ? 'Not enough available coins'
                            : '${city!.gamesCompleted} city games completed';
            return TableCard(
                title: _coinMode ? stage?.name ?? tier.title : tier.title,
                subtitle: status,
                buyIn: _coinMode ? stage?.stake.toString() ?? '—' : 'FREE',
                buyInLabel: _coinMode ? 'BUY IN' : 'AI PRACTICE',
                reward: _coinMode
                    ? stage?.unlockAt.toString() ?? '—'
                    : TableMatchSelection(room: room, tier: tier)
                        .difficulty
                        .toUpperCase(),
                rewardLabel: _coinMode ? 'UNLOCK AT GAMES' : 'DIFFICULTY',
                badge: tier.badge,
                locked: locked,
                onLockedTap: () => previewLocked(tier, stage),
                disabled:
                    _creating || (_coinMode && (!signedIn || !affordable)),
                wholeCardClickable: true,
                imageAsset: tier.imageAsset,
                onTap: () {
                  if (!_coinMode) {
                    practice(tier);
                  } else if (stage != null) {
                    create(stage);
                  }
                });
          });
    }

    return TablePageShell(
        title: room.title,
        titlePlateAsset: room == TableRoom.islamabad
            ? null
            : 'assets/images/cities/plates/${room.artwork}.png',
        backgroundAsset: room.stageSceneAsset,
        bottomRight: Row(mainAxisSize: MainAxisSize.min, children: [
          Tooltip(
              message: 'Daily missions',
              child: GameIconButton(
                  icon: Icons.task_alt,
                  label: 'Daily missions',
                  showLabel: false,
                  onTap: () => Navigator.pushNamed(context,
                      signedIn ? AppRoutes.sideQuests : AppRoutes.login))),
          const SizedBox(width: 8),
          Tooltip(
              message: _coinMode ? 'Practice against AI' : 'Play for coins',
              child: GameIconButton(
                  icon:
                      _coinMode ? Icons.sports_esports_outlined : Icons.groups,
                  label: _coinMode ? 'AI practice' : 'Multiplayer',
                  showLabel: false,
                  onTap: _creating
                      ? null
                      : () => setState(() => _coinMode = !_coinMode))),
        ]),
        child: Column(children: [
          const SizedBox(height: 40),
          Expanded(
              child: progress == null
                  ? cards(null)
                  : progress.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => Center(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                const Text('Unable to load city progress.'),
                                TextButton(
                                    onPressed: () =>
                                        ref.invalidate(cityProgressionProvider),
                                    child: const Text('Try again'))
                              ])),
                      data: cards)),
        ]));
  }
}
