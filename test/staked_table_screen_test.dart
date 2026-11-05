import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/tables/domain/city_progression.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_room.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/screens/table_room_screen.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/table_card.dart';
import 'package:daketi_phase1_modular/features/game/data/game_rest_client.dart';
import 'package:daketi_phase1_modular/features/game/data/game_socket_service.dart';
import 'package:daketi_phase1_modular/features/game/presentation/controllers/game_controller.dart';
import 'package:daketi_phase1_modular/core/routes/app_routes.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;
import 'city_progression_test.dart' show progressionFixture;

class TableController extends GameController {
  TableController()
      : super(
            restClient: GameRestClient(baseUrl: 'http://localhost'),
            socketService: GameSocketService(serverUrl: 'http://localhost'));
  String? city, stage;
  int? capacity;
  @override
  Future<bool> createMultiplayerRoom(
      {required String playerName,
      int maxPlayers = 4,
      String? city,
      String? stage}) async {
    this.city = city;
    this.stage = stage;
    capacity = maxPlayers;
    return true;
  }
}

void main() {
  for (final available in [100, 800]) {
    testWidgets(
        'stage affordability uses available=$available rather than total=1000',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(844, 390));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) => FakeAuth(AuthState(
                token: 'jwt',
                isRestoring: false,
                user: AuthUser.fromJson(
                    {'id': '1', 'name': 'Ali', 'coins': 1000})))),
            cityProgressionProvider.overrideWith(
                (ref) async => progressionFixture(available: available)),
          ],
          child: const MaterialApp(
              home: TableRoomScreen(room: TableRoom.oldLahore))));
      await tester.pumpAndSettle();
      final gold = tester
          .widgetList<TableCard>(find.byType(TableCard))
          .firstWhere((c) => c.title == 'MEHFIL');
      expect(gold.buyIn, '300');
      expect(gold.locked, false);
      expect(gold.disabled, available < 300);
      final platinum = tester
          .widgetList<TableCard>(find.byType(TableCard))
          .firstWhere((c) => c.title == 'NAWABI');
      expect(platinum.locked, true);
      expect(platinum.subtitle, contains('13 more games'));
      expect(find.byTooltip('Practice against AI'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'coin table asks for seats then creates a human room with stable stage ids',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = TableController();
    await tester.pumpWidget(ProviderScope(
        overrides: [
          gameControllerProvider.overrideWith((ref) => controller),
          authControllerProvider.overrideWith((ref) => FakeAuth(AuthState(
              token: 'jwt',
              isRestoring: false,
              user: AuthUser.fromJson(
                  {'id': '1', 'name': 'Ali', 'coins': 800})))),
          cityProgressionProvider
              .overrideWith((ref) async => progressionFixture()),
        ],
        child: MaterialApp(
            home: const TableRoomScreen(room: TableRoom.oldLahore),
            routes: {
              AppRoutes.waitingRoom: (_) =>
                  const Scaffold(body: Text('Waiting for humans')),
            })));
    await tester.pumpAndSettle();
    await tester.tap(
        find.byWidgetPredicate((w) => w is TableCard && w.title == 'ADDA'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.capacity, isNull);
    await tester.tap(find.text('3 players'));
    await tester.pumpAndSettle();
    expect(controller.city, 'lahore');
    expect(controller.stage, 'silver');
    expect(controller.capacity, 3);
    expect(find.text('Waiting for humans'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
