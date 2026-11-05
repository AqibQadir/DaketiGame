import 'game_card.dart';

class OpeningCard {
  const OpeningCard(
      {required this.playerId, required this.card, required this.rank});
  final String playerId;
  final GameCard card;
  final int rank;
  factory OpeningCard.fromJson(Map<String, dynamic> json) => OpeningCard(
      playerId: json['playerId'] as String,
      card: GameCard.fromId(json['card'] as String),
      rank: (json['rank'] as num).toInt());
}

class OpeningDraw {
  const OpeningDraw(
      {required this.rounds, required this.starterId, required this.revealMs});
  final List<List<OpeningCard>> rounds;
  final String starterId;
  final int revealMs;
  factory OpeningDraw.fromJson(Map<String, dynamic> json) => OpeningDraw(
      rounds: (json['rounds'] as List)
          .map((r) => (r as List)
              .map((c) =>
                  OpeningCard.fromJson((c as Map).cast<String, dynamic>()))
              .toList())
          .toList(),
      starterId: json['starterId'] as String,
      revealMs: (json['revealMs'] as num).toInt());
}

class MatchSettlement {
  const MatchSettlement(
      {required this.outcome,
      required this.stake,
      this.winnerPlayerId,
      this.pot,
      this.winnerNet,
      this.loserNet,
      this.stakesReturned,
      this.bonusEach,
      this.bonusesPaid});
  final String outcome;
  final int stake;
  final String? winnerPlayerId;
  final int? pot, winnerNet, loserNet, stakesReturned, bonusEach, bonusesPaid;
  factory MatchSettlement.fromJson(Map<String, dynamic> json) =>
      MatchSettlement(
          outcome: json['outcome'] as String,
          stake: (json['stake'] as num).toInt(),
          winnerPlayerId: json['winnerPlayerId'] as String?,
          pot: (json['pot'] as num?)?.toInt(),
          winnerNet: (json['winnerNet'] as num?)?.toInt(),
          loserNet: (json['loserNet'] as num?)?.toInt(),
          stakesReturned: (json['stakesReturned'] as num?)?.toInt(),
          bonusEach: (json['bonusEach'] as num?)?.toInt(),
          bonusesPaid: (json['bonusesPaid'] as num?)?.toInt());
  String describe(String? playerId) {
    if (outcome == 'no_winner') {
      return 'No winner. Stakes returned. No coins awarded.';
    }
    if (outcome == 'draw') {
      if (bonusesPaid == 0) {
        return 'Stakes returned. Draw bonus limit reached today.';
      }
      if (stakesReturned != null &&
          bonusesPaid == stakesReturned &&
          bonusEach != null) {
        return 'Stakes returned. +$bonusEach coins draw bonus each.';
      }
      return 'Stakes returned. Draw bonuses paid to ${bonusesPaid ?? '—'} of ${stakesReturned ?? '—'} players. Daily limits apply. Check your wallet for your credit.';
    }
    if (outcome == 'win') {
      final net = playerId == null || winnerPlayerId == null
          ? null
          : playerId == winnerPlayerId
              ? winnerNet
              : loserNet;
      return 'Full pot: ${pot ?? '—'} coins.${net == null ? '' : ' Your net change: ${net > 0 ? '+' : ''}$net coins.'}';
    }
    return 'Settlement received. Check your wallet for the final transactions.';
  }
}

class ReconnectWindow {
  const ReconnectWindow(
      {required this.playerId, required this.name, required this.deadline});
  final String playerId, name;
  final int deadline;
  int remainingSeconds(int nowMs) =>
      ((deadline - nowMs) / 1000).ceil().clamp(0, 2147483647);
}
