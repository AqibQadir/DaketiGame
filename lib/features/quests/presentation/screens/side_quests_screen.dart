import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/routes/app_routes.dart';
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
                child: Column(children: [
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close)),
            const Expanded(
                child: Text('DAILY MISSIONS',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
            TextButton(
                onPressed: () => Navigator.pushNamed(context, AppRoutes.wallet),
                child: const Text('Wallet')),
            IconButton(
                tooltip: 'Refresh missions',
                onPressed: _claiming == null
                    ? () => ref.read(dailyMissionsProvider.notifier).refresh()
                    : null,
                icon: const Icon(Icons.refresh)),
          ])),
      Expanded(
          child: missions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$error', textAlign: TextAlign.center),
          TextButton(
              onPressed: () =>
                  ref.read(dailyMissionsProvider.notifier).refresh(),
              child: const Text('Try again')),
        ])),
        data: (data) {
          final seconds = data.remainingSeconds;
          final reset = '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';
          return ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              children: [
                Text('${data.balance} coins • New missions in $reset',
                    textAlign: TextAlign.center),
                if (data.allClaimed)
                  const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                          'All rewards claimed. Come back when new missions arrive.',
                          textAlign: TextAlign.center)),
                for (final mission in data.missions)
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(mission.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  Text(mission.description),
                                  const SizedBox(height: 6),
                                  LinearProgressIndicator(
                                      value: mission.target > 0
                                          ? (mission.progress / mission.target)
                                              .clamp(0, 1)
                                          : 0),
                                  Text(
                                      '${mission.progress}/${mission.target} • ${mission.reward} coins'),
                                ])),
                            const SizedBox(width: 16),
                            ElevatedButton(
                                onPressed: mission.claimable &&
                                        _claiming == null &&
                                        seconds > 0
                                    ? () => _claim(mission)
                                    : null,
                                child: Text(_claiming == mission.key
                                    ? 'Claiming…'
                                    : mission.claimed
                                        ? 'Claimed'
                                        : 'Claim')),
                          ]))),
              ]);
        },
      )),
    ]))));
  }
}
