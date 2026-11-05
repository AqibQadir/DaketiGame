import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:daketi_phase1_modular/features/game/presentation/controllers/game_controller.dart';
import 'multiplayer_game_flow_test.dart' show FlowController;
import 'package:daketi_phase1_modular/core/routes/app_routes.dart';
import 'package:daketi_phase1_modular/core/routes/game_popup_route.dart';
import 'package:flutter/material.dart';
import 'package:daketi_phase1_modular/core/routes/fixed_background_page_route.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cancel guest form returns to previous screen instead of Home',
      (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        routes: {AppRoutes.home: (_) => const Text('Home destination')},
        home: const Scaffold(body: Text('Start screen'))));
    nav.currentState!.push(GamePopupRoute<void>(
        settings: const RouteSettings(name: AppRoutes.guestName),
        child: const SizedBox()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close popup'));
    await tester.pumpAndSettle();
    expect(find.text('Start screen'), findsOneWidget);
    expect(find.text('Home destination'), findsNothing);
    expect(nav.currentState!.canPop(), isFalse);
  });

  test('dashboard and option routes have no foreground transition delay', () {
    final home = FixedBackgroundPageRoute<void>(
        settings: const RouteSettings(name: AppRoutes.home),
        builder: (_) => const SizedBox());
    expect(home.transitionDuration, Duration.zero);
    for (final name in [
      AppRoutes.profile,
      AppRoutes.support,
      AppRoutes.settings,
      AppRoutes.menu,
      AppRoutes.multiplayer,
      AppRoutes.results
    ]) {
      final popup = GamePopupRoute<void>(
          settings: RouteSettings(name: name), child: const SizedBox());
      expect(popup.transitionDuration, Duration.zero);
      expect(popup.reverseTransitionDuration, Duration.zero);
    }
  });
  for (final route in [AppRoutes.menu, AppRoutes.settings]) {
    testWidgets('$route close preserves the previous page and its state',
        (tester) async {
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
          navigatorKey: nav, home: const Scaffold(body: TextField())));
      await tester.enterText(find.byType(TextField), 'unsaved input');
      nav.currentState!.push(GamePopupRoute<void>(
          settings: RouteSettings(name: route), child: const SizedBox()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close popup'));
      await tester.pumpAndSettle();
      expect(find.text('unsaved input'), findsOneWidget);
      expect(nav.currentState!.canPop(), isFalse);
    });
  }
  for (final systemBack in [false, true]) {
    testWidgets(
        'results ${systemBack ? 'Back' : 'close'} clears game and returns Home',
        (tester) async {
      final nav = GlobalKey<NavigatorState>();
      final controller = FlowController();
      await tester.pumpWidget(ProviderScope(
          overrides: [gameControllerProvider.overrideWith((ref) => controller)],
          child: MaterialApp(
              navigatorKey: nav,
              routes: {
                AppRoutes.home: (_) =>
                    const Scaffold(body: Text('Home destination')),
              },
              home: const Scaffold(body: Text('Previous game')))));
      nav.currentState!.push(GamePopupRoute<void>(
          settings: const RouteSettings(name: AppRoutes.results),
          child: const SizedBox()));
      await tester.pumpAndSettle();
      if (systemBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('Close popup'));
      }
      await tester.pumpAndSettle();
      expect(find.text('Home destination'), findsOneWidget);
      expect(find.text('Previous game'), findsNothing);
      expect(nav.currentState!.canPop(), isFalse);
      expect(controller.state.game, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
