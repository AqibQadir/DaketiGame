import '../../../../core/routes/game_popup_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/controllers/guest_name_provider.dart';
import '../../../game/presentation/controllers/game_controller.dart';
import '../../../quests/presentation/widgets/daily_missions_button.dart';
import '../../domain/city_progression.dart';
import '../../domain/table_room.dart';
import '../../domain/table_match_selection.dart';
import '../widgets/table_card.dart';
import '../widgets/focused_card_carousel.dart';
import '../widgets/table_page_shell.dart';

class TableRoomScreen extends ConsumerStatefulWidget {
  const TableRoomScreen(
      {super.key, required this.room, this.offlinePlayerName});
  final TableRoom room;
  final String? offlinePlayerName;
  @override
  ConsumerState<TableRoomScreen> createState() => _TableRoomScreenState();
}

class _TableRoomScreenState extends ConsumerState<TableRoomScreen> {
  int? _selectedTier;
  Future<void> practice(TableTier tier) async {
    if (widget.offlinePlayerName != null) {
      final selection = TableMatchSelection(room: widget.room, tier: tier);
      final success = await ref
          .read(gameControllerProvider.notifier)
          .createOfflineSoloGame(
              playerName: widget.offlinePlayerName!,
              city: widget.room.artwork,
              stage: tier.name,
              difficulty: selection.difficulty);
      if (!mounted) return;
      if (success) {
        Navigator.pushNamed(context, AppRoutes.game, arguments: selection);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(ref.read(gameControllerProvider).error ??
                'Unable to start offline practice.')));
      }
      return;
    }
    final name = ref.read(authControllerProvider).user?.name ??
        ref.read(guestNameProvider);
    final selection = TableMatchSelection(room: widget.room, tier: tier);
    Navigator.pushNamed(
        context, name == null ? AppRoutes.guestName : AppRoutes.guestOpponents,
        arguments: name == null
            ? selection
            : TableMatchArguments(playerName: name, selection: selection));
  }

  void previewLocked(TableTier tier, CityStage? stage, CityProgress? city) {
    Navigator.of(context).push<void>(GamePopupRoute<void>(
        settings: const RouteSettings(name: '/locked-stage-preview'),
        backgroundAsset: widget.room.stageSceneAsset,
        child: Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 700,
              height: 320,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 270,
                      height: 210,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset(tier.imageAsset, fit: BoxFit.cover),
                          const ColoredBox(color: Color(0xB9000000)),
                          Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(stage?.name ?? tier.title,
                                    style: const TextStyle(
                                        fontFamily: 'Dirty Brush',
                                        color: Color(0xFFFF8500),
                                        fontSize: 27)),
                                const Text('STAGE LOCKED',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 9)),
                                const SizedBox(height: 12),
                                const Icon(Icons.lock_rounded,
                                    color: Color(0xFFFF8500), size: 54),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _progressStat(
                                      city?.gamesCompleted.toString() ?? '—',
                                      'GAMES PLAYED',
                                    ),
                                    Container(
                                        width: 1,
                                        height: 36,
                                        color: Colors.white24),
                                    _progressStat(
                                      stage == null
                                          ? '—'
                                          : (city?.gamesLeftFor(stage) ??
                                                  stage.gamesRemaining)
                                              .toString(),
                                      'GAMES LEFT',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'IN ${widget.room.cityName.toUpperCase()}',
                                  style: const TextStyle(
                                      color: Colors.white60, fontSize: 9),
                                ),
                              ]),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                        stage == null
                            ? 'SIGN IN TO TRACK PROGRESS'
                            : '${city?.gamesLeftFor(stage) ?? stage.gamesRemaining} GAMES NEEDED TO UNLOCK THIS STAGE',
                        textAlign: TextAlign.center,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11)),
                  ]),
            ),
          ),
        )));
  }

  Widget _progressStat(String value, String label) => SizedBox(
        width: 110,
        child: Column(children: [
          Text(value,
              style: const TextStyle(
                  fontSize: 24,
                  height: 1.1,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 3),
          Text(label,
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 9,
                  fontWeight: FontWeight.w600)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final signedIn =
        ref.watch(authControllerProvider.select((s) => s.isAuthenticated));
    final progress = signedIn && widget.offlinePlayerName == null
        ? ref.watch(cityProgressionProvider)
        : null;
    final room = widget.room;
    Widget cards(CityProgression? all) {
      final city = all?.city(room.artwork);
      if (all != null && city == null) {
        return const Center(
            child: Text('This city is not currently available.'));
      }
      var highestUnlocked = 0;
      if (city != null) {
        for (var i = 0; i < TableTier.values.length; i++) {
          if (city.stage(TableTier.values[i].name)?.unlocked == true) {
            highestUnlocked = i;
          }
        }
      }
      return FocusedCardCarousel(
          pageKey: const ValueKey('table-tier-pages'),
          label: 'Tables',
          itemCount: TableTier.values.length,
          visibleCards: 4,
          looping: false,
          initialIndex: highestUnlocked,
          selectedItem: _selectedTier ?? highestUnlocked,
          itemBuilder: (context, index) {
            final tier = TableTier.values[index];
            final stage = city?.stage(tier.name);
            final locked = widget.offlinePlayerName != null
                ? false
                : signedIn
                    ? stage?.unlocked != true
                    : tier.locked;
            final status = widget.offlinePlayerName != null
                ? 'Offline AI • No rewards or progress'
                : locked
                    ? signedIn
                        ? '${stage == null ? '—' : city!.gamesLeftFor(stage)} games left to unlock'
                        : 'Sign in to track city progress'
                    : 'AI opponents • No coin stakes';
            return TableCard(
                homeStyle: true,
                title: stage?.name ?? tier.title,
                subtitle: status,
                buyIn: 'FREE',
                buyInLabel: 'AI PRACTICE',
                reward: widget.offlinePlayerName != null
                    ? ''
                    : city?.gamesCompleted.toString() ?? '—',
                rewardLabel:
                    widget.offlinePlayerName != null ? '' : 'GAMES PLAYED',
                badge: tier.badge,
                locked: locked,
                onLockedTap: () {
                  setState(() => _selectedTier = index);
                  previewLocked(tier, stage, city);
                },
                wholeCardClickable: true,
                imageAsset: tier.imageAsset,
                onTap: () {
                  setState(() => _selectedTier = index);
                  practice(tier);
                });
          });
    }

    return TablePageShell(
        offline: widget.offlinePlayerName != null,
        title: room.title,
        titlePlateAsset: room == TableRoom.islamabad
            ? null
            : 'assets/images/cities/plates/${room.artwork}.png',
        backgroundAsset: room.stageSceneAsset,
        bottomRight: widget.offlinePlayerName != null
            ? null
            : const Tooltip(
                message: 'Daily missions', child: DailyMissionsButton()),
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
                      data: cards));
  }
}
