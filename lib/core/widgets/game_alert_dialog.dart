import 'package:flutter/material.dart';
import 'game_styled_dialog.dart';

/// Standard Material alerts share the same top-right dismissal convention.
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
    final dismiss = actions.where(GameStyledDialog.isDismissAction).toList();
    final close = dismiss.isEmpty
        ? () => Navigator.pop(context)
        : GameStyledDialog.dismissCallback(dismiss.first);
    return AlertDialog(
      constraints:
          maxWidth == null ? null : BoxConstraints(maxWidth: maxWidth!),
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(24, 4, 4, 8),
      title: Row(children: [
        Expanded(child: title ?? const SizedBox.shrink()),
        IconButton(
            tooltip: 'Close dialog',
            onPressed: close,
            icon: const Icon(Icons.close_rounded, color: Color(0xFFFFD699))),
      ]),
      content: content,
      actions: actions
          .where((action) => !GameStyledDialog.isDismissAction(action))
          .toList(),
    );
  }
}
