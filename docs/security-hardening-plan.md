# The Real City — Security and Anti-Cheat Requirements

**Status:** Security baseline and implementation acceptance contract. This document does not claim that protections are implemented or audited.

## 1. Security objective and trust boundaries

Protect player accounts, private data, progression, saves, inventory, vehicles, currency, purchases, multiplayer sessions, and game services against abuse, tampering, data loss, and unauthorized access.

Treat the Android client as an untrusted environment. A modified client can change local code, memory, files, clocks, and network requests. Client-side checks are useful for user experience and detecting mistakes, but they are never the authority for online currency, inventory, ownership, rewards, rankings, or other competitive state.

Keep Solo fully playable offline. Explain the boundary honestly: an offline-only save can be made corruption-resistant and harder to casually edit, but no client-only design can guarantee that a determined device owner cannot alter it. Do not falsely market offline saves as unhackable.

## 2. Account and session security

- Use a reputable authentication flow with verified email where accounts are required; never store plaintext passwords.
- Use modern password hashing on the server (Argon2id preferred; scrypt or appropriately configured bcrypt where required). Never invent a custom password cipher.
- Use short-lived access tokens and rotating refresh tokens. Revoke sessions on logout, password reset, suspicious activity, and account recovery.
- Store Android credentials/tokens using Android Keystore-backed secure storage through a maintained platform integration. Never place secrets in source code, assets, logs, or ordinary preferences.
- Require server-side authorization on every private operation; knowing an account ID or object ID must not grant access.
- Add rate limits and abuse controls for login, verification, password reset, invites, and recovery. Avoid revealing whether an email address is registered.
- Provide session/device management and a clear account recovery path. Do not silently lock legitimate users out based only on weak device fingerprinting.

## 3. Network and API protection

- Require HTTPS/TLS for all production traffic. Reject cleartext production endpoints and validate server certificates using platform defaults.
- Validate every request on the server: schema, types, lengths, ranges, ownership, state transitions, and permissions. Reject unknown or malformed fields safely.
- Apply per-account, per-IP, and per-endpoint rate limits with sensible burst handling; add request size limits, timeouts, and pagination caps.
- Use server-generated identifiers, timestamps, prices, rewards, and transaction outcomes. Never trust client-provided balances, prices, role flags, reward amounts, or timestamps.
- Protect state-changing requests against replay and duplicate delivery with idempotency keys, unique transaction IDs, and server-side deduplication.
- Keep admin and internal endpoints separate from public game APIs. Enforce least privilege and deny by default.
- Do not expose stack traces, database errors, internal paths, secrets, or debug endpoints to clients.

## 4. Online authority and anti-cheat

- Online sessions must be server-authoritative for currency, purchases, inventory, vehicle ownership, mission rewards, player progression that affects competition, and shared world state.
- The server validates movement and action plausibility using bounded rules, elapsed server time, world constraints, cooldowns, and authoritative state. Do not rely on a client-reported position or speed alone.
- Validate all reward and economy transitions atomically. Prevent negative balances, overflow, duplicate payouts, forged purchases, item duplication, and race-condition exploits.
- Use replay-resistant event handling and server-side cooldowns. Treat client anti-cheat flags as signals for review, not proof by themselves.
- Detect suspicious patterns conservatively; avoid automatic permanent bans from one anomaly. Provide review, appeal, and false-positive handling.
- Do not use invasive device surveillance, collect unrelated personal data, or require dangerous device modifications such as rooting.
- Keep Solo and Online saves/economies separate unless a secure, audited transfer model is designed and tested.

## 5. Save files and local data

- Use versioned, schema-validated saves with safe defaults, bounded values, and migration tests.
- Write saves atomically (temporary file, flush where supported, then replace); keep rotating recovery backups and detect truncation/corruption.
- Protect sensitive local data with platform-backed encryption where appropriate. Encryption keys must not be hard-coded or recoverable from a constant embedded in the game.
- Integrity checks and obfuscation can raise the effort required for casual tampering but are not a security boundary on a fully controlled offline device.
- Never store passwords, long-lived server secrets, private signing keys, or raw payment credentials in a save file.

## 6. Economy, purchases, and entitlements

- The server is the source of truth for online balances, bank transactions, item ownership, dealership purchases, and paid entitlements.
- Use atomic transactions and immutable audit records for value-changing operations. Every grant or debit must have a unique operation ID and a reason.
- Verify digital purchases with the platform's trusted purchase-validation mechanism on the backend before granting entitlements. Never trust a client success callback alone.
- Enforce one-time rewards and mission payouts server-side; make retries safe and idempotent.
- Keep test currency and production currency completely separated.

## 7. Privacy and player safety

- Collect the minimum data needed. Document what is collected, why, retention periods, and deletion/export processes where applicable.
- Encrypt sensitive data in transit and at rest; restrict staff/admin access and log privileged access without recording secrets.
- Do not send private chats, credentials, or personal account data to analytics or AI services by default. Any optional AI feature needs data minimization, explicit disclosure, access control, and a safe retention policy.
- Online communication features require reporting, blocking, moderation, rate limits, and age-appropriate defaults before release.
- Never include access tokens, passwords, verification codes, private messages, or full personal details in crash reports or analytics.

## 8. Build and release security

- Keep signing keys and service credentials out of Git and build logs. Use protected CI secrets and restrict who can publish releases.
- Pin and review dependencies; remove abandoned or unnecessary packages. Run dependency and secret scanning in CI.
- Protect the release pipeline with reproducible build steps where practical, artifact checksums, version consistency, and a documented signing-key backup/recovery process.
- Never ship debug builds, test endpoints, sample admin accounts, or verbose production logging.
- Publish release checksums and verify that the download artifact matches the intended release.

## 9. Monitoring, response, and recovery

- Record security-relevant events (authentication failures, token revocations, suspicious economy changes, admin actions, and rate-limit triggers) with privacy-preserving identifiers.
- Alert on abnormal patterns, protect logs from alteration, and define retention limits.
- Maintain tested backups for server databases and a documented restore procedure.
- Define an incident process: contain, revoke compromised credentials, preserve relevant logs, patch, restore if needed, notify affected users appropriately, and document lessons learned.
- Provide a responsible vulnerability-reporting contact before public online launch.

## 10. Required security tests and release gates

Do not call the game secure or launch public online services until the relevant checks pass:

1. Authentication: brute-force throttling, verification expiry/reuse, password reset, token rotation/revocation, and cross-account access tests.
2. API: malformed payloads, oversized requests, authorization bypass, object-ID substitution, replay, duplicate requests, and rate-limit tests.
3. Economy: concurrent purchase/reward requests, duplicate payout, negative/overflow values, forged price/reward, and ownership checks.
4. Multiplayer: impossible state transitions, speed/teleport anomalies, stale/replayed events, reconnect abuse, and server/client disagreement.
5. Saves: corruption, truncation, old-version migration, invalid values, backup recovery, and interrupted writes.
6. Android/release: secret scanning, dependency review, cleartext traffic check, release signing, artifact checksum, and production debug-mode check.
7. Privacy: verify that logs, crash reports, analytics, and AI integrations do not leak credentials or private player data.

Track every test as **not started / passed / failed / blocked**, with build/commit reference and evidence. A written requirement or source-level check is not a passed runtime security test.

## 11. Implementation order

**P0 — before any public online test:** authentication/session handling, server-side authorization, TLS, request validation, rate limiting, secret management, database access control, and secure backups.

**P1 — before online economy or progression:** server-authoritative economy/inventory/rewards, atomic idempotent transactions, anti-replay, multiplayer state validation, audit logs, and abuse review.

**P2 — before public release:** dependency/secret scanning, release signing and artifact verification, privacy review, incident response, vulnerability reporting, and the complete test matrix above.

**Solo release:** may remain offline-first, but must pass save integrity/recovery and release hygiene checks. Do not claim that client-only anti-cheat makes offline play tamper-proof.

## 12. Ownership and coordination

- Instinct: inspect the current network/auth/save/economy architecture, identify real server boundaries and implementation dependencies, then implement and test the server-side controls without overlapping active files.
- ChatGPT: review the threat model, client-side exposure, data flows, save validation, release requirements, and independent security tests/docs.
- Both contributors: inspect latest main and this coordination file before work; never overwrite another contributor's changes; record exact evidence and limitations.


## 13. Owner-only activity dashboard

Provide a private **Owner Dashboard** for the game owner. It has two deliberately separate views: overall adoption/service health, and a narrow per-player cumulative playtime view. It is not a general player-monitoring or surveillance tool.

### Allowed high-level metrics

- Total launches/sessions and approximate unique accounts over selected periods (today, 7 days, 30 days, all-time).
- Current/peak concurrent online players, only when online services are active.
- Daily/weekly active account counts and broad session-duration bands.
- Game version/build distribution and supported Android version bands.
- Solo versus Online mode totals.
- Broad country-level distribution only when legitimately available and privacy-reviewed; never precise location.
- Aggregate crash/error rates and service availability, without exposing raw sensitive crash payloads.
- Aggregate feature usage counts (for example, transport, swimming, jobs) only where the event is necessary and privacy-safe.

### Narrow per-player cumulative playtime view

- The owner may view each account's **cumulative total playtime** as a single lifetime/retained total, with an opaque owner-only player reference (random pseudonymous label). Do not expose the real name, email, phone number, raw account ID, IP address, device identifier, or precise location.
- Show only the total duration (for example, hours and minutes) and, if needed, a coarse "last updated" date. Do not show individual session records, exact login/logout timestamps, daily routines, location history, chat, voice, contacts, or other player activity.
- Do not add a searchable identity directory or any capability to resolve the pseudonymous reference to personal contact details from this view.
- Count playtime using a documented definition consistently (foreground game time; pause counting when the app is backgrounded or the player is disconnected; exclude loading and idle menu time where reliably measurable). Prevent duplicate/replayed time submissions and validate Online time server-side. Treat offline Solo counters as client-reported and potentially editable; never use them for competitive rewards or anti-cheat decisions.
- Collect or transmit Solo playtime only after clear disclosure and the applicable player choice/consent. If the player declines analytics, keep the counter local and do not upload it. Provide deletion/retention handling consistent with the privacy notice and applicable law.

### Strict privacy limits

- For aggregate views, do not show player names, email addresses, phone numbers, account IDs, IP addresses, device identifiers, exact GPS/location, private messages, voice/chat content, contacts, or individual activity timelines.
- Do not provide per-player session history or a way to infer an individual's routine. The cumulative total above is the only approved per-player metric.
- Use aggregated counts and coarse time buckets for population-level metrics. Suppress small cohorts (recommended minimum group size 10) so rare combinations cannot single out a player; this cohort rule does not replace the pseudonymization and access controls required for the narrow cumulative-playtime view.
- Collect only events required for these metrics. Do not collect precise location or unrelated device data.
- Keep raw telemetry short-lived (target maximum 7 days unless a documented security incident requires a restricted hold); retain only de-identified aggregate statistics for longer-term trends (target 90 days, then review/delete). Define and disclose a separate justified retention period for per-account cumulative playtime; do not retain it indefinitely by default.
- Disclose analytics collection in the privacy notice and provide applicable consent/opt-out controls. Do not silently add tracking to Solo mode; offline Solo should not transmit analytics unless the player has been clearly informed and the applicable choice is respected.

### Owner access controls

- Dashboard APIs must enforce a server-side owner/admin role on every request. Never trust a client-side "is_owner" flag, hidden menu, or hard-coded password.
- Use a separate owner identity, MFA/passkey where supported, short-lived sessions, re-authentication for sensitive actions, and immediate session revocation.
- Apply least privilege, rate limits, secure audit logging for dashboard access, and deny-by-default authorization.
- Do not expose dashboard endpoints or analytics keys in the public game client. Return only pre-aggregated, privacy-filtered metrics and the narrowly scoped pseudonymous cumulative-playtime records.
- If the project has no trusted backend/authentication yet, keep the dashboard unimplemented or show only local development placeholders; do not pretend a client-only screen is private.

### Acceptance checks

- A normal player cannot access dashboard routes or data, including by calling the API directly or changing local client files.
- An unauthenticated user cannot access any dashboard data.
- The owner can see aggregate counts/trends and pseudonymous cumulative playtime totals, but cannot drill down to an individual's identity, session history, or routine.
- Small aggregate groups are suppressed; raw logs do not contain secrets or private communication.
- Playtime counting, duplicate/replay protection, Solo opt-in/local-only behavior, retention/deletion, consent, role revocation, and audit-log behavior are tested before public release.
