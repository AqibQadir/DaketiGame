import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/game/presentation/controllers/game_controller.dart';
import '../constants/app_assets.dart';
import 'package:flutter/material.dart';
import '../widgets/looping_video_background.dart';
import '../widgets/daketi_logo.dart';
import '../widgets/game_viewport.dart';
import '../../features/wallet/domain/starting_balance.dart';
import 'app_routes.dart';

/// Secondary tools have a dedicated close-button header above their content.
class GamePopupRoute<T> extends PopupRoute<T> {
  GamePopupRoute(
      {required this.child,
      required super.settings,
      this.videoBackground = false,
      this.backgroundAsset});
  final bool videoBackground;
  final String? backgroundAsset;
  final Widget child;
  bool get referencePanel =>
      settings.name == AppRoutes.profile || settings.name == AppRoutes.support;
  @override
  bool get opaque => settings.name != AppRoutes.results;
  @override
  Color get barrierColor => const Color(0x99000000);
  @override
  bool get barrierDismissible => false;
  @override
  String get barrierLabel => 'Close panel';
  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => Duration.zero;

  void _close(BuildContext context) {
    final navigator = Navigator.of(context);
    if (settings.name == AppRoutes.results) {
      ProviderScope.containerOf(context, listen: false)
          .read(gameControllerProvider.notifier)
          .resetSession();
      navigator.pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } else if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
    }
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation) =>
      PopScope(
          canPop: settings.name != AppRoutes.results,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && settings.name == AppRoutes.results) _close(context);
          },
          child: Stack(children: [
          Positioned.fill(child: SafeArea(
            child: Center(
                child: Padding(
              padding: const EdgeInsets.all(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: AspectRatio(
                  aspectRatio: 844 / 442,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Material(
                      color: Colors.transparent,
                      child: Stack(children: [
                        Positioned(
                            left: 0,
                            right: 0,
                            top: 52,
                            bottom: 0,
                            child: Theme(
                                data: Theme.of(context).copyWith(
                                    scaffoldBackgroundColor:
                                        Colors.transparent),
                                child: child)),
                      ]),
                    ),
                  ),
                ),
              ),
            )),
          )),
          Positioned.fill(child: GameViewport(child: Stack(children: [
            const Positioned(left: 16, top: 12,
                child: IgnorePointer(child: DaketiLogo(width: 116, height: 45))),
            if (settings.name == AppRoutes.guestOpponents)
              Positioned(right: 76, top: 17, child: Consumer(builder: (context, ref, _) {
                final balance = ref.watch(startingBalanceProvider);
                return Material(color: Colors.transparent, child: Container(height: 28, padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(color: const Color(0xFF30251B), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFF77533A))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.monetization_on, size: 14, color: Color(0xFFFF8500)),
                    const SizedBox(width: 5),
                    Text(balance.coinLabel, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, decoration: TextDecoration.none)),
                  ])));
              })),
            Positioned(right: 18, top: 12, child: IconButton(
              tooltip: 'Close popup',
              onPressed: () => _close(context),
              icon: const Icon(Icons.close_rounded, color: Color(0xFFFFD699)),
              style: IconButton.styleFrom(backgroundColor: const Color(0xFF30251B)),
            )),
          ]))),
          ]));

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (settings.name == AppRoutes.results) return child;
    return Stack(fit: StackFit.expand, children: [
      Image.asset(backgroundAsset ?? AppAssets.chaiHotelBackground,
          fit: BoxFit.cover),
      const ColoredBox(color: Color(0x66000000)),
      if (videoBackground &&
          backgroundAsset == null &&
          !PersistentBackgroundScope.present(context))
        const LoopingVideoBackground(),
      FadeTransition(
        opacity: animation,
        child: ScaleTransition(
            scale: animation.drive(Tween(begin: .97, end: 1.0)
                .chain(CurveTween(curve: Curves.easeOutCubic))),
            child: child),
      ),
    ]);
  }
}
