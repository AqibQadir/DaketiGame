import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/friends/domain/friends_controller.dart';
import 'package:daketi_phase1_modular/features/friends/presentation/friends_screen.dart';
import 'package:daketi_phase1_modular/features/game/data/game_api_exception.dart';
import 'package:daketi_phase1_modular/features/game/data/game_socket_service.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

const ali = {'id': 'friend-1', 'name': 'Ali', 'imageUrl': null};
http.Response socialJson(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(jsonEncode({'success': status < 400, ...data}), status);

class SocialServer {
  final requests = <http.Request>[];
  bool friend = false, requested = false, blocked = false, mutual = false;
  bool failLookup = false;
  int payments = 0;
  Future<http.Response> handle(http.Request r) async {
    requests.add(r);
    if (r.url.path != '/api/reports/reasons') {
      expect(r.headers['Authorization'], 'Bearer jwt');
    }
    switch ('${r.method} ${r.url.path}') {
      case 'GET /api/friends':
        return socialJson({
          'friends': friend ? [ali] : [],
          'hasMore': false
        });
      case 'GET /api/friends/requests':
        return socialJson({
          'incoming': [],
          'outgoing': requested
              ? [
                  {'requestId': 'request-1', 'player': ali}
                ]
              : []
        });
      case 'GET /api/invitations':
        return socialJson({'incoming': [], 'outgoing': []});
      case 'GET /api/referrals/me':
        return socialJson({'referralCode': 'ABCD2345'});
      case 'GET /api/presence':
        return socialJson({
          'presence': {
            'friend-1': {'status': 'online', 'gameId': null}
          },
          'ttlSeconds': 90
        });
      case 'GET /api/reports/reasons':
        return socialJson({
          'reasons': [
            {'key': 'other', 'label': 'Something else'}
          ],
          'maxDetailsLength': 1000
        });
      case 'GET /api/friends/lookup/ZZZZ2345':
        return failLookup
            ? socialJson({'error': 'No such player'}, 404)
            : socialJson({
                'status': friend
                    ? 'friends'
                    : requested
                        ? 'request_sent'
                        : 'none',
                'player': ali
              });
      case 'GET /api/friends/status/friend-1':
        return socialJson({
          'status': friend
              ? 'friends'
              : requested
                  ? 'request_sent'
                  : 'none',
          'requestId': requested ? 'request-1' : null,
          'player': ali
        });
      case 'POST /api/friends/requests':
        expect(jsonDecode(r.body), {'userId': 'friend-1'});
        final already = requested;
        if (mutual) {
          friend = true;
          requested = false;
        } else {
          requested = true;
        }
        return socialJson({
          'becameFriends': mutual,
          'alreadyRequested': already,
          'status': mutual ? 'friends' : 'request_sent',
          'player': ali,
          'requestId': 'request-1'
        });
      case 'DELETE /api/friends/requests/request-1':
        requested = false;
        return socialJson({'removed': true, 'action': 'cancelled'});
      case 'DELETE /api/friends/friend-1':
        friend = false;
        return socialJson({'removed': true});
      case 'POST /api/blocks':
        blocked = true;
        final removed = friend;
        friend = false;
        requested = false;
        return socialJson(
            {'friendshipRemoved': removed, 'invitationsCancelled': 1});
      case 'GET /api/blocks':
        return socialJson({
          'blocked': blocked ? [ali] : [],
          'hasMore': false
        });
      case 'DELETE /api/blocks/friend-1':
        blocked = false;
        return socialJson({'removed': true});
      case 'POST /api/reports':
        payments++;
        return socialJson({
          'reference': 'DK-ABCDE',
          'message': payments == 1 ? 'Received' : 'Already reported',
          'alreadyReported': payments > 1
        });
      case 'POST /api/invitations/invite-1/accept':
        return socialJson({'gameId': '0472', 'accepted': true});
      case 'POST /api/invitations':
        return socialJson({'alreadyInvited': false, 'created': true});
    }
    throw StateError('Unexpected request: ${r.method} ${r.url}');
  }
}

class SocialSocket extends GameSocketService {
  SocialSocket() : super(serverUrl: 'http://localhost');
  final updates = StreamController<GameSocketEvent>.broadcast(sync: true);
  int identifies = 0, disconnects = 0;
  String identifiedId = 'me';
  @override
  Future<void> connect() async {
    updates.add(const GameSocketEvent('connected', {}));
  }

  @override
  Stream<GameSocketEvent> get events => updates.stream;
  @override
  Future<Map<String, dynamic>> performAction(
      String event, Map<String, dynamic> payload) async {
    expect(event, 'identify');
    expect(payload, {'token': 'jwt'});
    identifies++;
    return {'success': true, 'userId': identifiedId};
  }

  @override
  void disconnect() {
    disconnects++;
  }

  @override
  void dispose() {
    updates.close();
    super.dispose();
  }
}

void main() {
  late SocialServer server;
  late AuthRestClient api;
  late FriendsController controller;
  setUp(() async {
    server = SocialServer();
    api = AuthRestClient(
        baseUrl: 'https://example.test', client: MockClient(server.handle));
    controller = FriendsController(api: api, token: 'jwt');
    await controller.refresh();
  });
  tearDown(() {
    if (controller.mounted) controller.dispose();
    api.dispose();
  });
  test(
      'share-code lookup and repeated requests use the API, never a local directory',
      () async {
    await controller.refresh();
    await controller.lookup(' zzzz2345 ');
    expect(controller.state.found!.player.name, 'Ali');
    expect(await controller.add('friend-1'), 'Request sent');
    expect(controller.state.outgoing.single.id, 'request-1');
    expect(await controller.add('friend-1'), '');
    await controller.dismissRequest('request-1');
    expect(controller.state.outgoing, isEmpty);
    expect(
        server.requests.any((r) => r.url.queryParameters.containsKey('name')),
        false);
  });
  test('a reciprocal request becomes a friendship and blocking removes it',
      () async {
    await controller.refresh();
    server.mutual = true;
    expect(await controller.add('friend-1'), 'You are now friends');
    expect(controller.state.friends.single.id, 'friend-1');
    expect(controller.state.presence['friend-1']!.current, 'online');
    expect(await controller.block('friend-1'), contains('no longer friends'));
    expect(controller.state.friends, isEmpty);
    expect(controller.state.blocked.single.id, 'friend-1');
    await controller.unblock('friend-1');
    expect(controller.state.friends, isEmpty);
    expect(controller.state.blocked, isEmpty);
  });
  test(
      'reports use server reasons and preserve the original reference on retry',
      () async {
    await controller.refresh();
    await controller.reportReasons();
    await controller.reportReasons();
    expect(
        server.requests
            .where((r) => r.url.path == '/api/reports/reasons')
            .length,
        1);
    final first =
        await controller.report('friend-1', 'other', 'Details', gameId: '0472');
    final second =
        await controller.report('friend-1', 'other', 'Details', gameId: '0472');
    expect(first['reference'], 'DK-ABCDE');
    expect(second['reference'], first['reference']);
    expect(second['alreadyReported'], true);
    final body =
        jsonDecode(server.requests.lastWhere((r) => r.method == 'POST').body);
    expect(body, {
      'userId': 'friend-1',
      'reason': 'other',
      'details': 'Details',
      'gameId': '0472'
    });
  });
  test(
      'invitation acceptance returns the unchanged room code; expired invitations never post',
      () async {
    await controller.refresh();
    final invitation = SocialInvitation.fromJson({
      'id': 'invite-1',
      'gameId': '0472',
      'expiresInSeconds': 120,
      'player': ali
    });
    expect(await controller.acceptInvitation(invitation), '0472');
    final count = server.requests.length;
    await expectLater(
        controller.acceptInvitation(SocialInvitation.fromJson({
          'id': 'expired',
          'gameId': '0001',
          'expiresInSeconds': 0,
          'player': ali
        })),
        throwsA(isA<GameApiException>()));
    expect(server.requests.length, count);
  });
  test('lookup 404 keeps the backend privacy wording', () async {
    await controller.refresh();
    server.failLookup = true;
    await expectLater(
        controller.lookup('ZZZZ2345'),
        throwsA(isA<GameApiException>()
            .having((e) => e.message, 'message', 'No such player')));
  });
  test('socket re-identifies on each reconnect and presence is account scoped',
      () async {
    await controller.refresh();
    controller.dispose();
    final socket = SocialSocket();
    controller = FriendsController(
        api: api, token: 'jwt', accountId: 'me', socket: socket);
    await controller.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(socket.identifies, 1);
    server.friend = true;
    await controller.refresh();
    socket.updates.add(const GameSocketEvent('friend_presence',
        {'playerId': 'friend-1', 'status': 'in_game', 'gameId': '0042'}));
    expect(controller.state.presence['friend-1']!.gameId, '0042');
    socket.updates.add(const GameSocketEvent('connected', {}));
    await Future<void>.delayed(Duration.zero);
    expect(socket.identifies, 2);
    controller.dispose();
    expect(socket.disconnects, greaterThan(0));
    controller = FriendsController(api: api, token: null);
    socket.dispose();
  });
  test('disposed accounts cannot submit new actions', () async {
    final before = server.requests.length;
    controller.dispose();
    await expectLater(
        controller.add('friend-1'), throwsA(isA<GameApiException>()));
    expect(server.requests.length, before);
    await expectLater(
        controller.relationship('friend-1'), throwsA(isA<GameApiException>()));
    expect(server.requests.length, before);
  });
  test(
      'socket identity mismatch disconnects and expires the originating session',
      () async {
    controller.dispose();
    final socket = SocialSocket()..identifiedId = 'other-account';
    var expired = 0;
    controller = FriendsController(
        api: api,
        token: 'jwt',
        accountId: 'me',
        socket: socket,
        onUnauthorized: () async {
          expired++;
        });
    await controller.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(expired, 1);
    expect(socket.disconnects, greaterThan(0));
    controller.dispose();
    controller = FriendsController(api: api, token: null);
    socket.dispose();
  });
  test('a lookup completing after logout cannot repopulate social data',
      () async {
    final pending = Completer<http.Response>();
    final delayedApi = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) {
          if (r.url.path.contains('/lookup/')) return pending.future;
          return server.handle(r);
        }));
    final oldAccount = FriendsController(api: delayedApi, token: 'jwt');
    await oldAccount.refresh();
    final lookup = oldAccount.lookup('ZZZZ2345');
    final result = expectLater(lookup, throwsA(isA<GameApiException>()));
    await Future<void>.delayed(Duration.zero);
    oldAccount.dispose();
    pending.complete(socialJson({'player': ali, 'status': 'none'}));
    await result;
    delayedApi.dispose();
  });
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    testWidgets('live friend lookup and request fits $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
          overrides: [
            friendsProvider.overrideWith((ref) => controller),
            authControllerProvider.overrideWith((ref) =>
                FakeAuth(const AuthState(token: 'jwt', isRestoring: false)))
          ],
          child: const MaterialApp(
              home: FriendsScreen(initialTab: FriendsTab.find))));
      await tester.pumpAndSettle();
      expect(find.text('Your code: ABCD2345'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ZZZZ2345');
      await tester.tap(find.text('Find'));
      await tester.pumpAndSettle();
      expect(find.text('Ali'), findsOneWidget);
      await tester.tap(find.text('Add friend'));
      await tester.pumpAndSettle();
      expect(find.text('Request sent'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller = FriendsController(api: api, token: null);
    });
  }
}
