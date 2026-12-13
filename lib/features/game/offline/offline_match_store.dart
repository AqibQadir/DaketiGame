import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A local engine checkpoint. Wallet balances and rewards are deliberately not
/// represented: their offline contract must be supplied by the server.
class OfflineMatchCheckpoint {
  const OfflineMatchCheckpoint({
    required this.ownerId,
    required this.matchId,
    required this.city,
    required this.stage,
    required this.engineVersion,
    required this.engineState,
  });

  final String ownerId, matchId, city, stage, engineVersion;
  final Map<String, dynamic> engineState;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'ownerId': ownerId,
        'matchId': matchId,
        'city': city,
        'stage': stage,
        'engineVersion': engineVersion,
        'engineState': engineState,
      };

  static OfflineMatchCheckpoint? fromJson(Object? value) {
    if (value is! Map || value['version'] != 1) return null;
    final ownerId = value['ownerId'];
    final matchId = value['matchId'];
    final city = value['city'];
    final stage = value['stage'];
    final engineVersion = value['engineVersion'];
    final engineState = value['engineState'];
    if (ownerId is! String || ownerId.isEmpty ||
        matchId is! String || matchId.isEmpty ||
        city is! String || city.isEmpty ||
        stage is! String || stage.isEmpty ||
        engineVersion is! String || engineVersion.isEmpty ||
        engineState is! Map<String, dynamic>) return null;
    return OfflineMatchCheckpoint(
      ownerId: ownerId,
      matchId: matchId,
      city: city,
      stage: stage,
      engineVersion: engineVersion,
      engineState: engineState,
    );
  }
}

/// Checkpoints are isolated by account. They are not a trusted wallet ledger.
class OfflineMatchStore {
  OfflineMatchStore(this._preferences);
  final SharedPreferences _preferences;

  String _key(String ownerId) =>
      'offline_match_v1_${base64Url.encode(utf8.encode(ownerId))}';

  Future<bool> save(OfflineMatchCheckpoint checkpoint) => _preferences.setString(
      _key(checkpoint.ownerId), jsonEncode(checkpoint.toJson()));

  OfflineMatchCheckpoint? read(String ownerId) {
    final raw = _preferences.getString(_key(ownerId));
    if (raw == null) return null;
    try {
      final checkpoint = OfflineMatchCheckpoint.fromJson(jsonDecode(raw));
      return checkpoint?.ownerId == ownerId ? checkpoint : null;
    } on FormatException {
      return null;
    }
  }

  Future<bool> clear(String ownerId) => _preferences.remove(_key(ownerId));
}
