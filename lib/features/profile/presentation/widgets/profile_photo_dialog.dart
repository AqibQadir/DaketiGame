import '../../../../core/widgets/game_alert_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/player_photo.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../game/data/game_api_exception.dart';
import '../../domain/avatar_photo.dart';

Future<void> showProfilePhotoDialog(BuildContext context) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const ProfilePhotoDialog());

class ProfilePhotoDialog extends ConsumerStatefulWidget {
  const ProfilePhotoDialog({super.key});
  @override
  ConsumerState<ProfilePhotoDialog> createState() => _ProfilePhotoDialogState();
}

class _ProfilePhotoDialogState extends ConsumerState<ProfilePhotoDialog> {
  Map<String, dynamic>? limits;
  String? error;
  bool busy = false;
  late final String? token = ref.read(authControllerProvider).token;
  bool get current =>
      mounted && ref.read(authControllerProvider).token == token;
  @override
  void initState() {
    super.initState();
    _limits();
  }

  Future<void> _limits() async {
    try {
      final data = await ref
          .read(authRestClientProvider)
          .request('GET', '/api/auth/avatar-limits');
      if (current) {
        setState(
            () => limits = (data['limits'] as Map).cast<String, dynamic>());
      }
    } catch (_) {
      if (current) {
        setState(() => error = 'Unable to load photo limits. Please retry.');
      }
    }
  }

  Future<void> change({bool remove = false}) async {
    if (busy || !current || token == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    final api = ref.read(authRestClientProvider);
    final auth = ref.read(authControllerProvider.notifier);
    try {
      final user = remove
          ? await api.removeAvatar(token!)
          : await () async {
              final bytes = await ref.read(avatarPickerProvider).pick();
              if (bytes == null || !current) return null;
              final resized = await ref.read(avatarPrepareProvider)(bytes);
              if (!current) return null;
              if (resized.length > (limits!['maxBytes'] as num).toInt()) {
                throw FormatException(
                    'Photo must be ${limits!['maxBytesLabel']} or smaller.');
              }
              return api.uploadAvatar(token!, resized);
            }();
      if (!current || user == null) return;
      if (auth.applyUserForToken(token!, user) && mounted) {
        Navigator.pop(context);
      }
    } on GameApiException catch (e) {
      if (current && e.statusCode == 401) {
        await auth.expireSessionForToken(token!);
      }
      if (current) setState(() => error = e.message);
    } on FormatException catch (e) {
      if (current) setState(() => error = e.message);
    } catch (_) {
      if (current) {
        setState(
            () => error = 'Unable to update your photo. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final active = auth.token == token && auth.isAuthenticated;
    return PopScope(
        canPop: !busy,
        child: GameAlertDialog(
          title: const Text('Profile photo'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: 112,
                height: 112,
                child: ClipOval(
                    child:
                        PlayerPhoto(url: active ? auth.user?.imageUrl : null))),
            const SizedBox(height: 12),
            if (limits != null)
              Text('JPEG, PNG or WebP • ${limits!['maxBytesLabel']} maximum',
                  textAlign: TextAlign.center),
            if (!active)
              const Text('Your account session changed. Close this window.'),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            if (busy) const LinearProgressIndicator(),
            if (limits == null && !busy)
              TextButton(
                  onPressed: _limits, child: const Text('Retry photo limits')),
          ])),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: const Text('Close')),
            if (auth.user?.imageUrl != null)
              TextButton(
                  onPressed:
                      busy || !active ? null : () => change(remove: true),
                  child: const Text('Remove photo')),
            FilledButton(
                onPressed: busy || !active || limits == null ? null : change,
                child: const Text('Choose photo')),
          ],
        ));
  }
}
