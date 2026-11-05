import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daketi_phase1_modular/features/game/domain/models/daketi_game.dart';
import 'package:daketi_phase1_modular/features/game/domain/models/match_outcome.dart';
import 'package:daketi_phase1_modular/features/game/presentation/widgets/opening_cards_reveal.dart';
import 'package:daketi_phase1_modular/features/game/presentation/widgets/reconnect_countdowns.dart';

Map<String, dynamic> openingGameJson() => {
      'gameId': '0472',
      'status': 'playing',
      'currentPlayerId': 'b',
      'turnTimeLimit': 30,
      'players': [
        {'id': 'a', 'name': 'Ali', 'isConnected': true},
        {'id': 'b', 'name': 'Sara', 'isConnected': true},
        {'id': 'c', 'name': 'Bilal', 'isConnected': true}
      ],
      'opening': {
        'revealMs': 1200,
        'starterId': 'b',
        'rounds': [
          [
            {'playerId': 'a', 'card': 'KH', 'rank': 13},
            {'playerId': 'b', 'card': 'KS', 'rank': 13},
            {'playerId': 'c', 'card': '7C', 'rank': 7}
          ],
          [
            {'playerId': 'a', 'card': '4H', 'rank': 4},
            {'playerId': 'b', 'card': 'AD', 'rank': 14}
          ],
        ]
      },
    };
void main() {
  test('opening preserves server tie rounds, Ace rank and chosen starter', () {
    final game = DaketiGame.fromJson(openingGameJson());
    expect(game.opening!.starterId, 'b');
    expect(game.opening!.rounds[1].length, 2);
    expect(game.opening!.rounds[1][1].rank, 14);
    expect(
        game
            .withPlayers(game.players.map((p) => p.withReady(true)).toList())
            .opening,
        same(game.opening));
  });
  test('settlement distinguishes gross pot from signed net and draw limits',
      () {
    final win = MatchSettlement.fromJson({
      'outcome': 'win',
      'stake': 300,
      'pot': 600,
      'winnerPlayerId': 'b',
      'winnerNet': 300,
      'loserNet': -300
    });
    expect(win.describe('b'), contains('Full pot: 600'));
    expect(win.describe('b'), contains('+300 coins'));
    expect(win.describe('a'), contains('-300 coins'));
    final draw = MatchSettlement.fromJson({
      'outcome': 'draw',
      'stake': 300,
      'stakesReturned': 2,
      'bonusEach': 50,
      'bonusesPaid': 1
    });
    expect(draw.describe('b'), contains('1 of 2'));
    expect(draw.describe('b'), isNot(contains('+50')));
    expect(
        MatchSettlement.fromJson({
          'outcome': 'draw',
          'stake': 300,
          'stakesReturned': 2,
          'bonusEach': 50,
          'bonusesPaid': 0
        }).describe('b'),
        contains('limit reached'));
    expect(
        MatchSettlement.fromJson(
                {'outcome': 'no_winner', 'stake': 300, 'stakesReturned': 2})
            .describe('b'),
        contains('No coins awarded'));
  });
  testWidgets(
      'opening reveals tied players only in next round and completes once',
      (tester) async {
    var completed = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OpeningCardsReveal(
                game: DaketiGame.fromJson(openingGameJson()),
                cardBuilder: (card) => Text(card.id),
                onComplete: () => completed++))));
    expect(find.text('KH'), findsOneWidget);
    expect(find.text('7C'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('AD'), findsOneWidget);
    expect(find.text('7C'), findsNothing);
    expect(find.text('Sara takes the first move'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(completed, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'expired reconnect window awaits server and never declares a forfeit',
      (tester) async {
    const window = ReconnectWindow(playerId: 'a', name: 'Ali', deadline: 1000);
    expect(window.remainingSeconds(500), 1);
    expect(window.remainingSeconds(1001), 0);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ReconnectCountdowns(windows: {'a': window}))));
    expect(find.text('Ali: awaiting server forfeit decision'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Ali: awaiting server forfeit decision'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
