import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/push_notification_service.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import 'game_alert.dart';

class NotificationToggle extends ConsumerStatefulWidget {
  const NotificationToggle({super.key});

  @override
  ConsumerState<NotificationToggle> createState() => _NotificationToggleState();
}

class _NotificationToggleState extends ConsumerState<NotificationToggle> {
  bool _enabled = false;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final enabled = await ref
          .read(pushNotificationServiceProvider)
          .notificationsEnabled();
      if (mounted) setState(() => _enabled = enabled);
    } catch (_) {
      // Leave the control off if notification status cannot be read.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(bool value) async {
    setState(() => _busy = true);
    final service = ref.read(pushNotificationServiceProvider);
    final token = ref.read(authControllerProvider).token;
    String? error;
    try {
      if (value) {
        if (token == null) {
          error = 'Sign in to enable notifications.';
        } else if (!service.isAvailable) {
          error = 'Notifications are not available in this build yet.';
        } else {
          await service.bindAccount(token);
          if (await service.enableNotifications()) {
            _enabled = true;
          } else {
            error =
                'Notifications could not be enabled. Check notification permission in your phone settings, then try again.';
          }
        }
      } else {
        await service.disableNotifications(token);
        _enabled = false;
      }
    } catch (_) {
      if (!value) _enabled = false;
      error =
          'Unable to update notifications. Check your connection and try again.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) await showGameAlert(context, error);
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.notifications_outlined, size: 17, color: Color(0xFFFF8500)),
        const SizedBox(width: 9),
        const Expanded(
            child: Text('NOTIFICATIONS',
                style: TextStyle(
                    fontSize: 14, color: Colors.white, fontWeight: FontWeight.bold))),
        Switch(
            value: _enabled,
            onChanged: _busy ? null : _change,
            activeThumbColor: const Color(0xFFFF8500),
            activeTrackColor: const Color(0xFF7A3C0A),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFF30251B)),
      ]);
}
