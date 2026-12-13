import 'package:daketi_phase1_modular/features/game/presentation/controllers/game_controller.dart';
import 'package:daketi_phase1_modular/features/game/data/game_socket_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game_recovery_test.dart' show RecoveryRest, RecoverySocket;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('local engine drives the existing game controller without a server',
      () async {
    SharedPreferences.setMockInitialValues({});
    final rest = RecoveryRest();
    final socket = RecoverySocket();
    final controller = GameController(restClient: rest, socketService: socket);
    addTearDown(() {
      controller.dispose();
      socket.dispose();
      rest.dispose();
    });
    expect(
        await controller.createOfflineSoloGame(
            playerName: 'Player', difficulty: 'beginner'),
        isTrue);
    expect(controller.state.isOffline, isTrue);
    expect(controller.state.game!.players, hasLength(3));
    expect(socket.joins, 0);
    socket.updates.add(const GameSocketEvent('disconnected', {}));
    expect(controller.state.recoveryFailed, isFalse);
    for (var i = 0;
        i < 100 &&
            (!controller.state.isCurrentPlayersTurn ||
                controller.state.openingInProgress);
        i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    expect(controller.state.isCurrentPlayersTurn, isTrue);
    await controller.loadAvailableActions();
    expect(controller.state.availableActions, isNotEmpty);
    expect(
        await controller.performAction(controller.state.availableActions.first),
        isTrue);
    expect(
        (await SharedPreferences.getInstance()).getString('daketi_local_game'),
        isNotNull);

    final savedGameId = controller.state.gameId;
    final restored = GameController(restClient: rest, socketService: socket);
    addTearDown(restored.dispose);
    expect(await restored.hasSavedOfflineGame(), isTrue);
    expect(await restored.resumeOfflineGame(playerName: 'Player'), isTrue);
    expect(restored.state.isOffline, isTrue);
    expect(restored.state.gameId, savedGameId);
    expect(socket.joins, 0);
  }, timeout: const Timeout(Duration(seconds: 45)));
}
