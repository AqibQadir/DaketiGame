import 'package:daketi_phase1_modular/features/game/domain/models/game_card.dart';
import 'package:daketi_phase1_modular/features/game/presentation/widgets/fanned_card_hand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a restored hand can contain multiple hidden cards', (tester) async {
    const hidden = GameCard(id: 'hidden', value: '', suit: '');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: 300, height: 120,
      child: FannedCardHand(
        cards: const [hidden, hidden, hidden], selectedCardId: null,
        enabled: false, onCardTap: (_) {},
        cardBuilder: (_, __, ___) => const ColoredBox(color: Colors.black),
      ),
    ))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('hidden-card-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('hidden-card-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('hidden-card-2')), findsOneWidget);
  });
}
