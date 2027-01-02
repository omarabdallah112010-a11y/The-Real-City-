# Optional Online Multiplayer — The Real City

Status: approved product/architecture specification and implementation handoff; not yet implemented or playable.

## Core product rule
- Single Player remains the default, complete, always-available mode. The player can enter and enjoy the city alone without creating an online account, joining a server, or depending on network availability.
- Online Multiplayer is an optional mode selected explicitly from the main menu. Never silently switch a solo session online.
- If online services are unavailable or the connection drops, preserve the solo mode and the player's local progress.

## Mode selection and sessions
- Main menu choices: Play Solo and Play Online.
- Solo: local world simulation and local save; no remote players or online dependency.
- Online: join a public city instance or a private invite-only session when those services are available. Show region/ping and player count before joining where practical.
- Provide leave-session and return-to-solo controls. Never erase or overwrite a solo save when leaving online.
- Keep solo and online progression clearly separated initially; define any later cross-mode progression only after anti-cheat and save-authority design is reviewed.

## Multiplayer gameplay scope
- Synchronize player avatars, appearance customizations, basic movement, animation state, emotes and safe interactions.
- Allow friends/party invitations and private sessions, with sensible session capacity and server-side validation.
- Replicate only relevant nearby entities and events; use interest management, interpolation, prediction where appropriate, and bandwidth budgets for Android/mobile networks.
- Keep traffic, NPC simulation, weather and city ambience primarily server/instance authoritative or deterministically approximated so clients see a coherent shared session without replicating every city entity.
- Support reconnect where safe, graceful timeout handling, and clear connection status.
- Do not promise a fully persistent single shared mega-server; use multiple city instances/shards if required by scale and hosting cost.

## Safety, privacy and moderation
- Use age-appropriate communication. Start with emotes and preset messages; any free-text or voice communication requires a separate moderation, reporting, blocking, parental-safety and privacy review before release.
- Provide mute, block, report, and leave-session controls that are easy to find.
- Do not expose real-world addresses, phone numbers, precise device location, or other private account information to players.
- Use display names/avatars rather than exposing account identifiers. Add rate limits and abuse prevention.
- Do not allow user-created content or uploads in multiplayer until moderation and storage controls exist.

## Technical architecture
- Define a transport abstraction so solo gameplay does not depend on networking code being active.
- Evaluate Godot 4.3 multiplayer APIs and a suitable authoritative server/relay deployment. Do not select a production hosting provider or claim scalability until latency, bandwidth, security and operating cost are measured.
- Server-authoritative validation for movement bounds, inventory/economy transactions, ownership, rewards and session membership; clients must not be trusted to award currency/items or alter authoritative state.
- Use authenticated session tokens, encrypted transport where supported by the selected deployment, server-side input validation, rate limiting, replay protection for sensitive actions, and version compatibility checks.
- Keep online services modular: authentication/session, matchmaking/rooms, replication, moderation/reporting, persistence, telemetry and graceful fallback.
- Set initial target session size only after profiling representative Android devices and network conditions. Begin with a small test cohort and expand based on measured results.

## Saves and economy
- Solo saves remain locally available and must not be invalidated by online outages.
- Online state is stored separately and validated by the authoritative service.
- Do not permit duplication or transfer exploits between solo and online inventories. Initially keep economies/inventories separate unless a secure migration/authority model is proven.
- Purchases/rewards and player-owned vehicles/items require server-side transaction IDs, idempotency and audit history before online enablement.

## Acceptance tests
- Launch and play solo with airplane mode/network disabled; verify core city gameplay and local save/load remain functional.
- Enter online only after explicit selection; join/leave sessions without corrupting solo saves.
- Verify two or more test clients see consistent player positions, appearances, animations and emotes under latency and packet loss.
- Test reconnect, timeout, server restart, version mismatch, full room and service outage paths.
- Verify server rejects invalid movement/state and duplicate reward/transaction requests.
- Test block/report/mute and privacy controls before enabling any player-to-player communication beyond preset emotes/messages.
- Measure CPU, memory, bandwidth, battery and frame time on representative Android hardware. Do not claim a player capacity or stable FPS before measurement.

## Implementation ownership and boundary
- Instinct: own multiplayer transport/session architecture, server-authoritative gameplay, matchmaking/rooms, replication, reconnect, persistence boundaries and Android/network performance.
- ChatGPT: own player-facing mode UX, safe interaction catalogue, avatar/appearance replication data contract and visual presentation specs; coordinate before touching runtime files owned by Instinct.
- Inspect latest main and current save/player/network architecture before implementation. Do not modify protected scripts/main.gd or scenes/main.tscn without a reviewed diff and Omar's explicit approval.
- No multiplayer server, lobby, networking code, online save, or playable online mode is claimed by this document.