import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/notification_toggle.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../../core/widgets/game_button.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/presentation/widgets/account_options_dialog.dart';
import '../../../profile/presentation/widgets/profile_edit_dialog.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_close_button.dart';
import '../../../../core/widgets/glass_panel.dart';

class GeneralSettingsScreen extends ConsumerWidget {
  const GeneralSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    void accountAction(Widget dialog) {
      if (user == null) {
        showGameAlert(context, 'Sign in to manage your account.');
      } else {
        showDialog<void>(context: context, builder: (_) => dialog);
      }
    }

    return Scaffold(
      body: GameBackground(
        child: Stack(children: [
          Positioned(
              left: 18,
              top: 18,
              child: GameCloseButton(onTap: Navigator.of(context).pop)),
          Center(
              child: GlassPanel(
            width: 600,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('ACCOUNT SETTINGS',
                  style: TextStyle(
                      fontFamily: 'Dirty Brush',
                      fontSize: 27,
                      color: Color(0xFFFF8500))),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(user?.name ?? 'Guest',
                          style: const TextStyle(
                              fontFamily: 'Dirty Brush',
                              color: Color(0xFFFF8500),
                              fontSize: 22)),
                      Text(user?.email ?? 'Not signed in',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11)),
                      const SizedBox(height: 12),
                      _AccountLink('Edit profile', Icons.edit_outlined,
                          () => accountAction(const ProfileEditDialog())),
                      _AccountLink('Password & email', Icons.lock_outline,
                          () => accountAction(const AccountOptionsDialog())),
                    ])),
                const SizedBox(width: 24),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('MORE',
                          style: TextStyle(
                              color: Color(0xFFFF8500),
                              fontFamily: 'Dirty Brush',
                              fontSize: 17)),
                      _AccountLink(
                          'Profile & stats',
                          Icons.person_outline,
                          () =>
                              Navigator.pushNamed(context, AppRoutes.profile)),
                      _AccountLink(
                          'Privacy policy',
                          Icons.shield_outlined,
                          () =>
                              Navigator.pushNamed(context, AppRoutes.privacy)),
                      _AccountLink(
                          'Help & support',
                          Icons.help_outline,
                          () =>
                              Navigator.pushNamed(context, AppRoutes.support)),

                    ])),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                const Expanded(child: NotificationToggle()),
                const SizedBox(width: 24),
                Expanded(child: Align(alignment: Alignment.centerLeft, child:
                  GameButton(
                          text: 'Logout',
                          width: 150,
                          fontSize: 16,
                          onTap: () async {
                            await ref
                                .read(authControllerProvider.notifier)
                                .logout();
                            if (context.mounted)
                              Navigator.pushNamedAndRemoveUntil(
                                  context, AppRoutes.welcome, (_) => false);
                          })
                )),
              ]),
            ]),
          )),
        ]),
      ),
    );
  }
}

class _AccountLink extends StatelessWidget {
  const _AccountLink(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: SizedBox(
            height: 31,
            child: Row(children: [
              Icon(icon, size: 17, color: const Color(0xFFFF8500)),
              const SizedBox(width: 9),
              Expanded(
                  child: Text(label.toUpperCase(), maxLines: 1, style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.bold))),
              const Icon(Icons.chevron_right,
                  size: 17, color: Color(0xFFFF8500)),
            ])),
      );
}
