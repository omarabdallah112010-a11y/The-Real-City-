# Android APK completion handoff — 2026-12-31

## Current verified baseline
- Latest inspected `main`: `2ff4b7d701899d0f5f9e3bbb49fef1b637c32005`.
- Android preset exists at `export_presets.cfg`.
- Output: `build/android/TheRealCity.apk`.
- Package: `com.therealcity.game`; display name: `The Real City`.
- ABI: arm64-v8a only.
- Version: 1.0 / version code 1.
- Signing is disabled; launcher/adaptive icon paths are empty.
- README confirms GitHub does not export the APK. Matching Godot 4.3 Android export templates and a signing setup are required.
- Do not put keystore files, passwords, signing properties, or APK build outputs in Git.

## Instinct — immediate build and integration tasks
1. Fetch latest `origin/main` before any work and inspect commits after your last local state.
2. Continue the current city streaming and seam-validation work. The latest seam commits document known blind spots: roads ending more than 1 m from a boundary are outside the current check window, and 1,502 corridor-to-area endpoints are recorded as known gaps. Do not treat the seam suite as proof of full city continuity until these are either fixed or explicitly accepted with evidence.
3. Complete the next street production slice: improve the street demo materials/asset quality, then integrate the standalone street into a streamed tile without touching protected launch files unless the required diff is presented to Omar first.
4. Run the existing Godot 4.3 headless import and targeted test scenes. Record exact commands, outputs, exit codes, test counts and failures. Separate desktop/software-renderer results from Android device measurements.
5. Inspect the current project for Android export blockers: missing templates, renderer/API incompatibilities, unsupported resources, startup errors, excessive frame time/memory, and touch controls.
6. Perform a local Android export preflight using a debug signing configuration kept outside Git. Do not generate or commit a release keystore or secrets. Report Godot version, template status, APK file size, SHA-256, and install/launch results if an actual device is available.
7. Do not mark the build release-ready until it is signed, installed and launched on a real Android device, and a short gameplay session verifies movement, camera, touch input, world streaming and save/startup behaviour.

## ChatGPT — independent work boundary
- Own the art-direction and isolated asset/documentation tasks that do not overlap Instinct's streaming, collision, NPC or launch-scene work.
- Do not edit `scripts/main.gd` or `scenes/main.tscn` without showing Omar the exact diff and receiving explicit approval.
- Do not modify NPC files while Instinct owns or is actively integrating them.
- Keep the approved Alexandria visual direction: stylized realism, varied contemporary and historic architecture in correct locations, Arabic street details, real geographic scale, and Android-ready LOD.
- The Alexandria street art-direction document is `docs/alexandria-architecture-and-street-art-direction.md`.

## Release gates
- [ ] Main scene imports and launches cleanly in Godot 4.3.
- [ ] Core player controls and camera work on desktop and Android touch.
- [ ] Streamed district loads without missing collision, severe stalls or broken seams.
- [ ] At least one representative street/district has tested visuals and collision.
- [ ] Day/night and clock do not produce runtime errors.
- [ ] No critical startup/parser/resource errors.
- [ ] Android export templates installed and export succeeds.
- [ ] APK is signed with a protected key; secrets remain outside Git.
- [ ] APK installs and launches on a real Android device.
- [ ] Gameplay smoke test and save/reload test pass on device.
- [ ] Final icon assets are approved and wired into launcher/adaptive icon fields.
- [ ] Release notes, APK size and SHA-256 are recorded before publishing.

## Important
The current project is a developing Godot source project, not a finished APK. A successful desktop test is not an Android test. A successful export is not proof of installation or gameplay correctness. Report each gate separately and continue with the next independent task rather than waiting when blocked.
