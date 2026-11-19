import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daketi_phase1_modular/core/widgets/game_alert.dart';
import 'package:daketi_phase1_modular/core/widgets/game_styled_dialog.dart';
import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/tables/domain/city_progression.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_room.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/screens/table_room_screen.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/table_card.dart';
import 'city_progression_test.dart' show progressionFixture;
import 'profile_setup_gate_test.dart' show FakeAuth;

void main() {
  testWidgets('confirmation closes with false using cross and hides Cancel',
      (tester) async {
    bool? confirmed;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      confirmed = await showGameConfirmation(context,
                          title: 'Confirm', message: 'Do this?');
                    },
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('CANCEL'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    await tester.tap(find.byTooltip('Close dialog'));
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);
    expect(find.byType(GameStyledDialog), findsNothing);
  });
  testWidgets('cross retains disabled dismissal during a pending action',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: GameStyledDialog(title: Text('Saving'), actions: [
      TextButton(onPressed: null, child: Text('Cancel')),
    ])));
    expect(
        tester
            .widget<IconButton>(find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Close dialog'))
            .onPressed,
        isNull);
    expect(find.text('Cancel'), findsNothing);
  });
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    testWidgets(
        'locked stage opens enlarged details with accessible cross at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) => FakeAuth(AuthState(
                token: 'jwt',
                isRestoring: false,
                user: AuthUser.fromJson({'id': '1', 'name': 'Ali'})))),
            cityProgressionProvider
                .overrideWith((ref) async => progressionFixture()),
          ],
          child: const MaterialApp(
              home: TableRoomScreen(room: TableRoom.oldLahore))));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Play for coins'));
      await tester.pumpAndSettle();
      final pages = tester
          .widget<PageView>(find.byKey(const ValueKey('table-tier-pages')));
      pages.controller!.jumpToPage(2);
      await tester.pumpAndSettle();
      final locked =
          find.byWidgetPredicate((w) => w is TableCard && w.title == 'NAWABI');
      final cardWidth = tester.getRect(locked).width;
      await tester.tap(locked);
      await tester.pumpAndSettle();
      expect(find.text('STAGE LOCKED'), findsOneWidget);
      expect(
          find.byWidgetPredicate((w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  TableRoom.oldLahore.stageSceneAsset),
          findsWidgets);
      expect(find.text('13 games left to unlock'), findsOneWidget);
      expect(find.text('500 coins'), findsOneWidget);
      final dialog = find.byType(GameStyledDialog);
      final surface =
          find.descendant(of: dialog, matching: find.byType(BackdropFilter));
      expect(tester.getRect(surface).width, greaterThan(cardWidth));
      final close = tester.getRect(find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == 'Close popup'));
      final panel = tester.getRect(surface);
      expect(close.left, greaterThan(panel.right));
      expect(close.top, lessThan(panel.top));
      expect(find.byTooltip('Close dialog'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close popup'));
      await tester.pumpAndSettle();
      expect(find.byType(GameStyledDialog), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
