# The Real City

**Project Owner & Creative Lead: Omar Abdallah**

**The Real City** is an original open-world 3D city-life game built with **Godot 4**, targeting Android first.

## Project ownership and development

**Project owner and creative lead: Omar Abdallah.** Omar directs the game's concept, product decisions, world and gameplay requirements, visual direction, priorities, and review of changes. Development is carried out through a human-led workflow: Omar makes the decisions and reviews the work, while development tools and AI agents may assist with implementation, research, and testing. Repository commit authorship remains accurate to whoever or whatever actually created each commit; this README identifies project ownership and leadership, not a claim that every line of code was typed manually by the owner.

## Current foundation
- Godot 4 project configured with the mobile-friendly GL Compatibility renderer.
- Procedurally generated starter district with roads and collision-enabled buildings.
- Third-person player prototype, camera, keyboard testing controls, and on-screen touch buttons.
- Modular scripts for future vehicles, NPCs, interiors, jobs, and streamed city districts.

## Open the project
1. Open this repository folder in Godot 4.3 or a compatible later Godot 4 release.
2. Import it as a Godot project.
3. Run the main scene at `scenes/main.tscn`.

GitHub stores the source code; it does not run the game or automatically create an Android APK.

## Roadmap
1. Playable vertical slice: movement, camera, touch controls, and one polished district.
2. Character quality: detailed 3D character, animation state machine, outfits, and interactions.
3. Vehicles: bicycle, scooter, economy and classic cars, SUVs, sports cars, and supercars.
4. Life simulation: NPC routines, jobs, economy, homes, shops, and public transport.
5. World systems: interiors, maintenance, weather, day/night, marine areas, and dynamic events.
6. Android optimization: LOD, visibility range, district streaming, and scalable graphics.

## Performance principles
The large-city vision will be built as streamed districts, not one fully loaded scene. High-detail showcase assets will have optimized game-ready versions and LODs for Android. The current prototype uses placeholder geometry and is a technical foundation, not final art quality.

## Project structure
- `scenes/` — Godot scenes.
- `scripts/` — gameplay and world logic.
## Controls and code layout
- `scripts/camera_orbit.gd` — third-person orbit camera. Drag on the touchscreen, or hold the left mouse button and drag on desktop, to orbit; pitch is clamped so the camera cannot flip under the ground.
- `scripts/mobile_controls.gd` — the on-screen buttons (forward, back, left, right, jump), anchored and laid out with containers so they stay in place on any screen size.
- `scripts/player.gd` — movement, gravity and jump. Movement is camera-relative: pushing forward always walks away from the camera.
- Keyboard testing still works: arrows or WASD to move, space to jump.

## Android export
`export_presets.cfg` contains one preset named **Android** (arm64-v8a, GL Compatibility, APK output to `build/android/TheRealCity.apk`).

The preset is deliberately **unsigned** (`package/signed=false`) and contains no signing key, keystore path, password or other secret. To produce an installable APK:

1. Install the Godot 4.3 export templates (Editor > Manage Export Templates).
2. Open Project > Export > Android and point the debug and release keystore fields at your own keystore, kept outside this repository.
3. Set `package/signed=true`, then export.

`.gitignore` excludes `*.keystore`, `*.jks`, `keystore.properties`, `build/` and the other export output, so keys and builds never land in git.
