# Fill empty multiplayer seats with AI

The current API guide defines multiplayer rooms as human-only and exposes no operation to add AI to an existing room. The Flutter client cannot add a seat or start a server-authoritative game on its own.

## Requested behavior

In a waiting room, a player can request that all currently empty seats be filled with AI. For example, in a four-seat room with three humans, one AI joins. Existing humans and their seats stay in the same room. The game starts when the room is full and all human players have indicated Ready; AI seats should be ready automatically. A request made after the room fills or the game starts must not add extra players.

## Backend contract needed

Add an authenticated Socket.io operation for filling the vacant seats in a waiting room. Define who may invoke it (preferably the room creator), the request and acknowledgement payloads, error codes, AI difficulty, and the room update event. Perform the seat fill and start checks atomically against concurrent joins and requests. Broadcast the authoritative game state to every participant. Preserve reconnect and game-result behavior for human seats.

For coin tables, define explicitly whether AI filling is permitted and how entry fees, pot, settlement, progression and forfeits work. Until those rules are supplied, coin rooms must not expose an active AI-fill action. Free rooms also need the new server operation before the client can perform this action.

Once the contract is available, add a waiting-room button, prevent duplicate requests while pending, handle server errors, and navigate only when the server announces that the game started. Cover partially filled rooms, races with a human joining, readiness, disconnects, and the coin-table policy.
