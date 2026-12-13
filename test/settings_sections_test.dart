import 'package:daketi_phase1_modular/core/routes/app_router.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/settings/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

void main() {
  testWidgets('settings opens a separate account settings screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [authControllerProvider.overrideWith((ref) => FakeAuth(const AuthState(isRestoring: false)))],
      child: const MaterialApp(home: SettingsScreen(), onGenerateRoute: AppRouter.onGenerateRoute),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account settings'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Password & email'), findsOneWidget);
    expect(find.text('Help & support'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
