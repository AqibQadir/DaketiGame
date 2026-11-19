import '../../../../core/routes/game_popup_route.dart';
import '../../../../core/widgets/game_icon_button.dart';
import '../../../../core/widgets/game_styled_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/controllers/guest_name_provider.dart';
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

  void previewLocked(TableTier tier, CityStage? stage, CityProgress? city) {
    final threshold = stage?.unlockAt ?? int.parse(tier.reward);
    Navigator.of(context).push<void>(GamePopupRoute<void>(
        settings: const RouteSettings(name: '/locked-stage-preview'),
        backgroundAsset: widget.room.stageSceneAsset,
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
                        '${city?.gamesCompleted ?? 0}/$threshold games completed in ${widget.room.cityName}.'),
                    const SizedBox(height: 8),
                    Text(
                        stage == null
                            ? 'Sign in to track progress.'
                            : '${city?.gamesLeftFor(stage) ?? stage.gamesRemaining} games left to unlock',
                        style: const TextStyle(color: Colors.white)),
                  ])),
            ]),

          ]),
        )));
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
            final status = locked
                ? signedIn
                    ? '${stage == null ? '—' : city!.gamesLeftFor(stage)} games left to unlock'
                    : 'Sign in to track city progress'
                : 'AI opponents • No coin stakes';
            return TableCard(
                title: stage?.name ?? tier.title,
                subtitle: status,
                buyIn: 'FREE',
                buyInLabel: 'AI PRACTICE',
                reward: stage?.unlockAt.toString() ?? tier.reward,
                rewardLabel: 'UNLOCK AT GAMES',
                badge: tier.badge,
                locked: locked,
                onLockedTap: () => previewLocked(tier, stage, city),
                wholeCardClickable: true,
                imageAsset: tier.imageAsset,
                onTap: () => practice(tier));
          });
    }

    return TablePageShell(
        title: room.title,
        titlePlateAsset: room == TableRoom.islamabad
            ? null
            : 'assets/images/cities/plates/${room.artwork}.png',
        backgroundAsset: room.stageSceneAsset,
        bottomRight: Tooltip(
            message: 'Daily missions',
            child: GameIconButton(
                icon: Icons.task_alt,
                label: 'Daily missions',
                showLabel: false,
                onTap: () => Navigator.pushNamed(context,
                    signedIn ? AppRoutes.sideQuests : AppRoutes.login))),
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
