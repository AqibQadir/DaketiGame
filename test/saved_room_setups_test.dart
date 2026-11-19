import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:daketi_phase1_modular/features/game/data/saved_room_setups.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_room.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
      'preserves multiple setups across storage instances and isolates accounts',
      () async {
    final storage = SavedRoomSetups();
    await storage.save(
        'one',
        const SavedRoomSetup(
            name: 'Friday',
            city: TableRoom.oldLahore,
            stage: 'silver',
            players: 4));
    await storage.save(
        'one',
        const SavedRoomSetup(
            name: 'Duo',
            city: TableRoom.karachiClan,
            stage: 'gold',
            players: 2));
    final rooms = await SavedRoomSetups().read('one');
    expect(rooms.length, 2);
    expect(rooms.first.city, TableRoom.karachiClan);
    expect(rooms.first.stage, 'gold');
    expect(rooms.first.players, 2);
    expect(await storage.read('two'), isEmpty);
    await storage.remove('one', 'Duo');
    expect((await storage.read('one')).single.name, 'Friday');
  });
  test('saving the same name updates its setup', () async {
    final storage = SavedRoomSetups();
    await storage.save(
        'one',
        const SavedRoomSetup(
            name: 'Friday',
            city: TableRoom.oldLahore,
            stage: 'silver',
            players: 4));
    await storage.save(
        'one',
        const SavedRoomSetup(
            name: 'friday',
            city: TableRoom.karachiClan,
            stage: 'gold',
            players: 3));
    final rooms = await storage.read('one');
    expect(rooms.length, 1);
    expect(rooms.single.players, 3);
  });
  test('corrupt stored data does not break the room screen', () async {
    SharedPreferences.setMockInitialValues(
        {'daketi_room_setups_one': 'invalid json'});
    expect(await SavedRoomSetups().read('one'), isEmpty);
  });
}
