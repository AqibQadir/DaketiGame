import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../tables/domain/table_match_selection.dart';
import '../../tables/domain/table_room.dart';

class SavedRoomSetup {
  const SavedRoomSetup(
      {required this.name,
      required this.city,
      required this.stage,
      required this.players});
  final String name;
  final TableRoom city;
  final String stage;
  final int players;
  Map<String, dynamic> toJson() => {
        'name': name,
        'city': city.artwork,
        'stage': stage,
        'players': players,
      };
}

/// Account-scoped local presets. Never stores live codes, seats or tokens.
class SavedRoomSetups {
  String _key(String accountId) =>
      'daketi_room_setups_${Uri.encodeComponent(accountId)}';
  Future<List<SavedRoomSetup>> read(String accountId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(accountId));
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (item is Map &&
              item['name'] is String &&
              (item['name'] as String).trim().isNotEmpty &&
              TableRoomDetails.forCity(item['city']?.toString()) != null &&
              TableTier.values.any((t) => t.name == item['stage']) &&
              const [2, 3, 4].contains(item['players']))
            SavedRoomSetup(
                name: item['name'] as String,
                city: TableRoomDetails.forCity(item['city'].toString())!,
                stage: item['stage'] as String,
                players: item['players'] as int),
      ];
    } on FormatException {
      return [];
    }
  }

  Future<void> save(String accountId, SavedRoomSetup setup) async {
    final rooms = await read(accountId);
    rooms.removeWhere((r) => r.name.toLowerCase() == setup.name.toLowerCase());
    rooms.insert(0, setup);
    await _write(accountId, rooms);
  }

  Future<void> remove(String accountId, String name) async {
    final rooms = await read(accountId);
    rooms.removeWhere((r) => r.name == name);
    await _write(accountId, rooms);
  }

  Future<void> _write(String accountId, List<SavedRoomSetup> rooms) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
        _key(accountId), jsonEncode(rooms.map((r) => r.toJson()).toList()))) {
      throw StateError('Unable to save room setups. Please try again.');
    }
  }
}

final savedRoomSetupsStorageProvider = Provider((ref) => SavedRoomSetups());
final savedRoomSetupsProvider = FutureProvider.autoDispose
    .family<List<SavedRoomSetup>, String>((ref, accountId) =>
        ref.watch(savedRoomSetupsStorageProvider).read(accountId));
