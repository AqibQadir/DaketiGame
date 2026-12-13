import '../../../../core/widgets/game_alert_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/friends_controller.dart';

Future<void> showPlayerActions(
    BuildContext context, WidgetRef ref, SocialPlayer player,
    {String? gameId}) async {
  final token = ref.read(authControllerProvider).token;
  if (token == null || ref.read(authControllerProvider).user?.id == player.id) {
    return;
  }
  final controller = ref.read(friendsProvider.notifier);
  try {
    final data = await controller.relationship(player.id);
    if (!context.mounted || ref.read(authControllerProvider).token != token) {
      return;
    }
    final relationship = PlayerRelationship.fromJson(data);
    final action = await showDialog<String>(
        context: context,
        builder: (context) => GameAlertDialog(
            title: Text(player.name),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              if (relationship.status == 'none')
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, 'add'),
                    child: const Text('Add friend')),
              if (relationship.status == 'request_received' &&
                  relationship.requestId != null)
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, 'accept'),
                    child: const Text('Accept request')),
              if (relationship.status == 'request_sent' &&
                  relationship.requestId != null)
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, 'cancel'),
                    child: const Text('Cancel request')),
              if (relationship.status == 'friends')
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, 'remove'),
                    child: const Text('Remove friend')),
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, 'block'),
                  child: const Text('Block player')),
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, 'report'),
                  child: const Text('Report player')),
            ])));
    if (!context.mounted || ref.read(authControllerProvider).token != token) {
      return;
    }
    String? message;
    switch (action) {
      case 'add':
        message = await controller.add(player.id);
        break;
      case 'accept':
        await controller.accept(relationship.requestId!, playerId: player.id);
        message = 'You are now friends';
        break;
      case 'cancel':
        await controller.dismissRequest(relationship.requestId!);
        break;
      case 'remove':
        if (await _confirm(
            context, 'Remove ${player.name} from your friends?')) {
          if (!context.mounted ||
              ref.read(authControllerProvider).token != token) {
            return;
          }
          await controller.remove(player.id);
          message = 'Friend removed';
        }
        break;
      case 'block':
        if (await _confirm(context,
            'Block ${player.name}? This removes your friendship and pending invitations. Unblocking does not restore them.')) {
          if (!context.mounted ||
              ref.read(authControllerProvider).token != token) {
            return;
          }
          message = await controller.block(player.id);
        }
        break;
      case 'report':
        await _report(context, ref, player, gameId: gameId);
        return;
    }
    if (context.mounted &&
        ref.read(authControllerProvider).token == token &&
        message != null &&
        message.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  } catch (error) {
    if (context.mounted && ref.read(authControllerProvider).token == token) {
      showGameAlert(context, '$error');
    }
  }
}

Future<bool> _confirm(BuildContext context, String message) async =>
    await showDialog<bool>(
        context: context,
        builder: (context) => GameAlertDialog(
                title: const Text('Confirm'),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Continue')),
                ])) ??
    false;

Future<void> _report(BuildContext context, WidgetRef ref, SocialPlayer player,
    {String? gameId}) async {
  final controller = ref.read(friendsProvider.notifier);
  final token = ref.read(authControllerProvider).token;
  final data = await controller.reportReasons();
  if (!context.mounted || ref.read(authControllerProvider).token != token) {
    return;
  }
  final reasons = (data['reasons'] as List).cast<Map>();
  if (reasons.isEmpty) {
    showGameAlert(context, 'Reporting is not available right now.');
    return;
  }
  final details = TextEditingController();
  String reason = reasons.first['key'] as String;
  try {
    final selected = await showDialog<Map<String, String>>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setState) => GameAlertDialog(
                    title: Text('Report ${player.name}'),
                    content: SingleChildScrollView(
                        child: SizedBox(
                            width: 420,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  DropdownButtonFormField<String>(
                                      initialValue: reason,
                                      isExpanded: true,
                                      items: [
                                        for (final item in reasons)
                                          DropdownMenuItem(
                                              value: item['key'] as String,
                                              child: Text(
                                                  item['label'] as String,
                                                  overflow:
                                                      TextOverflow.ellipsis))
                                      ],
                                      onChanged: (value) {
                                        if (value != null) {
                                          setState(() => reason = value);
                                        }
                                      }),
                                  TextField(
                                      controller: details,
                                      maxLines: 3,
                                      maxLength:
                                          (data['maxDetailsLength'] as num)
                                              .toInt(),
                                      decoration: const InputDecoration(
                                          labelText: 'Details optional')),
                                ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context,
                              {'reason': reason, 'details': details.text}),
                          child: const Text('Submit report'))
                    ])));
    if (selected == null ||
        !context.mounted ||
        ref.read(authControllerProvider).token != token) {
      return;
    }
    final result = await controller.report(
        player.id, selected['reason']!, selected['details']!,
        gameId: gameId);
    if (context.mounted && ref.read(authControllerProvider).token == token) {
      showGameAlert(
          context, '${result['message']}\nReference: ${result['reference']}');
    }
  } finally {
    details.dispose();
  }
}
