import 'package:daketi_phase1_modular/features/game/presentation/widgets/watch_earn_control.dart';
import 'package:daketi_phase1_modular/features/wallet/domain/starting_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the real balance and explains unavailable ads',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        startingBalanceProvider.overrideWith(
            (ref) => const StartingBalance(coins: 2450, rupees: 0))
      ],
      child: const MaterialApp(home: Scaffold(body: WatchEarnControl())),
    ));
    expect(find.text('2450'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('watch-earn-button')));
    await tester.pump();
    expect(find.text('Watch Video & Earn'), findsOneWidget);
    expect(find.text('Reward videos are not available yet.'), findsOneWidget);
    expect(find.text('2450'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.cancel_outlined));
    await tester.pump();
    expect(find.text('Watch Video & Earn'), findsNothing);
  });
}
