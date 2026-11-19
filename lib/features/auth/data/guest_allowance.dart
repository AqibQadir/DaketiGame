import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../presentation/controllers/auth_controller.dart';
import 'auth_rest_client.dart';
import '../../game/data/game_api_exception.dart';

class GuestCredentialStorage {
  static const _key = 'daketi_guest_allowance_credential';
  final FlutterSecureStorage storage = const FlutterSecureStorage();
  Future<String?> read() => storage.read(key: _key);
  Future<void> write(String value) => storage.write(key: _key, value: value);
  Future<void> clear() => storage.delete(key: _key);
}

class GuestAllowance {
  GuestAllowance.fromJson(Map<String, dynamic> json)
      : coins = (json['coins'] as num).toInt(),
        perWin = (json['perWin'] as num).toInt(),
        cap = (json['cap'] as num).toInt(),
        atCap = json['atCap'] == true;
  final int coins, perWin, cap;
  final bool atCap;
}

final guestCredentialStorageProvider =
    Provider((ref) => GuestCredentialStorage());
final guestAllowanceProvider =
    StateNotifierProvider<GuestAllowanceController, AsyncValue<GuestAllowance>>(
        (ref) {
  final signedIn =
      ref.watch(authControllerProvider.select((s) => s.isAuthenticated));
  final controller = GuestAllowanceController(ref.read(authRestClientProvider),
      ref.read(guestCredentialStorageProvider));
  if (!signedIn) unawaited(controller.ensure().catchError((Object _) => null));
  return controller;
});

class GuestAllowanceController
    extends StateNotifier<AsyncValue<GuestAllowance>> {
  GuestAllowanceController(this.api, this.credentials)
      : super(const AsyncLoading());
  final AuthRestClient api;
  final GuestCredentialStorage credentials;
  Future<String?>? _pending;
  int _balanceRevision = 0;
  Future<String?> ensure() =>
      _pending ??= _load().whenComplete(() => _pending = null);
  Future<String?> _load() async {
    final revision = _balanceRevision;
    try {
      var id = await credentials.read();
      Map<String, dynamic> data;
      if (id == null) {
        data = await api.request('POST', '/api/guest');
        id = data['guestId'] as String;
        await credentials.write(id);
      } else {
        try {
          data = await api
              .request('GET', '/api/guest', headers: {'X-Guest-Session': id});
        } on GameApiException catch (error) {
          if (![401, 404, 410].contains(error.statusCode)) rethrow;
          await credentials.clear();
          data = await api.request('POST', '/api/guest');
          id = data['guestId'] as String;
          await credentials.write(id);
        }
      }
      if (mounted && revision == _balanceRevision) {
        state = AsyncData(GuestAllowance.fromJson(data));
      }
      return id;
    } catch (e, st) {
      if (mounted) state = AsyncError(e, st);
      rethrow;
    }
  }

  void applyBalance(Map<String, dynamic> json) {
    _balanceRevision++;
    if (mounted) state = AsyncData(GuestAllowance.fromJson(json));
  }

  void converted() {
    if (mounted) state = const AsyncLoading();
  }
}
