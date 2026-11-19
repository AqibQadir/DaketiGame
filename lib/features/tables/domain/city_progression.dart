import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../game/data/game_api_exception.dart';

class CityStage {
  const CityStage(
      {required this.id,
      required this.name,
      required this.stake,
      required this.unlockAt,
      required this.unlocked,
      required this.gamesRemaining});
  final String id, name;
  final int stake, unlockAt, gamesRemaining;
  final bool unlocked;
  factory CityStage.fromJson(Map<String, dynamic> json) => CityStage(
      id: json['id'] as String,
      name: json['name'] as String,
      stake: (json['stake'] as num).toInt(),
      unlockAt: (json['unlockAt'] as num).toInt(),
      unlocked: json['unlocked'] == true,
      gamesRemaining: (json['gamesRemaining'] as num).toInt());
}

class CityProgress {
  const CityProgress(
      {required this.id,
      required this.name,
      required this.gamesCompleted,
      required this.stages,
      this.gamesStaked = 0,
      this.gamesPractice = 0});
  final String id, name;
  final int gamesCompleted, gamesStaked, gamesPractice;
  final List<CityStage> stages;
  int gamesLeftFor(CityStage stage) =>
      (stage.unlockAt - gamesCompleted).clamp(0, stage.unlockAt);

  CityStage? stage(String id) {
    for (final item in stages) {
      if (item.id == id) return item;
    }
    return null;
  }

  factory CityProgress.fromJson(Map<String, dynamic> json) => CityProgress(
      id: json['id'] as String,
      name: json['name'] as String,
      gamesCompleted: (json['gamesCompleted'] as num).toInt(),
      gamesStaked: (json['gamesStaked'] as num?)?.toInt() ?? 0,
      gamesPractice: (json['gamesPractice'] as num?)?.toInt() ?? 0,
      stages: (json['stages'] as List)
          .map((e) => CityStage.fromJson((e as Map).cast<String, dynamic>()))
          .toList());
}

class CityProgression {
  const CityProgression(
      {required this.cities,
      required this.available,
      required this.reserved,
      required this.balance});
  final List<CityProgress> cities;
  final int available, reserved, balance;
  CityProgress? city(String id) {
    for (final item in cities) {
      if (item.id == id) return item;
    }
    return null;
  }

  factory CityProgression.fromJson(Map<String, dynamic> json) {
    final wallet = (json['wallet'] as Map).cast<String, dynamic>();
    return CityProgression(
        cities: (json['cities'] as List)
            .map((e) =>
                CityProgress.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        available: (wallet['available'] as num).toInt(),
        reserved: (wallet['reserved'] as num).toInt(),
        balance: (wallet['balance'] as num).toInt());
  }
}

final cityProgressionProvider =
    FutureProvider.autoDispose<CityProgression>((ref) async {
  final token = ref.watch(authControllerProvider.select((s) => s.token));
  if (token == null || token.isEmpty) {
    throw const GameApiException('Sign in to play for coins.');
  }
  var active = true;
  ref.onDispose(() => active = false);
  try {
    final data = await ref
        .read(authRestClientProvider)
        .request('GET', '/api/progression/cities', token: token);
    return CityProgression.fromJson(data);
  } on GameApiException catch (error) {
    if (active && error.statusCode == 401) {
      await ref
          .read(authControllerProvider.notifier)
          .expireSessionForToken(token);
    }
    rethrow;
  }
});
