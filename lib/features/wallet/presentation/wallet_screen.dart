import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/game_background.dart';
import '../../../core/routes/app_routes.dart';
import '../domain/wallet.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});
  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  int offset = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(walletProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider(offset));
    return Scaffold(
        body: GameBackground(
            child: SafeArea(
                child: Column(children: [
      Row(children: [
        IconButton(
            tooltip: 'Close wallet',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close)),
        const Expanded(
            child: Text('COIN WALLET',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22))),
        TextButton(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.sideQuests),
            child: const Text('Earn coins')),
        IconButton(
            tooltip: 'Refresh wallet',
            onPressed: () => ref.invalidate(walletProvider),
            icon: const Icon(Icons.refresh)),
      ]),
      Expanded(
          child: wallet.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$error', textAlign: TextAlign.center),
          TextButton(
              onPressed: () => ref.invalidate(walletProvider(offset)),
              child: const Text('Try again')),
        ])),
        data: (data) => ListView(padding: const EdgeInsets.all(16), children: [
          Wrap(spacing: 24, runSpacing: 8, children: [
            Text('Total: ${data.balance} coins'),
            Text('Available: ${data.available} coins'),
            Text('Reserved: ${data.reserved} coins'),
          ]),
          if (data.activeMatch != null)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                    '${data.reserved} coins are reserved in room ${data.activeMatch!['gameId']} in ${data.activeMatch!['city']}.')),
          const SizedBox(height: 16),
          const Text('TRANSACTIONS',
              style: TextStyle(fontWeight: FontWeight.bold)),
          if (data.transactions.isEmpty)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No transactions yet.')),
          for (final tx in data.transactions)
            ListTile(
                title: Text(tx.label),
                subtitle: Text([
                  if (tx.detail != null) tx.detail!,
                  if (tx.createdAt != null)
                    tx.createdAt!.toLocal().toString().split('.').first
                ].join('\n')),
                trailing: Text('${tx.amount > 0 ? '+' : ''}${tx.amount}',
                    style: TextStyle(
                        color: tx.amount > 0
                            ? Colors.greenAccent
                            : Colors.orangeAccent))),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(
                onPressed: offset > 0
                    ? () =>
                        setState(() => offset = (offset - 20).clamp(0, offset))
                    : null,
                child: const Text('Previous')),
            Text('Page ${offset ~/ 20 + 1}'),
            TextButton(
                onPressed:
                    data.hasMore ? () => setState(() => offset += 20) : null,
                child: const Text('Next')),
          ]),
        ]),
      )),
    ]))));
  }
}
