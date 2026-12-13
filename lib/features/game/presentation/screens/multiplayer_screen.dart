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
import '../../../../core/widgets/game_styled_dialog.dart';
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
  bool showRooms = false;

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

  void _showJoin(bool loading) => showDialog<void>(
        context: Navigator.of(context, rootNavigator: true).context,
        builder: (dialogContext) => GameStyledDialog(
          title: const Text('JOIN WITH CODE'),
          content: RoomCodeInput(controller: codeController, enabled: !loading),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('CANCEL')),
            TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  joinRoom();
                },
                child: const Text('JOIN ROOM'))
          ],
        ),
      );

  Widget _heading(String text) => Text(text,
      style: const TextStyle(
          fontFamily: 'Dirty Brush', fontSize: 20, color: Color(0xFFFF8500)));

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    if (auth.isRestoring)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!auth.isAuthenticated) return const AccountRequiredScreen();
    final progression = ref.watch(cityProgressionProvider);
    final progress = progression.asData?.value;
    final city = progress?.city(roomCity?.artwork ?? '');
    final selectedStage = city?.stage(stageId);
    final canCreate = selectedStage != null &&
        selectedStage.unlocked &&
        (progress?.available ?? 0) >= selectedStage.stake;
    final loading = ref.watch(gameControllerProvider).isLoading;
    final accountId = auth.user?.id;
    final setups = accountId == null
        ? null
        : ref.watch(savedRoomSetupsProvider(accountId));

    return Scaffold(
        body: GameBackground(
            child: GameViewport(
                child: Stack(children: [
      Positioned(
          left: 12,
          top: 10,
          child: GameCloseButton(onTap: Navigator.of(context).pop)),
      Positioned(
          right: 22,
          top: 14,
          child: Row(children: [
            Text.rich(TextSpan(
              style: const TextStyle(color: Color(0xFFFF8500)),
              children: [
                TextSpan(text: '${progress?.available ?? 0} ', style: const TextStyle(fontWeight: FontWeight.bold)),
                const TextSpan(text: 'COINS', style: TextStyle(fontFamily: 'Dirty Brush', fontSize: 19)),
              ],
            )),
            const SizedBox(width: 18),
            TextButton(
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFFF8500), textStyle: const TextStyle(fontFamily: 'Dirty Brush', fontSize: 19)),
                onPressed: () => setState(() => showRooms = !showRooms),
                child: Text(showRooms ? 'FRIENDS' : 'CREATE ROOM')), 
            TextButton(
                style: TextButton.styleFrom(foregroundColor: const Color(0xFFFF8500), textStyle: const TextStyle(fontFamily: 'Dirty Brush', fontSize: 19)),
                onPressed: () => _showJoin(loading),
                child: const Text('JOIN WITH CODE')),
          ])),
      Positioned(
        left: 34,
        right: 34,
        top: 58,
        bottom: 12,
        child: !showRooms
          ? GlassPanel(width: 776, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: const FriendsScreen(embedded: true))
          : GlassPanel(
            width: 776,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Form(
                key: roomForm,
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                          flex: 6,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _heading('SELECT LOCATION'),
                                const SizedBox(height: 6),
                                RoomCityPicker(
                                    selected: roomCity,
                                    enabled: !loading,
                                    onChanged: (value) =>
                                        setState(() => roomCity = value)),
                                const SizedBox(height: 8),
                                const Divider(color: Colors.white24),
                                _heading('TABLE'),
                                const SizedBox(height: 6),
                                Expanded(
                                    child: Row(children: [
                                  ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.asset(
                                          roomCity == null
                                              ? 'assets/images/table_bg.png'
                                              : 'assets/images/cities/game_tables/${roomCity!.artwork}.jpg',
                                          width: 125,
                                          height: 85,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox(
                                                  width: 125, height: 85))),
                                  const SizedBox(width: 14),
                                  Expanded(
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(
                                            roomCity?.cityName.toUpperCase() ??
                                                'SELECT A LOCATION',
                                            style: const TextStyle(
                                                color: Color(0xFFFFA340),
                                                fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 5),
                                        const Text(
                                            'Choose a city and coin table for your room.',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.white70)),
                                        if (setups != null)
                                          setups.when(
                                              loading: () =>
                                                  const SizedBox.shrink(),
                                              error: (_, __) =>
                                                  const SizedBox.shrink(),
                                              data: (rooms) => rooms.isEmpty
                                                  ? const SizedBox.shrink()
                                                  : DropdownButton<
                                                      SavedRoomSetup>(
                                                      isExpanded: true,
                                                      hint: const Text(
                                                          'Load saved setup',
                                                          style: TextStyle(
                                                              fontSize: 11)),
                                                      items: [
                                                        for (final setup
                                                            in rooms)
                                                          DropdownMenuItem(
                                                              value: setup,
                                                              child: Text(
                                                                  setup.name,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          11)))
                                                      ],
                                                      onChanged: loading
                                                          ? null
                                                          : (setup) {
                                                              if (setup != null)
                                                                setState(() {
                                                                  roomNameController
                                                                          .text =
                                                                      setup
                                                                          .name;
                                                                  roomCity =
                                                                      setup
                                                                          .city;
                                                                  stageId = setup
                                                                      .stage;
                                                                  maxPlayers =
                                                                      setup
                                                                          .players;
                                                                });
                                                            },
                                                    )),
                                      ])),
                                ])),
                              ])),
                      const VerticalDivider(width: 28, color: Colors.white24),
                      Expanded(
                          flex: 5,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _heading('ROOM RULES'),
                                const SizedBox(height: 4),
                                Row(children: [
                                  const Expanded(
                                      child: Text('PLAYERS',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.white70))),
                                  for (final count in [2, 3, 4])
                                    Padding(
                                        padding: const EdgeInsets.only(left: 5),
                                        child: ChoiceChip(
                                            label: Text('$count'),
                                            selected: maxPlayers == count,
                                            visualDensity:
                                                VisualDensity.compact,
                                            onSelected: loading
                                                ? null
                                                : (_) => setState(
                                                    () => maxPlayers = count)))
                                ]),
                                if (progression.isLoading)
                                  const Text('Loading coin tables…',
                                      style: TextStyle(fontSize: 11))
                                else if (progression.hasError)
                                  TextButton(
                                      onPressed: () => ref
                                          .invalidate(cityProgressionProvider),
                                      child: const Text(
                                          'Retry loading coin tables'))
                                else
                                  DropdownButtonFormField<String>(
                                      key: ValueKey(
                                          '${roomCity?.artwork}-$stageId'),
                                      initialValue: city?.stage(stageId) == null
                                          ? null
                                          : stageId,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                          labelText: 'Coin table',
                                          isDense: true),
                                      items: [
                                        for (final stage
                                            in city?.stages ?? <CityStage>[])
                                          DropdownMenuItem(
                                              value: stage.id,
                                              enabled: stage.unlocked &&
                                                  (progress?.available ?? 0) >=
                                                      stage.stake,
                                              child: Text(
                                                  '${stage.name} • ${stage.stake} coins${!stage.unlocked ? ' • ${stage.gamesRemaining} games to unlock' : (progress?.available ?? 0) < stage.stake ? ' • insufficient coins' : ''}',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 11)))
                                      ],
                                      onChanged: loading
                                          ? null
                                          : (value) {
                                              if (value != null)
                                                setState(() => stageId = value);
                                            }),
                                const SizedBox(height: 8),
                                _heading('ROOM NAME'),
                                TextFormField(
                                    controller: roomNameController,
                                    enabled: !loading,
                                    maxLength: 40,
                                    style: const TextStyle(fontSize: 12),
                                    decoration: const InputDecoration(
                                        hintText: 'Name your room',
                                        counterText: '',
                                        isDense: true),
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'Enter a room name.'
                                            : null),
                                const Spacer(),
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      IconButton(
                                          tooltip: 'Save room setup',
                                          onPressed: loading || _savingSetup
                                              ? null
                                              : saveSetup,
                                          icon: const Icon(
                                              Icons.bookmark_add_outlined,
                                              color: Color(0xFFFFA340))),
                                      GameButton(
                                          text: 'Create',
                                          width: 130,
                                          fontSize: 18,
                                          isLoading: loading,
                                          onTap: loading || !canCreate
                                              ? null
                                              : createRoom),
                                    ]),
                              ])),
                    ]))),
      ),
    ]))));
  }
}
