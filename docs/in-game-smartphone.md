# In-Game Smartphone — The Real City

Status: first in-world UI foundation committed; service integrations remain pending.

## Player experience

- A touch-accessible phone button is displayed in the game HUD.
- Press P on keyboard or tap the phone button to open/close the handset.
- Esc closes the phone while it is open.
- Arabic RTL-friendly app launcher with messages, contacts, map, wallet, calendar and settings.
- Header clock reads the existing WorldClock service and updates with game time.
- Map page reports the player's live world-space coordinates; it does not pretend to provide road routing yet.
- Wallet and messaging pages explicitly report unavailable integrations rather than showing fabricated money or conversations.

## Architecture

- UI: `scripts/phone/smartphone_ui.gd`, attached as a CanvasLayer child of the player.
- Player integration: `scripts/player.gd` registers `phone_toggle` and binds P, then creates the phone layer.
- Existing WorldClock is discovered as the player's sibling at `../WorldClock`; the UI listens to `time_changed` and uses `get_time_string()`.
- UI is modular and does not change `scripts/main.gd` or `scenes/main.tscn`.

## Required next integrations

1. **NPC messaging/contacts:** connect to the actual NPC identity and dialogue/message services; persist conversations in the existing save system. Do not fabricate live NPC chats.
2. **GPS/map:** connect to the authoritative geographic projection, road graph, POI registry and route solver. Preserve real-world city distances and streamed-world coordinates.
3. **Wallet:** connect to the central economy ledger and transaction API. Never keep a second phone-only balance.
4. **Calendar/tasks:** connect to world clock, job shifts, daily missions and event scheduling.
5. **Notifications/calls:** use actual NPC/job/transport events; support quieting and unread state.
6. **Camera/gallery:** integrate with an approved in-game photo capture pipeline; no unsupported device camera access.
7. **Persistence:** save preferences, contacts, unread state and message history through the project's canonical save service.

## Acceptance checks

- Phone opens/closes by touch and P without interfering with movement controls.
- Esc closes the phone.
- Time label follows WorldClock and crosses midnight correctly.
- Map coordinates update while the player moves.
- Every unavailable backend is labelled clearly; no fake balance, route, messages or calls.
- Portrait and landscape layouts remain inside the viewport on Android.
- No phone panel appears while closed; no per-frame rebuilding of app pages.
- Godot 4.3 editor import and launch-scene runtime checks pass.
- Android touch test confirms the open button does not overlap critical movement/swim controls.

## Known limitations

The current foundation is a local UI shell. Messages, real contact records, road navigation, economy transactions, calendar/task data, calls, notifications and save persistence are not yet connected. A Godot import/runtime test and Android device test have not yet been recorded.
