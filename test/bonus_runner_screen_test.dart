import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/runner/presentation/screens/runner_test_screen.dart';
import 'package:daketi_phase1_modular/features/runner/presentation/screens/runner_history_screen.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

void main() {
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    testWidgets(
        'signed-in runner starts, finishes and displays server award at $size',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final submissions = <Map>[];
      var starts = 0;
      final api = AuthRestClient(
          baseUrl: 'https://example.test',
          client: MockClient((r) async {
            expect(r.headers['Authorization'], 'Bearer jwt');
            Map<String, dynamic> data;
            if (r.url.path == '/api/bonus/me') {
              data = {
                'bonus': {
                  'remainingToday': 170,
                  'totalBonusPoints': 30,
                  'activeRun': null
                }
              };
            } else if (r.url.path.endsWith('/complete')) {
              submissions.add(jsonDecode(r.body) as Map);
              data = {
                'pointsAwarded': 3,
                'earnedBeforeCaps': 8,
                'capped': true,
                'bonus': {'totalBonusPoints': 33, 'remainingToday': 167},
                'run': {'runId': 'run-1', 'status': 'completed'}
              };
            } else {
              starts++;
              data = {
                'resumed': false,
                'run': {'runId': 'run-1', 'status': 'active'},
                'rules': {'coinsPerPoint': 20, 'maxPointsPerRun': 3}
              };
            }
            return http.Response(jsonEncode({'success': true, ...data}), 200);
          }));
      addTearDown(api.dispose);
      final auth = FakeAuth(AuthState(
          token: 'jwt',
          isRestoring: false,
          user: AuthUser.fromJson({'id': 'me', 'name': 'Member'})));
      await tester.pumpWidget(ProviderScope(overrides: [
        authControllerProvider.overrideWith((ref) => auth),
        authRestClientProvider.overrideWithValue(api)
      ], child: const MaterialApp(home: RunnerTestScreen())));
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.text('Start run'));
      await tester.pump();
      await tester.tap(find.text('Start run'));
      await tester.pump();
      await tester.pump();
      // Storage writes must finish before any gameplay controls are enabled.
      for (var i = 0; i < 10 && find.text('Jump').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(starts, 1);
      expect(find.text('Jump'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.ensureVisible(find.text('Finish run'));
      await tester.tap(find.text('Finish run'));
      for (var i = 0;
          i < 20 &&
              find.textContaining('Run result: 3 points').evaluate().isEmpty;
          i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(submissions.length, 1);
      expect(submissions.single.keys,
          unorderedEquals(['durationMs', 'distanceM', 'coins', 'runScore']));
      expect(submissions.single.values, everyElement(isA<int>()));
      expect(find.textContaining('Run result: 3 points'), findsOneWidget);
      expect(find.textContaining('8 before run/daily limits'), findsOneWidget);
      expect(auth.state.stats.gamesPlayed, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
      'run history displays server points without changing match counts',
      (tester) async {
    final auth = FakeAuth(const AuthState(token: 'jwt', isRestoring: false));
    await tester.pumpWidget(ProviderScope(overrides: [
      authControllerProvider.overrideWith((ref) => auth),
      runnerHistoryProvider.overrideWith((ref) async => [
            {
              'status': 'completed',
              'distanceM': 600,
              'coins': 250,
              'runScore': 3000,
              'pointsAwarded': 25
            }
          ]),
    ], child: const MaterialApp(home: RunnerHistoryScreen())));
    await tester.pumpAndSettle();
    expect(find.textContaining('25 bonus points'), findsOneWidget);
    expect(find.textContaining('600 m'), findsOneWidget);
    expect(auth.state.stats.gamesPlayed, 0);
    await tester.pumpWidget(const SizedBox());
  });
}
