import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/wallet/domain/wallet.dart';
import 'package:daketi_phase1_modular/features/wallet/domain/starting_balance.dart';
import 'package:daketi_phase1_modular/features/quests/domain/daily_missions.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

Map<String, dynamic> missions({bool claimed = false}) => {
      'success': true,
      'day': '2026-11-03',
      'balance': claimed ? 50 : 0,
      'resetInSeconds': 100,
      'allClaimed': claimed,
      'missions': [
        {
          'key': 'daily_login',
          'title': 'Open Daketi today',
          'description': 'No game needed',
          'reward': 50,
          'target': 1,
          'progress': 1,
          'claimed': claimed,
          'claimable': !claimed
        }
      ],
    };
http.Response response(Map<String, dynamic> data) =>
    http.Response(jsonEncode(data), 200);

void main() {
  test('account coins parse zero and never substitute welcome allowance', () {
    final user = AuthUser.fromJson(
        {'id': '1', 'coins': 0, 'imageUrl': 'https://example.test/a.jpg'});
    expect(user.coins, 0);
    expect(user.imageUrl, 'https://example.test/a.jpg');
    final container = ProviderContainer(overrides: [
      authControllerProvider.overrideWith((ref) =>
          FakeAuth(AuthState(token: 'jwt', user: user, isRestoring: false))),
      walletProvider(0).overrideWith((ref) async => throw Exception('offline')),
    ]);
    addTearDown(container.dispose);
    expect(container.read(startingBalanceProvider).coins, 0);
    expect(container.read(startingBalanceProvider).coinsKnown, isTrue);
  });
  test(
      'wallet uses bearer auth and available coins; keeps unknown transaction labels',
      () async {
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          expect(r.url.path, '/api/wallet');
          expect(r.url.queryParameters, {'limit': '20', 'offset': '20'});
          expect(r.headers['Authorization'], 'Bearer jwt');
          return response({
            'success': true,
            'balance': 800,
            'available': 500,
            'reserved': 300,
            'walletVersion': 7,
            'offset': 20,
            'hasMore': true,
            'activeMatch': {'gameId': '0472'},
            'transactions': [
              {
                'id': 'x',
                'amount': -300,
                'reason': 'future_reason',
                'label': 'Server label'
              }
            ]
          });
        }));
    addTearDown(api.dispose);
    final container = ProviderContainer(overrides: [
      authControllerProvider.overrideWith(
          (ref) => FakeAuth(const AuthState(token: 'jwt', isRestoring: false))),
      authRestClientProvider.overrideWithValue(api),
    ]);
    addTearDown(container.dispose);
    final wallet = await container.read(walletProvider(20).future);
    expect(wallet.available, 500);
    expect(wallet.reserved, 300);
    expect(wallet.activeMatch!['gameId'], '0472');
    expect(wallet.transactions.single.label, 'Server label');
  });
  test('claim replaces screen from response and duplicate payout stays quiet',
      () async {
    var gets = 0, posts = 0, changes = 0;
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          if (r.method == 'GET') {
            gets++;
            return response(missions());
          }
          expect(r.url.path, '/api/missions/daily_login/claim');
          expect(r.headers['Authorization'], 'Bearer jwt');
          posts++;
          return response({
            ...missions(claimed: true),
            'credited': posts == 1,
            'alreadyClaimed': posts != 1,
            'reward': 50
          });
        }));
    addTearDown(api.dispose);
    final controller =
        DailyMissionsController(api, 'jwt', onBalanceChanged: () => changes++);
    addTearDown(controller.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.asData!.value.missions.single.claimable, true);
    expect(await controller.claim('daily_login'), 50);
    expect(controller.state.asData!.value.balance, 50);
    expect(controller.state.asData!.value.missions.single.claimed, true);
    expect(await controller.claim('daily_login'), 0);
    expect(gets, 1);
    expect(posts, 2);
    expect(changes, 2);
  });
  test('disposed mission requests cannot update a later account or wallet',
      () async {
    final pending = Completer<http.Response>();
    var changes = 0;
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) => pending.future));
    addTearDown(api.dispose);
    final controller = DailyMissionsController(api, 'old-token',
        onBalanceChanged: () => changes++);
    controller.dispose();
    pending.complete(response(missions()));
    await Future<void>.delayed(Duration.zero);
    expect(changes, 0);
  });
}
