# Guide 8 integration — 18 November 2026

Compared the supplied guide 8 against guide 7 and the app. Server-returned balances, thresholds, ranks, and names remain authoritative.

## Implemented

- Solo creation sends the chosen city and stage. Signed-in city AI games now count towards city unlocks. No direct account-wallet stake or winnings for AI. Two AI opponents remain fixed as requested.
- All practice stages are playable without coin-table locks. Coin multiplayer retains backend unlock/affordability checks. ADDA/MEHFIL send beginner; NAWABI/BAAZI send master. BAAZI fallback threshold is 50; real thresholds come from progression API.
- City counters parse completed, staked and practice totals; city cards again say CITY GAMES. Coin-table cards/previews show remaining games. Practice cards show progress towards their corresponding coin table.
- Guest session credential stored separately in secure storage; POST/GET /api/guest, private X-Guest-Session header, guest_balance event, refresh after game completion. Guest and account credentials never coexist in join_game payloads; account token takes priority. Resume/rejoin paths include guest credentials too.
- Home guest coins use server values, not the former static 200. Guests are told their coins transfer at signup but their games are not saved. No local calculation of payouts.
- Email signup sends an existing guest credential, parses guestCoins and displays transfer confirmation. user.coins already includes the transfer; never adds it twice. Successful signup clears the guest credential. Existing-account login does not bank a guest allowance.
- Player level parsed from auth/me and leaderboard. Profile shows badge, progress and next-rank points, handling top-rank null fields. Home shows level and lifetime points. Public ladder fetched and cached for app lifetime without hardcoded names.
- Existing missions, token-authenticated joins, rewards, and Facebook needsEmail handling remain in use.

## Guide contradictions

The revised solo/progression sections explicitly say signed-in city practice counts; an old AI example table still says no city progress. Implemented the revised contract. Guest signup examples assume a 1,000 signup award, while an older defaults section differs: the client uses server user.coins and guestCoins, without calculating the signup award.

## Verification

- Full existing regression suite passed after updates to changed product expectations.
- New contract tests: guest secure-credential flow, header use and server balances; guest signup transfer without double credit; solo city/stage/two-opponent request; server-defined level names/top-level null fields; real local WebSocket credential exclusivity.
- Live public health and levels endpoints returned HTTP 200.
- Live anonymous guest create/read returned 250 coins, 50 per win, cap 1,000.
- Live anonymous solo creation with Karachi/gold/two AI returned beginner and countsTowardUnlock=true. No account joined or was charged.

## Device/backend acceptance still required

On a test device: finish a guest match and observe guest_balance, then sign up and confirm transfer once; finish signed-in city AI games and verify backend city totals and mission progress. Complete authenticated multiplayer and verify stakes/unlocks. These account-changing live flows were not performed against a real user account.

Facebook Meta console tester membership, public app ID/client token, and registered Android key hashes remain external configuration. Guide 8 does not add WhatsApp login. No Unready backend API is documented in guide 8, so the waiting room remains one-way Ready.
