// Preserve existing IDs for the supported city selections.
enum TableRoom {
  oldLahore('Lahore', 'lahore'),
  karachiClan('Karachi', 'karachi'),
  islamabad('Islamabad', 'islamabad'),
  thaiBliss('Multan', 'multan'),
  faisalabad('Faisalabad', 'faisalabad'),
  peshawar('Peshawar', 'peshawar'),
  quetta('Quetta', 'quetta'),
  gujranwala('Gujranwala', 'gujranwala'),
  sialkot('Sialkot', 'sialkot'),
  hyderabad('Hyderabad', 'hyderabad');

  const TableRoom(this.cityName, this.artwork);
  final String cityName;
  final String artwork;
}

extension TableRoomDetails on TableRoom {
  String get title => cityName.toUpperCase();
  String get subtitle => switch (this) {
        TableRoom.oldLahore => 'OYE, PATTA CHAK!',
        TableRoom.karachiClan => 'BOSS, CHAAL CHALO!',
        TableRoom.thaiBliss => 'SOHAN MEETHA, CHAAL TEEKHI!',
        TableRoom.islamabad => 'CHILL SCENE, TEZ CHAAL!',
        TableRoom.faisalabad => 'JUGAT BHI, JEET BHI!',
        TableRoom.peshawar => 'CHAI PIYO, CHAAL CHALO!',
        TableRoom.quetta => 'KARAK CHAI, KARAK CHAAL!',
        TableRoom.gujranwala => 'PEHLWAN WALI CHAAL!',
        TableRoom.sialkot => 'CHAAL KA GOAL KAR!',
        TableRoom.hyderabad => 'SAEEN, PATTA CHALO!',
      };
  bool get locked => false;
  String get sceneAsset => 'assets/images/cities/scenes/$artwork.jpg';
  String get stageSceneAsset =>
      'assets/images/cities/scenes/${artwork}_stage.jpg';
  String get cardBackAsset => 'assets/images/cities/card_backs/$artwork.png';
  static TableRoom? forCity(String? city) {
    for (final room in TableRoom.values) {
      if (room.artwork == city?.toLowerCase()) return room;
    }
    return null;
  }

  String get imageAsset => tableAsset();
  String tableAsset({bool advanced = false}) =>
      'assets/images/cities/game_tables/$artwork${advanced ? '2' : ''}.jpg';
  String backgroundAsset({required bool portrait, bool dark = false}) =>
      'assets/images/cities/${artwork}_${portrait ? (dark ? "portrait_dark" : "portrait") : "landscape"}.png';
}
