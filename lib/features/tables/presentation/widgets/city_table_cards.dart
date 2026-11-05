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
            imageAsset: city.backgroundAsset(portrait: true),
            onTap: () => Navigator.pushNamed(context, AppRoutes.tableRoom,
                arguments: city));
      },
    );
  }
}
