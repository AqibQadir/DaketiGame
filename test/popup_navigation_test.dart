import 'package:daketi_phase1_modular/features/home/presentation/controllers/online_players_provider.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/screens/welcome_screen.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/screens/table_room_screen.dart';
import 'package:daketi_phase1_modular/core/routes/app_router.dart';
import 'package:daketi_phase1_modular/core/routes/app_routes.dart';
import 'package:daketi_phase1_modular/core/routes/game_popup_route.dart';
import 'package:daketi_phase1_modular/features/home/presentation/screens/home_screen.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/guest_name_provider.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tools preserve welcome and guest proceeds to city selection',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final nav = GlobalKey<NavigatorState>();
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      onlinePlayersProvider.overrideWith((ref) async => 12),
      authControllerProvider
          .overrideWith((ref) => FakeAuth(const AuthState(isRestoring: false)))
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            navigatorKey: nav,
            home: const WelcomeScreen(),
            onGenerateRoute: AppRouter.onGenerateRoute)));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text('SIGN UP'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).first, 'saved@example.test');
    nav.currentState!.pushNamed(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.text('TUTORIAL'), findsNothing);
    await tester.tap(find.byTooltip('Close popup'));
    await tester.pumpAndSettle();
    nav.currentState!.pushNamed(AppRoutes.menu);
    await tester.pumpAndSettle();
    final close = find.byTooltip('Close popup');
    expect(close, findsOneWidget);
    expect(ModalRoute.of(tester.element(close)), isA<GamePopupRoute>());
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(nav.currentState!.canPop(), isFalse);
    expect(find.text('saved@example.test'), findsOneWidget);
    expect(find.text('PLAY AS GUEST'), findsOneWidget);
    await tester.tap(find.text('PLAY AS GUEST'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Guest tester');
    await tester.tap(find.text('PLAY AS GUEST'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('GUEST TESTER'), findsOneWidget);
    expect(find.text('LAHORE'), findsOneWidget);
    expect(find.text('START GAME'), findsNothing);
    await tester.tap(find.text('LAHORE'));
    await tester.pumpAndSettle();
    expect(find.byType(TableRoomScreen), findsOneWidget);
    expect(find.text('ADDA'), findsOneWidget);
    expect(find.byTooltip('Play for coins'), findsOneWidget);
    expect(find.byTooltip('Daily missions'), findsOneWidget);
    expect(find.text('PLAY AS GUEST'), findsNothing);
    expect(container.read(guestNameProvider), 'Guest tester');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
