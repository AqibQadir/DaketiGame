import 'package:daketi_phase1_modular/features/auth/domain/auth_user.dart';
import 'package:daketi_phase1_modular/features/auth/presentation/controllers/auth_controller.dart';
import 'package:daketi_phase1_modular/features/tables/domain/city_progression.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_room.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/screens/table_room_screen.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/table_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'profile_setup_gate_test.dart' show FakeAuth;

void main() {
  testWidgets('selects highest unlocked room and displays city progress',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const city = CityProgress(
      id: 'faisalabad',
      name: 'Faisalabad',
      gamesCompleted: 11,
      stages: [
        CityStage(
            id: 'silver',
            name: 'ADDA',
            stake: 100,
            unlockAt: 0,
            unlocked: true,
            gamesRemaining: 0),
        CityStage(
            id: 'gold',
            name: 'MEHFIL',
            stake: 300,
            unlockAt: 10,
            unlocked: true,
            gamesRemaining: 0),
        CityStage(
            id: 'platinum',
            name: 'NAWABI',
            stake: 500,
            unlockAt: 25,
            unlocked: false,
            gamesRemaining: 14),
        CityStage(
            id: 'diamond',
            name: 'BAAZI',
            stake: 700,
            unlockAt: 50,
            unlocked: false,
            gamesRemaining: 39),
      ],
    );
    await tester.pumpWidget(ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => FakeAuth(AuthState(
              token: 'jwt',
              isRestoring: false,
              user:
                  AuthUser.fromJson({'id': '1', 'name': 'Ali', 'coins': 0})))),
          cityProgressionProvider.overrideWith((ref) async =>
              const CityProgression(
                  cities: [city], available: 0, reserved: 0, balance: 0)),
        ],
        child: const MaterialApp(
            home: TableRoomScreen(room: TableRoom.faisalabad))));
    await tester.pumpAndSettle();
    final carousel =
        tester.widget<PageView>(find.byKey(const ValueKey('table-tier-pages')));
    expect(carousel.controller!.page!.round() % 4, 1);
    final cards = tester.widgetList<TableCard>(find.byType(TableCard)).toList();
    expect(cards.firstWhere((card) => card.title == 'MEHFIL').reward, '11');
    expect(cards.firstWhere((card) => card.title == 'MEHFIL').rewardLabel,
        'GAMES PLAYED');
    final selected = find
        .byWidgetPredicate(
            (widget) => widget is TableCard && widget.title == 'MEHFIL')
        .first;
    final practiceLabel =
        find.descendant(of: selected, matching: find.text('AI PRACTICE'));
    final gamesLabel =
        find.descendant(of: selected, matching: find.text('GAMES PLAYED'));
    expect(tester.getCenter(practiceLabel).dy,
        closeTo(tester.getCenter(gamesLabel).dy, 3));
    expect(cards.firstWhere((card) => card.title == 'NAWABI').subtitle,
        '14 games left to unlock');
    await tester.tap(find
        .byWidgetPredicate(
            (widget) => widget is TableCard && widget.title == 'NAWABI')
        .first);
    await tester.pumpAndSettle();
    expect(find.text('11'), findsWidgets);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('GAMES PLAYED'), findsWidgets);
    expect(find.text('GAMES LEFT'), findsOneWidget);
    expect(find.text('14 GAMES NEEDED TO UNLOCK THIS STAGE'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
