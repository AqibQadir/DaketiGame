import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daketi_phase1_modular/features/auth/data/auth_rest_client.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/quests/presentation/screens/side_quests_screen.dart';
import 'package:daketi_phase1_modular/features/wallet/presentation/wallet_screen.dart';
import 'package:daketi_phase1_modular/features/wallet/domain/wallet.dart';
import 'package:http/testing.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;
import 'wallet_missions_test.dart' show missions, response;

void main() {
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    testWidgets('live missions can be claimed at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var claims = 0;
      final api = AuthRestClient(
          baseUrl: 'https://example.test',
          client: MockClient((r) async {
            if (r.method == 'POST') {
              claims++;
              return response(
                  {...missions(claimed: true), 'credited': true, 'reward': 50});
            }
            return response(missions());
          }));
      addTearDown(api.dispose);
      await tester.pumpWidget(ProviderScope(overrides: [
        authControllerProvider.overrideWith((ref) =>
            FakeAuth(const AuthState(token: 'jwt', isRestoring: false))),
        authRestClientProvider.overrideWithValue(api),
      ], child: const MaterialApp(home: SideQuestsScreen())));
      await tester.pumpAndSettle();
      expect(find.text('Open Daketi today'), findsOneWidget);
      await tester.tap(find.text('Claim'));
      await tester.pumpAndSettle();
      expect(claims, 1);
      expect(find.text('Claimed'), findsOneWidget);
      expect(find.text('50 coins added to your wallet'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets('wallet shows held funds and transactions at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final data = Wallet.fromJson({
        'balance': 800,
        'available': 500,
        'reserved': 300,
        'walletVersion': 1,
        'activeMatch': {'gameId': '0472', 'city': 'lahore'},
        'transactions': [
          {
            'id': '1',
            'amount': -300,
            'label': 'Game entry fee',
            'reason': 'entry_fee'
          }
        ]
      });
      await tester.pumpWidget(ProviderScope(overrides: [
        walletProvider(0).overrideWith((ref) async => data),
      ], child: const MaterialApp(home: WalletScreen())));
      await tester.pumpAndSettle();
      expect(find.text('500 coins'), findsOneWidget);
      expect(find.text('300 coins'), findsOneWidget);
      expect(find.textContaining('room 0472'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(find.text('-300'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
