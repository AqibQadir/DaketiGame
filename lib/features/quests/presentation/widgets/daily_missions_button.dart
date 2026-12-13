import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_icon_button.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/account_required_screen.dart';
import '../../domain/daily_missions.dart';

class DailyMissionsButton extends ConsumerWidget {
  const DailyMissionsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn =
        ref.watch(authControllerProvider.select((s) => s.isAuthenticated));
    final claimable = signedIn &&
        (ref.watch(dailyMissionsProvider).asData?.value.missions.any(
                  (mission) => mission.claimable && !mission.claimed,
                ) ??
            false);
    return Stack(clipBehavior: Clip.none, children: [
      GameIconButton(
        icon: Icons.task_alt,
        label: 'Daily missions',
        showLabel: false,
        onTap: () {
          if (signedIn) {
            Navigator.pushNamed(context, AppRoutes.sideQuests);
          } else {
            showRewardsSignupAlert(context);
          }
        },
      ),
      if (claimable)
        const Positioned(right: -5, top: -7, child: _PulsingStar()),
    ]);
  }
}

class _PulsingStar extends StatefulWidget {
  const _PulsingStar();
  @override
  State<_PulsingStar> createState() => _PulsingStarState();
}

class _PulsingStarState extends State<_PulsingStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 750))
    ..repeat(reverse: true);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Daily mission reward available',
        child: ScaleTransition(
          scale: Tween<double>(begin: .85, end: 1.2).animate(
              CurvedAnimation(parent: controller, curve: Curves.easeInOut)),
          child: const Icon(Icons.stars_rounded,
              key: ValueKey('claimable-mission-star'),
              size: 21,
              color: Color(0xFFFFB83F)),
        ),
      );
}
