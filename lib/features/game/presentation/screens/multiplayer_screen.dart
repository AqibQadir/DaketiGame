import '../../data/saved_room_setups.dart';
import 'package:flutter/material.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/account_required_screen.dart';
import '../../../auth/presentation/controllers/guest_name_provider.dart';
import '../widgets/room_code_input.dart';
import '../widgets/room_city_picker.dart';
import '../controllers/custom_room_details.dart';
import '../../../tables/domain/table_room.dart';
import '../../../tables/domain/city_progression.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_alert.dart';
import '../../../../core/widgets/game_button.dart';
import '../../../../core/widgets/game_close_button.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/game_viewport.dart';
import '../../../friends/presentation/friends_screen.dart';
import '../controllers/game_controller.dart';
import '../../domain/models/daketi_game.dart';

class MultiplayerScreen extends ConsumerStatefulWidget {
  const MultiplayerScreen({
    super.key,
    this.initialPlayerName = '',
  });

  final String initialPlayerName;

  @override
  ConsumerState<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends ConsumerState<MultiplayerScreen> {
  final codeController = TextEditingController();
  final roomNameController = TextEditingController();
  final roomForm = GlobalKey<FormState>();
  TableRoom? roomCity;
  int maxPlayers = 4;
  String stageId = 'silver';

  String get playerName => (ref.read(authControllerProvider).user?.name ??
          (widget.initialPlayerName.trim().isNotEmpty
              ? widget.initialPlayerName
              : null) ??
          ref.read(guestNameProvider) ??
          '')
      .trim();

  bool _identityPending = false;
  bool _savingSetup = false;

  Future<void> saveSetup() async {
    if (_savingSetup || !(roomForm.currentState?.validate() ?? false)) return;
    final accountId = ref.read(authControllerProvider).user?.id;
    if (roomCity == null || accountId == null) {
      _message('Select a city and load your profile before saving.');
      return;
    }
    setState(() => _savingSetup = true);
    try {
      await ref.read(savedRoomSetupsStorageProvider).save(
          accountId,
          SavedRoomSetup(
              name: roomNameController.text.trim(),
              city: roomCity!,
              stage: stageId,
              players: maxPlayers));
      ref.invalidate(savedRoomSetupsProvider(accountId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Room setup saved on this device')));
      }
    } catch (_) {
      if (mounted) _message('Could not save this setup. Please try again.');
    } finally {
      if (mounted) setState(() => _savingSetup = false);
    }
  }

  Future<void> deleteSetup(String accountId, SavedRoomSetup setup) async {
    if (_savingSetup) return;
    setState(() => _savingSetup = true);
    try {
      await ref
          .read(savedRoomSetupsStorageProvider)
          .remove(accountId, setup.name);
      ref.invalidate(savedRoomSetupsProvider(accountId));
    } catch (_) {
      if (mounted) _message('Could not remove this setup. Please try again.');
    } finally {
      if (mounted) setState(() => _savingSetup = false);
    }
  }

  Future<bool> ensureIdentity() async {
    if (playerName.isNotEmpty) return true;
    if (_identityPending) return false;
    _identityPending = true;
    try {
      await Navigator.pushNamed(context, AppRoutes.guestName,
          arguments: AppRoutes.multiplayer);
      return mounted && playerName.isNotEmpty;
    } finally {
      _identityPending = false;
    }
  }

  @override
  void dispose() {
    codeController.dispose();
    roomNameController.dispose();
    super.dispose();
  }

  Future<void> createRoom() async {
    if (ref.read(gameControllerProvider).isLoading) return;
    if (!(roomForm.currentState?.validate() ?? false)) return;
    if (roomCity == null) {
      _message('Please select a city for your room.');
      return;
    }
    if (!await ensureIdentity() || !mounted) return;
    final progress = ref.read(cityProgressionProvider).asData?.value;
    final stage = progress?.city(roomCity!.artwork)?.stage(stageId);
    if (stage == null || !stage.unlocked) {
      _message('This stage is locked or its progress has not loaded.');
      return;
    }
    if (progress!.available < stage.stake) {
      _message(
          'You need ${stage.stake - progress.available} more available coins. Complete daily missions to earn coins.');
      return;
    }
    final name = playerName;
    final success = await ref
        .read(gameControllerProvider.notifier)
        .createMultiplayerRoom(
            playerName: name,
            maxPlayers: maxPlayers,
            city: roomCity!.artwork,
            stage: stageId);
    if (mounted) ref.invalidate(cityProgressionProvider);
    if (mounted && success) {
      final gameId = ref.read(gameControllerProvider).gameId;
      if (gameId != null) {
        ref.read(customRoomDetailsProvider.notifier).state = CustomRoomDetails(
            gameId: gameId,
            name: roomNameController.text.trim(),
            city: roomCity!);
      }
    }
    if (mounted) _finish(success);
  }

  Future<void> joinRoom() async {
    if (ref.read(gameControllerProvider).isLoading) return;
    if (!await ensureIdentity() || !mounted) return;
    final name = playerName;
    final code = codeController.text.trim();
    if (name.isEmpty || !RegExp(r'^\d{4}$').hasMatch(code)) {
      _message('Enter a four-digit room code.');
      return;
    }
    final success = await ref
        .read(gameControllerProvider.notifier)
        .joinExistingGame(gameId: code, playerName: name);
    if (mounted) _finish(success);
  }

  void _finish(bool success) {
    if (success) {
      final status = ref.read(gameControllerProvider).game?.status;
      Navigator.pushReplacementNamed(
          context,
          status == DaketiGameStatus.playing
              ? AppRoutes.game
              : status == DaketiGameStatus.finished
                  ? AppRoutes.results
                  : AppRoutes.waitingRoom);
    } else {
      _message(
        ref.read(gameControllerProvider).error ?? 'Unable to join the room.',
      );
    }
  }

  void _message(String value) {
    showGameAlert(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    if (auth.isRestoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isAuthenticated) return const AccountRequiredScreen();
    final accountId = auth.user?.id;
    final setups = accountId == null
        ? null
        : ref.watch(savedRoomSetupsProvider(accountId));
    final progression = ref.watch(cityProgressionProvider);
    final city = progression.asData?.value.city(roomCity?.artwork ?? '');
    final selectedStage = city?.stage(stageId);
    final canCreate = selectedStage != null &&
        selectedStage.unlocked &&
        (progression.asData?.value.available ?? 0) >= selectedStage.stake;
    final loading = ref.watch(gameControllerProvider).isLoading;
    return Scaffold(
      body: GameBackground(
        child: GameViewport(
          child: Stack(children: [
            Positioned(
                left: 12,
                top: 10,
                child: GameCloseButton(onTap: Navigator.of(context).pop)),
            const Positioned(
                left: 62,
                top: 18,
                child: Text('FRIENDS & CUSTOM ROOM',
                    style: TextStyle(
                        fontFamily: 'Dirty Brush',
                        fontSize: 24,
                        color: Colors.white))),
            Positioned(
              left: 10,
              right: 10,
              top: 54,
              bottom: 10,
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                        child: GlassPanel(
                      padding: const EdgeInsets.all(12),
                      child: SingleChildScrollView(
                          child: Form(
                              key: roomForm,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(children: [
                                    const Expanded(
                                        child: Text('CUSTOM ROOM',
                                            style: TextStyle(
                                                fontFamily: 'Dirty Brush',
                                                fontSize: 24,
                                                color: Color(0xFFFFA340)))),
                                    GameButton(
                                        text: 'Create room',
                                        isLoading: loading,
                                        width: 126,
                                        fontSize: 14,
                                        onTap: loading || !canCreate
                                            ? null
                                            : createRoom),
                                  ]),
                                  const SizedBox(height: 12),
                                  if (setups != null)
                                    setups.when(
                                      loading: () => const SizedBox.shrink(),
                                      error: (_, __) => TextButton(
                                          onPressed: () => ref.invalidate(
                                              savedRoomSetupsProvider(
                                                  accountId!)),
                                          child:
                                              const Text('Retry saved setups')),
                                      data: (rooms) => rooms.isEmpty
                                          ? const SizedBox.shrink()
                                          : ExpansionTile(
                                              tilePadding: EdgeInsets.zero,
                                              title: Text(
                                                  'Saved setups (${rooms.length})',
                                                  style: const TextStyle(
                                                      fontSize: 13,
                                                      color:
                                                          Color(0xFFFFC16B))),
                                              subtitle: const Text(
                                                  'Load a setup to create a fresh room',
                                                  style:
                                                      TextStyle(fontSize: 10)),
                                              children: [
                                                  for (final setup in rooms)
                                                    ListTile(
                                                      dense: true,
                                                      contentPadding:
                                                          EdgeInsets.zero,
                                                      title: Text(setup.name,
                                                          style:
                                                              const TextStyle(
                                                                  fontSize:
                                                                      13)),
                                                      subtitle: Text(
                                                          '${setup.city.cityName} • ${setup.stage.toUpperCase()} • ${setup.players} players',
                                                          style:
                                                              const TextStyle(
                                                                  fontSize:
                                                                      10)),
                                                      onTap: loading ||
                                                              _savingSetup
                                                          ? null
                                                          : () => setState(() {
                                                                roomNameController
                                                                        .text =
                                                                    setup.name;
                                                                roomCity =
                                                                    setup.city;
                                                                stageId =
                                                                    setup.stage;
                                                                maxPlayers =
                                                                    setup
                                                                        .players;
                                                              }),
                                                      trailing: IconButton(
                                                          tooltip:
                                                              'Delete saved setup',
                                                          onPressed: loading ||
                                                                  _savingSetup
                                                              ? null
                                                              : () =>
                                                                  deleteSetup(
                                                                      accountId!,
                                                                      setup),
                                                          icon: const Icon(
                                                              Icons
                                                                  .delete_outline,
                                                              size: 18)),
                                                    ),
                                                ]),
                                    ),
                                  TextFormField(
                                    controller: roomNameController,
                                    enabled: !loading,
                                    maxLength: 40,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    style: const TextStyle(fontSize: 13),
                                    decoration: InputDecoration(
                                      labelText: 'Room name',
                                      hintText:
                                          'e.g. Friday night with friends',
                                      counterText: '',
                                      prefixIcon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18),
                                      filled: true,
                                      fillColor: Colors.black26,
                                      isDense: true,
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'Enter a room name.'
                                            : null,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(children: [
                                    const Icon(Icons.location_on_outlined,
                                        size: 16, color: Color(0xFFFFA340)),
                                    const SizedBox(width: 5),
                                    Expanded(
                                        child: Text(
                                            roomCity == null
                                                ? 'Select room location'
                                                : roomCity!.cityName,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.white))),
                                    const Icon(Icons.swipe,
                                        size: 15, color: Colors.white54),
                                  ]),
                                  const SizedBox(height: 8),
                                  RoomCityPicker(
                                      selected: roomCity,
                                      enabled: !loading,
                                      onChanged: (city) =>
                                          setState(() => roomCity = city)),
                                  const SizedBox(height: 12),
                                  progression.when(
                                      loading: () =>
                                          const Text('Loading coin tables…'),
                                      error: (error, _) => TextButton(
                                          onPressed: () => ref.invalidate(
                                              cityProgressionProvider),
                                          child: const Text(
                                              'Retry loading coin tables')),
                                      data: (progress) => Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                Text(
                                                    '${progress.available} coins available'),
                                                if (city != null)
                                                  DropdownButtonFormField<
                                                          String>(
                                                      key: ValueKey(
                                                          '${roomCity?.artwork}-$stageId'),
                                                      initialValue:
                                                          city.stage(stageId) ==
                                                                  null
                                                              ? null
                                                              : stageId,
                                                      decoration:
                                                          const InputDecoration(
                                                              labelText:
                                                                  'Coin table'),
                                                      isExpanded: true,
                                                      items: [
                                                        for (final stage
                                                            in city.stages)
                                                          DropdownMenuItem(
                                                              value: stage.id,
                                                              enabled: stage
                                                                      .unlocked &&
                                                                  progress.available >=
                                                                      stage
                                                                          .stake,
                                                              child: Text(
                                                                  '${stage.name} • ${stage.stake} coins${!stage.unlocked ? ' • ${stage.gamesRemaining} games to unlock' : progress.available < stage.stake ? ' • insufficient coins' : ''}',
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          11)))
                                                      ],
                                                      onChanged: loading
                                                          ? null
                                                          : (value) {
                                                              if (value !=
                                                                  null) {
                                                                setState(() =>
                                                                    stageId =
                                                                        value);
                                                              }
                                                            }),
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pushNamed(
                                                            context,
                                                            AppRoutes
                                                                .sideQuests),
                                                    child: const Text(
                                                        'Earn coins with daily missions')),
                                                const Text(
                                                    'Every player must qualify. Stakes are held when everyone is ready.',
                                                    style: TextStyle(
                                                        fontSize: 10)),
                                              ])),
                                  const SizedBox(height: 12),
                                  const Text('PLAYERS',
                                      style: TextStyle(
                                          fontSize: 11, color: Colors.white60)),
                                  const SizedBox(height: 6),
                                  Row(children: [
                                    for (final count in [2, 3, 4]) ...[
                                      if (count > 2) const SizedBox(width: 8),
                                      Expanded(
                                          child: Semantics(
                                        label: '$count players',
                                        button: true,
                                        selected: maxPlayers == count,
                                        child: InkWell(
                                          onTap: loading
                                              ? null
                                              : () => setState(
                                                  () => maxPlayers = count),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Container(
                                            height: 56,
                                            decoration: BoxDecoration(
                                                color: maxPlayers == count
                                                    ? const Color(0x332D1905)
                                                    : Colors.black26,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                    color: maxPlayers == count
                                                        ? const Color(
                                                            0xFFFF8500)
                                                        : Colors.white24,
                                                    width: maxPlayers == count
                                                        ? 2
                                                        : 1)),
                                            child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      children: List.generate(
                                                          count,
                                                          (_) => Icon(
                                                              Icons.person,
                                                              size: 16,
                                                              color: maxPlayers ==
                                                                      count
                                                                  ? const Color(
                                                                      0xFFFFAC50)
                                                                  : Colors
                                                                      .white60))),
                                                  const SizedBox(height: 6),
                                                  Text('$count PLAYERS',
                                                      style: const TextStyle(
                                                          fontSize: 10,
                                                          color: Colors.white)),
                                                ]),
                                          ),
                                        ),
                                      )),
                                    ],
                                  ]),
                                  TextButton.icon(
                                      onPressed: loading || _savingSetup
                                          ? null
                                          : saveSetup,
                                      icon: const Icon(
                                          Icons.bookmark_add_outlined,
                                          size: 18),
                                      label: Text(_savingSetup
                                          ? 'Saving…'
                                          : 'Save room setup')),
                                  const Text(
                                      'Saved on this device. Each match gets a new room code.',
                                      style: TextStyle(
                                          fontSize: 10, color: Colors.white54)),
                                  const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 10),
                                      child: Divider(
                                          height: 1, color: Colors.white24)),
                                  const Text('JOIN A ROOM',
                                      style: TextStyle(
                                          fontFamily: 'Dirty Brush',
                                          fontSize: 20)),
                                  const SizedBox(height: 6),
                                  const Text(
                                      'Enter your friend’s four-digit code.',
                                      style: TextStyle(
                                          color: Colors.white60, fontSize: 11)),
                                  const SizedBox(height: 10),
                                  Row(children: [
                                    Expanded(
                                        child: RoomCodeInput(
                                            controller: codeController,
                                            enabled: !loading,
                                            onSubmitted: (_) => joinRoom())),
                                    const SizedBox(width: 10),
                                    GameButton(
                                        text: 'Join room',
                                        isLoading: loading,
                                        width: 112,
                                        fontSize: 14,
                                        onTap: loading ? null : joinRoom),
                                  ]),
                                ],
                              ))),
                    )),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: GlassPanel(
                            padding: EdgeInsets.all(12),
                            child: FriendsScreen(embedded: true))),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}
