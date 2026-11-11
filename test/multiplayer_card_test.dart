import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daketi_phase1_modular/core/routes/app_routes.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/tables/domain/city_progression.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/city_table_cards.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/table_card.dart';
import 'city_progression_test.dart' show progressionFixture;
import 'profile_setup_gate_test.dart' show FakeAuth;

void main() {
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    testWidgets('first card opens multiplayer with signed-in name at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? name;
      await tester.pumpWidget(ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) => FakeAuth(AuthState(
                token: 'jwt',
                isRestoring: false,
                user: AuthUser.fromJson({'id': '1', 'name': 'Ali'})))),
            cityProgressionProvider
                .overrideWith((ref) async => progressionFixture()),
          ],
          child: MaterialApp(
              home: const Scaffold(body: CityTableCards()),
              routes: {
                AppRoutes.multiplayer: (context) {
                  name = ModalRoute.of(context)!.settings.arguments as String;
                  return const Scaffold(body: Text('Multiplayer panel'));
                },
              })));
      await tester.pumpAndSettle();
      final cards =
          tester.widgetList<TableCard>(find.byType(TableCard)).toList();
      expect(cards.first.title, 'MULTIPLAYER');
      expect(cards.first.showValues, isFalse);
      expect(tester.takeException(), isNull);
      final fixedCard = find.byKey(const ValueKey('multiplayer-card'));
      final original = tester.getRect(fixedCard);
      final pages = find.byKey(const ValueKey('city-pages'));
      expect(tester.getRect(pages).left, greaterThanOrEqualTo(original.right));
      await tester.drag(pages, const Offset(-200, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(fixedCard), original);
      await tester.pumpAndSettle();
      final pageController = tester.widget<PageView>(pages).controller!;
      pageController.jumpToPage(7);
      await tester.pumpAndSettle();
      expect(find.text('MULTIPLAYER'), findsOneWidget);
      expect(tester.getRect(fixedCard), original);
      expect(find.ancestor(of: pages, matching: find.byType(ClipRect)),
          findsWidgets);
      await tester.tap(find.text('MULTIPLAYER'));
      await tester.pumpAndSettle();
      expect(name, 'Ali');
      expect(find.text('Multiplayer panel'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
