import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../auth/data/auth_rest_client.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../game/data/game_api_exception.dart';

class RunnerStore {
  Future<void> _queue = Future.value();
  String key(String account) => 'daketi_bonus_run_$account';
  Future<Map<String, dynamic>?> read(String account) async {
    await _queue;
    final raw = (await SharedPreferences.getInstance()).getString(key(account));
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String account, Map<String, dynamic>? value) {
    final operation = _queue.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final saved = value == null
          ? await prefs.remove(key(account))
          : await prefs.setString(key(account), jsonEncode(value));
      if (!saved) throw StateError('Unable to save run recovery data.');
    });
    _queue = operation.catchError((Object _) {});
    return operation;
  }
}

final runnerStoreProvider = Provider<RunnerStore>((ref) => RunnerStore());
final bonusRunnerProvider =
    StateNotifierProvider.autoDispose<BonusRunnerController, BonusRunnerState>(
        (ref) {
  final identity =
      ref.watch(authControllerProvider.select((s) => (s.token, s.user?.id)));
  return BonusRunnerController(
      api: ref.read(authRestClientProvider),
      store: ref.read(runnerStoreProvider),
      token: identity.$1,
      account: identity.$2,
      onUnauthorized: () async {
        if (identity.$1 != null) {
          await ref
              .read(authControllerProvider.notifier)
              .expireSessionForToken(identity.$1!);
        }
      },
      onSettled: () async {
        if (ref.read(authControllerProvider).token == identity.$1) {
          await ref.read(authControllerProvider.notifier).refreshSession();
        }
      });
});

class BonusRunnerState {
  const BonusRunnerState(
      {this.busy = false,
      this.ready = false,
      this.run,
      this.rules = const {},
      this.summary = const {},
      this.pending,
      this.result,
      this.error});
  final bool busy, ready;
  final Map<String, dynamic>? run, pending, result;
  final Map<String, dynamic> rules, summary;
  final String? error;
  String? get runId => run?['runId'] as String?;
}

class BonusRunnerController extends StateNotifier<BonusRunnerState> {
  BonusRunnerController(
      {required this.api,
      required this.store,
      this.token,
      this.account,
      this.onUnauthorized,
      this.onSettled})
      : super(const BonusRunnerState());
  final AuthRestClient api;
  final RunnerStore store;
  final String? token, account;
  final Future<void> Function()? onUnauthorized, onSettled;
  bool get canEarn => token != null && token!.isNotEmpty && account != null;
  void _set(
      {bool? busy,
      bool? ready,
      Object? run = _same,
      Map<String, dynamic>? rules,
      Map<String, dynamic>? summary,
      Object? pending = _same,
      Object? result = _same,
      Object? error = _same}) {
    if (!mounted) return;
    state = BonusRunnerState(
        busy: busy ?? state.busy,
        ready: ready ?? state.ready,
        run: identical(run, _same) ? state.run : run as Map<String, dynamic>?,
        rules: rules ?? state.rules,
        summary: summary ?? state.summary,
        pending: identical(pending, _same)
            ? state.pending
            : pending as Map<String, dynamic>?,
        result: identical(result, _same)
            ? state.result
            : result as Map<String, dynamic>?,
        error: identical(error, _same) ? state.error : error as String?);
  }

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, dynamic>? body}) async {
    if (!mounted || !canEarn) {
      throw const GameApiException('Sign in to earn runner points.');
    }
    try {
      final data = await api.request(method, path, token: token, body: body);
      if (!mounted) {
        throw const GameApiException('Your account session changed.');
      }
      return data;
    } on GameApiException catch (e) {
      if (mounted && e.statusCode == 401) await onUnauthorized?.call();
      rethrow;
    }
  }

  Future<void> _save() => store.write(
      account!,
      state.run == null
          ? null
          : {
              'run': state.run,
              'rules': state.rules,
              if (state.pending != null) 'pending': state.pending,
            });
  Future<void> initialize() async {
    if (state.busy || state.ready) return;
    if (!canEarn) {
      _set(ready: true);
      return;
    }
    _set(busy: true, error: null);
    try {
      final saved = await store.read(account!);
      if (!mounted) return;
      if (saved != null) {
        _set(
            run: _map(saved['run']),
            rules: _map(saved['rules']) ?? {},
            pending: _map(saved['pending']));
        if (state.runId != null) {
          try {
            await _recover();
          } catch (e) {
            await _failure(e);
          }
        }
      }
      await _summary();
      _set(ready: true);
    } catch (e) {
      _set(error: _message(e));
    } finally {
      _set(busy: false);
    }
  }

  Future<void> _summary() async {
    final data = await _request('GET', '/api/bonus/me');
    final summary = _map(data['bonus']) ?? data;
    _set(summary: summary);
    if (state.run == null &&
        state.result == null &&
        summary['activeRun'] is Map) {
      _set(run: _map(summary['activeRun']));
      await _save();
    }
  }

  Future<bool> start() async {
    if (!mounted || state.busy || !state.ready || state.run != null) {
      return false;
    }
    if (!canEarn) return true;
    _set(busy: true, error: null, result: null);
    try {
      final data = await _request('POST', '/api/bonus/runs');
      final run = _map(data['run']);
      if (run?['runId'] is! String || run?['status'] != 'active') {
        throw const GameApiException('Unable to open a runner session.');
      }
      _set(run: run, rules: _map(data['rules']) ?? {}, pending: null);
      await _save();
      if (!mounted) return false;
      if (data['resumed'] == true) {
        _set(
            error:
                'An unfinished run was found. Check its result or abandon it before starting again.');
        return false;
      }
      return true;
    } catch (e) {
      _set(error: _message(e));
      return false;
    } finally {
      _set(busy: false);
    }
  }

  Future<void> complete(Map<String, dynamic> metrics) async {
    if (!mounted || state.busy || !canEarn || state.runId == null) return;
    _set(
        busy: true,
        error: null,
        pending: Map<String, dynamic>.unmodifiable(metrics));
    try {
      await _save(); // Save the identical submission before making a request.
      if (!mounted) return;
      await _submit();
    } catch (e) {
      await _failure(e);
    } finally {
      _set(busy: false);
    }
  }

  Future<void> retry() async {
    if (!mounted ||
        state.busy ||
        state.pending == null ||
        state.runId == null) {
      return;
    }
    _set(busy: true, error: null);
    try {
      await _save();
      if (mounted) await _submit();
    } catch (e) {
      await _failure(e);
    } finally {
      _set(busy: false);
    }
  }

  Future<void> _submit() async {
    final data = await _request(
        'POST', '/api/bonus/runs/${Uri.encodeComponent(state.runId!)}/complete',
        body: state.pending);
    await _settled(data);
  }

  Future<void> _settled(Map<String, dynamic> data) async {
    _set(result: data, run: null, pending: null, summary: _map(data['bonus']));
    await _save();
    if (mounted) await onSettled?.call();
  }

  Future<void> recover() async {
    if (!mounted || state.busy || !canEarn) return;
    _set(busy: true, error: null);
    try {
      if (state.runId != null) await _recover();
      await _summary();
      _set(ready: true);
    } catch (e) {
      await _failure(e);
    } finally {
      _set(busy: false);
    }
  }

  Future<void> _recover() async {
    final data = await _request(
        'GET', '/api/bonus/runs/${Uri.encodeComponent(state.runId!)}');
    final run = _map(data['run']);
    if (run == null) {
      throw const GameApiException('Unable to read this run. Please retry.');
    }
    if (run['status'] == 'active') {
      _set(run: run);
      await _save();
    } else {
      await _settled({
        ...data,
        'run': run,
        'pointsAwarded': data['pointsAwarded'] ?? run['pointsAwarded'],
        'reason': data['reason'] ??
            run['reason'] ??
            (run['status'] == 'completed' ? null : run['status'])
      });
    }
  }

  Future<void> abandon() async {
    if (!mounted ||
        state.busy ||
        state.runId == null ||
        state.pending != null) {
      return;
    }
    _set(busy: true, error: null);
    try {
      final data = await _request('POST',
          '/api/bonus/runs/${Uri.encodeComponent(state.runId!)}/abandon');
      if (_map(data['run'])?['status'] == 'completed') {
        await _settled(data);
      } else {
        _set(run: null, pending: null, result: {'reason': 'abandoned'});
        await _save();
      }
      await _summary();
    } catch (e) {
      await _failure(e);
    } finally {
      _set(busy: false);
    }
  }

  Future<void> _failure(Object e) async {
    if (!mounted) return;
    if (e is GameApiException && [404, 410, 422].contains(e.statusCode)) {
      _set(
          run: null,
          pending: null,
          result: {
            'reason': e.statusCode == 422 ? 'validation_failed' : 'expired'
          },
          error: e.statusCode == 422
              ? 'This result could not be validated. No points were awarded. Start a new run.'
              : 'This run is no longer available. Start a new run.');
      try {
        await _save();
      } catch (_) {/* Recovery will re-read server state. */}
    } else {
      _set(error: _message(e));
    }
  }

  Future<List<Map<String, dynamic>>> history() async {
    final data = await _request('GET', '/api/bonus/history?limit=20');
    final rows = data['runs'] ?? data['history'];
    if (rows is! List) {
      throw const FormatException('Unexpected run history response.');
    }
    return rows.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  String _message(Object e) => e is GameApiException
      ? e.message
      : 'Unable to reach the server. Your run is saved; check its result or retry.';
  static Map<String, dynamic>? _map(Object? value) =>
      value is Map ? value.cast<String, dynamic>() : null;
}

const _same = Object();
