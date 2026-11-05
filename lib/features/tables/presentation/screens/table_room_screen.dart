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
  void practice() {
    final name = ref.read(authControllerProvider).user?.name ??
        ref.read(guestNameProvider);
    final selection =
        TableMatchSelection(room: widget.room, tier: TableTier.silver);
    Navigator.pushNamed(
        context, name == null ? AppRoutes.guestName : AppRoutes.guestOpponents,
        arguments: name == null
            ? selection
            : TableMatchArguments(playerName: name, selection: selection));
  }

  Future<void> create(CityStage stage) async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final seats = await showDialog<int>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text('${widget.room.cityName} • ${stage.name}'),
                  content: Text(
                      '${stage.stake} coins per player. Stakes are held only when everyone is ready. Choose room size, then share the room code.'),
                  actions: [
                    for (final count in [2, 3, 4])
                      TextButton(
                          onPressed: () => Navigator.pop(context, count),
                          child: Text('$count players'))
                  ]));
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
            final status = !signedIn
                ? 'Sign in to play for coins'
                : locked
                    ? '${stage?.gamesRemaining ?? '—'} more games in ${room.cityName}'
                    : !affordable
                        ? 'Not enough available coins'
                        : '${city!.gamesCompleted} city games completed';
            return TableCard(
                title: stage?.name ?? tier.title,
                subtitle: status,
                buyIn: stage?.stake.toString() ?? '—',
                reward: stage?.unlockAt.toString() ?? '—',
                rewardLabel: 'UNLOCK AT GAMES',
                badge: tier.badge,
                locked: locked,
                disabled: _creating || !signedIn || !affordable,
                wholeCardClickable: true,
                imageAsset: tier.imageAsset,
                onTap: () {
                  if (stage != null) create(stage);
                });
          });
    }

    return TablePageShell(
        title: room.title,
        titlePlateAsset: room == TableRoom.islamabad
            ? null
            : 'assets/images/cities/plates/${room.artwork}.png',
        backgroundAsset: room.backgroundAsset(
            dark: true,
            portrait: MediaQuery.sizeOf(context).height >
                MediaQuery.sizeOf(context).width),
        child: Column(children: [
          SizedBox(
              height: 40,
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                    tooltip: 'Practice against AI',
                    onPressed: _creating ? null : practice,
                    icon: const Icon(Icons.sports_esports_outlined, size: 24)),
                IconButton(
                    tooltip: signedIn ? 'Daily missions' : 'Sign in',
                    onPressed: () => Navigator.pushNamed(context,
                        signedIn ? AppRoutes.sideQuests : AppRoutes.login),
                    icon: Icon(signedIn ? Icons.task_alt : Icons.login,
                        size: 24)),
                if (signedIn)
                  IconButton(
                      tooltip: 'Refresh city progress',
                      icon: const Icon(Icons.refresh, size: 22),
                      onPressed: _creating
                          ? null
                          : () => ref.invalidate(cityProgressionProvider)),
                if (_creating)
                  const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2)),
              ])),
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
