import '../../../../core/widgets/game_styled_dialog.dart';
import '../../../../core/widgets/player_photo.dart';
import '../widgets/profile_photo_dialog.dart';
import '../../../../core/widgets/game_navigation_footer.dart';
import '../widgets/profile_edit_dialog.dart';
import '../widgets/account_options_dialog.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../../core/widgets/game_button.dart';
import '../../../../core/widgets/game_icon_button.dart';
import '../../../../core/widgets/game_viewport.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ScoreTile extends StatelessWidget {
  const _ScoreTile(
      {required this.label,
      required this.value,
      required this.height,
      this.large = false});
  final String label, value;
  final double height;
  final bool large;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(
            color: const Color(0xFF24150A),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFFF8500), width: 1)),
        child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (!large)
            Text(label.toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold)),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: TextStyle(
                      color: const Color(0xFFFF8500),
                      fontSize: large ? 30 : 19,
                      fontWeight: FontWeight.w900,
                      height: 1))),
          if (large)
            Text(label.toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
        ]))),
      );
}

class _ProfileStatLine extends StatelessWidget {
  const _ProfileStatLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(
              child: Text(label.toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))),
          Text(value,
              style: const TextStyle(color: Color(0xFFFF8500), fontSize: 11, fontWeight: FontWeight.bold))
        ]),
      );
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _refreshingStats = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshStats();
    });
  }

  Future<void> _refreshStats() async {
    if (_refreshingStats || !ref.read(authControllerProvider).isAuthenticated) {
      return;
    }
    setState(() => _refreshingStats = true);
    final success =
        await ref.read(authControllerProvider.notifier).refreshSession();
    if (!mounted) return;
    setState(() => _refreshingStats = false);
    if (!success && ref.read(authControllerProvider).isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not refresh profile stats. Showing the last loaded values.')));
    }
  }

  String _number(int value) => value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]},');

  Widget buildStatRow(String label, String value) => Container(
        height: 28,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 17),
        decoration: BoxDecoration(
          color: const Color(0xFFFF8000),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(
                      color: Color(0xFF261A10),
                      fontSize: 14,
                      fontWeight: FontWeight.w700))),
          Text(value,
              style: const TextStyle(
                  color: Color(0xFF261A10),
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    void edit() {
      if (user == null) {
        _message(context, 'Sign in to edit your profile.');
      } else {
        _editProfile(context, ref);
      }
    }

    Widget logout() => GameButton(
          text: 'Logout', width: 105, fontSize: 14,
          onTap: () => _logout(context, ref));

    return Scaffold(
        body: GameBackground(
      overlayOpacity: .20,
      child: GameViewport(
          child: Stack(children: [
        const Positioned(
            left: 23,
            top: 24,
            child: Row(children: [
              Text('PROFILE',
                  style: TextStyle(
                      fontFamily: 'Dirty Brush',
                      color: Color(0xFFFF8500),
                      fontSize: 23)),
            ])),
        Positioned(
            right: 32,
            top: 32,
            child: GameIconButton(
                icon: Icons.menu,
                onTap: () => Navigator.pushNamed(context, AppRoutes.menu))),
        const GameNavigationFooter(),
        Positioned(
            left: 192,
            top: 57,
            width: 467,
            height: 272,
            child: ClipRRect(
                borderRadius: BorderRadius.circular(23),
                child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(23),
                      border:
                          Border.all(color: const Color(0xFF77746A), width: .8),
                      gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0x882B2923),
                            Color(0xA6100B05),
                            Color(0xB3140803)
                          ]),
                    ))))),
        Positioned(
            left: 237,
            top: 90,
            width: 112,
            height: 112,
            child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF58483C),
                    border: Border.all(color: const Color(0xFF8E8173))),
                child: InkWell(
                    borderRadius: BorderRadius.circular(56),
                    onTap: user == null
                        ? null
                        : () => showProfilePhotoDialog(context),
                    child: Tooltip(
                        message: 'Change profile photo',
                        child: ClipOval(
                            child: ColoredBox(
                                color: const Color(0xFFC8C8C8),
                                child: PlayerPhoto(url: user?.imageUrl))))))),
        Positioned(
            left: 218,
            top: 214,
            width: 154,
            child: Column(children: [
              SizedBox(
                  height: 20,
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(user?.name.toUpperCase() ?? 'GUEST PLAYER',
                          style: const TextStyle(
                              color: Color(0xFFFF8000),
                              fontFamily: 'Dirty Brush',
                              fontSize: 20,
                              height: 1)))),
              const SizedBox(height: 2),
              Text(
                  user == null
                      ? 'Not signed in'
                      : user.needsEmail
                          ? 'No email added'
                          : user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: Colors.white, fontSize: 11)),
            ])),
        Positioned(
            left: 237,
            top: 260,
            width: 112,
            child: Column(children: [
              GameButton(
                  text: 'History',
                  width: 105,
                  fontSize: 14,
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.gameHistory)),
              const SizedBox(height: 5),
              logout(),
            ])),
        Positioned(
            left: 393,
            top: 94,
            width: 223,
            child: Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    flex: 3,
                    child: _ScoreTile(
                        label: 'Total Score',
                        value:
                            user == null ? '—' : _number(auth.stats.totalScore),
                        height: 98,
                        large: true)),
                const SizedBox(width: 5),
                Expanded(
                    flex: 2,
                    child: Column(children: [
                      _ScoreTile(
                          label: 'Total Wins',
                          value: _number(auth.stats.gamesWon),
                          height: 47),
                      const SizedBox(height: 4),
                      _ScoreTile(
                          label: 'Level',
                          value: auth.stats.level?.number
                                  .toString()
                                  .padLeft(2, '0') ??
                              '—',
                          height: 47),
                    ])),
              ]),
              const SizedBox(height: 8),
              _ProfileStatLine(
                  label: 'Matches Played',
                  value: _number(auth.stats.gamesPlayed)),
              _ProfileStatLine(
                  label: 'Bonus Points',
                  value: user == null ? '—' : _number(auth.stats.bonusPoints)),
              _ProfileStatLine(
                  label: 'Card Score',
                  value: user == null ? '—' : _number(auth.stats.cardScore)),
              if (auth.stats.level case final level?) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                    value: level.isTop ? 1 : level.progress / 100,
                    color: const Color(0xFFFF8500),
                    backgroundColor: Colors.white24,
                    minHeight: 3),
                const SizedBox(height: 4),
                Text(
                    level.isTop
                        ? 'Highest level reached'
                        : '${level.pointsToNext ?? 0} points to ${level.nextName ?? 'next level'}',
                    style: const TextStyle(fontSize: 8, color: Colors.white60)),
              ],
            ])),
        if (auth.isAuthenticated)
          Positioned(
              left: 610,
              top: 65,
              width: 32,
              height: 32,
              child: _refreshingStats
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      tooltip: 'Refresh profile stats',
                      padding: EdgeInsets.zero,
                      onPressed: _refreshStats,
                      icon: const Icon(Icons.refresh,
                          size: 22, color: Color(0xFFFF8500)))),
        if (auth.isAuthenticated)
          Positioned(
            left: 351,
            top: 125,
            width: 34,
            height: 38,
            child: IconButton(
                tooltip: 'Profile options',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.manage_accounts_outlined,
                    color: Color(0xFFFF8500), size: 25),
                onPressed: () => showDialog<void>(
                    context: context,
                    builder: (menuContext) => GameStyledDialog(
                        title: const Text('PROFILE OPTIONS'),
                        content:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          ListTile(
                              leading: const Icon(Icons.edit_outlined,
                                  color: Color(0xFFFF8500)),
                              title: const Text('EDIT'),
                              onTap: () {
                                Navigator.pop(menuContext);
                                edit();
                              }),
                          const Divider(color: Colors.white24),
                          ListTile(
                              leading: const Icon(
                                  Icons.manage_accounts_outlined,
                                  color: Color(0xFFFF8500)),
                              title: const Text('Account options'),
                              enabled: user != null,
                              onTap: user == null
                                  ? null
                                  : () {
                                      Navigator.pop(menuContext);
                                      showDialog<void>(
                                          context: context,
                                          builder: (_) =>
                                              const AccountOptionsDialog());
                                    }),
                        ]))))),
        if (user != null)
          Positioned(
              left: 321,
              top: 173,
              width: 30,
              height: 30,
              child: IconButton(
                  tooltip: 'Change profile photo',
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFFF8500),
                      foregroundColor: const Color(0xFF20150C),
                      side: const BorderSide(
                          color: Color(0xFFFFD699), width: 1.5)),
                  icon: const Icon(Icons.add, size: 22),
                  onPressed: () => showProfilePhotoDialog(context))),
      ])),
    ));
  }

  Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const ProfileEditDialog(),
    );
    if (context.mounted && saved == true) {
      _message(context, 'Profile updated.');
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    await ref.read(authControllerProvider.notifier).logout();
    navigator.pushNamedAndRemoveUntil(
      AppRoutes.welcome,
      (_) => false,
    );
  }

  void _message(BuildContext context, String value) =>
      showGameAlert(context, value);
}
