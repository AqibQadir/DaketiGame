import '../../tables/domain/city_progression.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../auth/data/auth_rest_client.dart';
import '../../game/data/game_api_exception.dart';
import '../../wallet/domain/wallet.dart';

class DailyMission {
  const DailyMission(
      {required this.key,
      required this.title,
      required this.description,
      required this.reward,
      required this.progress,
      required this.target,
      required this.claimed,
      required this.claimable});
  final String key, title, description;
  final int reward, progress, target;
  final bool claimed, claimable;
  factory DailyMission.fromJson(Map<String, dynamic> json) => DailyMission(
      key: json['key'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      reward: (json['reward'] as num).toInt(),
      progress: (json['progress'] as num).toInt(),
      target: (json['target'] as num).toInt(),
      claimed: json['claimed'] == true,
      claimable: json['claimable'] == true);
}

class DailyMissions {
  DailyMissions.fromJson(Map<String, dynamic> json)
      : day = json['day'] as String,
        balance = (json['balance'] as num).toInt(),
        resetInSeconds = (json['resetInSeconds'] as num).toInt(),
        allClaimed = json['allClaimed'] == true,
        missions = (json['missions'] as List)
            .map((e) =>
                DailyMission.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        elapsed = Stopwatch()..start();
  final String day;
  final int balance, resetInSeconds;
  final bool allClaimed;
  final List<DailyMission> missions;
  final Stopwatch elapsed;
  int get remainingSeconds => (resetInSeconds - elapsed.elapsed.inSeconds)
      .clamp(0, resetInSeconds < 0 ? 0 : resetInSeconds);
}

final dailyMissionsProvider = StateNotifierProvider.autoDispose<
    DailyMissionsController, AsyncValue<DailyMissions>>((ref) {
  final token = ref.watch(authControllerProvider.select((s) => s.token));
  return DailyMissionsController(ref.read(authRestClientProvider), token,
      onUnauthorized: () async {
    if (token != null) {
      await ref
          .read(authControllerProvider.notifier)
          .expireSessionForToken(token);
    }
  }, onBalanceChanged: () {
    ref.invalidate(walletProvider);
    ref.invalidate(cityProgressionProvider);
  });
});

class DailyMissionsController extends StateNotifier<AsyncValue<DailyMissions>> {
  DailyMissionsController(this._api, this._token,
      {required this.onBalanceChanged, this.onUnauthorized})
      : super(const AsyncLoading()) {
    refresh();
  }
  final AuthRestClient _api;
  final String? _token;
  final void Function() onBalanceChanged;
  final Future<void> Function()? onUnauthorized;
  bool _busy = false;
  Future<void> refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      if (_token == null || _token.isEmpty) {
        throw const GameApiException(
            'Sign in to earn and claim daily rewards.');
      }
      final response =
          await _api.request('GET', '/api/missions', token: _token);
      if (mounted) state = AsyncData(DailyMissions.fromJson(response));
    } catch (error, stack) {
      if (mounted && error is GameApiException && error.statusCode == 401) {
        await onUnauthorized?.call();
      }
      if (mounted) state = AsyncError(error, stack);
    } finally {
      _busy = false;
    }
  }

  /// Returns a credit only for a new payout. Already-claimed retries are quiet.
  Future<int> claim(String key) async {
    if (_busy || _token == null || _token.isEmpty) return 0;
    _busy = true;
    try {
      final response = await _api.request(
          'POST', '/api/missions/${Uri.encodeComponent(key)}/claim',
          token: _token);
      if (!mounted) return 0;
      state = AsyncData(DailyMissions.fromJson(response));
      onBalanceChanged();
      return response['credited'] == true
          ? (response['reward'] as num).toInt()
          : 0;
    } on GameApiException catch (error) {
      if (mounted && error.statusCode == 401) await onUnauthorized?.call();
      rethrow;
    } finally {
      _busy = false;
    }
  }
}
