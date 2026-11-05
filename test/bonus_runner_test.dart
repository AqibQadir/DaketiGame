import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/game/data/game_api_exception.dart';
import 'package:daketi_phase1_modular/features/runner/domain/bonus_runner.dart';

const metrics = {
  'durationMs': 60000,
  'distanceM': 600,
  'coins': 250,
  'runScore': 3000
};

class BonusServer {
  String? status;
  bool loseCompletion = false, reject = false, unauthorized = false;
  int completions = 0, awards = 0;
  final calls = <http.Request>[];
  Map<String, dynamic> get run => {
        'runId': 'run-1',
        'status': status,
        'pointsAwarded': status == 'completed' ? 25 : 0,
        'expiresAt': '2026-11-03T20:00:00Z'
      };
  Map<String, dynamic> get summary => {
        'totalBonusPoints': awards,
        'remainingToday': 200 - awards,
        'activeRun': status == 'active' ? run : null
      };
  http.Response json(Map<String, dynamic> data, [int status = 200]) =>
      http.Response(jsonEncode({'success': status < 400, ...data}), status);
  Future<http.Response> handle(http.Request r) async {
    calls.add(r);
    expect(r.headers['Authorization'], 'Bearer jwt');
    if (unauthorized) return json({'error': 'Invalid token'}, 401);
    if (r.url.path == '/api/bonus/me') return json({'bonus': summary});
    if (r.url.path == '/api/bonus/history') {
      return json({
        'runs': status == 'completed' ? [run] : []
      });
    }
    if (r.url.path == '/api/bonus/runs') {
      final resumed = status == 'active';
      status = 'active';
      return json({
        'resumed': resumed,
        'run': run,
        'rules': {
          'coinsPerPoint': 10,
          'maxPointsPerRun': 50,
          'maxPointsPerDay': 200,
          'minDurationMs': 5000
        }
      });
    }
    if (r.url.path.endsWith('/complete')) {
      completions++;
      expect(jsonDecode(r.body), metrics);
      if (reject) return json({'error': 'Validation failed'}, 422);
      final duplicate = status == 'completed';
      if (!duplicate) awards += 25;
      status = 'completed';
      if (loseCompletion) {
        loseCompletion = false;
        throw const GameApiException('Connection lost');
      }
      return json({
        'alreadyCredited': duplicate,
        'pointsAwarded': 25,
        'earnedBeforeCaps': 25,
        'capped': false,
        'run': run,
        'bonus': summary
      });
    }
    if (r.url.path.endsWith('/abandon')) {
      status = 'abandoned';
      return json({'run': run});
    }
    if (status == null) return json({'error': 'No such run'}, 404);
    return json({'run': run});
  }
}

void main() {
  late BonusServer server;
  late RunnerStore store;
  late AuthRestClient api;
  late BonusRunnerController controller;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = BonusServer();
    store = RunnerStore();
    api = AuthRestClient(
        baseUrl: 'https://example.test', client: MockClient(server.handle));
    controller = BonusRunnerController(
        api: api, store: store, token: 'jwt', account: 'me');
    await controller.initialize();
  });
  tearDown(() {
    if (controller.mounted) controller.dispose();
    api.dispose();
  });
  test('a run is persisted before play and rewards come only from settlement',
      () async {
    expect(await controller.start(), isTrue);
    expect((await store.read('me'))!['run']['runId'], 'run-1');
    expect(controller.state.rules['coinsPerPoint'], 10);
    await controller.complete(metrics);
    expect(controller.state.result!['pointsAwarded'], 25);
    expect(controller.state.summary['totalBonusPoints'], 25);
    expect(await store.read('me'), isNull);
    expect(controller.state.run, isNull);
    expect((await controller.history()).single['status'], 'completed');
  });
  test('lost completion response recovers original award after app restart',
      () async {
    await controller.start();
    server.loseCompletion = true;
    await controller.complete(metrics);
    expect(controller.state.pending, metrics);
    expect((await store.read('me'))!['pending'], metrics);
    controller.dispose();
    controller = BonusRunnerController(
        api: api, store: store, token: 'jwt', account: 'me');
    await controller.initialize();
    expect(controller.state.result!['pointsAwarded'], 25);
    expect(controller.state.pending, isNull);
    expect(server.awards, 25);
    expect(server.completions, 1);
  });
  test('retry submits the identical saved result without double credit',
      () async {
    await controller.start();
    server.loseCompletion = true;
    await controller.complete(metrics);
    await controller.retry();
    expect(controller.state.result!['alreadyCredited'], isTrue);
    expect(server.completions, 2);
    expect(server.awards, 25);
    await controller.retry();
    expect(server.completions, 2);
  });
  test('a validation refusal discards unsafe retry values', () async {
    await controller.start();
    server.reject = true;
    await controller.complete(metrics);
    expect(controller.state.pending, isNull);
    expect(controller.state.error, contains('could not be validated'));
    expect(await store.read('me'), isNull);
    await controller.retry();
    expect(server.completions, 1);
  });
  test('unfinished runs are discovered and cannot silently restart', () async {
    server.status = 'active';
    controller.dispose();
    controller = BonusRunnerController(
        api: api, store: store, token: 'jwt', account: 'me');
    await controller.initialize();
    expect(controller.state.runId, 'run-1');
    expect(await controller.start(), isFalse);
    await controller.abandon();
    expect(controller.state.run, isNull);
    expect(await controller.start(), isTrue);
  });
  test('a missing persisted run is cleared and does not block a new run',
      () async {
    await store.write('me', {
      'run': {'runId': 'gone', 'status': 'active'}
    });
    controller.dispose();
    controller = BonusRunnerController(
        api: api, store: store, token: 'jwt', account: 'me');
    await controller.initialize();
    expect(controller.state.run, isNull);
    expect(await controller.start(), isTrue);
  });
  test('recovering another account never reads or submits this account run',
      () async {
    await controller.start();
    final other = BonusRunnerController(
        api: api, store: store, token: null, account: 'other');
    await other.initialize();
    expect(other.state.run, isNull);
    expect(await other.start(), isTrue); // guest practice only
    await other.complete(metrics);
    expect(server.completions, 0);
    expect((await store.read('me'))!['run']['runId'], 'run-1');
    other.dispose();
  });
  test('unauthorized requests expire only the originating account', () async {
    controller.dispose();
    var expired = 0;
    server.unauthorized = true;
    controller = BonusRunnerController(
        api: api,
        store: store,
        token: 'jwt',
        account: 'me',
        onUnauthorized: () async {
          expired++;
        });
    await controller.initialize();
    expect(expired, 1);
    expect(controller.state.ready, isFalse);
  });
  test('an in-flight start cannot start gameplay after sign-out', () async {
    final pending = Completer<http.Response>();
    final delayed = AuthRestClient(
        baseUrl: 'https://example.test',
        client: MockClient(
            (r) => r.method == 'POST' ? pending.future : server.handle(r)));
    final old = BonusRunnerController(
        api: delayed, store: store, token: 'jwt', account: 'old');
    await old.initialize();
    final started = old.start();
    old.dispose();
    pending.complete(server.json({
      'run': {'runId': 'late', 'status': 'active'},
      'rules': {}
    }));
    expect(await started, isFalse);
    expect(await store.read('old'), isNull);
    delayed.dispose();
  });
}
