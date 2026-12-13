import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/game_background.dart';
import '../../../core/widgets/game_alert.dart';
import '../domain/friends_controller.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../auth/presentation/widgets/account_required_screen.dart';
import '../../game/presentation/controllers/game_controller.dart';
import '../../game/domain/models/daketi_game.dart';
import 'widgets/player_actions.dart';

enum FriendsTab { friends, find, requests, invitations, blocked }

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen(
      {super.key, this.initialTab = FriendsTab.friends, this.embedded = false});
  final bool embedded;
  final FriendsTab initialTab;
  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen>
    with WidgetsBindingObserver {
  late FriendsTab tab = widget.initialTab;
  final search = TextEditingController();
  Timer? _timer;
  bool _working = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authControllerProvider).isAuthenticated) {
        ref.read(friendsProvider.notifier).refresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(authControllerProvider).isAuthenticated) {
      ref.read(friendsProvider.notifier).reconnect();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    search.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> run(Future<String?> Function() action) async {
    if (_working) return;
    final token = ref.read(authControllerProvider).token;
    setState(() => _working = true);
    try {
      final message = await action();
      if (mounted &&
          ref.read(authControllerProvider).token == token &&
          message != null &&
          message.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted && ref.read(authControllerProvider).token == token) {
        showGameAlert(context, '$error');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _acceptInvitation(SocialInvitation invitation) async {
    final session = ref.read(gameControllerProvider);
    if (session.game != null &&
        session.game!.status != DaketiGameStatus.finished &&
        session.gameId != invitation.gameId) {
      showGameAlert(context,
          'Leave your current room before joining another invitation.');
      return;
    }
    final token = ref.read(authControllerProvider).token;
    await run(() async {
      final gameId =
          await ref.read(friendsProvider.notifier).acceptInvitation(invitation);
      if (!mounted || ref.read(authControllerProvider).token != token) {
        return null;
      }
      final name = ref.read(authControllerProvider).user?.name;
      if (name == null || name.isEmpty) {
        throw Exception('Load your profile before joining.');
      }
      final success = await ref
          .read(gameControllerProvider.notifier)
          .joinExistingGame(gameId: gameId, playerName: name);
      if (!mounted || ref.read(authControllerProvider).token != token) {
        return null;
      }
      if (!success) {
        throw Exception(ref.read(gameControllerProvider).error ??
            'Unable to enter this room.');
      }
      final status = ref.read(gameControllerProvider).game?.status;
      Navigator.pushNamed(
          context,
          status == DaketiGameStatus.playing
              ? AppRoutes.game
              : status == DaketiGameStatus.finished
                  ? AppRoutes.results
                  : AppRoutes.waitingRoom);
      return null;
    });
  }

  Future<void> select(FriendsTab value) async {
    setState(() => tab = value);
    if (value == FriendsTab.blocked) {
      await run(() async {
        await ref.read(friendsProvider.notifier).loadBlocks();
        return null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    if (auth.isRestoring) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!auth.isAuthenticated) return const AccountRequiredScreen();
    final state = ref.watch(friendsProvider);
    final controller = ref.read(friendsProvider.notifier);
    final busy = _working || state.busy;
    Widget button(String text, Future<String?> Function() action) => TextButton(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFFFF8500),
          textStyle: const TextStyle(fontFamily: 'Dirty Brush', fontSize: 18)),
        onPressed: busy ? null : () => run(action), child: Text(text.toUpperCase()));
    Widget player(SocialPlayer p, {List<Widget> actions = const []}) => Card(
        key: ValueKey(p.id),
        color: const Color(0xFF211713),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6),
          side: const BorderSide(color: Color(0xFF77533A))),
        child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              CircleAvatar(
                  backgroundImage:
                      p.imageUrl == null ? null : NetworkImage(p.imageUrl!),
                  onBackgroundImageError:
                      p.imageUrl == null ? null : (_, __) {},
                  child: p.imageUrl == null ? const Icon(Icons.person) : null),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                    if (tab == FriendsTab.friends)
                      Text(_presence(state.presence[p.id]),
                          style: const TextStyle(color: Color(0xFFFFB15D), fontSize: 11)),
                  ])),
              ...actions,
              if (tab != FriendsTab.blocked)
                IconButton(
                    tooltip: 'Player actions',
                    onPressed:
                        busy ? null : () => showPlayerActions(context, ref, p),
                    icon: const Icon(Icons.more_vert, color: Color(0xFFFF8500))),
            ])));
    final content = Column(children: [
      Row(children: [
        if (!widget.embedded)
          IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back)),
        const Expanded(
            child: Text('FRIENDS',
                style: TextStyle(fontFamily: 'Dirty Brush', fontSize: 24, color: Color(0xFFFF8500)))),
        IconButton(
            tooltip: 'Refresh friends',
            onPressed: busy ? null : () => controller.reconnect(),
            icon: const Icon(Icons.refresh, color: Color(0xFFFF8500))),
      ]),
      Row(children: [
            for (final entry in {
              FriendsTab.friends: 'My friends (${state.friends.length})',
              FriendsTab.find: 'Find friends',
              FriendsTab.requests: 'Requests (${state.incoming.length})',
              FriendsTab.invitations:
                  'Invitations (${state.invitations.where((i) => i.remaining > 0).length})',
              FriendsTab.blocked: 'Blocked',
            }.entries)
              Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: SizedBox(width: double.infinity, child: FittedBox(
                        fit: BoxFit.scaleDown, child: Text.rich(TextSpan(children: [
                          TextSpan(text: entry.value.toUpperCase().replaceFirst(RegExp(r' \([0-9]+\)$'), '')),
                          if (RegExp(r' \([0-9]+\)$').firstMatch(entry.value) case final count?)
                            TextSpan(text: count.group(0), style: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.bold)),
                        ])))),
                      labelStyle: const TextStyle(color: Colors.white, fontFamily: 'Dirty Brush', fontSize: 16),
                      selectedColor: const Color(0xFF8A430E),
                      backgroundColor: const Color(0xFF211713),
                      side: BorderSide(color: tab == entry.key ? const Color(0xFFFF8500) : const Color(0xFF77533A)),
                      selected: tab == entry.key,
                      onSelected: (_) => select(entry.key)),
                  )),
          ]),
      if (state.loading) const LinearProgressIndicator(),
      if (state.error != null)
        Text(state.error!,
            style: const TextStyle(color: Colors.orangeAccent),
            textAlign: TextAlign.center),
      Expanded(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 16),
              children: switch (tab) {
                FriendsTab.friends => [
                    if (state.friends.isEmpty && !state.loading)
                      const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('YOUR FRIEND LIST IS EMPTY', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold))),
                    for (final p in state.friends)
                      player(p, actions: [
                        if (ref.watch(gameControllerProvider).game?.status ==
                            DaketiGameStatus.waiting)
                          button(
                              'Invite',
                              () => controller.invite(p.id,
                                  ref.read(gameControllerProvider).gameId!)),
                      ]),
                    if (state.friendsHasMore)
                      button('Load more friends', () async {
                        await controller.loadMoreFriends();
                        return null;
                      }),
                  ],
                FriendsTab.find => [
                    const Text(
                        'FIND A FRIEND USING THEIR 8 CHARACTER SHARE CODE.',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    if (state.code != null)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('YOUR CODE: ${state.code}', style: const TextStyle(color: Color(0xFFFFB15D), fontSize: 14, fontWeight: FontWeight.bold)),
                          trailing: IconButton(
                              tooltip: 'Copy share code',
                              icon: const Icon(Icons.copy, color: Color(0xFFFF8500)),
                              onPressed: () => Clipboard.setData(
                                  ClipboardData(text: state.code!)))),
                    Row(children: [
                      Expanded(
                          child: TextField(
                              controller: search,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                              textCapitalization: TextCapitalization.characters,
                              maxLength: 8,
                              decoration: const InputDecoration(
                                  labelText: 'FRIEND SHARE CODE',
                                  labelStyle: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF77533A))),
                                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFFF8500))),
                                  counterText: ''),
                              onSubmitted: (_) => run(() async {
                                    await controller.lookup(search.text);
                                    return null;
                                  }))),
                      button('Find', () async {
                        await controller.lookup(search.text);
                        return null;
                      })
                    ]),
                    if (state.found != null)
                      player(state.found!.player, actions: [
                        switch (state.found!.status) {
                          'none' => button('Add friend',
                              () => controller.add(state.found!.player.id)),
                          'request_received' => button('Accept', () async {
                              final id = state.found!.requestId;
                              if (id != null) await controller.accept(id, playerId: state.found!.player.id);
                              return 'You are now friends';
                            }),
                          'request_sent' => button('Cancel', () async {
                              final id = state.found!.requestId;
                              if (id != null) {
                                await controller.dismissRequest(id);
                              }
                              return null;
                            }),
                          'friends' => const Text('Friends'),
                          _ => const Text('Your account'),
                        }
                      ]),
                  ],
                FriendsTab.requests => [
                    if (state.incoming.isEmpty && state.outgoing.isEmpty)
                      const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('NO PENDING REQUESTS', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold))),
                    for (final r in state.incoming)
                      player(r.player, actions: [
                        button('Accept', () async {
                          await controller.accept(r.id, playerId: r.player.id);
                          return 'You are now friends';
                        }),
                        button('Decline', () async {
                          await controller.dismissRequest(r.id);
                          return null;
                        })
                      ]),
                    for (final r in state.outgoing)
                      player(r.player, actions: [
                        const Text('Request sent'),
                        button('Cancel', () async {
                          await controller.dismissRequest(r.id);
                          return null;
                        })
                      ]),
                  ],
                FriendsTab.invitations => [
                    if (!state.invitations.any((i) => i.remaining > 0) &&
                        !state.sentInvitations.any((i) => i.remaining > 0))
                      const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('NO LIVE INVITATIONS', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold))),
                    for (final i
                        in state.invitations.where((i) => i.remaining > 0))
                      Card(
                          child: ListTile(
                              title:
                                  Text('${i.player.name} • room ${i.gameId}'),
                              subtitle: Text('Expires in ${i.remaining}s'),
                              trailing: Wrap(children: [
                                TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => _acceptInvitation(i),
                                    child: const Text('Join')),
                                button('Decline', () async {
                                  await controller.declineInvitation(i.id);
                                  return null;
                                })
                              ]))),
                    for (final i
                        in state.sentInvitations.where((i) => i.remaining > 0))
                      Card(
                          child: ListTile(
                              title: Text(
                                  'To ${i.player.name} • room ${i.gameId}'),
                              subtitle: Text('Expires in ${i.remaining}s'),
                              trailing: button('Cancel', () async {
                                await controller.cancelInvitation(i.id);
                                return null;
                              }))),
                  ],
                FriendsTab.blocked => [
                    const Text(
                        'Unblocking does not restore a friendship or invitation.'),
                    if (state.blocked.isEmpty)
                      const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('NO BLOCKED PLAYERS', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold))),
                    for (final p in state.blocked)
                      player(p, actions: [
                        button('Unblock', () async {
                          await controller.unblock(p.id);
                          return 'Player unblocked';
                        })
                      ]),
                    if (state.blocksHasMore)
                      button('Load more blocked players', () async {
                        await controller.loadBlocks(more: true);
                        return null;
                      }),
                  ],
              })),
    ]);
    if (widget.embedded) return content;
    return Scaffold(
        body: GameBackground(
            child: SafeArea(
                child: Padding(
                    padding: const EdgeInsets.all(12), child: content))));
  }

  String _presence(SocialPresence? presence) => switch (presence?.current) {
        'online' => 'Online',
        'in_game' => 'In game • room ${presence!.gameId ?? '—'}',
        'offline' => 'Offline',
        _ => 'Status unavailable'
      };
}
