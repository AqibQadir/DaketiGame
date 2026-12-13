import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_js/flutter_js.dart';

/// A local-only bridge to the unmodified server engine bundle.
class OfflineEngine {
  OfflineEngine._(this._js);
  final JavascriptRuntime _js;

  static Future<OfflineEngine> create() async {
    final js = getJavascriptRuntime(xhr: false);
    final result =
        js.evaluate(await rootBundle.loadString('assets/daketi-engine.js'));
    if (result.isError) {
      js.dispose();
      throw StateError('Could not load the offline game engine.');
    }
    final engine = OfflineEngine._(js);
    if (js.evaluate('Daketi.apiVersion').stringResult != '1') {
      js.dispose();
      throw StateError('Unsupported offline game engine version.');
    }
    return engine;
  }

  Map<String, dynamic> _decode(String value) {
    final decoded = jsonDecode(value);
    final data = (decoded is String ? jsonDecode(decoded) : decoded)
        as Map<String, dynamic>;
    if (data['ok'] != true) {
      throw StateError(data['error']?.toString() ?? 'Offline game error');
    }
    return data;
  }

  Map<String, dynamic> call(String method, [List<Object?> args = const []]) {
    final arguments = args.map(jsonEncode).join(',');
    final result = _js.evaluate('JSON.stringify(Daketi.$method($arguments))');
    if (result.isError) throw StateError(result.stringResult);
    return _decode(result.stringResult);
  }

  Future<Map<String, dynamic>> aiTurn(String gameId) async {
    final result = _js
        .evaluate('Daketi.aiTurn(${jsonEncode(gameId)}).then(JSON.stringify)');
    if (result.isError) throw StateError(result.stringResult);
    final resolved =
        await _js.handlePromise(result, timeout: const Duration(seconds: 10));
    if (resolved.isError) throw StateError(resolved.stringResult);
    return _decode(resolved.stringResult);
  }

  void dispose() => _js.dispose();
}
