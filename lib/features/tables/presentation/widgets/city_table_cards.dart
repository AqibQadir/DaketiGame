import '../../../../core/widgets/game_alert.dart';
import '../../../../core/widgets/game_button.dart';
import '../../../auth/presentation/widgets/account_required_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/city_progression.dart';
import '../../../../core/routes/app_routes.dart';
import '../../domain/table_room.dart';
import '../../domain/table_match_selection.dart';
import 'focused_card_carousel.dart';
import 'table_card.dart';

class CityTableCards extends ConsumerWidget {
  const CityTableCards({super.key, this.offlinePlayerName});
  final String? offlinePlayerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn =
        ref.watch(authControllerProvider.select((s) => s.isAuthenticated));
    final progress = signedIn && offlinePlayerName == null
        ? ref.watch(cityProgressionProvider).asData?.value
        : null;
    return FocusedCardCarousel(
      pageKey: const ValueKey('city-pages'),
      label: 'Cities',
      itemCount: TableRoom.values.length,
      visibleCards: 3,
      looping: false,
      initialIndex: ref.read(lastSelectedCityProvider) == null
          ? 0
          : (TableRoom.values.indexOf(ref.read(lastSelectedCityProvider)!) - 1)
              .clamp(0, TableRoom.values.length - 3),
      leadingCard: offlinePlayerName != null
          ? null
          : TableCard(
              key: const ValueKey('multiplayer-card'),
              homeStyle: true,
              guestLocked: !signedIn,
              title: 'APNA ADDA',
              subtitle: 'Doston Ke Saath Khelo!',
              buyIn: '',
              reward: '',
              badge: '',
              showValues: false,
              imageAsset: 'assets/images/multiplayer_friends.png',
              centerGraphic: const Align(
                alignment: Alignment.bottomCenter,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: 170, child: _MultiplayerCardFooter()),
                ),
              ),
              wholeCardClickable: true,
              onTap: () {
                final auth = ref.read(authControllerProvider);
                if (!auth.isAuthenticated) {
                  showFriendsSignupAlert(context);
                  return;
                }
                if (auth.user == null) {
                  ref.read(authControllerProvider.notifier).refreshSession();
                  showGameAlert(context, 'Loading your profile. Try again.');
                  return;
                }
                Navigator.pushNamed(context, AppRoutes.multiplayer,
                    arguments: auth.user!.name);
              },
            ),
      itemBuilder: (context, index) {
        final city = TableRoom.values[index];
        return TableCard(
            homeStyle: true,
            title: city.title,
            subtitle: city.subtitle,
            buyIn: offlinePlayerName != null
                ? 'FREE'
                : signedIn
                    ? progress
                            ?.city(city.artwork)
                            ?.stage('silver')
                            ?.stake
                            .toString() ??
                        '—'
                    : 'FREE',
            buyInLabel: offlinePlayerName != null
                ? 'OFFLINE PRACTICE'
                : signedIn
                    ? 'Entry'
                    : 'AI PRACTICE',
            reward: offlinePlayerName != null
                ? ''
                : progress?.city(city.artwork)?.gamesCompleted.toString() ??
                    '—',
            rewardLabel: offlinePlayerName != null ? '' : 'Matches',
            badge: '',
            wholeCardClickable: true,
            imageAsset: city.sceneAsset,
            onTap: () {
              ref.read(lastSelectedCityProvider.notifier).state = city;
              Navigator.pushNamed(context, AppRoutes.tableRoom,
                  arguments: offlinePlayerName == null
                      ? city
                      : OfflineRoomSelection(city, offlinePlayerName!));
            });
      },
    );
  }
}

class _MultiplayerCardFooter extends StatelessWidget {
  const _MultiplayerCardFooter();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(4, 7, 4, 7),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xB80F0905), Color(0xF20F0905)]),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _MultiplayerFeature(
                    icon: Icons.groups_rounded, label: 'Create Room'),
                _MultiplayerFeature(
                    icon: Icons.link_rounded, label: 'Invite Friends'),
                _MultiplayerFeature(
                    icon: Icons.sports_esports_outlined,
                    label: 'Play Together'),
              ])),
          const SizedBox(height: 5),
          const IgnorePointer(
            child: GameButton(
              text: 'Multiplayer',
              width: 105,
              fontSize: 14,
              onTap: null,
            ),
          ),
        ]),
      );
}

class _MultiplayerFeature extends StatelessWidget {
  const _MultiplayerFeature({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: const Color(0xFFFFA51F), size: 15),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                color: Colors.white, fontSize: 7, fontWeight: FontWeight.w600)),
      ]);
}
