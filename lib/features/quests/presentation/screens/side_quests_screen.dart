import 'dart:async';
import '../../../../core/services/game_sound_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/routes/game_popup_route.dart';
import '../../../../core/widgets/game_background.dart';
import '../../domain/daily_missions.dart';

class SideQuestsScreen extends ConsumerStatefulWidget {
  const SideQuestsScreen({super.key});
  @override
  ConsumerState<SideQuestsScreen> createState() => _SideQuestsScreenState();
}

class _SideQuestsScreenState extends ConsumerState<SideQuestsScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  String? _claiming;
  bool _resetRequested = false;
  DateTime? _lastResetAttempt;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final data = ref.read(dailyMissionsProvider).asData?.value;
      if (data != null &&
          data.remainingSeconds == 0 &&
          !_resetRequested &&
          (_lastResetAttempt == null ||
              DateTime.now().difference(_lastResetAttempt!).inSeconds >= 30)) {
        _resetRequested = true;
        _lastResetAttempt = DateTime.now();
        ref.read(dailyMissionsProvider.notifier).refresh().whenComplete(() {
          if (mounted) _resetRequested = false;
        });
      }
      setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(dailyMissionsProvider.notifier).refresh();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _claim(DailyMission mission) async {
    setState(() => _claiming = mission.key);
    try {
      final credited =
          await ref.read(dailyMissionsProvider.notifier).claim(mission.key);
      if (!mounted) return;
      if (credited > 0) {
        GameSoundService.coinsCollected();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$credited coins added to your wallet')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _claiming = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final missions = ref.watch(dailyMissionsProvider);
    return Scaffold(
        body: GameBackground(
            child: SafeArea(
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: const Color(0xEB16120F),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFF514334))),
                        child: Column(children: [
                          Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              child: Row(children: [
                                if (ModalRoute.of(context) is! GamePopupRoute)
                                  IconButton(
                                      tooltip: 'Close',
                                      onPressed: () => Navigator.pop(context),
                                      icon: const Icon(Icons.close)),
                                const Expanded(
                                    child: Text('DAILY MISSIONS',
                                        style: TextStyle(
                                            fontFamily: 'Dirty Brush',
                                            fontSize: 24,
                                            color: Color(0xFFFFC16B)))),
                                TextButton.icon(
                                    onPressed: () => Navigator.pushNamed(
                                        context, AppRoutes.wallet),
                                    icon: const Icon(
                                        Icons.account_balance_wallet_outlined,
                                        size: 18),
                                    label: const Text('Wallet')),
                                IconButton(
                                    tooltip: 'Refresh missions',
                                    onPressed: _claiming == null
                                        ? () => ref
                                            .read(
                                                dailyMissionsProvider.notifier)
                                            .refresh()
                                        : null,
                                    icon: const Icon(Icons.refresh)),
                              ])),
                          Expanded(
                              child: missions.when(
                            loading: () => const Center(
                                child: CircularProgressIndicator()),
                            error: (error, _) => Center(
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                  Text('$error', textAlign: TextAlign.center),
                                  TextButton(
                                      onPressed: () => ref
                                          .read(dailyMissionsProvider.notifier)
                                          .refresh(),
                                      child: const Text('Try again')),
                                ])),
                            data: (data) {
                              final seconds = data.remainingSeconds;
                              final reset =
                                  '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';
                              return ListView(
                                  padding:
                                      const EdgeInsets.fromLTRB(24, 0, 24, 20),
                                  children: [
                                    Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFF3A2817),
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                        child: Wrap(
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            spacing: 18,
                                            runSpacing: 6,
                                            children: [
                                              Text('${data.balance} coins',
                                                  style: const TextStyle(
                                                      color: Color(0xFFFFC16B),
                                                      fontWeight:
                                                          FontWeight.bold)),
                                              Text('New missions in $reset',
                                                  style: const TextStyle(
                                                      color: Colors.white70)),
                                            ])),
                                    if (data.allClaimed)
                                      const Padding(
                                          padding: EdgeInsets.all(12),
                                          child: Text(
                                              'All rewards claimed. Come back when new missions arrive.',
                                              textAlign: TextAlign.center)),
                                    for (final mission in data.missions)
                                      Card(
                                          color: const Color(0xFF211B16),
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              side: BorderSide(
                                                  color: mission.claimable &&
                                                          !mission.claimed
                                                      ? const Color(0xFF9C6A2B)
                                                      : const Color(
                                                          0xFF393027))),
                                          child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Row(children: [
                                                Expanded(
                                                    child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                      Text(mission.title,
                                                          style: const TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold)),
                                                      if (mission.description
                                                          .isNotEmpty) ...[
                                                        const SizedBox(
                                                            height: 4),
                                                        Text(
                                                            mission.description,
                                                            style:
                                                                const TextStyle(
                                                                    color: Colors
                                                                        .white60,
                                                                    fontSize:
                                                                        11)),
                                                      ],
                                                      const SizedBox(height: 6),
                                                      ClipRRect(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                          child: LinearProgressIndicator(
                                                              minHeight: 5,
                                                              color: const Color(
                                                                  0xFFFFAC12),
                                                              backgroundColor:
                                                                  const Color(
                                                                      0xFF44382D),
                                                              value: mission
                                                                          .target >
                                                                      0
                                                                  ? (mission.progress /
                                                                          mission
                                                                              .target)
                                                                      .clamp(
                                                                          0, 1)
                                                                  : 0)),
                                                      const SizedBox(height: 6),
                                                      Text(
                                                          '${mission.progress}/${mission.target} • ${mission.reward} coins',
                                                          style: const TextStyle(
                                                              fontSize: 11,
                                                              color: Color(
                                                                  0xFFFFC16B))),
                                                    ])),
                                                const SizedBox(width: 16),
                                                ElevatedButton(
                                                    style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            const Color(
                                                                0xFFFF8500),
                                                        foregroundColor:
                                                            Colors.black,
                                                        disabledBackgroundColor:
                                                            const Color(
                                                                0xFF302820),
                                                        disabledForegroundColor:
                                                            Colors.white54,
                                                        shape: RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        8))),
                                                    onPressed: mission.claimable &&
                                                            _claiming == null &&
                                                            seconds > 0
                                                        ? () => _claim(mission)
                                                        : null,
                                                    child: Text(
                                                        _claiming == mission.key
                                                            ? 'Claiming…'
                                                            : mission.claimed
                                                                ? 'Claimed'
                                                                : 'Claim')),
                                              ]))),
                                  ]);
                            },
                          )),
                        ]))))));
  }
}
