import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/game_background.dart';
import '../../../core/routes/game_popup_route.dart';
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
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                            color: const Color(0xEB16120F),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFF514334))),
                        child: Column(children: [
                          Row(children: [
                            if (ModalRoute.of(context) is! GamePopupRoute)
                              IconButton(
                                  tooltip: 'Close wallet',
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFF30251B), foregroundColor: const Color(0xFFFFD699)),
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(Icons.close)),
                            const Expanded(
                                child: Text('COIN WALLET',
                                    style: TextStyle(
                                        fontFamily: 'Dirty Brush',
                                        color: Color(0xFFFFC16B),
                                        fontSize: 24))),
                            TextButton.icon(
                                onPressed: () => Navigator.pushNamed(
                                    context, AppRoutes.sideQuests),
                                icon: const Icon(Icons.task_alt, size: 18),
                                label: const Text('Earn coins')),
                            IconButton(
                                tooltip: 'Refresh wallet',
                                onPressed: () => ref.invalidate(walletProvider),
                                icon: const Icon(Icons.refresh)),
                          ]),
                          Expanded(
                              child: wallet.when(
                            loading: () => const Center(
                                child: CircularProgressIndicator()),
                            error: (error, _) => Center(
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                  Text('$error', textAlign: TextAlign.center),
                                  TextButton(
                                      onPressed: () => ref
                                          .invalidate(walletProvider(offset)),
                                      child: const Text('Try again')),
                                ])),
                            data: (data) => ListView(
                                padding: const EdgeInsets.all(16),
                                children: [
                                  Row(children: [
                                    Expanded(
                                        child: _BalanceTile(
                                            label: 'Available',
                                            value: data.available,
                                            icon:
                                                Icons.monetization_on_outlined,
                                            highlighted: true)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: _BalanceTile(
                                            label: 'Reserved',
                                            value: data.reserved,
                                            icon: Icons.lock_outline)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: _BalanceTile(
                                            label: 'Total',
                                            value: data.balance,
                                            icon: Icons
                                                .account_balance_wallet_outlined)),
                                  ]),
                                  if (data.activeMatch != null)
                                    Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8),
                                        child: Text(
                                            '${data.reserved} coins are reserved in room ${data.activeMatch!['gameId']} in ${data.activeMatch!['city']}.')),
                                  const SizedBox(height: 16),
                                  const Text('TRANSACTIONS',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  if (data.transactions.isEmpty)
                                    const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Text('No transactions yet.')),
                                  for (final tx in data.transactions)
                                    Container(
                                        margin: const EdgeInsets.only(top: 8),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFF211B16),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                                color:
                                                    const Color(0xFF393027))),
                                        child: ListTile(
                                            leading: Icon(
                                                tx.amount > 0
                                                    ? Icons.south_west
                                                    : Icons.north_east,
                                                color: tx.amount > 0
                                                    ? Colors.greenAccent
                                                    : Colors.orangeAccent,
                                                size: 20),
                                            title: Text(tx.label,
                                                style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                            subtitle: Text(
                                                [
                                                  if (tx.detail != null)
                                                    tx.detail!,
                                                  if (tx.createdAt != null)
                                                    tx.createdAt!
                                                        .toLocal()
                                                        .toString()
                                                        .split('.')
                                                        .first
                                                ].join('\n'),
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.white60)),
                                            trailing: Text(
                                                '${tx.amount > 0 ? '+' : ''}${tx.amount}',
                                                style: TextStyle(
                                                    color: tx.amount > 0
                                                        ? Colors.greenAccent
                                                        : Colors.orangeAccent,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15)))),
                                  Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        TextButton(
                                            onPressed: offset > 0
                                                ? () => setState(() => offset =
                                                    (offset - 20)
                                                        .clamp(0, offset))
                                                : null,
                                            child: const Text('Previous')),
                                        Text('Page ${offset ~/ 20 + 1}'),
                                        TextButton(
                                            onPressed: data.hasMore
                                                ? () =>
                                                    setState(() => offset += 20)
                                                : null,
                                            child: const Text('Next')),
                                      ]),
                                ]),
                          )),
                        ]))))));
  }
}

class _BalanceTile extends StatelessWidget {
  const _BalanceTile(
      {required this.label,
      required this.value,
      required this.icon,
      this.highlighted = false});
  final String label;
  final int value;
  final IconData icon;
  final bool highlighted;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color:
              highlighted ? const Color(0xFF3A2817) : const Color(0xFF231E19),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: highlighted
                  ? const Color(0xFF9C6A2B)
                  : const Color(0xFF44382D))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 16, color: const Color(0xFFFFC16B)),
          const SizedBox(width: 6),
          Flexible(
              child: Text(label,
                  style: const TextStyle(fontSize: 11, color: Colors.white60)))
        ]),
        const SizedBox(height: 6),
        Text('$value coins',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: highlighted ? const Color(0xFFFFC16B) : Colors.white)),
      ]));
}
