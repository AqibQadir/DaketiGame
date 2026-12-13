import 'package:daketi_phase1_modular/features/game/offline/offline_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('plays and restores a local game without rewards', () async {
    final engine = await OfflineEngine.create();
    addTearDown(engine.dispose);
    final created = engine.call('newGame', [
      {
        'gameId': 'test',
        'playerName': 'Test',
        'aiCount': 2,
        'difficulty': 'beginner'
      }
    ]);
    final saved = engine.call('save', ['test'])['saved'];
    engine.call('dispose', ['test']);
    expect(engine.call('load', [saved])['gameId'], 'test');
    expect(created['youAre'], 'you');
    var completed = false;
    for (var i = 0; i < 500; i++) {
      final state = engine.call('state', ['test']);
      if (state['gameOver'] == true) {
        final finish = engine.call('finish', ['test']);
        expect(finish['earns'], isNull);
        expect((finish['result'] as Map)['scores'], hasLength(3));
        completed = true;
        break;
      }
      if (state['yourTurn'] == true) {
        final actions = engine.call('actions', ['test'])['actions'] as List;
        expect(actions, isNotEmpty);
        engine.call('move', ['test', actions.first]);
      } else {
        await engine.aiTurn('test');
      }
    }
    expect(completed, isTrue);
  });
}
