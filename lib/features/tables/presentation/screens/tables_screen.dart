import 'package:flutter/material.dart';

import '../widgets/city_table_cards.dart';
import '../widgets/table_page_shell.dart';

class TablesScreen extends StatelessWidget {
  const TablesScreen({super.key, this.offlinePlayerName});
  final String? offlinePlayerName;

  @override
  Widget build(BuildContext context) {
    return TablePageShell(
      offline: offlinePlayerName != null,
      title: offlinePlayerName == null ? 'CITY TABLE' : 'OFFLINE PRACTICE',
      child: CityTableCards(offlinePlayerName: offlinePlayerName),
    );
  }
}
