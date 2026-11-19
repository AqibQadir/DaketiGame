import 'dart:async';

import 'package:daketi_phase1_modular/features/game/data/game_api_exception.dart';
import 'package:daketi_phase1_modular/features/game/data/game_rest_client.dart';
import 'package:daketi_phase1_modular/features/game/data/game_socket_service.dart';
import 'package:daketi_phase1_modular/features/game/data/previous_game_storage.dart';
import 'package:daketi_phase1_modular/features/game/domain/models/daketi_game.dart';
import 'package:daketi_phase1_modular/features/game/presentation/controllers/game_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:daketi_phase1_modular/features/home/presentation/screens/home_screen.dart';
import 'package:daketi_phase1_modular/core/routes/app_routes.dart';

Map<String, dynamic> snapshot({String status = 'playing'}) => {
      'gameId': '0093',
      'status': status,
      'currentPlayerId': 'p0',
      'players': [
        {
          'id': 'p0',
          'name': 'Player',
          'type': 'human',
          'hand': ['KH', '2D', '8C']
        }
      ],
    };

class MemoryStorage extends PreviousGameStorage {
  PreviousGame? saved;
  @override
  Future<PreviousGame?> read() async => saved;
  @override
  Future<void> write(PreviousGame game) async {
    saved = game;
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}

class RecoveryRest extends GameRestClient {
  RecoveryRest() : super(baseUrl: 'http://localhost');
  String status = 'playing';
  bool offline = false;
  int entryFee = 0;
  bool forfeited = false;
  @override
  Future<DaketiGame> getGame(String gameId) async {
    if (offline) throw const GameApiException('Offline');
    final data = {...snapshot(status: status), 'entryFee': entryFee};
    data['players'][0]['forfeited'] = forfeited;
    return DaketiGame.fromJson(data);
  }
}

class RecoverySocket extends GameSocketService {
  RecoverySocket() : super(serverUrl: 'http://localhost');
  final updates = StreamController<GameSocketEvent>.broadcast(sync: true);
  bool connected = false;
  int joins = 0;
  String playerId = 'p0';
  bool reclaimed = false;
  bool redactJoinHand = false;
  int entryFee = 0;
  bool loseMembershipOnce = false;
  String? receivedReconnectToken;
  Map<String, dynamic> currentSnapshot() {
    final value = {...snapshot(), 'entryFee': entryFee};
    value['currentPlayerId'] = playerId;
    (value['players'] as List).first['id'] = playerId;
    if (redactJoinHand) {
      (value['players'] as List).first['hand'] = ['hidden', 'hidden', 'hidden'];
    }
    return value;
  }

  String? discarded;
  @override
  Stream<GameSocketEvent> get events => updates.stream;
  @override
  bool get isConnected => connected;
  @override
  Future<void> connect() async {
    connected = true;
    updates.add(const GameSocketEvent('connected', {}));
  }

  @override
  Future<Map<String, dynamic>> joinGame(
      {required String gameId,
      required String playerName,
      String? token,
      String? reconnectToken,
      String? guestId}) async {
    joins++;
    receivedReconnectToken = reconnectToken;
    return {
      'playerId': playerId,
      'gameState': currentSnapshot(),
      'reconnectToken': 'seat-secret',
      'reclaimed': reclaimed
    };
  }

  @override
  Future<Map<String, dynamic>> getActions(String gameId) async {
    if (loseMembershipOnce) {
      loseMembershipOnce = false;
      throw const GameApiException('Rejoin required', code: 'NOT_IN_GAME');
    }
    return {
      'actions': [
        for (final card in ['KH', '2D', '8C'])
          {'type': 'discard', 'cardId': card}
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> performAction(
      String event, Map<String, dynamic> payload) async {
    discarded = payload['cardId'] as String;
    return {
      'gameState': {...snapshot(), 'currentPlayerId': 'p1'}
    };
  }

  @override
  void dispose() {
    updates.close();
    super.dispose();
  }
}

void main() {
  late MemoryStorage storage;
  late RecoveryRest rest;
  late RecoverySocket socket;
  late GameController controller;
  GameController makeController() => GameController(
      restClient: rest, socketService: socket, previousGameStorage: storage);
  setUp(() {
    storage = MemoryStorage();
    rest = RecoveryRest();
    socket = RecoverySocket();
    controller = makeController();
  });
  tearDown(() {
    if (controller.mounted) controller.dispose();
    socket.dispose();
    rest.dispose();
  });
  Future<void> join() async {
    expect(
        await controller.joinExistingGame(gameId: '0093', playerName: 'Player'),
        isTrue);
  }

  test('recovery prompt requires a verified playing match', () async {
    expect(await controller.hasActivePreviousGame(), isFalse);
    await join();
    rest.status = 'waiting';
    expect(await controller.hasActivePreviousGame(), isFalse);
    rest.status = 'playing';
    expect(await controller.hasActivePreviousGame(), isTrue);
    rest.offline = true;
    expect(await controller.hasActivePreviousGame(), isFalse);
    expect(storage.saved, isNotNull);
    rest.offline = false;
    rest.status = 'finished';
    expect(await controller.hasActivePreviousGame(), isFalse);
    expect(storage.saved, isNull);
  });

  test('explicit leave clears recovery now and after app restart', () async {
    await join();
    await controller.leaveMatch();
    expect(controller.state.gameId, isNull);
    expect(controller.state.previousGame, isNull);
    expect(storage.saved, isNull);
    expect(await controller.resumePreviousGame(), isFalse);
    controller.dispose();
    controller = makeController();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.previousGame, isNull);
  });

  test('room survives app restart and rejoins the original seat once',
      () async {
    await join();
    expect(storage.saved?.gameId, '0093');
    controller.dispose();
    socket.connected = false;
    controller = makeController();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.previousGame?.gameId, '0093');
    expect(await controller.resumePreviousGame(), isTrue);
    expect(socket.joins, 2);
    expect(controller.state.playerId, 'p0');
    expect(controller.state.isMultiplayer, isTrue);
    expect(controller.state.isResumedGame, isTrue);
    expect(controller.state.game?.status, DaketiGameStatus.playing);
  });

  testWidgets('long disconnect keeps the room available for retry',
      (tester) async {
    controller.dispose();
    controller = makeController();
    await join();
    socket.connected = false;
    socket.updates.add(const GameSocketEvent('disconnected', {}));
    await tester.pump(const Duration(seconds: 16));
    expect(controller.state.recoveryFailed, isTrue);
    expect(controller.state.gameId, '0093');
    expect(controller.state.previousGame?.gameId, '0093');
    expect(await controller.resumePreviousGame(), isTrue);
    expect(controller.state.recoveryFailed, isFalse);
    expect(socket.joins, 2);
  });

  test('temporary fetch failure preserves retry, finished room clears it',
      () async {
    await join();
    rest.offline = true;
    expect(await controller.resumePreviousGame(), isFalse);
    expect(storage.saved, isNotNull);
    rest.offline = false;
    rest.status = 'finished';
    expect(await controller.resumePreviousGame(), isFalse);
    expect(storage.saved, isNull);
    expect(controller.state.previousGame, isNull);
  });

  test('rejoin refuses a replacement seat', () async {
    await join();
    socket.playerId = 'p9';
    expect(await controller.resumePreviousGame(), isFalse);
    expect(controller.state.error, contains('original seat'));
    expect(controller.state.playerId, 'p0');
    expect(storage.saved, isNotNull);
  });

  test('seat token survives restart and accepts confirmed new socket identity',
      () async {
    await join();
    expect(storage.saved?.reconnectToken, 'seat-secret');
    controller.dispose();
    socket.connected = false;
    socket.playerId = 'new-socket';
    socket.reclaimed = true;
    controller = makeController();
    await Future<void>.delayed(Duration.zero);
    expect(await controller.resumePreviousGame(), isTrue);
    expect(socket.receivedReconnectToken, 'seat-secret');
    expect(controller.state.playerId, 'new-socket');
    expect(controller.state.game?.currentPlayerId, 'new-socket');
    expect(controller.state.game?.playerById('new-socket')?.hand.length, 3);
    expect(storage.saved?.playerId, 'new-socket');
  });

  test('NOT_IN_GAME reclaims seat then retries available actions', () async {
    await join();
    socket.loseMembershipOnce = true;
    socket.playerId = 'new-socket';
    socket.reclaimed = true;
    await controller.loadAvailableActions();
    expect(socket.joins, 2);
    expect(socket.receivedReconnectToken, 'seat-secret');
    expect(controller.state.playerId, 'new-socket');
    expect(controller.state.availableActions.length, 3);
  });

  test('AI redacted hand never replaces local cards and restores private seat',
      () async {
    await join();
    final original = controller.state.game;
    socket.updates.add(GameSocketEvent('ai_action', {
      'action': 'draw',
      'gameState': {
        ...snapshot(),
        'players': [
          {
            'id': 'p0',
            'name': 'Player',
            'type': 'human',
            'hand': ['hidden', 'hidden', 'hidden'],
            'handCount': 3,
          }
        ],
      },
    }));
    expect(controller.state.game, same(original));
    expect(
        controller.state.game!.playerById('p0')!.hand.every((c) => !c.isHidden),
        isTrue);
    expect(controller.state.isLoading, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(socket.joins, 2);
    expect(controller.state.isLoading, isFalse);
    expect(controller.state.game!.playerById('p0')!.hand.map((c) => c.id),
        ['KH', '2D', '8C']);
  });

  test('recovery refuses a redacted private-seat acknowledgement', () async {
    await join();
    final original = controller.state.game;
    socket.redactJoinHand = true;
    expect(await controller.resumePreviousGame(), isFalse);
    expect(controller.state.game, same(original));
    expect(storage.saved, isNotNull);
  });

  test('count-only local hand triggers recovery without publishing empty cards',
      () async {
    await join();
    final original = controller.state.game;
    socket.updates.add(GameSocketEvent('game_state', {
      'gameState': {
        ...snapshot(),
        'players': [
          {'id': 'p0', 'name': 'Player', 'type': 'human', 'handCount': 4}
        ],
      },
    }));
    expect(controller.state.game, same(original));
    await Future<void>.delayed(Duration.zero);
    expect(socket.joins, 2);
    expect(controller.state.isLoading, isFalse);
  });

  test('opponent reconnect replaces stale target IDs and available actions',
      () async {
    await join();
    await controller.loadAvailableActions();
    socket.updates.add(GameSocketEvent('player_reconnected', {
      'playerName': 'Friend',
      'gameState': {
        ...snapshot(),
        'players': [
          ...(snapshot()['players'] as List),
          {'id': 'new-opponent', 'name': 'Friend', 'type': 'human'}
        ]
      }
    }));
    expect(controller.state.game?.playerById('new-opponent'), isNotNull);
    expect(controller.state.availableActions, isEmpty);
  });

  test('timeout discards the smallest legal card even with a larger selection',
      () async {
    await join();
    expect(await controller.handleTurnTimeout(selectedCardId: 'KH'), isTrue);
    expect(socket.discarded, '2D');
  });

  testWidgets(
      'Home prompts to rejoin an interrupted match into the shared game route',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await join();
    await tester.pumpWidget(ProviderScope(
      overrides: [gameControllerProvider.overrideWith((ref) => controller)],
      child: MaterialApp(home: const HomeScreen(), routes: {
        AppRoutes.game: (_) => const Scaffold(body: Text('Resumed game')),
      }),
    ));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('BACK TO THE TABLE?'), findsOneWidget);
    final button = find.text('JOIN');
    expect(button, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Resumed game'), findsOneWidget);
    expect(socket.joins, 2);
  });

  test('completion clears saved room but another room event cannot clear it',
      () async {
    await join();
    socket.updates.add(const GameSocketEvent('game_over', {'gameId': '9999'}));
    expect(controller.state.previousGame, isNotNull);
    socket.updates.add(GameSocketEvent(
        'game_over', {'gameState': snapshot(status: 'finished')}));
    await Future<void>.delayed(Duration.zero);
    expect(storage.saved, isNull);
    expect(controller.state.previousGame, isNull);
  });
  test(
      'leaving a coin match preserves the seat token for the server grace window',
      () async {
    socket.entryFee = rest.entryFee = 300;
    await join();
    await controller.leaveMatch();
    expect(controller.state.gameId, isNull);
    expect(storage.saved!.reconnectToken, 'seat-secret');
    expect(controller.state.previousGame!.reconnectToken, 'seat-secret');
    socket.reclaimed = true;
    expect(await controller.resumePreviousGame(), true);
    expect(socket.receivedReconnectToken, 'seat-secret');
  });
  test('a forfeited saved seat is not offered as a resumable match', () async {
    await join();
    rest.forfeited = true;
    expect(await controller.hasActivePreviousGame(), false);
    expect(storage.saved, isNull);
  });
}
