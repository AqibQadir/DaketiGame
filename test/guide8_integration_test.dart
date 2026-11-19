import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/data/guest_allowance.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/game/data/game_rest_client.dart';

class MemoryGuestCredential extends GuestCredentialStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String id) async {
    value = id;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

void main() {
  test(
      'guest credential persists, GET uses private header, and balance follows server',
      () async {
    var creates = 0;
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          if (r.method == 'POST') {
            creates++;
            return http.Response(
                jsonEncode({
                  'guestId': 'private-guest',
                  'coins': 250,
                  'perWin': 50,
                  'cap': 1000,
                  'atCap': false
                }),
                200);
          }
          expect(r.headers['X-Guest-Session'], 'private-guest');
          return http.Response(
              jsonEncode(
                  {'coins': 300, 'perWin': 50, 'cap': 1000, 'atCap': false}),
              200);
        }));
    final storage = MemoryGuestCredential();
    final controller = GuestAllowanceController(api, storage);
    addTearDown(controller.dispose);
    addTearDown(api.dispose);
    expect(await controller.ensure(), 'private-guest');
    expect(storage.value, 'private-guest');
    expect(controller.state.asData!.value.coins, 250);
    await controller.ensure();
    expect(creates, 1);
    expect(controller.state.asData!.value.coins, 300);
    controller.applyBalance(
        {'coins': 1000, 'perWin': 50, 'cap': 1000, 'atCap': true});
    expect(controller.state.asData!.value.atCap, true);
    expect(controller.state.asData!.value.coins, 1000);
  });
  test(
      'signup transfers guest credential and uses server total without double credit',
      () async {
    final api = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          expect(jsonDecode(r.body)['guestId'], 'private-guest');
          return http.Response(
              jsonEncode({
                'success': true,
                'token': 'jwt',
                'guestCoins': 300,
                'user': {'id': 'account', 'name': 'A', 'coins': 1300}
              }),
              201);
        }));
    addTearDown(api.dispose);
    final result = await api.signup(
        name: 'A',
        email: 'a@example.test',
        password: 'password',
        guestId: 'private-guest');
    expect(result.guestCoins, 300);
    expect(result.user.coins, 1300);
  });
  test('solo request carries city and stage for city practice progression',
      () async {
    final api = GameRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          expect(jsonDecode(r.body), containsPair('city', 'karachi'));
          expect(jsonDecode(r.body), containsPair('stage', 'gold'));
          expect(jsonDecode(r.body), containsPair('aiCount', 2));
          return http.Response(
              jsonEncode({
                'success': true,
                'gameId': '0123',
                'gameState': {'gameId': '0123', 'players': []}
              }),
              200);
        }));
    addTearDown(api.dispose);
    await api.createSoloGame(
        playerName: 'A',
        aiCount: 2,
        city: 'karachi',
        stage: 'gold',
        difficulty: 'beginner');
  });
  test('level progress uses backend names and top-level nullable fields', () {
    final stats = AuthStats.fromJson({
      'total_score': 15000,
      'level': {
        'points': 15000,
        'level': 5,
        'name': 'Server renamed rank',
        'progress': 100,
        'nextName': null,
        'pointsToNext': null,
        'isTop': true
      }
    });
    expect(stats.level!.name, 'Server renamed rank');
    expect(stats.level!.isTop, true);
    expect(stats.level!.pointsToNext, isNull);
  });
}
