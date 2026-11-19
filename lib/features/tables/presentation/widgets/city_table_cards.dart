import 'multiplayer_emblem.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../auth/presentation/widgets/account_required_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/city_progression.dart';
import '../../../../core/routes/app_routes.dart';
import '../../domain/table_room.dart';
import 'focused_card_carousel.dart';
import 'table_card.dart';

class CityTableCards extends ConsumerWidget {
  const CityTableCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn =
        ref.watch(authControllerProvider.select((s) => s.isAuthenticated));
    final progress =
        signedIn ? ref.watch(cityProgressionProvider).asData?.value : null;
    return FocusedCardCarousel(
      pageKey: const ValueKey('city-pages'),
      label: 'Cities',
      itemCount: TableRoom.values.length,
      visibleCards: 3,
      looping: false,
      leadingCard: TableCard(
        key: const ValueKey('multiplayer-card'),
        title: 'MULTIPLAYER',
        subtitle: 'CREATE OR JOIN A ROOM',
        buyIn: '',
        reward: '',
        badge: '',
        showValues: false,
        centerGraphic: const MultiplayerEmblem(),
        backgroundColor: const Color(0xFF9D5000),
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
            title: city.title,
            subtitle: city.subtitle,
            buyIn: signedIn
                ? progress
                        ?.city(city.artwork)
                        ?.stage('silver')
                        ?.stake
                        .toString() ??
                    '—'
                : 'FREE',
            buyInLabel: signedIn ? 'FROM COINS' : 'AI PRACTICE',
            reward:
                progress?.city(city.artwork)?.gamesCompleted.toString() ?? '—',
            rewardLabel: 'CITY GAMES',
            badge: '',
            wholeCardClickable: true,
            imageAsset: city.sceneAsset,
            onTap: () => Navigator.pushNamed(context, AppRoutes.tableRoom,
                arguments: city));
      },
    );
  }
}
