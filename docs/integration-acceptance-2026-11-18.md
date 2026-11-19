# Integration acceptance — 18 November 2026

## Checks performed

- `flutter analyze`: no issues.
- `flutter test`: 296 tests passed.
- Production health, statistics, and WebSocket-only connection passed.
- A production guest solo game completed after a deliberate reconnect during an AI turn. A stale snapshot removed the reclaimed identity once; the diagnostic reclaimed the seat again and completed 36 human moves and 35 AI steps. This single successful recovery does not establish that the underlying server race is fixed.
- Both `https://game.daketi.pk/.well-known/apple-app-site-association` and `https://game.daketi.pk/.well-known/assetlinks.json` returned 404. HTTPS app links therefore still need server deployment and verification.
- Flutter detected an iOS simulator, macOS and Chrome, but no physical mobile device.

## Still required for end-to-end acceptance

- With designated test accounts and mobile devices, complete a guest game and signup transfer, signed-in city practice and mission progression, and multiplayer stake and settlement checks. Verify notification delivery and link handling on Android and iOS.
- Configure and verify Facebook using the real Meta app credentials, platform registrations and test users.
- Deploy the iOS association file and a completed Android association file using the actual distribution certificate fingerprint. Verify the production identifiers and both HTTPS endpoints.
- Investigate and fix the server-side AI/reconnect race with backend source and deployment access; repeat the diagnostic after the fix.

These checks involve external systems or account state and are not established by the local test suite. No live account or device acceptance was performed in this pass.
