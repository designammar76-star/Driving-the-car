# SPEED STORM — Android Open-World Driving Game

SPEED STORM is a Godot 4.3 Android driving project targeting ARM64 devices. The current repository baseline is **V10 / 0.10.0**.

## Project inventory

- **Four garage-selectable vehicles:** AETHER GT Sedan, Dune Titan 4x4, Apex Coupe R and Solaris Hyper.
- **Vehicle assets:** 6 GLB files (the four selectable cars, one additional hypercar prototype and one traffic sedan).
- **World assets:** 15 GLB models, plus the FBX 2K architecture set and its PBR textures.
- **World layout:** 5 regions and 13 streamed chunks, each defined by `data/world/regions.json`.
- **Landmarks:** 6 data-driven placements in `data/world/speed_storm_landmarks.json`, spawned with their owning chunk and removed when that chunk unloads.
- **Driving/gameplay source:** custom four-wheel raycast suspension and drivetrain, vehicle camera, weather, day/night cycle, traffic, missions, garage/economy, impact damage and supporting audio/VFX systems.
- **Localization source:** `data/localization/translations.csv` for English and Arabic.

The inventory describes repository content and authored systems. It does not certify runtime performance or completion of on-device QA.

## Build and CI

GitHub Actions uses Godot 4.3, Java 17 and Android SDK Platform 34 / Build Tools 34.0.0. The workflow imports project assets and translations, runs the headless unit and smoke checks, exports an ARM64 debug APK, and uploads the **`speed-storm-debug-apk`** artifact.

To run the same checks locally from the project root:

```bash
godot --headless --editor --path . --import --quit
test -s data/localization/translations.en.translation
test -s data/localization/translations.ar.translation
godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/test_runner.gd
godot --headless --path . --script res://tests/smoke_check.gd
mkdir -p build/out
godot --headless --path . --export-debug "Android Debug ARM64" build/out/speed-storm-debug.apk
```

See [BUILD_AND_TEST.md](BUILD_AND_TEST.md) for the exact verification sequence and [QA_AND_PERFORMANCE_REPORT.md](QA_AND_PERFORMANCE_REPORT.md) for the current verification status.

## Important release notes

- The Android application ID remains `com.aetherdrive.game` to preserve update compatibility with previously installed builds.
- The CI output is a **debug APK**, not a Play Store release AAB.
- Physical-device testing, performance/thermal profiling, production signing and Play Store compliance remain separate release gates.
- `assets/audio/speed_storm_theme_source.mp4` is a source asset. It has not yet been converted and wired as a looping in-game audio stream.
- The original project name may still appear in legacy asset/spec identifiers; the displayed product name is SPEED STORM.
