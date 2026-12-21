# SPEED STORM — Android Open-World Driving Game

SPEED STORM is a Godot 4.3 Android driving project targeting ARM64 devices. The current development branch is **V12 / 0.12.0**, based on the V10 repository baseline.

## Approved world design

The active world is organized into three zones:

- **Urban District (30% target):** metropolis, varied tower assets, and connected urban road corridors.
- **Nature & Waterfront (55% combined target):** coastline, an irregular hybrid lake, a procedural fountain, green connector and countryside.
- **Mountain Countryside (15% target):** winding mountain roads, procedural ridgelines, and a waterfall.

The approved area allocation is 40% forests/gardens/greenery, 15% lakes/water, 15% mountains/countryside, and 30% urban facilities. These values are design targets; final mesh coverage has not yet been measured.

The streamed layout contains **4 subregions and 12 chunks**. Road connectors are authored to meet at shared boundaries and form an urban/coastal/countryside loop, with a mountain branch. Final drivability across every boundary still requires Godot runtime and device testing.

## Procedural environment in V12

- Irregular lake mesh and animated water shader.
- Fountain plinth/core, water jets and mist particles.
- Procedural mountain and rolling-country heightfields with static mesh collision.
- Curved road mesh strips with collision for mountain and countryside paths.
- Waterfall flow shader, plunge pool and spray particles.
- A dedicated green connector chunk linking the urban and countryside road corridors.
- WorldStreamer applies features when their owning chunk is instantiated and removes them with that chunk.

The bridge V2 remains active. A separate V3 candidate with the agreed two descending ramps is not yet part of this repository branch; do not activate it until imported and its collision geometry is checked in Godot.

## Existing gameplay and assets

- Four garage-selectable vehicles: AETHER GT Sedan, Dune Titan 4x4, Apex Coupe R and Solaris Hyper.
- Six vehicle GLB assets and 15 existing world GLB assets.
- Custom four-wheel raycast suspension and drivetrain, vehicle camera, weather, day/night cycle, traffic, missions, garage/economy, impact damage and audio/VFX systems.
- English and Arabic localization source in data/localization/translations.csv.

This inventory describes authored source and assets. It does not certify runtime stability, visual completion, or performance on a physical device.

## Build and CI

GitHub Actions uses Godot 4.3, Java 17 and Android SDK Platform 34 / Build Tools 34.0.0. It imports resources and translations, runs project-scene test suites, exports an ARM64 **debug APK**, and uploads the speed-storm-debug-apk artifact.

The workflow runs on the V12 feature branch and on pull requests to main. A green V12 workflow and a non-empty artifact are required before merging the branch.

~~~bash
godot --headless --editor --path . --import --quit
test -s data/localization/translations.en.translation
test -s data/localization/translations.ar.translation
godot --headless --editor --path . --quit
godot --headless --path . res://tests/test_runner.tscn
godot --headless --path . res://tests/smoke_check.tscn
mkdir -p build/out
godot --headless --path . --export-debug "Android Debug ARM64" build/out/speed-storm-debug.apk
test -s build/out/speed-storm-debug.apk
~~~

See BUILD_AND_TEST.md, QA_AND_PERFORMANCE_REPORT.md, and RELEASE_CHECKLIST.md.

## Android release notes

- The application ID remains com.aetherdrive.game to preserve update compatibility.
- CI produces a debug APK, not a production Play Store AAB.
- The preset retains ARM64-only output and excludes the source MP4, unused FBX 2K source set and concept-only images.
- Landmark placements use exported GLB assets; the helix-spire placement was redirected from an excluded FBX to the tracked futuristic tower GLB.
- Physical-device QA, thermal/memory profiling, production signing and Play Store compliance remain separate release gates.
