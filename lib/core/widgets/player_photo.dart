import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../constants/app_assets.dart';

/// URL changes replace the image cache key; failed/deleted images use artwork.
final profileGenderProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, id) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('profile_gender_$id');
});

class PlayerPhoto extends ConsumerWidget {
  const PlayerPhoto({super.key, this.url, this.fallbackAsset, this.zoom = 1});
  final String? url;
  final String? fallbackAsset;
  final double zoom;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountId =
        ref.watch(authControllerProvider.select((s) => s.user?.id));
    final gender = fallbackAsset == null && accountId != null
        ? ref.watch(profileGenderProvider(accountId)).asData?.value
        : null;
    final asset = fallbackAsset ??
        (gender == 'Female' ? AppAssets.playerFemale : AppAssets.playerMale);
    Widget crop(Widget image) => zoom == 1
        ? image
        : ClipRect(
            child: Transform.scale(
                scale: zoom, alignment: Alignment.topCenter, child: image));
    Widget fallback() => crop(Image.asset(asset, fit: BoxFit.cover));
    final uri = Uri.tryParse(url ?? '');
    if (uri == null ||
        !uri.hasAuthority ||
        !{'https', 'http'}.contains(uri.scheme)) {
      return fallback();
    }
    return crop(Image.network(url!,
        key: ValueKey(url),
        fit: BoxFit.cover,
        errorBuilder: (_, error, stack) =>
            Image.asset(asset, fit: BoxFit.cover)));
  }
}
