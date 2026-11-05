class SocialPlayer {
  const SocialPlayer({required this.id, required this.name, this.imageUrl});
  final String id, name;
  final String? imageUrl;
  factory SocialPlayer.fromJson(Map<String, dynamic> json) => SocialPlayer(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Player',
      imageUrl: json['imageUrl'] as String?);
}

class FriendRequest {
  const FriendRequest({required this.id, required this.player});
  final String id;
  final SocialPlayer player;
  factory FriendRequest.fromJson(Map<String, dynamic> json) => FriendRequest(
      id: json['requestId'] as String,
      player: SocialPlayer.fromJson(
          (json['player'] as Map).cast<String, dynamic>()));
}

class SocialInvitation {
  SocialInvitation.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        gameId = json['gameId'] as String,
        player = SocialPlayer.fromJson(
            (json['player'] as Map).cast<String, dynamic>()),
        seconds = (json['expiresInSeconds'] as num?)?.toInt() ?? 0,
        elapsed = Stopwatch()..start();
  final String id, gameId;
  final SocialPlayer player;
  final int seconds;
  final Stopwatch elapsed;
  int get remaining =>
      (seconds - elapsed.elapsed.inSeconds).clamp(0, seconds < 0 ? 0 : seconds);
}

class SocialPresence {
  SocialPresence({required this.status, required this.ttlSeconds, this.gameId})
      : elapsed = Stopwatch()..start();
  final String status;
  final String? gameId;
  final int ttlSeconds;
  final Stopwatch elapsed;
  String get current =>
      elapsed.elapsed.inSeconds >= ttlSeconds ? 'unknown' : status;
}

class PlayerRelationship {
  const PlayerRelationship(
      {required this.player, required this.status, this.requestId});
  final SocialPlayer player;
  final String status;
  final String? requestId;
  factory PlayerRelationship.fromJson(Map<String, dynamic> json) =>
      PlayerRelationship(
          player: SocialPlayer.fromJson(
              (json['player'] as Map).cast<String, dynamic>()),
          status: json['status'] as String? ?? 'none',
          requestId: json['requestId'] as String?);
}

class SocialState {
  const SocialState(
      {this.loading = false,
      this.busy = false,
      this.friends = const [],
      this.incoming = const [],
      this.outgoing = const [],
      this.invitations = const [],
      this.sentInvitations = const [],
      this.blocked = const [],
      this.presence = const {},
      this.friendsHasMore = false,
      this.blocksHasMore = false,
      this.code,
      this.error,
      this.found});
  final bool loading, busy, friendsHasMore, blocksHasMore;
  final List<SocialPlayer> friends, blocked;
  final List<FriendRequest> incoming, outgoing;
  final List<SocialInvitation> invitations, sentInvitations;
  final Map<String, SocialPresence> presence;
  final String? code, error;
  final PlayerRelationship? found;
  SocialState copyWith(
          {bool? loading,
          bool? busy,
          List<SocialPlayer>? friends,
          List<SocialPlayer>? blocked,
          List<FriendRequest>? incoming,
          List<FriendRequest>? outgoing,
          List<SocialInvitation>? invitations,
          List<SocialInvitation>? sentInvitations,
          Map<String, SocialPresence>? presence,
          bool? friendsHasMore,
          bool? blocksHasMore,
          String? code,
          Object? error = _same,
          Object? found = _same}) =>
      SocialState(
          loading: loading ?? this.loading,
          busy: busy ?? this.busy,
          friends: friends ?? this.friends,
          blocked: blocked ?? this.blocked,
          incoming: incoming ?? this.incoming,
          outgoing: outgoing ?? this.outgoing,
          invitations: invitations ?? this.invitations,
          sentInvitations: sentInvitations ?? this.sentInvitations,
          presence: presence ?? this.presence,
          friendsHasMore: friendsHasMore ?? this.friendsHasMore,
          blocksHasMore: blocksHasMore ?? this.blocksHasMore,
          code: code ?? this.code,
          error: error == _same ? this.error : error as String?,
          found: found == _same ? this.found : found as PlayerRelationship?);
}

const _same = Object();
