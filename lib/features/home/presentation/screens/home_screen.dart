import '../../../../core/widgets/player_photo.dart';
import '../../../../core/widgets/game_viewport.dart';
import '../../../../core/widgets/game_navigation_footer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../access/presentation/access_controller.dart';
import '../../../access/presentation/waitlist_screen.dart';
import '../../../auth/presentation/controllers/guest_name_provider.dart';
import '../../../tables/presentation/widgets/city_table_cards.dart';
import '../../../../core/widgets/daketi_logo.dart';
import '../../../game/presentation/controllers/game_controller.dart';
import '../../../game/domain/models/daketi_game.dart';
import '../../../wallet/domain/starting_balance.dart';
import '../../../friends/domain/friends_controller.dart';
import '../../../quests/presentation/widgets/daily_missions_button.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Object? promptedGame;

  Future<void> offerRecentGame() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final active =
        await ref.read(gameControllerProvider.notifier).hasActivePreviousGame();
    if (!active || !mounted || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final join = await showGameConfirmation(
      context,
      title: 'BACK TO THE TABLE?',
      message: 'You have a recent match. Would you like to join it again?',
      confirmText: 'Join',
    );
    if (!mounted || !join) return;
    final resumed =
        await ref.read(gameControllerProvider.notifier).resumePreviousGame();
    if (!mounted) return;
    if (!resumed) {
      showGameAlert(
          context,
          ref.read(gameControllerProvider).error ??
              'Unable to rejoin. Please try again.');
      return;
    }
    final game = ref.read(gameControllerProvider).game;
    Navigator.pushNamed(
        context,
        game?.status == DaketiGameStatus.waiting
            ? AppRoutes.waitingRoom
            : AppRoutes.game);
  }

  Widget buildCounter({
    required IconData icon,
    required String value,
  }) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.tile,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: AppColors.tileBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppColors.orange,
            size: 14,
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    if (auth.isAuthenticated &&
        ref.watch(accessControllerProvider).waitlist?.canPlay != true) {
      return const WaitlistScreen();
    }
    final user = auth.user;
    final balance = ref.watch(startingBalanceProvider);
    final session = ref.watch(gameControllerProvider);
    if (session.previousGame != null && promptedGame != session.previousGame) {
      promptedGame = session.previousGame;
      WidgetsBinding.instance.addPostFrameCallback((_) => offerRecentGame());
    }
    final guestName = ref.watch(guestNameProvider)?.trim();
    final hasGuestIdentity = guestName != null && guestName.isNotEmpty;
    return Scaffold(
      body: GameBackground(
        child: GameViewport(
            child: Stack(
          children: [
            Positioned(
              right: 16,
              top: 12,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(context, AppRoutes.wallet),
                    child: buildCounter(icon: Icons.monetization_on, value: balance.coinLabel),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                button: true,
                label: 'Open profile',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.profile),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFF8500), width: 2)),
                        child: CircleAvatar(
                        radius: 23,
                        backgroundColor: const Color(0xFFE0CDB9),
                        child: SizedBox.expand(
                            child: ClipOval(
                                child: PlayerPhoto(url: user?.imageUrl))),
                      )),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name.toUpperCase() ??
                                (hasGuestIdentity
                                    ? guestName.toUpperCase()
                                    : 'GUEST PLAYER'),
                            style: const TextStyle(
                              color: Color(0xFFFFD699),
                              fontFamily: 'Dirty Brush',
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            user == null
                                ? 'GUEST'
                                : auth.stats.level == null
                                    ? 'PERSONAL'
                                    : '${auth.stats.level!.name} • Level ${auth.stats.level!.number}',
                            style: const TextStyle(fontSize: 10),
                          ),
                          if (auth.stats.level case final level?) ...[
                            const SizedBox(height: 3),
                            SizedBox(
                                width: 125,
                                child: LinearProgressIndicator(
                                    value:
                                        level.isTop ? 1 : level.progress / 100,
                                    minHeight: 4,
                                    color: AppColors.orange,
                                    backgroundColor: const Color(0xFF554539))),
                            Text(
                                level.isTop
                                    ? 'Highest level reached'
                                    : '${level.pointsToNext ?? 0} pts to ${level.nextName ?? 'next level'}',
                                style: const TextStyle(
                                    fontSize: 8, color: Colors.white70)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                  ),
                ],
              ),
            ),
            const Positioned(
                top: 12, left: 16, child: DaketiLogo(width: 116, height: 45)),
            const GameNavigationFooter(),
            if (!auth.isAuthenticated)
              const Positioned(
                  left: 140,
                  right: 90,
                  bottom: 20,
                  child: Text(
                      'Guest coins transfer at signup • Guest games are not saved',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 9))),
            if (auth.isAuthenticated &&
                (ref.watch(friendsProvider).incoming.isNotEmpty ||
                    ref
                        .watch(friendsProvider)
                        .invitations
                        .any((i) => i.remaining > 0)))
              Positioned(
                  right: 65,
                  bottom: 18,
                  child: TextButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.friends),
                      icon: const Icon(Icons.notifications_active, size: 18),
                      label: Text(
                          '${ref.watch(friendsProvider).incoming.length + ref.watch(friendsProvider).invitations.where((i) => i.remaining > 0).length} new'))),
            Positioned(
              right: 18,
              bottom: 18,
              child: const DailyMissionsButton(),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: 72,
              bottom: 38,
              child: CityTableCards(),
            ),

          ],
        )),
      ),
    );
  }
}
