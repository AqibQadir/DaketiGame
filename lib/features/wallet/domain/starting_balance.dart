import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import 'wallet.dart';

/// Guest allowances stay local. Account coins always come from the server.
class StartingBalance {
  const StartingBalance(
      {required this.coins, required this.rupees, this.coinsKnown = true});
  final int coins;
  final int rupees;
  final bool coinsKnown;
  String get coinLabel => coinsKnown ? coins.toString() : '—';
}

final startingBalanceProvider = Provider<StartingBalance>((ref) {
  final auth = ref.watch(authControllerProvider);
  if (!auth.isAuthenticated) {
    return const StartingBalance(coins: 200, rupees: 0);
  }
  final wallet = ref.watch(walletProvider(0)).asData?.value;
  final coins = wallet?.available ?? auth.user?.coins;
  return StartingBalance(
      coins: coins ?? 0, rupees: 10, coinsKnown: coins != null);
});
