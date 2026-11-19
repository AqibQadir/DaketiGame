import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:daketi_phase1_modular/features/tables/domain/city_progression.dart';
import 'package:daketi_phase1_modular/features/game/data/game_rest_client.dart';
import 'package:daketi_phase1_modular/features/game/data/game_api_exception.dart';

CityProgression progressionFixture({int available = 800}) =>
    CityProgression.fromJson({
      'wallet': {
        'balance': 1000,
        'available': available,
        'reserved': 1000 - available
      },
      'cities': [
        for (final city in ['lahore', 'karachi'])
          {
            'id': city,
            'name': city,
            'gamesCompleted': city == 'lahore' ? 12 : 0,
            'stages': [
              for (var i = 0; i < 4; i++)
                {
                  'id': ['silver', 'gold', 'platinum', 'diamond'][i],
                  'name': ['ADDA', 'MEHFIL', 'NAWABI', 'BAAZI'][i],
                  'stake': [100, 300, 500, 700][i],
                  'unlockAt': [0, 10, 25, 45][i],
                  'unlocked': i == 0 || (city == 'lahore' && i == 1),
                  'gamesRemaining':
                      ([0, 10, 25, 45][i] - (city == 'lahore' ? 12 : 0))
                          .clamp(0, 45),
                }
            ],
          }
      ],
    });
void main() {
  test('three completed city games leaves seven to unlock Mehfil', () {
    const stage = CityStage(
        id: 'gold',
        name: 'MEHFIL',
        stake: 300,
        unlockAt: 10,
        unlocked: false,
        gamesRemaining: 10);
    const city = CityProgress(
        id: 'lahore', name: 'Lahore', gamesCompleted: 3, stages: [stage]);
    expect(city.gamesLeftFor(stage), 7);
  });
  test('city unlocks and available funds are server authoritative', () {
    final data = progressionFixture(available: 100);
    expect(data.city('lahore')!.stage('gold')!.unlocked, true);
    expect(data.city('karachi')!.stage('gold')!.unlocked, false);
    expect(data.city('lahore')!.stage('platinum')!.gamesRemaining, 13);
    expect(data.available, 100);
    expect(data.balance, 1000);
  });
  test(
      'staked room sends token and stable ids and preserves room code and stake',
      () async {
    final api = GameRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          expect(r.headers['Authorization'], 'Bearer jwt');
          expect(jsonDecode(r.body), {
            'playerName': 'Ali',
            'maxPlayers': 3,
            'city': 'lahore',
            'stage': 'gold'
          });
          return http.Response(
              jsonEncode({
                'success': true,
                'gameId': '0472',
                'gameState': {
                  'gameId': '0472',
                  'city': 'lahore',
                  'stage': 'gold',
                  'entryFee': 300
                }
              }),
              200);
        }));
    addTearDown(api.dispose);
    final game = await api.createMultiplayerRoom(
        playerName: 'Ali',
        maxPlayers: 3,
        city: 'lahore',
        stage: 'gold',
        token: 'jwt');
    expect(game.gameId, '0472');
    expect(game.game.entryFee, 300);
    expect(game.game.city, 'lahore');
  });
  test('partial stage selection and guest staking never reach server',
      () async {
    var requests = 0;
    final api = GameRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          requests++;
          return http.Response('{}', 500);
        }));
    addTearDown(api.dispose);
    await expectLater(
        api.createMultiplayerRoom(playerName: 'Ali', city: 'lahore'),
        throwsA(isA<GameApiException>()));
    await expectLater(
        api.createMultiplayerRoom(
            playerName: 'Ali', city: 'lahore', stage: 'silver'),
        throwsA(isA<GameApiException>()
            .having((e) => e.code, 'code', 'LOGIN_REQUIRED')));
    expect(requests, 0);
  });
  test(
      'free rooms omit city and stage and structured staking refusals survive REST',
      () async {
    var fail = false;
    final api = GameRestClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          if (fail) {
            return http.Response(
                jsonEncode({
                  'success': false,
                  'code': 'STAGE_LOCKED',
                  'error': '6 more games'
                }),
                409);
          }
          expect(jsonDecode(r.body), {'playerName': 'Guest', 'maxPlayers': 4});
          expect(r.headers.containsKey('Authorization'), false);
          return http.Response(
              jsonEncode({
                'success': true,
                'gameId': '0001',
                'gameState': {'gameId': '0001'}
              }),
              200);
        }));
    addTearDown(api.dispose);
    expect(
        (await api.createMultiplayerRoom(playerName: 'Guest')).gameId, '0001');
    fail = true;
    await expectLater(
        api.createMultiplayerRoom(
            playerName: 'Ali', city: 'lahore', stage: 'gold', token: 'jwt'),
        throwsA(isA<GameApiException>()
            .having((e) => e.code, 'code', 'STAGE_LOCKED')));
  });
}
