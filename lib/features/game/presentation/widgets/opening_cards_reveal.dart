import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/widgets/daketi_logo.dart';
import '../../domain/models/daketi_game.dart';
import '../../domain/models/game_card.dart';

class OpeningCardsReveal extends StatefulWidget {
  const OpeningCardsReveal(
      {super.key,
      required this.game,
      required this.cardBuilder,
      this.starterAvatar,
      required this.onComplete});
  final DaketiGame game;
  final Widget Function(GameCard) cardBuilder;
  final VoidCallback onComplete;
  final Widget? starterAvatar;
  @override
  State<OpeningCardsReveal> createState() => _OpeningCardsRevealState();
}

class _OpeningCardsRevealState extends State<OpeningCardsReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  late final int remaining, elapsed;
  @override
  void initState() {
    super.initState();
    final opening = widget.game.opening!;
    remaining = math
        .min(
            opening.revealMs,
            (widget.game.turnStartTime ??
                    DateTime.now().millisecondsSinceEpoch + opening.revealMs) -
                DateTime.now().millisecondsSinceEpoch)
        .clamp(1, 2147483647);
    elapsed = math.max(0, opening.revealMs - remaining);
    controller = AnimationController(
        vsync: this, duration: Duration(milliseconds: remaining))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onComplete();
      })
      ..forward();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: const BoxDecoration(gradient: RadialGradient(
        radius: 1.1, colors: [Color(0xE9352013), Color(0xF7080808)])),
      child: Stack(children: [
        const Positioned(left: 16, top: 12,
          child: DaketiLogo(width: 116, height: 45)),
        Center(
          child: AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                final opening = widget.game.opening!;
                final index = opening.rounds.isEmpty
                    ? 0
                    : (((elapsed + controller.value * remaining) /
                                math.max(1, opening.revealMs)) *
                            opening.rounds.length)
                        .floor()
                        .clamp(0, opening.rounds.length - 1);
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('WHO MOVES FIRST',
                      style: TextStyle(
                          fontFamily: 'Dirty Brush',
                          fontSize: 26,
                          color: Color(0xFFFF8500))),
                  Text(index == 0
                      ? 'Highest rank starts. Suits do not break ties.'
                      : 'Tie break $index • tied players draw again',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  if (opening.rounds.isNotEmpty)
                    _OpeningRound(
                        game: widget.game,
                        round: index,
                        cardBuilder: widget.cardBuilder),
                  const SizedBox(height: 10),
                  if (index == opening.rounds.length - 1 && widget.starterAvatar != null) ...[
                    SizedBox(width: 42, height: 42, child: ClipOval(child: widget.starterAvatar!)),
                    const SizedBox(height: 4),
                  ],
                  if (index == opening.rounds.length - 1)
                    Text(
                        '${widget.game.playerById(opening.starterId)?.name ?? 'Starting player'} takes the first move',
                        style: const TextStyle(color: Color(0xFFFF8500), fontFamily: 'Dirty Brush', fontSize: 18)),
                ]);
              })),
      ]));
}

class _OpeningRound extends StatelessWidget {
  const _OpeningRound(
      {required this.game, required this.round, required this.cardBuilder});
  final DaketiGame game;
  final int round;
  final Widget Function(GameCard) cardBuilder;
  @override
  Widget build(BuildContext context) => Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          runSpacing: 10,
          children: [
            for (final entry in game.opening!.rounds[round])
              SizedBox(
                  width: 120,
                  child: Column(children: [
                    Text(game.playerById(entry.playerId)?.name ?? 'Player',
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Semantics(
                        label: 'Opening ${entry.card.id} rank ${entry.rank}',
                        child: cardBuilder(entry.card)),
                    Text('RANK ${entry.rank}', style: const TextStyle(color: Color(0xFFFF8500), fontWeight: FontWeight.bold)),
                  ])),
          ]);
}

class OpeningCardsHistory extends StatelessWidget {
  const OpeningCardsHistory(
      {super.key, required this.game, required this.cardBuilder});
  final DaketiGame game;
  final Widget Function(GameCard) cardBuilder;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < game.opening!.rounds.length; i++) ...[
          Text(i == 0 ? 'Opening cards' : 'Tie break $i'),
          _OpeningRound(game: game, round: i, cardBuilder: cardBuilder),
          const SizedBox(height: 12),
        ],
        Text(
            'Starting player: ${game.playerById(game.opening!.starterId)?.name ?? 'Recorded by server'}'),
      ]));
}
