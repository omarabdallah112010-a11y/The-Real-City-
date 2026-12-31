# Android APK release checklist

## Current repository state (2026-12-31)
- Engine target: Godot 4.3.
- Android export preset: present in `export_presets.cfg`.
- ABI: `arm64-v8a` enabled; other ABIs disabled.
- Output path: `build/android/TheRealCity.apk`.
- Package ID: `com.therealcity.game`.
- Display name: `The Real City`.
- Version: currently `1.0`, version code `1`.
- Signing: currently disabled (`package/signed=false`).
- Launcher and adaptive icon paths: currently empty.
- Signing files and build outputs are excluded by `.gitignore`.

## Approved icon art direction
The initial icon concept is approved as the visual direction for The Real City – Alexandria:
- Original Egyptian/Alexandrian open-world game-cover composition; do not copy GTA artwork, logos, characters, or trade dress.
- Alexandria waterfront identity, recognizable local architecture/landmarks, Egyptian street vehicles, and a central player-character silhouette.
- Strong readable `The Real City` title with an Alexandria subtitle.
- Preserve legibility at small launcher-icon sizes; create a simplified icon-safe crop if needed rather than shrinking all cover details into the launcher tile.
- Approval is for the concept direction only. The artwork has not yet been added to the repository or wired into the export preset.

## Required before a public APK release
1. Convert the approved concept into final launcher artwork and export the required Android icon sizes, including adaptive foreground/background assets.
2. Increment the version code for the first distributable build and set a clear version name.
3. Install the matching Godot 4.3 Android export templates.
4. Configure a release keystore outside the repository. Never commit the keystore, passwords, or signing properties.
5. Enable release signing in the local export preset without exposing secrets in Git.
6. Run a clean Godot import and export the APK.
7. Record the APK SHA-256 and file size.
8. Install and launch on a real Android device; check startup, touch input, orientation, permissions, and a short gameplay session.
9. Publish the tested APK as a GitHub Release asset. Do not publish a download link before the release asset exists.

## Debug APK versus release APK
A debug APK may be suitable for private testing when exported and signed with a debug key. A public release should use a protected release key and a tested signed APK. Keep the release keystore backed up securely outside the repository.

## Verification report template
- Godot version:
- Export templates:
- Clean import:
- APK export:
- APK size:
- SHA-256:
- Installed on Android device:
- Launch/gameplay test:
- Known blockers:
