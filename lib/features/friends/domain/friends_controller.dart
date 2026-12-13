import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/backend_config.dart';
import '../../auth/data/auth_rest_client.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../game/data/game_api_exception.dart';
import '../../game/data/game_socket_service.dart';
import 'social_models.dart';
export 'social_models.dart';

final socialSocketProvider =
    Provider.autoDispose.family<GameSocketService, String>((ref, token) {
  final socket = GameSocketService(serverUrl: BackendConfig.serverUrl);
  ref.onDispose(socket.dispose);
  return socket;
});
final friendsProvider =
    StateNotifierProvider<FriendsController, SocialState>((ref) {
  final identity =
      ref.watch(authControllerProvider.select((s) => (s.token, s.user?.id)));
  return FriendsController(
      api: ref.read(authRestClientProvider),
      token: identity.$1,
      accountId: identity.$2,
      socket: ref.watch(socialSocketProvider(identity.$1 ?? '')),
      onUnauthorized: () async {
        if (identity.$1 != null) {
          await ref
              .read(authControllerProvider.notifier)
              .expireSessionForToken(identity.$1!);
        }
      });
});

class FriendsController extends StateNotifier<SocialState> {
  FriendsController(
      {required AuthRestClient api,
      required String? token,
      GameSocketService? socket,
      this.accountId,
      Future<void> Function()? onUnauthorized})
      : _api = api,
        _token = token,
        _socket = socket,
        _onUnauthorized = onUnauthorized,
        super(const SocialState()) {
    if (token == null || token.isEmpty) return;
    _events = socket?.events.listen(_event);
    unawaited(refresh());
    unawaited(reportReasons().then<void>((_) {}).catchError((Object _) {}));
    if (socket != null) unawaited(_connect());
  }
  final AuthRestClient _api;
  final String? _token, accountId;
  final GameSocketService? _socket;
  final Future<void> Function()? _onUnauthorized;
  StreamSubscription<GameSocketEvent>? _events;
  Timer? _eventRefresh;
  Future<void>? _refreshing, _identifying;
  Future<Map<String, dynamic>>? _reasons;
  bool _refreshAgain = false, _identifiedBefore = false;
  bool _loadingMore = false, _loadingBlocks = false;
  int? _presenceTtl;
  int _presenceRevision = 0, _lookupRevision = 0;
  Future<Map<String, dynamic>> request(String method, String path,
      {Map<String, dynamic>? body, bool public = false}) async {
    if (!mounted) {
      throw const GameApiException('Your account session changed.');
    }
    if (!public && (_token == null || _token.isEmpty)) {
      throw const GameApiException('Sign in to use friends.');
    }
    try {
      final data = await _api.request(method, path,
          token: public ? null : _token, body: body);
      if (!mounted) {
        throw const GameApiException('Your account session changed.');
      }
      return data;
    } on GameApiException catch (error) {
      if (mounted && error.statusCode == 401) await _onUnauthorized?.call();
      rethrow;
    }
  }

  Future<void> _connect() async {
    try {
      await _socket!.connect();
    } catch (_) {/* REST remains usable during transport outages. */}
  }

  Future<void> reconnect() async {
    if (_token == null) return;
    await _connect();
    await refresh();
  }

  Future<void> _identify() {
    if (_identifying != null) return _identifying!;
    final task = _identifyOnce();
    _identifying = task.whenComplete(() => _identifying = null);
    return _identifying!;
  }

  Future<void> _identifyOnce() async {
    try {
      final ack = await _socket!.performAction('identify', {'token': _token});
      if (!mounted) return;
      final id = ack['userId']?.toString();
      if (id == null || id.isEmpty || (accountId != null && id != accountId)) {
        _socket.disconnect();
        await _onUnauthorized?.call();
        return;
      }
      if (_identifiedBefore) await refresh();
      _identifiedBefore = true;
    } on GameApiException catch (error) {
      if (mounted && error.statusCode == 401) {
        _socket!.disconnect();
        await _onUnauthorized?.call();
      }
    } catch (_) {/* Re-identify at the next transport connection. */}
  }

  void _event(GameSocketEvent event) {
    if (!mounted) return;
    if (event.name == 'connected') {
      unawaited(_identify());
      return;
    }
    if (event.name == 'disconnected') {
      state = state.copyWith(presence: const {});
      return;
    }
    if (event.name == 'friend_presence') {
      _presenceRevision++;
      final id = event.data['playerId']?.toString();
      if (id != null &&
          _presenceTtl != null &&
          state.friends.any((p) => p.id == id)) {
        state = state.copyWith(presence: {
          ...state.presence,
          id: SocialPresence(
              status: event.data['status']?.toString() ?? 'unknown',
              gameId: event.data['gameId']?.toString(),
              ttlSeconds: _presenceTtl!)
        });
      } else {
        _scheduleRefresh();
      }
      return;
    }
    if (const {
      'friend_request_received',
      'friend_request_accepted',
      'friend_request_withdrawn',
      'friend_removed',
      'match_invitation_received',
      'match_invitation_accepted',
      'match_invitation_declined',
      'match_invitation_cancelled'
    }.contains(event.name)) {
      _scheduleRefresh();
    }
  }

  void _scheduleRefresh() {
    _eventRefresh?.cancel();
    _eventRefresh = Timer(const Duration(milliseconds: 150), () {
      if (mounted) unawaited(refresh());
    });
  }

  Future<void> refresh() {
    if (_token == null || !mounted) return Future.value();
    if (_refreshing != null) {
      _refreshAgain = true;
      return _refreshing!;
    }
    final done = Completer<void>();
    _refreshing = done.future;
    unawaited(() async {
      do {
        _refreshAgain = false;
        await _load();
      } while (mounted && _refreshAgain);
      _refreshing = null;
      done.complete();
    }());
    return done.future;
  }

  Future<void> _load() async {
    state = state.copyWith(loading: true, error: null);
    try {
      final values = await Future.wait([
        request('GET', '/api/friends?limit=50&offset=0'),
        request('GET', '/api/friends/requests'),
        request('GET', '/api/invitations'),
        request('GET', '/api/referrals/me'),
      ]);
      if (!mounted) return;
      final friends = _players(values[0]['friends']);
      await _loadPresence(friends);
      if (!mounted) return;
      state = state.copyWith(
          friends: friends,
          friendsHasMore: values[0]['hasMore'] == true,
          incoming: _requests(values[1]['incoming']),
          outgoing: _requests(values[1]['outgoing']),
          invitations: _invitations(values[2]['incoming']),
          sentInvitations: _invitations(values[2]['outgoing']),
          code: values[3]['referralCode']?.toString(),
          loading: false,
          error: null,
          presence: Map.fromEntries(state.presence.entries
              .where((e) => friends.any((p) => p.id == e.key))));
    } catch (error) {
      if (mounted) {
        state = state.copyWith(loading: false, error: _message(error));
      }
    }
  }

  Future<void> _loadPresence(List<SocialPlayer> players) async {
    if (players.isEmpty) return;
    final revision = _presenceRevision;
    final ids = players.map((p) => p.id).take(100).join(',');
    try {
      final result = await request(
          'GET', '/api/presence?userIds=${Uri.encodeQueryComponent(ids)}');
      if (!mounted) return;
      _presenceTtl = (result['ttlSeconds'] as num).toInt();
      if (revision != _presenceRevision) {
        _scheduleRefresh();
        return;
      }
      final raw = (result['presence'] as Map).cast<String, dynamic>();
      state = state.copyWith(presence: {
        ...state.presence,
        for (final id in players.map((p) => p.id))
          if (raw[id] is Map)
            id: SocialPresence(
                status: raw[id]['status']?.toString() ?? 'unknown',
                gameId: raw[id]['gameId']?.toString(),
                ttlSeconds: _presenceTtl!)
      });
    } catch (_) {
      if (mounted) state = state.copyWith(presence: const {});
    }
  }

  Future<void> loadMoreFriends() async {
    if (_loadingMore || state.loading || !state.friendsHasMore) return;
    _loadingMore = true;
    try {
      final result = await request(
          'GET', '/api/friends?limit=50&offset=${state.friends.length}');
      if (!mounted) return;
      final extra = _players(result['friends']);
      state = state.copyWith(
          friends: {
            for (final p in [...state.friends, ...extra]) p.id: p
          }.values.toList(),
          friendsHasMore: result['hasMore'] == true);
      await _loadPresence(extra);
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> loadBlocks({bool more = false}) async {
    if (_loadingBlocks) return;
    _loadingBlocks = true;
    try {
      final result = await request('GET',
          '/api/blocks?limit=50&offset=${more ? state.blocked.length : 0}');
      if (mounted) {
        state = state.copyWith(
            blocked: more
                ? [...state.blocked, ..._players(result['blocked'])]
                : _players(result['blocked']),
            blocksHasMore: result['hasMore'] == true);
      }
    } finally {
      _loadingBlocks = false;
    }
  }

  Future<void> lookup(String code) async {
    final revision = ++_lookupRevision;
    state = state.copyWith(found: null);
    final result = await request('GET',
        '/api/friends/lookup/${Uri.encodeComponent(code.trim().replaceFirst('#', '').toUpperCase())}');
    if (!mounted || revision != _lookupRevision) return;
    final id = result['player']['id'] as String;
    final status =
        await request('GET', '/api/friends/status/${Uri.encodeComponent(id)}');
    if (mounted && revision == _lookupRevision) {
      state = state.copyWith(found: PlayerRelationship.fromJson(status));
    }
  }

  Future<Map<String, dynamic>> relationship(String id) =>
      request('GET', '/api/friends/status/${Uri.encodeComponent(id)}');
  Future<Map<String, dynamic>> _mutate(String method, String path,
      {Map<String, dynamic>? body}) async {
    if (!mounted) {
      throw const GameApiException('Your account session changed.');
    }
    if (state.busy) {
      throw const GameApiException('Please wait for the current action.');
    }
    state = state.copyWith(busy: true);
    try {
      final result = await request(method, path, body: body);
      await refresh();
      if (mounted && state.found != null) {
        try {
          final status = await relationship(state.found!.player.id);
          if (mounted) {
            state = state.copyWith(found: PlayerRelationship.fromJson(status));
          }
        } catch (_) {
          // The mutation already succeeded; a failed follow-up lookup must not
          // present a successful acceptance as a failed request.
          if (mounted) state = state.copyWith(found: null);
        }
      }
      return result;
    } finally {
      if (mounted) state = state.copyWith(busy: false);
    }
  }

  Future<String> add(String id) async {
    final r =
        await _mutate('POST', '/api/friends/requests', body: {'userId': id});
    return r['becameFriends'] == true
        ? 'You are now friends'
        : r['alreadyFriends'] == true
            ? 'Already friends'
            : r['alreadyRequested'] == true
                ? ''
                : 'Request sent';
  }

  Future<void> accept(String id, {String? playerId}) async {
    try {
      await _mutate(
          'POST', '/api/friends/requests/${Uri.encodeComponent(id)}/accept');
    } on GameApiException catch (error) {
      // A request may have been accepted or withdrawn on another device.
      // Refresh the list and only report success if the server confirms it.
      await refresh();
      if (playerId != null && mounted) {
        if (state.friends.any((player) => player.id == playerId)) return;
        try {
          final current = await relationship(playerId);
          if (current['status'] == 'friends') return;
        } catch (_) {}
      }
      throw error;
    }
  }

  Future<void> dismissRequest(String id) async {
    await _mutate('DELETE', '/api/friends/requests/${Uri.encodeComponent(id)}');
  }

  Future<void> remove(String id) async {
    await _mutate('DELETE', '/api/friends/${Uri.encodeComponent(id)}');
  }

  Future<String> block(String id) async {
    final r = await _mutate('POST', '/api/blocks', body: {'userId': id});
    await loadBlocks();
    return r['friendshipRemoved'] == true
        ? 'Player blocked. You are no longer friends. Pending invitations were cancelled.'
        : 'Player blocked';
  }

  Future<void> unblock(String id) async {
    await _mutate('DELETE', '/api/blocks/${Uri.encodeComponent(id)}');
    await loadBlocks();
  }

  Future<String> invite(String userId, String gameId) async {
    final r = await _mutate('POST', '/api/invitations',
        body: {'userId': userId, 'gameId': gameId});
    return r['alreadyInvited'] == true
        ? ''
        : r['replacedPrevious'] == true
            ? 'Invitation updated'
            : 'Invitation sent';
  }

  Future<String> acceptInvitation(SocialInvitation invitation) async {
    if (invitation.remaining <= 0) {
      throw const GameApiException('That invitation has expired.');
    }
    final r = await _mutate('POST',
        '/api/invitations/${Uri.encodeComponent(invitation.id)}/accept');
    return r['gameId'] as String;
  }

  Future<void> declineInvitation(String id) async {
    await _mutate(
        'POST', '/api/invitations/${Uri.encodeComponent(id)}/decline');
  }

  Future<void> cancelInvitation(String id) async {
    await _mutate('DELETE', '/api/invitations/${Uri.encodeComponent(id)}');
  }

  Future<Map<String, dynamic>> reportReasons() =>
      _reasons ??= request('GET', '/api/reports/reasons', public: true)
          .catchError((Object error) {
        _reasons = null;
        throw error;
      });
  Future<Map<String, dynamic>> report(String id, String reason, String details,
          {String? gameId}) =>
      _mutate('POST', '/api/reports', body: {
        'userId': id,
        'reason': reason,
        if (details.trim().isNotEmpty) 'details': details.trim(),
        if (gameId != null) 'gameId': gameId
      });
  List<SocialPlayer> _players(Object? value) => (value as List? ?? [])
      .map((e) => SocialPlayer.fromJson((e as Map).cast<String, dynamic>()))
      .toList();
  List<FriendRequest> _requests(Object? value) => (value as List? ?? [])
      .map((e) => FriendRequest.fromJson((e as Map).cast<String, dynamic>()))
      .toList();
  List<SocialInvitation> _invitations(Object? value) => (value as List? ?? [])
      .map((e) => SocialInvitation.fromJson((e as Map).cast<String, dynamic>()))
      .toList();
  String _message(Object e) => e is GameApiException
      ? e.message
      : 'Unable to load friends. Check your connection and try again.';
  @override
  void dispose() {
    _eventRefresh?.cancel();
    _events?.cancel();
    _socket?.disconnect();
    super.dispose();
  }
}
