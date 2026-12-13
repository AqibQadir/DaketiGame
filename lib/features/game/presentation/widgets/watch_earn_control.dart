import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../wallet/domain/starting_balance.dart';
import '../../../../core/constants/app_colors.dart';

/// Match header and reward panel. Rewarded ads are not configured yet, so
/// availability and coin awards must not be simulated on the client.
class WatchEarnControl extends ConsumerStatefulWidget {
  const WatchEarnControl({super.key});

  @override
  ConsumerState<WatchEarnControl> createState() => _WatchEarnControlState();
}

class _WatchEarnControlState extends ConsumerState<WatchEarnControl> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(startingBalanceProvider);
    const gold = AppColors.orange;
    return SizedBox(
      width: 340,
      height: open ? 270 : 28,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
            right: 0,
            top: 0,
            child: Row(children: [
              Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                    color: AppColors.tile,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: AppColors.tileBorder),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black87,
                          blurRadius: 7,
                          offset: Offset(0, 3))
                    ]),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.monetization_on, color: gold, size: 14),
                  const SizedBox(width: 6),
                  Text(balance.coinLabel,
                      key: const ValueKey('match-coin-balance'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ]),
              ),
              const SizedBox(width: 6),
              Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const ValueKey('watch-earn-button'),
                    borderRadius: BorderRadius.circular(5),
                    onTap: () => setState(() => open = !open),
                    child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        decoration: BoxDecoration(
                            color: const Color(0xE64C2B12),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: const Color(0xD9FF8500)),
                            boxShadow: const [
                              BoxShadow(
                                  color: Colors.black87,
                                  blurRadius: 7,
                                  offset: Offset(0, 3))
                            ]),
                        child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.movie_creation, color: gold, size: 14),
                              SizedBox(width: 6),
                              Text('Watch & Earn',
                                  style: TextStyle(
                                      color: Color(0xFFFFC575),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10))
                            ])),
                  )),
            ])),
        if (open)
          Positioned(
              right: 0,
              top: 36,
              child: Container(
                width: 220,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF1B291E), Color(0xFF121812)]),
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: const Color(0xFFC58B43), width: 1.2),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 10)
                    ]),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Align(
                      alignment: Alignment.topRight,
                      child: InkWell(
                          onTap: () => setState(() => open = false),
                          child: const Icon(Icons.cancel_outlined,
                              color: gold, size: 25))),
                  const Icon(Icons.video_collection_rounded,
                      size: 48, color: gold),
                  const SizedBox(height: 5),
                  const Text('Watch Video & Earn',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18)),
                  const SizedBox(height: 6),
                  const Text('Reward videos are not available yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 10),
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                          color: const Color(0xFF30342A),
                          borderRadius: BorderRadius.circular(5)),
                      child: const Text('Watch Ad',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white60,
                              fontWeight: FontWeight.bold))),
                ]),
              )),
      ]),
    );
  }
}
