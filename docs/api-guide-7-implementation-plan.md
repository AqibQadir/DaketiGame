# API guide 7 integration

Source: FLUTTER_API_GUIDE (7).md, last verified by the backend team on 2 November 2026.
Implementation started on 3 November 2026.

## Phase 1 implemented

- Parse account coins and profile image URLs from all existing user responses.
- Replace the fixed signed-in 500-coin allowance with the wallet's available balance, falling back to the account response while loading. A missing balance displays a dash; an existing account with zero coins displays zero. Guest allowances are unchanged.
- Open the wallet by tapping the coin counter on Home or in the tables header. Show total, available and reserved balances, the active match, signed transactions, refresh and transaction pagination.
- Replace sample quests with daily missions from GET /api/missions. Titles, descriptions, targets, progress, payouts and claim eligibility are server controlled.
- Claim through POST /api/missions/:key/claim and replace the mission screen from that response. Only credited=true announces a reward. An already-claimed retry stays quiet.
- Count down using the server-provided reset interval and a monotonic elapsed timer. Refresh on daily rollover and app resume; a failed rollover refresh has a 30-second retry interval.
- Scope requests to the account token; discard responses from disposed mission controllers. A 401 expires only the session whose token made that request.
- Refresh wallet data after claims, profile balance changes, app resume and completed games. Completed games also invalidate mission progress.
- Preserve structured REST error codes for subsequent staking and invitation integration.

No client-side crediting or coin arithmetic is used for payouts. No weekly reward API is documented in guide 7, so the earlier proposed weekly 500-coin claim is not implemented.

## Phase 2 implemented city progression and staked room entry

- Read GET /api/progression/cities once for the city and stage screens. Show server names, stakes, city-specific games completed, unlock thresholds, and games remaining.
- Gate coin-table entry using server unlocked flags and available coins, rather than total balance or static tier locks. Refresh after reward claims, match start/completion, profile balance changes and app resume.
- Tapping an eligible stage asks for two, three or four human seats, creates the staked room with bearer authentication plus stable city and stage IDs, then opens the shared-code waiting room. The guide has no matchmaking endpoint, so the UI does not simulate automatic matching.
- Custom rooms now select a coin stage and send both city and stage to the backend. Locked and unaffordable choices are disabled; the server rechecks entry and reserves stakes only at match start. The room name remains host-side presentation metadata because the guide has no shared room-name field.
- Guests cannot enter coin tables. Every city has a separate Free AI Practice action with explicit no-stake wording; existing solo difficulty behavior is preserved.
- Persist city, stage and entry fee from game snapshots. The waiting room displays the actual stage name, per-player stake and full-capacity pot.
- Subscribe to game_start_failed. Clear only the named players’ ready flags, distinguish another active match from a shortfall, and preserve the failure against an older Ready acknowledgement. A late acknowledgement cannot clear loading during a newer retry.
- Preserve structured REST and socket refusal codes, including socket reason values. Existing seat recovery and leading-zero room codes are retained.

Phase 2 verification: 230 tests passed in the full regression run. The only four failures are the same pre-existing navigation failures established in Phase 1. Static analysis has no errors or warnings; three existing const-style suggestions remain. Real authenticated multi-device staking has not been exercised, and no production build or deployment was performed.

## Phase 3 implemented opening cards and match settlement

- Parse opening rounds, server card ranks, starter ID and reveal duration. Reveal each round together and show subsequent cards only for tied players. Use the existing card artwork and server-selected starter; no client shuffle or tie-breaking logic is used.
- Respect the remaining server opening window rather than adding the old cosmetic deal animation after it. Modern game timers use the server turn limit and timestamp; legacy snapshots without opening metadata retain their existing timer fallback. Do not submit an action before the opening window ends.
- Rejoining skips the reveal. The match menu can show the stored opening cards without rerunning the draw.
- Track server reconnect deadlines for multiple disconnected players. At zero, show that the server decision is pending. Only player_forfeited and game_over determine outcomes. Remove deadlines after reclaim or forfeit; keep disconnected-player status when a deadline is unavailable.
- Parse player forfeit, disconnected-at and account identity fields. A forfeited player cannot take actions and sees a persistent no-city-progress notice. A saved forfeited seat is not offered for recovery.
- Warn before leaving a coin match and retain the saved seat token so the user can rejoin during the server grace window. Free-game explicit leave still clears recovery data.
- Store settlement from game_over. Distinguish full pot and local signed net change, draws with all/partial/zero bonus payments, and no-winner refunds. A terminal settlement disables gameplay even without a winner ID or final snapshot. No client-side wallet credit is performed.
- Refresh the wallet when it opens, even if Home is retaining a cached balance, so settlements missed while disconnected can be reconciled.
- Show a direct wallet link from results and rank the actual forfeit winner first even if another player has more card points. Free matches do not show fabricated zero-coin settlement rows.

Phase 3 verification: 246 tests passed in the full regression run, with only the four previously established navigation failures. Final focused recovery, opening, settlement and terminal-state checks also passed. Result layouts were checked at 844 by 390 and 568 by 320. Static analysis has no errors or warnings and retains three existing const-style suggestions. Real authenticated multi-device matches still require end-to-end validation.

### Backend response limitations

The documented draw settlement reports how many bonuses were paid, without identifying recipients. A partial payout therefore shows the aggregate and directs the player to their wallet; it does not claim a personal bonus or personal cap without evidence. A recipient-specific field would allow a more precise result message.

Live disconnect events contain absolute reconnect deadlines, but the documented game snapshot contains disconnectedAt without the configured grace or deadline. A player joining after that event sees disconnected status rather than an invented countdown. Include reconnectDeadline per disconnected seat in snapshots to restore exact countdowns after cold starts.

## Phase 4 implemented friends invitations and moderation

- Replace demo friends and requests with authenticated backend lists, pagination, incoming acceptance/decline, outgoing cancellation and friendship removal. Find players through share codes and authenticated account IDs from completed matches.
- Maintain a separate account-scoped social socket, identify with the JWT on every connection, verify the acknowledged account ID, and disconnect on logout/account disposal. Social events reconcile through REST without surfacing decline notifications. Presence updates expire using the server TTL.
- Show incoming and sent room invitations with monotonic server remaining-time countdowns, cancellation and decline. Acceptance obtains the unchanged string room code and then invokes the existing authenticated socket join; expired cards cannot submit. Room-full and other join refusals remain visible without navigating into a failed room.
- Add an Invite friends action to waiting rooms and a Home indicator for incoming requests/live invitations. Route opened social pushes to the relevant tab after reconciliation; ignore expired invitation pushes and avoid navigating over an active game screen. Refresh after app resume.
- Add block/unblock lists and player actions using account IDs rather than socket IDs. Blocking refreshes relationships/invitations and communicates removal; unblocking does not restore them. Keep server privacy wording intact.
- Build report forms from server-provided reasons and length limits, send optional match context, and show the returned reference/message, including duplicate reports. No moderation result is promised.
- Ignore responses after account disposal and reject actions started from an obsolete account controller. Confirm destructive relationship actions and check the account again after the confirmation dialog.

Phase 4 verification: 255 tests passed in the full regression run, with only the four previously established navigation failures. Focused tests cover real REST request shapes with HTTP mocks, idempotent actions, invitation expiry, leading-zero room codes, report references, reconnect identity, stale account responses and friend lookup layouts at 844 by 390 and 568 by 320. Room setup regression tests pass with the new share-code UI. Static analysis has no errors or warnings and retains the three existing const-style suggestions. Live authenticated multi-device invitation/push delivery and moderation flows have not been exercised.

## Phase 5A implemented profile photos and score sources

- Add gallery photo selection to the Profile avatar. Read server avatar limits, resize photos to at most 512 pixels on the longest side with JPEG quality 85, retain aspect ratio, and validate resized upload size before sending exactly one multipart `image` field. Decode and resize away from the UI thread on native platforms; reject unsupported bytes and excessively large source dimensions.
- Apply the full returned account object after upload/removal without an extra profile request, preserving match history and score statistics. Guard the originating token and account identity; a photo chosen after sign-out cannot be uploaded into a later session.
- Show upload progress, cancellation, retryable failures and removal; update Home and Profile from the returned immutable image URL. Failed or deleted URLs fall back to existing avatar artwork. Friends already display the image URLs returned by the social API.
- Configure iOS photo library usage text, desktop file picker registrations and macOS user-selected read access/network entitlement. The picker requests gallery access only.
- Parse `card_score` and `bonus_points` independently of `total_score`. Profile shows both sources while retaining the combined Worth total and card-game-only match counts.

Phase 5A verification: 261 tests passed in the full regression run, with only the four previously established navigation failures. Photo-specific coverage includes multipart field count, upload/removal responses, resizing and rejected file bytes, session changes during selection, score parsing and layouts at 844 by 390 and 568 by 320. Static analysis has no errors or warnings; three pre-existing const suggestions remain. Physical-device gallery permissions, authenticated uploads and native release builds have not been exercised.

## Phase 5B implemented Bonus Runner

- Open an authenticated server run before gameplay. Persist its ID and returned rules before enabling movement. Prevent concurrent starts and handle a server-resumed run as unfinished rather than silently resetting its progress.
- Keep guest gameplay as practice with no API submissions or account credits. Collected run coins are distinct from the account coin wallet; the server converts them to bonus points under the returned economy rules.
- Track active simulation time, distance, collected coins and run score locally. Pauses/background time do not increase the submitted gameplay duration. Finish either on collision or through Finish run in the pause panel.
- Persist the exact completion submission before sending it. On a lost response, preserve it for an explicit idempotent retry or read the stored server result. Reopening the runner reconciles saved IDs through the recovery endpoint and checks the account's active run fallback. Active runs without recoverable gameplay offer check/abandon instead of invented progress.
- Treat 404/410 runs as unavailable and 422 validation refusals as terminal for the saved values. Never automatically retry a validation failure. Keep pending ambiguous completions out of the abandon path.
- Show server rules, daily remaining allowance, confirmed awards, stored results, too-short outcomes and cap reductions. Refresh account statistics after settlement and invalidate the leaderboard when the combined account total changes. No client-side wallet or points credit is performed.
- Scope saved runs by account ID and requests by token, discard disposed-account responses, and expire only the token that received a 401. Sign-out resets the local play screen.
- Add Bonus Run and Run history to Profile options. History lists up to 20 finished runs separately from card matches. Check phone layouts at 844 by 390 and 568 by 320.

Phase 5B verification: 273 tests passed in the full regression run, with only the four previously established navigation failures. New coverage includes lost responses after server credit, restart recovery, identical safe retries, validation refusals, unfinished/missing runs, guest/account separation, stale in-flight requests, authenticated screen settlement and run history. Static analysis has no errors or warnings and retains the three pre-existing const suggestions.

### Runner contract details requiring live verification

Guide 7 describes numeric anti-cheat checks but does not specify their exact thresholds or the required runScore formula. The existing local distance simulation is retained; runScore is distanceM + collected coins * 10. Confirm that metric relationship and the existing speed/coin density with the backend before release. The client treats a 422 neutrally and does not retry those values.

The guide does not provide concrete response examples for bonus history or the bonus summary endpoint. The client accepts summary fields either at the top level or under bonus, and history rows under runs or history. An unrecognized history envelope shows a retryable error rather than a false empty list. Verify deployed response shapes in the authenticated end-to-end pass.

## Phase 5C local release validation completed

- Update legacy navigation fixtures for the current welcome form, guest entry and city cards, preserving unsaved input when tools close. Results now handles system Back and its close button consistently, resets the finished session and removes the previous game stack before returning Home.
- All 278 tests pass; no pre-existing failures remain in the suite. Static analysis reports no issues after clearing the remaining three const suggestions.
- Android release compilation passes. Add optional production signing from ignored key.properties, with a safe example. The local artifact remains QA/debug-signed and is not a store submission.
- Fix the iOS video-plugin Swift/Objective-C import failure by using project-local CocoaPods integration. Unsigned iOS device release compilation passes. No global Flutter setting or third-party cache source was changed.
- Public backend health, statistics and anonymous socket checks pass without creating a game. Both HTTPS association endpoints return 404; server-side app-link configuration is outstanding.
- Preserve existing artwork, record current bundled Firebase client configuration and document remaining distribution/device acceptance in [release validation](release-validation-2026-11-03.md).

## Remaining external acceptance

Provision production signing and publish the real association files, then exercise signed-in two-device matches, payouts/claims, invitations/moderation, avatar updates, runner validation/recovery, push delivery and account links on physical devices. The backend's exact runner metric constraints remain undocumented. These flows cannot be certified from mocked tests or successful local builds. No real account transactions or production deployment were performed by this implementation work.

## Verification and remaining limitations

Phase 1 uses HTTP mocks and widget tests; a real authenticated account has not been used to exercise server reward claims. Do not treat the mocked integration checks as production end-to-end verification.

The first full regression run passed 216 tests and found four failures in popup_close_home_test.dart and popup_navigation_test.dart. Those same four failures were reproduced against an isolated copy of HEAD before this work, confirming they predate Phase 1. Static analysis reports three existing prefer_const_constructors suggestions outside the Phase 1 changes, with no errors or warnings.

The working tree already contained city artwork and background changes. They were preserved.
