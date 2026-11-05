import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/account_required_screen.dart';
import '../../domain/bonus_runner.dart';

final runnerHistoryProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  ref.watch(authControllerProvider.select((a) => (a.token, a.user?.id)));
  return ref.watch(bonusRunnerProvider.notifier).history();
});

class RunnerHistoryScreen extends ConsumerWidget {
  const RunnerHistoryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authControllerProvider).isAuthenticated) {
      return const AccountRequiredScreen();
    }
    final history = ref.watch(runnerHistoryProvider);
    return Scaffold(
        body: GameBackground(
            child: SafeArea(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Row(children: [
                        IconButton(
                            tooltip: 'Back',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back)),
                        const Expanded(
                            child: Text('BONUS RUN HISTORY',
                                style: TextStyle(fontSize: 22))),
                        IconButton(
                            tooltip: 'Refresh runs',
                            onPressed: () =>
                                ref.invalidate(runnerHistoryProvider),
                            icon: const Icon(Icons.refresh))
                      ]),
                      const Text(
                          'Most recent 20 finished runs • Card match counts are separate'),
                      Expanded(
                          child: history.when(
                              loading: () => const Center(
                                  child: CircularProgressIndicator()),
                              error: (e, stack) => Center(
                                  child: Text(
                                      'Unable to load runs. Please refresh.\n$e',
                                      textAlign: TextAlign.center)),
                              data: (runs) => runs.isEmpty
                                  ? const Center(
                                      child: Text('No finished runs yet'))
                                  : ListView(children: [
                                      for (final run in runs)
                                        Card(
                                            child: ListTile(
                                          title: Text(
                                              '${run['pointsAwarded'] ?? '—'} bonus points • ${run['status'] ?? 'Finished'}'),
                                          subtitle: Text(
                                              '${run['distanceM'] ?? '—'} m • ${run['coins'] ?? '—'} run coins • Score ${run['runScore'] ?? '—'}'
                                              '${run['completedAt'] == null ? '' : '\n${run['completedAt']}'}'
                                              '${run['reason'] == null ? '' : '\n${run['reason'].toString().replaceAll('_', ' ')}'}'),
                                        ))
                                    ]))),
                    ])))));
  }
}
