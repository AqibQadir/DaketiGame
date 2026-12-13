import 'package:daketi_phase1_modular/features/game/offline/offline_match_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('persists a checkpoint separately for each player', () async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineMatchStore(await SharedPreferences.getInstance());
    const game = OfflineMatchCheckpoint(
      ownerId: 'player-1', matchId: 'match-1', city: 'lahore', stage: 'silver',
      engineVersion: 'test', engineState: {'turn': 3, 'hand': ['7H']},
    );
    await store.save(game);
    expect(store.read('player-1')?.engineState['hand'], ['7H']);
    expect(store.read('player-2'), isNull);
    await store.clear('player-1');
    expect(store.read('player-1'), isNull);
  });

  test('rejects unsupported or malformed checkpoints', () {
    expect(OfflineMatchCheckpoint.fromJson({'version': 2}), isNull);
    expect(OfflineMatchCheckpoint.fromJson({'version': 1}), isNull);
  });
}
