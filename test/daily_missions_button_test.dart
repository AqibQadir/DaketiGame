import 'dart:convert';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/quests/presentation/widgets/daily_missions_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

void main() {
  for (final claimable in [true, false]) {
    testWidgets('mission star visibility when claimable is $claimable', (tester) async {
      final api = AuthRestClient(baseUrl: 'https://example.test', client: MockClient((_) async => http.Response(jsonEncode({
        'day': '2026-12-08', 'balance': 0, 'resetInSeconds': 3600, 'allClaimed': false,
        'missions': [{'key': 'play', 'title': 'Play', 'reward': 10, 'progress': 1, 'target': 1, 'claimed': false, 'claimable': claimable}]
      }), 200)));
      addTearDown(api.dispose);
      await tester.pumpWidget(ProviderScope(overrides: [
        authControllerProvider.overrideWith((ref) => FakeAuth(const AuthState(token: 'jwt', isRestoring: false))),
        authRestClientProvider.overrideWithValue(api),
      ], child: const MaterialApp(home: Scaffold(body: DailyMissionsButton()))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('claimable-mission-star')), claimable ? findsOneWidget : findsNothing);
      if (claimable) {
        final transition = tester.widget<ScaleTransition>(find.ancestor(
            of: find.byKey(const ValueKey('claimable-mission-star')),
            matching: find.byType(ScaleTransition)).first);
        final before = transition.scale.value;
        await tester.pump(const Duration(milliseconds: 300));
        expect(transition.scale.value, isNot(before));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
