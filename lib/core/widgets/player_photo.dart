import 'package:flutter/material.dart';
import '../constants/app_assets.dart';

/// URL changes replace the image cache key; failed/deleted images use artwork.
class PlayerPhoto extends StatelessWidget {
  const PlayerPhoto(
      {super.key, this.url, this.fallbackAsset = AppAssets.playerAvatar});
  final String? url;
  final String fallbackAsset;
  @override
  Widget build(BuildContext context) {
    Widget fallback() => Image.asset(fallbackAsset, fit: BoxFit.cover);
    final uri = Uri.tryParse(url ?? '');
    if (uri == null ||
        !uri.hasAuthority ||
        !{'https', 'http'}.contains(uri.scheme)) {
      return fallback();
    }
    return Image.network(url!,
        key: ValueKey(url),
        fit: BoxFit.cover,
        errorBuilder: (_, error, stack) => fallback());
  }
}
