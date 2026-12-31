# The Real City

**The Real City** is an original open-world 3D city-life game built with **Godot 4**, targeting Android first.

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
