import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../game/data/game_api_exception.dart';

class WalletTransaction {
  const WalletTransaction(
      {required this.id,
      required this.amount,
      required this.reason,
      required this.label,
      this.detail,
      this.createdAt});
  final String id, reason, label;
  final int amount;
  final String? detail;
  final DateTime? createdAt;
  factory WalletTransaction.fromJson(Map<String, dynamic> json) =>
      WalletTransaction(
          id: json['id'] as String,
          amount: (json['amount'] as num).toInt(),
          reason: json['reason'] as String,
          label: json['label'] as String,
          detail: json['detail'] as String?,
          createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''));
}

class Wallet {
  const Wallet(
      {required this.balance,
      required this.available,
      required this.reserved,
      required this.version,
      required this.transactions,
      required this.hasMore,
      required this.offset,
      this.activeMatch});
  final int balance, available, reserved, version, offset;
  final List<WalletTransaction> transactions;
  final bool hasMore;
  final Map<String, dynamic>? activeMatch;
  factory Wallet.fromJson(Map<String, dynamic> json) => Wallet(
      balance: (json['balance'] as num).toInt(),
      available: (json['available'] as num).toInt(),
      reserved: (json['reserved'] as num).toInt(),
      version: (json['walletVersion'] as num).toInt(),
      offset: (json['offset'] as num?)?.toInt() ?? 0,
      hasMore: json['hasMore'] == true,
      activeMatch: (json['activeMatch'] as Map?)?.cast<String, dynamic>(),
      transactions: (json['transactions'] as List? ?? [])
          .map((e) =>
              WalletTransaction.fromJson((e as Map).cast<String, dynamic>()))
          .toList());
}

/// Account-scoped: switching accounts disposes the old request and its data.
final walletProvider =
    FutureProvider.autoDispose.family<Wallet, int>((ref, offset) async {
  final token = ref.watch(authControllerProvider.select((s) => s.token));
  if (token == null || token.isEmpty) {
    throw const GameApiException('Sign in to view your wallet.');
  }
  var active = true;
  ref.onDispose(() => active = false);
  try {
    final data = await ref
        .read(authRestClientProvider)
        .request('GET', '/api/wallet?limit=20&offset=$offset', token: token);
    return Wallet.fromJson(data);
  } on GameApiException catch (error) {
    if (active && error.statusCode == 401) {
      await ref
          .read(authControllerProvider.notifier)
          .expireSessionForToken(token);
    }
    rethrow;
  }
});
