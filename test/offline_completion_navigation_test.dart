import 'package:daketi_phase1_modular/core/routes/app_routes.dart';
import 'package:daketi_phase1_modular/features/game/data/game_rest_client.dart';
import 'package:daketi_phase1_modular/features/game/data/game_socket_service.dart';
import 'package:daketi_phase1_modular/features/game/presentation/controllers/game_controller.dart';
import 'package:daketi_phase1_modular/features/game/presentation/screens/game_screen.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_match_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class OfflineNavigationController extends GameController {
  OfflineNavigationController()
      : super(
            restClient: GameRestClient(baseUrl: 'http://localhost'),
            socketService: GameSocketService(serverUrl: 'http://localhost')) {
    state = const GameSessionState(isOffline: true, playerName: 'Aqib');
  }

  void finish() => state = state.copyWith(winner: 'draw');
}

void main() {
  testWidgets('completed offline game opens offline city selection directly',
      (tester) async {
    final controller = OfflineNavigationController();
    await tester.pumpWidget(ProviderScope(
      overrides: [gameControllerProvider.overrideWith((ref) => controller)],
      child: MaterialApp(
        home: const GameScreen(),
        onGenerateRoute: (settings) {
          if (settings.name == AppRoutes.tables) {
            final selection = settings.arguments as OfflineCitySelection;
            return MaterialPageRoute<void>(
                builder: (_) =>
                    Text('Offline cities: ${selection.playerName}'));
          }
          return null;
        },
      ),
    ));
    controller.finish();
    await tester.pumpAndSettle();
    expect(find.text('Offline cities: Aqib'), findsOneWidget);
  });
}
