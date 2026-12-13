import 'table_room.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final lastSelectedCityProvider = StateProvider<TableRoom?>((ref) => null);

class OfflineCitySelection {
  const OfflineCitySelection(this.playerName);
  final String playerName;
}

class OfflineRoomSelection {
  const OfflineRoomSelection(this.room, this.playerName);
  final TableRoom room;
  final String playerName;
}

enum TableTier {
  silver('ADDA', 'LOW STAKES', '100', '0', 'STARTER'),
  gold('MEHFIL', 'MID STAKES', '300', '10', 'POPULAR'),
  platinum('NAWABI', 'HIGHEST STAKES', '500', '25', ''),
  diamond('BAAZI', 'EXCLUSIVE STAKES', '700', '50', '');

  const TableTier(
      this.title, this.subtitle, this.buyIn, this.reward, this.badge);

  String get difficultyLabel => switch (this) {
        TableTier.silver => 'Baccha',
        TableTier.gold => 'Khiladi',
        TableTier.platinum => 'Ustaad',
        TableTier.diamond => 'Badshah',
      };

  bool get locked => this != TableTier.silver;

  // Artwork follows the displayed tier progression; retain existing tier IDs.
  String get imageAsset => switch (this) {
        TableTier.silver => 'assets/images/tables/lobbies/tier_bronze.png',
        TableTier.gold => 'assets/images/tables/lobbies/tier_silver.png',
        TableTier.platinum => 'assets/images/tables/lobbies/tier_gold.png',
        TableTier.diamond => 'assets/images/tables/lobbies/tier_final.png',
      };

  final String title;
  final String subtitle;
  final String buyIn;
  final String reward;
  final String badge;
}

/// Keeps the table choice intact through player setup and game creation.
class TableMatchSelection {
  const TableMatchSelection({required this.room, required this.tier});

  final TableRoom room;
  final TableTier tier;

  // The current solo API uses beginner and master. Keep the progression here
  // so room/tier balancing never depends on a player's manual guest setting.
  String get difficulty =>
      const [TableTier.silver, TableTier.gold].contains(tier)
          ? 'beginner'
          : 'master';
}

class TableMatchArguments {
  const TableMatchArguments(
      {required this.playerName, required this.selection});

  final String playerName;
  final TableMatchSelection selection;
}
