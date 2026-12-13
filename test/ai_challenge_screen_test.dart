import 'package:daketi_phase1_modular/features/auth/presentation/screens/guest_opponent_screen.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_match_selection.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_room.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('offline and saved game keep play button visible',
      (tester) async {
    SharedPreferences.setMockInitialValues({'daketi_local_game': 'saved'});
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
            home: GuestOpponentScreen(
      playerName: 'Player',
      tableSelection:
          TableMatchSelection(room: TableRoom.peshawar, tier: TableTier.silver),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Resume offline game'), findsNothing);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('CHALO KHELEIN!').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI challenge shows seats and explains offline practice',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
            home: GuestOpponentScreen(
      playerName: 'Qamar',
      tableSelection: TableMatchSelection(
          room: TableRoom.faisalabad, tier: TableTier.platinum),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('USTAAD CHALLENGE'), findsOneWidget);
    expect(find.text('USTAAD 1'), findsOneWidget);
    expect(find.text('USTAAD 2'), findsOneWidget);
    expect(find.text('CHALO KHELEIN!'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('No rewards or progress'), findsOneWidget);
    await tester.tap(find.byTooltip('About offline practice'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Offline games do not earn coins'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
