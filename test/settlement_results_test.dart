import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daketi_phase1_modular/features/game/domain/models/match_outcome.dart';
import 'package:daketi_phase1_modular/features/game/domain/models/daketi_game.dart';
import 'package:daketi_phase1_modular/features/game/presentation/controllers/game_controller.dart';
import 'package:daketi_phase1_modular/features/game/presentation/screens/game_results_screen.dart';
import 'package:daketi_phase1_modular/features/game/presentation/screens/game_screen.dart';
import 'package:daketi_phase1_modular/features/game/presentation/widgets/opening_cards_reveal.dart';
import 'results_layout_test.dart' show ResultsController;
import 'multiplayer_game_flow_test.dart' show FlowController;
import 'match_outcome_test.dart' show openingGameJson;

class SettledController extends ResultsController {
  SettledController(Map<String, dynamic> settlement) : super(false) {
    state = state.copyWith(
        settlement: MatchSettlement.fromJson(settlement),
        winner: settlement['outcome'] == 'draw'
            ? 'draw'
            : settlement['outcome'] == 'win'
                ? 'a'
                : null,
        scores: [
          {'id': 'a', 'name': 'Forfeit winner', 'score': 10},
          {'id': 'b', 'name': 'Local player', 'score': 125},
          {'id': 'c', 'name': 'Player C', 'score': 80},
          {'id': 'd', 'name': 'Player D', 'score': 30},
        ]);
  }
}

class OpeningController extends FlowController {
  OpeningController({super.resumed = false}) : super(count: 3) {
    state = state.copyWith(
        game: DaketiGame.fromJson({
          ...openingGameJson(),
          'turnStartTime': DateTime.now().millisecondsSinceEpoch + 1200
        }),
        playerId: 'b');
  }
}

void main() {
  for (final size in [const Size(844, 390), const Size(568, 320)]) {
    for (final outcome in ['win', 'draw', 'no_winner']) {
      testWidgets(
          '$outcome settlement fits $size and separates stake from payout',
          (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final controller = SettledController({
          'outcome': outcome,
          'stake': 300,
          'pot': 1200,
          'winnerPlayerId': 'a',
          'winnerNet': 900,
          'loserNet': -300,
          'stakesReturned': 4,
          'bonusEach': 50,
          'bonusesPaid': 2
        });
        await tester.pumpWidget(ProviderScope(overrides: [
          gameControllerProvider.overrideWith((ref) => controller)
        ], child: const MaterialApp(home: GameResultsScreen())));
        await tester.pumpAndSettle();
        expect(find.text('View wallet').hitTestable(), findsOneWidget);
        if (outcome == 'win') {
          expect(find.textContaining('Your net change: -300 coins'),
              findsOneWidget);
          expect(tester.getTopLeft(find.text('FORFEIT WINNER')).dy,
              lessThan(tester.getTopLeft(find.text('LOCAL PLAYER')).dy));
          expect(find.text('1'), findsOneWidget);
        }
        if (outcome == 'draw') {
          expect(find.textContaining('2 of 4 players'), findsOneWidget);
        }
        if (outcome == 'no_winner') {
          expect(find.textContaining('No coins awarded'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final resumed in [false, true]) {
    testWidgets('server opening reveal on resumed=$resumed', (tester) async {
      await tester.binding.setSurfaceSize(const Size(844, 390));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = OpeningController(resumed: resumed);
      await tester.pumpWidget(ProviderScope(
          overrides: [gameControllerProvider.overrideWith((ref) => controller)],
          child: const MaterialApp(home: GameScreen())));
      await tester.pump();
      expect(find.byType(OpeningCardsReveal),
          resumed ? findsNothing : findsOneWidget);
      expect(find.text('DEALING CARDS…'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byType(OpeningCardsReveal), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
