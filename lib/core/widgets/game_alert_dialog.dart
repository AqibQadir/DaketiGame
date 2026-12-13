import 'package:flutter/material.dart';
import 'game_styled_dialog.dart';

/// Alerts use the same presentation and dismissal behavior as other dialogs.
class GameAlertDialog extends StatelessWidget {
  const GameAlertDialog(
      {super.key,
      this.title,
      this.content,
      this.actions = const [],
      this.maxWidth});
  final Widget? title, content;
  final List<Widget> actions;
  final double? maxWidth;
  @override
  Widget build(BuildContext context) {
    return GameStyledDialog(
      title: title,
      content: content,
      actions: actions,
      maxWidth: maxWidth ?? 350,
    );
  }
}
