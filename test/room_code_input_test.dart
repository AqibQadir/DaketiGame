import 'package:daketi_phase1_modular/features/friends/domain/friends_controller.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;
import 'package:daketi_phase1_modular/features/game/presentation/widgets/room_code_input.dart';
import 'package:flutter/material.dart';
import 'package:daketi_phase1_modular/core/widgets/glass_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:daketi_phase1_modular/features/game/presentation/screens/multiplayer_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('merged room keeps player buttons, code input and friend search',
      (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in [const Size(640, 360), const Size(844, 390)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(ProviderScope(
          overrides: [
            friendsProvider.overrideWith((ref) {
              final api = AuthRestClient(baseUrl: 'https://example.test');
              ref.onDispose(api.dispose);
              return FriendsController(api: api, token: null);
            }),
            authControllerProvider.overrideWith((ref) =>
                FakeAuth(const AuthState(token: 'test', isRestoring: false)))
          ],
          child: const MaterialApp(
              home: MultiplayerScreen(initialPlayerName: 'Guest'))));
      await tester.pump();
      expect(find.byType(GlassPanel), findsOneWidget);
      await tester.tap(find.text('CREATE ROOM'));
      await tester.pump();
      expect(find.byType(VerticalDivider), findsOneWidget);
      expect(find.text('SELECT LOCATION'), findsOneWidget);
      for (final count in [2, 3, 4]) {
        await tester.tap(find.widgetWithText(ChoiceChip, '$count'));
        await tester.pump();
      }
      await tester.tap(find.text('JOIN WITH CODE'));
      await tester.pumpAndSettle();
      expect(find.byType(RoomCodeInput), findsOneWidget);
      await tester.tap(find.byTooltip('Close dialog'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('FRIENDS'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ChoiceChip).at(1));
      await tester.pump();
      expect(find.widgetWithText(TextField, 'FRIEND SHARE CODE'), findsOneWidget);
      await tester.tap(find.byType(ChoiceChip).at(2)); 
      await tester.pumpAndSettle();
      expect(find.text('NO PENDING REQUESTS'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('room code supports paste, leading zeros and deletion',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
      child: SizedBox(width: 270, child: RoomCodeInput(controller: controller)),
    ))));
    await tester.enterText(find.byType(TextField), '0a12345');
    await tester.pump();
    expect(controller.text, '0123');
    for (final digit in ['0', '1', '2', '3']) {
      expect(find.text(digit), findsOneWidget);
    }
    await tester.enterText(find.byType(TextField), '01');
    await tester.pump();
    expect(controller.text, '01');
    expect(find.text('2'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
