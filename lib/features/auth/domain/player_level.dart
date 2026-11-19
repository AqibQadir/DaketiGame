import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../presentation/controllers/auth_controller.dart';

class PlayerLevel {
  PlayerLevel.fromJson(Map<String, dynamic> json)
      : number = (json['level'] as num).toInt(),
        name = json['name'] as String,
        points = (json['points'] as num?)?.toInt() ?? 0,
        nextName = json['nextName'] as String?,
        pointsToNext = (json['pointsToNext'] as num?)?.toInt(),
        progress = ((json['progress'] as num?)?.toInt() ?? 0).clamp(0, 100),
        isTop = json['isTop'] == true;
  final int number, points, progress;
  final String name;
  final String? nextName;
  final int? pointsToNext;
  final bool isTop;
}

/// Cached for the lifetime of the app; names always come from the backend.
final levelLadderProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final data =
      await ref.read(authRestClientProvider).request('GET', '/api/levels');
  return (data['levels'] as List)
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});
