import 'dart:async';
import 'package:flutter/material.dart';
import '../../domain/models/match_outcome.dart';

/// Deadlines inform the player. Only a server event can declare a forfeit.
class ReconnectCountdowns extends StatefulWidget {
  const ReconnectCountdowns(
      {super.key, required this.windows, this.disconnectedNames = const []});
  final Map<String, ReconnectWindow> windows;
  final List<String> disconnectedNames;
  @override
  State<ReconnectCountdowns> createState() => _ReconnectCountdownsState();
}

class _ReconnectCountdownsState extends State<ReconnectCountdowns> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: Container(
          padding: const EdgeInsets.all(8),
          color: const Color(0xE820160D),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final name in widget.disconnectedNames)
              Text('$name disconnected. Waiting for server reconnect status.',
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Color(0xFFFFC575), fontSize: 11)),
            for (final window in widget.windows.values)
              Text(
                  window.remainingSeconds(
                              DateTime.now().millisecondsSinceEpoch) >
                          0
                      ? '${window.name}: reconnect within ${window.remainingSeconds(DateTime.now().millisecondsSinceEpoch)}s or forfeit'
                      : '${window.name}: awaiting server forfeit decision',
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Color(0xFFFFC575), fontSize: 11)),
          ])));
}
