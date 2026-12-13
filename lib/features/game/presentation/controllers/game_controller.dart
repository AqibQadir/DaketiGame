import 'package:shared_preferences/shared_preferences.dart';
import '../../offline/offline_engine.dart';
import '../../../auth/data/guest_allowance.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend_config.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../access/presentation/access_controller.dart';
import '../../../wallet/domain/wallet.dart';
import '../../../tables/domain/city_progression.dart';
import '../../../quests/domain/daily_missions.dart';
import '../../data/game_api_exception.dart';
import '../../data/game_rest_client.dart';
import '../../data/previous_game_storage.dart';
import '../../data/game_socket_service.dart';
import '../../domain/models/daketi_game.dart';
import '../../domain/models/game_action.dart';
import '../../domain/models/match_outcome.dart';

enum GameConnectionStatus { disconnected, connecting, connected }

class RoomChatMessage {
  const RoomChatMessage({
    required this.senderId,
    required this.senderName,
    required this.message,
    required this.sentAt,
  });

  final String? senderId;
  final String senderName;
  final String message;
  final DateTime sentAt;

  factory RoomChatMessage.fromJson(Map<String, dynamic> json) =>
      RoomChatMessage(
        senderId: (json['playerId'] ?? json['senderId'])?.toString(),
        senderName:
            (json['playerName'] ?? json['senderName'] ?? 'Player').toString(),
        message: (json['message'] ?? '').toString(),
        sentAt: DateTime.tryParse((json['sentAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class GameSessionState {
  const GameSessionState({
    this.connectionStatus = GameConnectionStatus.disconnected,
    this.isLoading = false,
    this.gameId,
    this.playerId,
    this.playerName,
    this.game,
    this.availableActions = const [],
    this.error,
    this.winner,
    this.scores = const [],
    this.activity,
    this.disconnectedPlayer,
    this.lastAiCount = 2,
    this.lastDifficulty = 'master',
    this.chatMessages = const [],
    this.latestChatMessage,
    this.turnTimerRevision = 0,
    this.recoveryFailed = false,
    this.previousGame,
    this.isMultiplayer = false,
    this.isResumedGame = false,
    this.isOffline = false,
    this.settlement,
    this.reconnectWindows = const {},
  });

  final GameConnectionStatus connectionStatus;
  final bool isLoading;
  final String? gameId;
  final String? playerId;
  final String? playerName;
  final DaketiGame? game;
  final List<GameAction> availableActions;
  final String? error;
  final String? winner;
  final List<Map<String, dynamic>> scores;
  final String? activity;
  final String? disconnectedPlayer;
  final int lastAiCount;
  final String lastDifficulty;
  final List<RoomChatMessage> chatMessages;
  // Live delivery only; loading chat history must not replay reactions.
  final RoomChatMessage? latestChatMessage;
  final int turnTimerRevision;
  final bool recoveryFailed;
  final PreviousGame? previousGame;
  final bool isMultiplayer;
  final bool isResumedGame;
  final bool isOffline;
  final MatchSettlement? settlement;
  final Map<String, ReconnectWindow> reconnectWindows;
  bool get hasEnded =>
      winner != null ||
      settlement != null ||
      game?.status == DaketiGameStatus.finished;
  bool get openingInProgress =>
      game?.opening != null &&
      game?.turnStartTime != null &&
      DateTime.now().millisecondsSinceEpoch < game!.turnStartTime!;

  bool get isCurrentPlayersTurn =>
      !hasEnded &&
      game?.currentPlayerId != null &&
      game?.currentPlayerId == playerId &&
      game?.playerById(playerId)?.forfeited != true;

  GameSessionState copyWith({
    GameConnectionStatus? connectionStatus,
    bool? isLoading,
    Object? gameId = _unchanged,
    Object? playerId = _unchanged,
    Object? playerName = _unchanged,
    Object? game = _unchanged,
    List<GameAction>? availableActions,
    Object? error = _unchanged,
    Object? winner = _unchanged,
    List<Map<String, dynamic>>? scores,
    Object? activity = _unchanged,
    Object? disconnectedPlayer = _unchanged,
    int? lastAiCount,
    String? lastDifficulty,
    List<RoomChatMessage>? chatMessages,
    RoomChatMessage? latestChatMessage,
    int? turnTimerRevision,
    bool? recoveryFailed,
    Object? previousGame = _unchanged,
    bool? isMultiplayer,
    bool? isResumedGame,
    bool? isOffline,
    Object? settlement = _unchanged,
    Map<String, ReconnectWindow>? reconnectWindows,
  }) {
    return GameSessionState(
      settlement: settlement == _unchanged
          ? this.settlement
          : settlement as MatchSettlement?,
      reconnectWindows: reconnectWindows ?? this.reconnectWindows,
      isMultiplayer: isMultiplayer ?? this.isMultiplayer,
      isResumedGame: isResumedGame ?? this.isResumedGame,
      isOffline: isOffline ?? this.isOffline,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      isLoading: isLoading ?? this.isLoading,
      gameId: gameId == _unchanged ? this.gameId : gameId as String?,
      playerId: playerId == _unchanged ? this.playerId : playerId as String?,
      playerName:
          playerName == _unchanged ? this.playerName : playerName as String?,
      game: game == _unchanged ? this.game : game as DaketiGame?,
      availableActions: availableActions ?? this.availableActions,
      error: error == _unchanged ? this.error : error as String?,
      winner: winner == _unchanged ? this.winner : winner as String?,
      scores: scores ?? this.scores,
      activity: activity == _unchanged ? this.activity : activity as String?,
      disconnectedPlayer: disconnectedPlayer == _unchanged
          ? this.disconnectedPlayer
          : disconnectedPlayer as String?,
      lastAiCount: lastAiCount ?? this.lastAiCount,
      lastDifficulty: lastDifficulty ?? this.lastDifficulty,
      chatMessages: chatMessages ?? this.chatMessages,
      latestChatMessage: latestChatMessage ?? this.latestChatMessage,
      turnTimerRevision: turnTimerRevision ?? this.turnTimerRevision,
      recoveryFailed: recoveryFailed ?? this.recoveryFailed,
      previousGame: previousGame == _unchanged
          ? this.previousGame
          : previousGame as PreviousGame?,
    );
  }
}

const Object _unchanged = Object();

final gameRestClientProvider = Provider<GameRestClient>((ref) {
  final client = GameRestClient(baseUrl: BackendConfig.serverUrl);
  ref.onDispose(client.dispose);
  return client;
});

final gameSocketServiceProvider = Provider<GameSocketService>((ref) {
  final service = GameSocketService(serverUrl: BackendConfig.serverUrl);
  ref.onDispose(service.dispose);
  return service;
});

final gameControllerProvider =
    StateNotifierProvider<GameController, GameSessionState>((ref) {
  return GameController(
    previousGameStorage: PreviousGameStorage(),
    restClient: ref.watch(gameRestClientProvider),
    socketService: ref.watch(gameSocketServiceProvider),
    tokenLoader: ref.watch(authTokenStorageProvider).read,
    guestIdLoader: () => ref.read(guestAllowanceProvider.notifier).ensure(),
    onGuestBalance: (data) =>
        ref.read(guestAllowanceProvider.notifier).applyBalance(data),
    accountIdLoader: () => ref.read(authControllerProvider).user?.id,
    sessionValidator: () =>
        ref.read(authControllerProvider.notifier).refreshSession(),
    eligibilityValidator: () =>
        ref.read(accessControllerProvider.notifier).checkEligibility(),
    onStakesChanged: () {
      ref.invalidate(walletProvider);
      ref.invalidate(cityProgressionProvider);
    },
    onGameCompleted: () async {
      if (!ref.read(authControllerProvider).isAuthenticated) {
        await ref.read(guestAllowanceProvider.notifier).ensure();
        return;
      }
      ref.invalidate(walletProvider);
      ref.invalidate(cityProgressionProvider);
      ref.invalidate(dailyMissionsProvider);
      await ref.read(authControllerProvider.notifier).refreshSession();
    },
  );
});

class GameController extends StateNotifier<GameSessionState> {
  GameController({
    PreviousGameStorage? previousGameStorage,
    required GameRestClient restClient,
    required GameSocketService socketService,
    Future<String?> Function()? tokenLoader,
    Future<String?> Function()? guestIdLoader,
    void Function(Map<String, dynamic>)? onGuestBalance,
    String? Function()? accountIdLoader,
    Future<bool> Function()? sessionValidator,
    Future<bool> Function()? eligibilityValidator,
    Future<void> Function()? onGameCompleted,
    void Function()? onStakesChanged,
  })  : _previousGameStorage = previousGameStorage,
        _restClient = restClient,
        _socketService = socketService,
        _tokenLoader = tokenLoader ?? _noToken,
        _guestIdLoader = guestIdLoader ?? _noToken,
        _onGuestBalance = onGuestBalance,
        _accountIdLoader = accountIdLoader,
        _sessionValidator = sessionValidator,
        _eligibilityValidator = eligibilityValidator,
        _onGameCompleted = onGameCompleted,
        _onStakesChanged = onStakesChanged,
        super(const GameSessionState()) {
    _eventsSubscription = _socketService.events.listen(_handleSocketEvent);
    unawaited(_restorePreviousGame());
  }

  final PreviousGameStorage? _previousGameStorage;
  final GameRestClient _restClient;
  Future<void>? _rejoinOperation;
  String? _reconnectToken;
  String? _practiceCity, _practiceStage;
  bool _resuming = false;
  final GameSocketService _socketService;
  final Future<String?> Function() _tokenLoader;
  final Future<String?> Function() _guestIdLoader;
  final void Function(Map<String, dynamic>)? _onGuestBalance;
  final String? Function()? _accountIdLoader;
  final Future<bool> Function()? _sessionValidator;
  final Future<bool> Function()? _eligibilityValidator;
  final Future<void> Function()? _onGameCompleted;
  final void Function()? _onStakesChanged;
  late final StreamSubscription<GameSocketEvent> _eventsSubscription;
  Timer? _reconnectTimer;
  int _rejoinAttempts = 0;
  int _roomStateRevision = 0;
  int _readyRequestId = 0;
  int _sessionRevision = 0;
  bool _actionInFlight = false;
  Future<void>? _storageChanges;
  OfflineEngine? _offlineEngine;
  bool _offlineTurnRunning = false;

  bool _isSession(int revision) => mounted && revision == _sessionRevision;

  Future<void> _changeStorage(Future<void> Function() change) {
    final operation = _storageChanges == null
        ? Future<void>.sync(change)
        : _storageChanges!.then((_) => change());
    _storageChanges = operation.catchError((Object _) {});
    return operation;
  }

  int _beginGame({required String playerName, required bool multiplayer}) {
    resetSession();
    state = state.copyWith(
        isLoading: true, playerName: playerName, isMultiplayer: multiplayer);
    return _sessionRevision;
  }

  static const _reconnectDeadline = Duration(seconds: 15);

  Future<void> _restorePreviousGame() async {
    final revision = _sessionRevision;
    try {
      final previous = await _previousGameStorage?.read();
      if (_isSession(revision) &&
          state.gameId == null &&
          state.previousGame == null) {
        state = state.copyWith(previousGame: previous);
      }
    } catch (_) {
      // A storage failure must not prevent playing.
    }
  }

  Future<void> _rememberGame() async {
    final gameId = state.gameId;
    final playerId = state.playerId;
    final name = state.playerName;
    if (gameId == null || playerId == null || name == null) return;
    final revision = _sessionRevision;
    final token = await _tokenLoader();
    if (!_isSession(revision) ||
        state.gameId != gameId ||
        state.game?.status == DaketiGameStatus.finished ||
        state.hasEnded) {
      return;
    }
    final previous = PreviousGame(
        gameId: gameId,
        playerId: playerId,
        playerName: name,
        isMultiplayer: state.isMultiplayer,
        ownerToken: token,
        ownerAccountId: _accountIdLoader?.call(),
        reconnectToken: _reconnectToken);
    state = state.copyWith(previousGame: previous);
    try {
      await _changeStorage(() async {
        await _previousGameStorage?.write(previous);
      });
    } catch (_) {}
  }

  Future<void> _forgetPreviousGame() async {
    _reconnectToken = null;
    state = state.copyWith(previousGame: null);
    try {
      await _changeStorage(() async {
        await _previousGameStorage?.clear();
      });
    } catch (_) {}
  }

  /// Only offer recovery for an active match belonging to this identity.
  Future<bool> hasActivePreviousGame() async {
    final previous = state.previousGame;
    if (previous == null || state.isLoading) return false;
    final revision = _sessionRevision;
    try {
      final token = await _validatedTokenForGame();
      final ownsGame = previous.ownerAccountId != null
          ? token != null && _accountIdLoader?.call() == previous.ownerAccountId
          : token == previous.ownerToken;
      if (!ownsGame) return false;
      final game = await _restClient.getGame(previous.gameId);
      if (!_isSession(revision) || state.previousGame != previous) return false;
      if (game.status == DaketiGameStatus.finished ||
          game.playerById(previous.playerId) == null ||
          game.playerById(previous.playerId)?.forfeited == true) {
        await _forgetPreviousGame();
        return false;
      }
      return game.status == DaketiGameStatus.playing && game.winner == null;
    } catch (error) {
      if (_isSession(revision) &&
          state.previousGame == previous &&
          error is GameApiException &&
          error.statusCode == 404) {
        await _forgetPreviousGame();
      }
      // Keep recovery data during outages, but don't offer an unverified match.
      return false;
    }
  }

  Future<bool> resumePreviousGame() async {
    final previous = state.previousGame;
    if (previous == null || state.isLoading) return false;
    final session = ++_sessionRevision;
    _reconnectTimer?.cancel();
    _resuming = true;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final currentToken = await _validatedTokenForGame();
      if (!_isSession(session)) return false;
      final accountMatches = previous.ownerAccountId != null
          ? currentToken != null &&
              _accountIdLoader?.call() == previous.ownerAccountId
          : currentToken == previous.ownerToken;
      if (!accountMatches) {
        throw const GameApiException(
            'Sign in with the account used for this game to rejoin.');
      }
      final game = await _restClient.getGame(previous.gameId);
      if (!_isSession(session)) return false;
      if (game.status == DaketiGameStatus.finished ||
          game.playerById(previous.playerId)?.forfeited == true) {
        await _forgetPreviousGame();
        throw const GameApiException(
            'Your previous game has finished. You can start a new game.');
      }
      await _ensureConnected();
      if (!_isSession(session)) return false;
      state = state.copyWith(gameId: previous.gameId);
      final revision = _roomStateRevision;
      final response = await _socketService.joinGame(
          gameId: previous.gameId,
          playerName: previous.playerName,
          token: currentToken,
          guestId: currentToken == null ? await _guestIdLoader() : null,
          reconnectToken: previous.reconnectToken);
      if (!_isSession(session)) return false;
      final restored = _gameFrom(response['gameState']);
      if (restored == null ||
          restored.gameId != previous.gameId ||
          restored.playerById(response['playerId']?.toString()) == null ||
          _hasRedactedHand(restored, response['playerId']?.toString()) ||
          (response['reclaimed'] != true &&
              response['playerId']?.toString() != previous.playerId)) {
        throw const GameApiException(
            'The server could not restore your original seat. Please try again.');
      }
      state = state.copyWith(
          isMultiplayer: previous.isMultiplayer,
          isResumedGame: true,
          gameId: previous.gameId,
          playerName: previous.playerName,
          playerId: response['playerId']?.toString(),
          game: revision == _roomStateRevision
              ? restored
              : state.game ?? restored,
          isLoading: false,
          recoveryFailed: false,
          error: null,
          availableActions: const [],
          winner: state.winner ?? restored.winner,
          scores: const [],
          activity: 'Rejoined your game');
      _reconnectToken =
          response['reconnectToken']?.toString() ?? previous.reconnectToken;
      await _rememberGame();
      await loadAvailableActions();
      return _isSession(session);
    } catch (error) {
      if (!_isSession(session)) return false;
      if (error is GameApiException && error.statusCode == 404) {
        await _forgetPreviousGame();
      }
      if (mounted) _setError(error);
      return false;
    } finally {
      if (_isSession(session)) _resuming = false;
    }
  }

  Future<bool> createSoloGame({
    required String playerName,
    int aiCount = 2,
    String difficulty = 'master',
    String? city,
    String? stage,
  }) async {
    if (state.isLoading) return false;
    final session = _beginGame(playerName: playerName, multiplayer: false);
    _practiceCity = city;
    _practiceStage = stage;
    state = state.copyWith(lastAiCount: 2, lastDifficulty: difficulty);
    try {
      final token = await _validatedTokenForGame();
      if (!_isSession(session)) return false;
      final created = await _restClient.createSoloGame(
          playerName: playerName,
          aiCount: 2,
          difficulty: difficulty,
          city: city,
          stage: stage);
      if (!_isSession(session)) return false;
      state = state.copyWith(gameId: created.gameId, game: created.game);
      return await _joinRoom(session, created.gameId, playerName, token);
    } catch (error) {
      if (_isSession(session)) _setError(error);
      return false;
    }
  }

  Future<bool> createOfflineSoloGame(
      {required String playerName,
      String difficulty = 'master',
      String? city,
      String? stage}) async {
    if (state.isLoading) return false;
    final name = playerName;
    final session = _beginGame(playerName: name, multiplayer: false);
    try {
      final engine = await OfflineEngine.create();
      if (!_isSession(session)) {
        engine.dispose();
        return false;
      }
      _offlineEngine = engine;
      _practiceCity = city;
      _practiceStage = stage;
      final data = engine.call('newGame', [
        {'playerName': name, 'aiCount': 2, 'difficulty': difficulty}
      ]);
      state = state.copyWith(
          isOffline: true,
          isLoading: false,
          gameId: data['gameId'],
          playerId: data['youAre'],
          game: _gameFrom(data['state']),
          lastDifficulty: difficulty,
          lastAiCount: 2,
          activity: 'Offline game');
      await _saveOffline();
      if (!_isSession(session)) return false;
      unawaited(_advanceOffline(session));
      return true;
    } catch (error) {
      if (_isSession(session))
        state = state.copyWith(
            isLoading: false, error: 'Unable to start offline game: $error');
      return false;
    }
  }

  Future<void> _saveOffline() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted ||
        !state.isOffline ||
        state.gameId == null ||
        _offlineEngine == null) return;
    final saved =
        _offlineEngine!.call('save', [state.gameId])['saved'] as String;
    await prefs.setString('daketi_local_game', saved);
  }

  Future<bool> hasSavedOfflineGame() async =>
      (await SharedPreferences.getInstance()).getString('daketi_local_game') !=
      null;

  Future<bool> resumeOfflineGame({required String playerName}) async {
    if (state.isLoading) return false;
    final saved =
        (await SharedPreferences.getInstance()).getString('daketi_local_game');
    if (saved == null) return false;
    final session = _beginGame(playerName: playerName, multiplayer: false);
    OfflineEngine? engine;
    try {
      engine = await OfflineEngine.create();
      if (!_isSession(session)) {
        engine.dispose();
        return false;
      }
      final loaded = engine.call('load', [saved]);
      final gameId = loaded['gameId'] as String;
      final status = engine.call('state', [gameId]);
      _offlineEngine = engine;
      state = state.copyWith(
        isOffline: true,
        isLoading: false,
        gameId: gameId,
        playerId: status['youAre']?.toString() ?? 'you',
        game: _gameFrom(loaded['state']),
        activity: 'Offline practice',
      );
      unawaited(_advanceOffline(session));
      return true;
    } catch (error) {
      engine?.dispose();
      if (_isSession(session)) {
        state = state.copyWith(
            isLoading: false, error: 'Unable to resume offline game: $error');
      }
      return false;
    }
  }

  Future<bool> _performOfflineAction(GameAction action) async {
    if (_offlineTurnRunning || _actionInFlight) return false;
    final session = _sessionRevision;
    _actionInFlight = true;
    try {
      final type = switch (action.type) {
        GameActionType.captureTable => 'capture_table',
        GameActionType.stealOpponent => 'steal_opponent',
        GameActionType.extendStack => 'extend_stack',
        GameActionType.discard => 'discard',
        GameActionType.unknown => ''
      };
      final data = _offlineEngine!.call('move', [
        state.gameId,
        {
          'type': type,
          'cardId': action.cardId,
          if (action.targetPlayerId != null)
            'targetPlayerId': action.targetPlayerId
        }
      ]);
      state = state.copyWith(
          game: _gameFrom(data['state']),
          availableActions: const [],
          activity: 'Action: ${type.replaceAll('_', ' ')}',
          turnTimerRevision: state.turnTimerRevision + 1);
      await _saveOffline();
      if (_isSession(session)) unawaited(_advanceOffline(session));
      return true;
    } catch (error) {
      if (_isSession(session))
        state = state.copyWith(error: 'Could not play that card: $error');
      return false;
    } finally {
      _actionInFlight = false;
    }
  }

  Future<void> _advanceOffline(int session) async {
    if (_offlineTurnRunning) return;
    _offlineTurnRunning = true;
    final runningEngine = _offlineEngine;
    try {
      while (_isSession(session) && state.isOffline && _offlineEngine != null) {
        final status = _offlineEngine!.call('state', [state.gameId]);
        final game = _gameFrom(status['state']);
        if (status['gameOver'] == true) {
          final result =
              _offlineEngine!.call('finish', [state.gameId])['result'] as Map;
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove('daketi_local_game');
          if (!_isSession(session)) return;
          state = state.copyWith(
              game: game,
              winner: result['winner']?.toString() ?? 'draw',
              scores: (result['scores'] as List)
                  .whereType<Map>()
                  .map((s) => s.cast<String, dynamic>())
                  .toList(),
              availableActions: const []);
          return;
        }
        state = state.copyWith(game: game);
        if (status['yourTurn'] == true) {
          await loadAvailableActions();
          return;
        }
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!_isSession(session)) return;
        final data = await _offlineEngine!.aiTurn(state.gameId!);
        if (!_isSession(session)) return;
        await _saveOffline();
        final actions = data['actions'] as List? ?? const [];
        for (final item in actions) {
          if (!_isSession(session)) return;
          final hold = (item as Map)['holdMs'];
          await Future<void>.delayed(
              Duration(milliseconds: hold is num ? hold.toInt() : 0));
        }
      }
    } catch (error) {
      if (_isSession(session))
        state = state.copyWith(error: 'Offline game error: $error');
    } finally {
      if (!_isSession(session)) runningEngine?.dispose();
      if (_isSession(session)) _offlineTurnRunning = false;
    }
  }

  Future<bool> createMultiplayerRoom({
    required String playerName,
    int maxPlayers = 4,
    String? city,
    String? stage,
  }) async {
    if (state.isLoading) return false;
    final session = _beginGame(playerName: playerName, multiplayer: true);
    try {
      final token = await _validatedTokenForGame();
      if (!_isSession(session)) return false;
      final created = await _restClient.createMultiplayerRoom(
          playerName: playerName,
          maxPlayers: maxPlayers,
          city: city,
          stage: stage,
          token: token);
      if (!_isSession(session)) return false;
      state = state.copyWith(gameId: created.gameId, game: created.game);
      return await _joinRoom(session, created.gameId, playerName, token);
    } catch (error) {
      if (_isSession(session)) _setError(error);
      return false;
    }
  }

  Future<bool> joinExistingGame({
    required String gameId,
    required String playerName,
    bool preserveLoading = false,
  }) async {
    if (state.isLoading) return false;
    if (!RegExp(r'^\d{4}$').hasMatch(gameId)) {
      _setError(const GameApiException('Enter the four-digit room code.'));
      return false;
    }
    final session = _beginGame(playerName: playerName, multiplayer: true);
    state = state.copyWith(gameId: gameId);
    try {
      final token = await _validatedTokenForGame();
      if (!_isSession(session)) return false;
      final previous = state.previousGame;
      final ownsSavedSeat = previous != null &&
          previous.gameId == gameId &&
          (previous.ownerAccountId != null
              ? token != null &&
                  _accountIdLoader?.call() == previous.ownerAccountId
              : previous.ownerToken == token);
      return await _joinRoom(session, gameId, playerName, token,
          reconnectToken: ownsSavedSeat ? previous.reconnectToken : null);
    } catch (error) {
      if (_isSession(session)) _setError(error);
      return false;
    }
  }

  Future<bool> _joinRoom(
      int session, String gameId, String playerName, String? token,
      {String? reconnectToken}) async {
    await _ensureConnected();
    if (!_isSession(session)) return false;
    final revision = _roomStateRevision;
    final response = await _socketService.joinGame(
        gameId: gameId,
        playerName: playerName,
        token: token,
        guestId: token == null ? await _guestIdLoader() : null,
        reconnectToken: reconnectToken);
    if (!_isSession(session)) return false;
    final snapshot = _gameFrom(response['gameState']);
    final playerId = response['playerId']?.toString();
    if (snapshot == null ||
        snapshot.gameId != gameId ||
        snapshot.playerById(playerId) == null ||
        _hasRedactedHand(snapshot, playerId)) {
      throw const GameApiException(
          'The server could not confirm your game seat.');
    }
    final game =
        revision == _roomStateRevision ? snapshot : state.game ?? snapshot;
    state = state.copyWith(
        isLoading: false,
        playerId: playerId,
        game: game,
        winner: game.winner ?? state.winner,
        isResumedGame: response['reclaimed'] == true);
    _reconnectToken = response['reconnectToken']?.toString();
    await _rememberGame();
    return _isSession(session);
  }

  Future<void> sendReady() async {
    final session = _sessionRevision;
    final gameId = state.gameId;
    final player = state.game?.playerById(state.playerId);
    if (gameId == null ||
        state.isLoading ||
        player == null ||
        player.isReady ||
        state.game?.status != DaketiGameStatus.waiting) {
      return;
    }
    final revision = _roomStateRevision;
    final requestId = ++_readyRequestId;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final response = await _socketService.playerReady(gameId);
      if (!_isSession(session) ||
          state.gameId != gameId ||
          requestId != _readyRequestId) {
        return;
      }
      // Broadcasts can precede the acknowledgement, including game_started.
      // Never replace their newer state with the request's waiting snapshot.
      final snapshot = revision == _roomStateRevision
          ? _currentSeatSnapshot(response['gameState'])
          : null;
      state = state.copyWith(
        isLoading: _rejoinOperation != null,
        game: snapshot ?? state.game,
        error: revision == _roomStateRevision ? null : state.error,
      );
    } catch (error) {
      if (_isSession(session) &&
          state.gameId == gameId &&
          requestId == _readyRequestId) {
        _setError(error);
      }
    }
  }

  Future<bool> sendChatMessage(String message) async {
    final session = _sessionRevision;
    final gameId = state.gameId;
    final value = message.trim();
    if (gameId == null || value.isEmpty) return false;
    if (value.length > 200) {
      state =
          state.copyWith(error: 'Messages can contain up to 200 characters.');
      return false;
    }
    try {
      await _socketService.sendChatMessage(gameId: gameId, message: value);
      if (!_isSession(session)) return false;
      state = state.copyWith(error: null);
      return true;
    } catch (error) {
      if (_isSession(session)) _setError(error, loading: false);
      return false;
    }
  }

  Future<bool> replaySolo() {
    if (state.isOffline) {
      return createOfflineSoloGame(
          playerName: state.playerName ?? 'Player',
          difficulty: state.lastDifficulty,
          city: _practiceCity,
          stage: _practiceStage);
    }
    return createSoloGame(
      playerName: state.playerName ?? 'Player',
      aiCount: state.lastAiCount,
      city: state.game?.city ?? _practiceCity,
      stage: state.game?.stage ?? _practiceStage,
      difficulty: state.lastDifficulty,
    );
  }

  /// Explicit departure abandons recovery; interruptions keep the saved room.
  Future<void> leaveMatch() async {
    final staked = (state.game?.entryFee ?? 0) > 0;
    resetSession();
    if (!staked) await _forgetPreviousGame();
  }

  void resetSession() {
    _sessionRevision++;
    _roomStateRevision++;
    _actionInFlight = false;
    _resuming = false;
    _rejoinOperation = null;
    _socketService.disconnect();
    if (!_offlineTurnRunning) _offlineEngine?.dispose();
    _offlineEngine = null;
    _offlineTurnRunning = false;
    _reconnectTimer?.cancel();
    _rejoinAttempts = 0;
    _reconnectToken = null;
    state = GameSessionState(
        previousGame: state.previousGame,
        lastAiCount: state.lastAiCount,
        lastDifficulty: state.lastDifficulty);
  }

  Future<Map<String, dynamic>> _getActionsRecovering(String gameId) async {
    final session = _sessionRevision;
    try {
      return await _socketService.getActions(gameId);
    } on GameApiException catch (error) {
      if (!_isSession(session)) rethrow;
      if (error.code != 'NOT_IN_GAME') rethrow;
      await _attemptRejoin();
      if (!_isSession(session) ||
          state.gameId != gameId ||
          state.recoveryFailed) {
        rethrow;
      }
      return _socketService.getActions(gameId);
    }
  }

  Future<void> loadAvailableActions() async {
    final session = _sessionRevision;
    final gameId = state.gameId;
    if (gameId == null || state.hasEnded || !state.isCurrentPlayersTurn) return;
    if (state.isOffline) {
      final data = _offlineEngine!.call('actions', [gameId]);
      state = state.copyWith(
          availableActions: (data['actions'] as List)
              .whereType<Map>()
              .map((a) => GameAction.fromJson(a.cast<String, dynamic>()))
              .toList());
      return;
    }
    final revision = _roomStateRevision;
    try {
      final response = await _getActionsRecovering(gameId);
      if (!_isSession(session) ||
          state.gameId != gameId ||
          !state.isCurrentPlayersTurn ||
          revision != _roomStateRevision) {
        return;
      }
      final actions = (response['actions'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(GameAction.fromJson)
          .toList(growable: false);
      state = state.copyWith(availableActions: actions, error: null);
    } catch (error) {
      if (_isSession(session)) _setError(error, loading: false);
    }
  }

  Future<bool> performAction(GameAction action) async {
    if (_actionInFlight ||
        state.isLoading ||
        state.openingInProgress ||
        !state.isCurrentPlayersTurn ||
        state.recoveryFailed ||
        state.hasEnded ||
        state.game?.status != DaketiGameStatus.playing) {
      return false;
    }
    final gameId = state.gameId;
    if (gameId == null) return false;
    if (state.isOffline) return _performOfflineAction(action);
    final event = switch (action.type) {
      GameActionType.captureTable => 'capture_table',
      GameActionType.stealOpponent => 'steal_opponent',
      GameActionType.extendStack => 'extend_stack',
      GameActionType.discard => 'discard_card',
      GameActionType.unknown => '',
    };
    if (event.isEmpty) return false;
    final payload = <String, dynamic>{
      'gameId': gameId,
      'cardId': action.cardId,
      if (action.targetPlayerId != null)
        'targetPlayerId': action.targetPlayerId,
    };
    final completed =
        await _runAction(() => _socketService.performAction(event, payload));
    if (completed) {
      // A successful move must always receive a fresh turn allowance. Socket
      // events still reset remote/AI turns, while this guarantees that local
      // moves reset immediately even if an action event is delayed or omitted.
      state = state.copyWith(
        turnTimerRevision: state.turnTimerRevision + 1,
      );
    }
    return completed;
  }

  Future<bool> handleTurnTimeout({String? selectedCardId}) async {
    final session = _sessionRevision;
    if (!state.isCurrentPlayersTurn || state.gameId == null) return true;
    if ((!state.isOffline && !_socketService.isConnected) ||
        state.recoveryFailed) return false;

    state = state.copyWith(activity: 'TIME OVER');

    // The API has no timeout event. Use only server-approved actions and keep
    // the room authoritative. When a discard is available, always put the
    // lowest-ranked card on the table and end the expired turn.
    for (var step = 0; step < 12 && state.isCurrentPlayersTurn; step++) {
      final gameId = state.gameId;
      if (gameId == null) return false;
      try {
        final response = state.isOffline
            ? _offlineEngine!.call('actions', [gameId])
            : await _getActionsRecovering(gameId);
        if (!_isSession(session) || state.gameId != gameId) return false;
        final actions = (response['actions'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(GameAction.fromJson)
            .toList(growable: false);
        if (actions.isEmpty) {
          state = state.copyWith(
            error: 'Time expired, but the server returned no legal move.',
          );
          return false;
        }
        final discardActions = actions
            .where((item) => item.type == GameActionType.discard)
            .toList(growable: false);
        final action = discardActions.isEmpty
            ? actions.first
            : discardActions.reduce((lowest, candidate) =>
                _cardRank(candidate.cardId) < _cardRank(lowest.cardId)
                    ? candidate
                    : lowest);
        state = state.copyWith(
          activity: 'TIME OVER · AUTO ${_actionLabel(action)}',
        );
        final ended = action.type == GameActionType.discard;
        if (!await performAction(action)) return false;
        if (ended) return true;
      } catch (error) {
        if (_isSession(session)) _setError(error, loading: false);
        return false;
      }
    }
    return !state.isCurrentPlayersTurn;
  }

  String _actionLabel(GameAction action) => switch (action.type) {
        GameActionType.captureTable => 'CAPTURE ${action.cardId}',
        GameActionType.stealOpponent => 'STEAL WITH ${action.cardId}',
        GameActionType.extendStack => 'EXTEND WITH ${action.cardId}',
        GameActionType.discard => 'DISCARD ${action.cardId}',
        GameActionType.unknown => 'MOVE ${action.cardId}',
      };

  int _cardRank(String cardId) {
    if (cardId.isEmpty) return 99;
    return switch (cardId[0].toUpperCase()) {
      'A' => 14,
      'K' => 13,
      'Q' => 12,
      'J' => 11,
      'T' => 10,
      final value => int.tryParse(value) ?? 99,
    };
  }

  Future<void> _ensureConnected() async {
    final session = _sessionRevision;
    if (_socketService.isConnected) {
      state = state.copyWith(connectionStatus: GameConnectionStatus.connected);
      return;
    }
    state = state.copyWith(connectionStatus: GameConnectionStatus.connecting);
    await _socketService.connect();
    if (_isSession(session)) {
      state = state.copyWith(connectionStatus: GameConnectionStatus.connected);
    }
  }

  Future<String?> _validatedTokenForGame() async {
    final token = await _tokenLoader();
    if (token == null || token.isEmpty) return null;
    final validator = _sessionValidator;
    if (validator == null || await validator()) {
      if (_eligibilityValidator != null && !await _eligibilityValidator()) {
        throw const GameApiException(
            'Your play access is not unlocked yet. Open the waiting list from Home.',
            code: 'PLAY_LOCKED');
      }
      return token;
    }
    throw const GameApiException(
      'Your account session could not be verified. Please log in again or check your connection.',
    );
  }

  Future<bool> _runAction(
    Future<Map<String, dynamic>> Function() operation,
  ) async {
    final gameId = state.gameId;
    final session = _sessionRevision;
    final revision = _roomStateRevision;
    _actionInFlight = true;
    try {
      final response = await operation();
      if (!_isSession(session) || state.gameId != gameId) return false;
      final snapshot = revision == _roomStateRevision
          ? _currentSeatSnapshot(response['gameState'])
          : null;
      state = state.copyWith(
        game: snapshot ?? state.game,
        availableActions: const [],
        error: null,
      );
      return true;
    } catch (error) {
      if (_isSession(session)) _setError(error, loading: false);
      return false;
    } finally {
      if (_isSession(session)) _actionInFlight = false;
    }
  }

  void _handleSocketEvent(GameSocketEvent event) {
    if (!mounted || state.isOffline) return;
    if (event.name == 'connected') {
      _reconnectTimer?.cancel();
      state = state.copyWith(
        connectionStatus: GameConnectionStatus.connected,
        disconnectedPlayer: null,
      );
      // The initial connection belongs to the explicit join/create request.
      // Rejoining it concurrently can create/reset a player's room entry.
      if (state.playerId != null &&
          state.winner == null &&
          !_resuming &&
          !state.recoveryFailed) {
        unawaited(_attemptRejoin());
      }
      return;
    }
    if (event.name == 'disconnected') {
      if (state.gameId != null &&
          state.playerId != null &&
          !state.isMultiplayer &&
          (state.game?.entryFee ?? 0) == 0 &&
          state.winner == null) {
        _endUnrecoverableSession();
        return;
      }
      state = state.copyWith(
        connectionStatus: GameConnectionStatus.disconnected,
        activity: 'Connection lost. Reconnecting…',
        availableActions: const [],
      );
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(_reconnectDeadline, () {
        if (!_socketService.isConnected && state.gameId != null) {
          _endUnrecoverableSession();
        }
      });
      return;
    }
    if (event.name == 'guest_balance') {
      _onGuestBalance?.call(event.data);
      return;
    }
    if (state.gameId == null) return;
    final eventGameId = event.data['gameId']?.toString() ??
        (event.data['gameState'] is Map
            ? event.data['gameState']['gameId']?.toString()
            : null);
    if (eventGameId != null && eventGameId != state.gameId) return;
    if (event.name == 'game_started') _onStakesChanged?.call();
    if (event.name == 'game_start_failed') {
      _onStakesChanged?.call();
      _roomStateRevision++;
      final failures =
          (event.data['players'] as List? ?? []).whereType<Map>().toList();
      final ids = failures.map((p) => p['playerId']?.toString()).toSet();
      final explanations = failures
          .map((p) => p['busy'] == true
              ? '${p['playerName'] ?? 'Player'} is in another coin match'
              : '${p['playerName'] ?? 'Player'} needs ${p['shortfall'] ?? 0} more coins')
          .join('. ');
      state = state.copyWith(
          isLoading: false,
          game: state.game?.withPlayers(state.game!.players
              .map((p) => ids.contains(p.id) ? p.withReady(false) : p)
              .toList()),
          error: explanations.isEmpty
              ? 'The room could not reserve every stake. Please try Ready again.'
              : explanations);
      return;
    }
    if (event.name == 'game_over') {
      _roomStateRevision++;
      _reconnectTimer?.cancel();
      unawaited(_forgetPreviousGame());
      final rawScores = event.data['scores'] as List<dynamic>? ?? const [];
      state = state.copyWith(
        settlement: event.data['settlement'] is Map
            ? MatchSettlement.fromJson(
                (event.data['settlement'] as Map).cast<String, dynamic>())
            : null,
        reconnectWindows: const {},
        game: _gameFrom(event.data['gameState']) ?? state.game,
        winner: event.data['winner']?.toString() ??
            _gameFrom(event.data['gameState'])?.winner,
        availableActions: const [],
        isLoading: false,
        scores: rawScores
            .whereType<Map>()
            .map((score) => score.map(
                  (key, value) => MapEntry(key.toString(), value),
                ))
            .toList(growable: false),
      );
      final refreshAccount = _onGameCompleted;
      if (refreshAccount != null) {
        unawaited(refreshAccount().catchError((Object _) {}));
      }
      return;
    }
    if (event.name == 'chat_message') {
      final message = RoomChatMessage.fromJson(event.data);
      if (message.message.isNotEmpty) {
        state = state.copyWith(
            chatMessages: [...state.chatMessages, message],
            latestChatMessage: message);
      }
      return;
    }
    if (event.name == 'chat_history') {
      final rawMessages = event.data['messages'] as List<dynamic>? ?? const [];
      state = state.copyWith(
        chatMessages: rawMessages
            .whereType<Map>()
            .map((item) => RoomChatMessage.fromJson(
                  item.map((key, value) => MapEntry(key.toString(), value)),
                ))
            .where((item) => item.message.isNotEmpty)
            .toList(growable: false),
      );
      return;
    }
    if (event.name == 'ai_action') {
      // AI moves update gameplay silently; never show technical action banners.
      state = state.copyWith(
        activity: null,
        turnTimerRevision: state.turnTimerRevision + 1,
      );
    } else if (event.name == 'action_performed') {
      state = state.copyWith(
        activity: null,
        turnTimerRevision: state.turnTimerRevision + 1,
      );
    } else if (event.name == 'turn_started') {
      state = state.copyWith(
        activity: null,
        turnTimerRevision: state.turnTimerRevision + 1,
      );
    } else if (event.name == 'player_reconnected') {
      state = state.copyWith(
        reconnectWindows: {...state.reconnectWindows}
          ..remove(event.data['playerId']?.toString()),
        availableActions: const [],
        disconnectedPlayer: null,
        activity: '${event.data['playerName'] ?? 'Player'} reconnected',
      );
    } else if (event.name == 'player_joined') {
      state = state.copyWith(
        activity: '${event.data['playerName'] ?? 'Player'} joined',
      );
    } else if (event.name == 'player_forfeited') {
      state = state.copyWith(
        reconnectWindows: {...state.reconnectWindows}
          ..remove(event.data['playerId']?.toString()),
        availableActions: const [],
        activity:
            '${event.data['playerName'] ?? 'Player'} forfeited${event.data['stake'] is num ? ' • ${event.data['stake']} coin stake lost' : ''}',
      );
    } else if (event.name == 'player_disconnected') {
      final name = event.data['playerName']?.toString() ?? 'Player';
      state = state.copyWith(
        disconnectedPlayer: name,
        reconnectWindows: {
          ...state.reconnectWindows,
          if (event.data['reconnectDeadline'] is num &&
              event.data['playerId'] != null)
            event.data['playerId'].toString(): ReconnectWindow(
                playerId: event.data['playerId'].toString(),
                name: name,
                deadline: (event.data['reconnectDeadline'] as num).toInt()),
        },
        activity: '$name disconnected',
      );
    }
    final game = _currentSeatSnapshot(event.data['gameState']);
    if (game != null && game.gameId == state.gameId) {
      _roomStateRevision++;
      state = state.copyWith(
          game: game,
          availableActions: const [],
          reconnectWindows: Map.fromEntries(state.reconnectWindows.entries
              .where((entry) =>
                  game.playerById(entry.key)?.isConnected == false &&
                  game.playerById(entry.key)?.forfeited != true)));
      // A delayed server AI snapshot can still contain the socket ID from
      // before a reclaim. Never adopt that ID or a hidden hand as our seat.
      // Re-authenticate the seat instead, using the same recovery contract.
      if (state.playerId != null &&
          game.playerById(state.playerId) == null &&
          game.status != DaketiGameStatus.finished &&
          _reconnectToken != null &&
          !_resuming &&
          !state.isLoading &&
          !state.recoveryFailed) {
        unawaited(_attemptRejoin());
      }
    }
  }

  Future<void> _attemptRejoin() {
    if (_rejoinOperation != null) return _rejoinOperation!;
    final session = _sessionRevision;
    return _rejoinOperation = _rejoin().whenComplete(() {
      if (_isSession(session)) _rejoinOperation = null;
    });
  }

  Future<void> _rejoin() async {
    final session = _sessionRevision;
    final gameId = state.gameId;
    final playerName = state.playerName;
    if (gameId == null ||
        playerName == null ||
        state.game == null ||
        state.winner != null) {
      return;
    }
    try {
      final token = await _validatedTokenForGame();
      if (!_isSession(session)) return;
      final revision = _roomStateRevision;
      final response = await _socketService.joinGame(
        gameId: gameId,
        playerName: playerName,
        token: token,
        guestId: token == null ? await _guestIdLoader() : null,
        reconnectToken: _reconnectToken ?? state.previousGame?.reconnectToken,
      );
      if (!_isSession(session) || state.gameId != gameId) return;
      if (response['reclaimed'] != true &&
          response['playerId']?.toString() != state.playerId) {
        throw const GameApiException(
            'The server could not restore your original seat.');
      }
      final restored = _gameFrom(response['gameState']);
      if (restored == null ||
          restored.gameId != gameId ||
          restored.playerById(response['playerId']?.toString()) == null ||
          _hasRedactedHand(restored, response['playerId']?.toString())) {
        throw const GameApiException(
            'The server could not confirm your game seat.');
      }
      state = state.copyWith(
        isLoading: false,
        playerId: response['playerId']?.toString() ?? state.playerId,
        game: revision == _roomStateRevision ? restored : state.game,
        winner: state.winner ?? restored.winner,
        activity: 'Reconnected to room $gameId',
        availableActions: const [],
        error: null,
        recoveryFailed: false,
      );
      _reconnectToken =
          response['reconnectToken']?.toString() ?? _reconnectToken;
      await _rememberGame();
      _rejoinAttempts = 0;
    } catch (error) {
      if (!_isSession(session) || state.gameId != gameId) return;
      _rejoinAttempts += 1;
      try {
        await _restClient.getGame(gameId);
        if (!_isSession(session) || state.gameId != gameId) return;
        state = state.copyWith(
          activity: 'Restoring connection to room $gameId…',
          error: null,
        );
      } catch (_) {
        if (_isSession(session)) _endUnrecoverableSession();
        return;
      }
      if (_rejoinAttempts >= 3) {
        _endUnrecoverableSession();
        return;
      }
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(
        const Duration(seconds: 2),
        () => unawaited(_attemptRejoin()),
      );
    }
  }

  void _endUnrecoverableSession() {
    _reconnectTimer?.cancel();
    _rejoinAttempts = 0;
    state = state.copyWith(
      isLoading: false,
      availableActions: const [],
      connectionStatus: _socketService.isConnected
          ? GameConnectionStatus.connected
          : GameConnectionStatus.disconnected,
      recoveryFailed: true,
      error: 'Connection lost. Use Join previous game to try again.',
    );
  }

  bool _hasRedactedHand(DaketiGame game, String? playerId) {
    final player = game.playerById(playerId);
    return player != null &&
        (player.hand.any((card) => card.isHidden) ||
            player.handCount > player.hand.length);
  }

  /// Room-wide/AI snapshots must not replace the local private hand.
  DaketiGame? _currentSeatSnapshot(Object? value) {
    final game = _gameFrom(value);
    if (game == null || game.gameId != state.gameId) return null;
    if (game.status == DaketiGameStatus.playing &&
        state.playerId != null &&
        (game.playerById(state.playerId) == null ||
            _hasRedactedHand(game, state.playerId))) {
      if (!_resuming && !state.recoveryFailed && _rejoinOperation == null) {
        state = state.copyWith(
          isLoading: true,
          availableActions: const [],
          activity: 'Restoring your hand…',
        );
        unawaited(_attemptRejoin());
      }
      return null;
    }
    return game;
  }

  DaketiGame? _gameFrom(Object? value) {
    if (value is! Map) return null;
    final map = value.map((key, value) => MapEntry(key.toString(), value));
    return DaketiGame.fromJson(map);
  }

  void _setError(Object error, {bool loading = false}) {
    if (!mounted) return;
    final message = error is GameApiException
        ? error.message
        : 'Something went wrong while connecting to the game.';
    state = state.copyWith(isLoading: loading, error: message);
  }

  void clearError() => state = state.copyWith(error: null);

  @override
  void dispose() {
    _sessionRevision++;
    _reconnectTimer?.cancel();
    _eventsSubscription.cancel();
    if (!_offlineTurnRunning) _offlineEngine?.dispose();
    _offlineEngine = null;
    super.dispose();
  }
}

Future<String?> _noToken() async => null;
