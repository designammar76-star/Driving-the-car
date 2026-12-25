# SPEED STORM V12 — Build and Test Guide

## Pinned toolchain

| Component | CI configuration |
|---|---|
| Engine | Godot 4.3.0 Standard |
| Android export templates | Godot 4.3 stable templates |
| Java | Temurin 17 |
| Android platform | API 34 |
| Android Build Tools | 34.0.0 |
| Target ABI | ARM64 (arm64-v8a) |
| Minimum Android SDK | 24 |
| Project version | 0.12.1 |

The application ID remains com.aetherdrive.game.

## CI verification sequence

The repository integrity gate (`python3 tools/qa/verify_repository_integrity.py`) runs before Godot setup. It checks the main scene, version consistency, statically declared `res://` paths, JSON/translation integrity, source-tree naming and generated-file exclusions.

The workflow at .github/workflows/android.yml is a manual, main-only Android debug export gate. The separate .github/workflows/qa.yml validates pull requests without exporting an APK. When the Android workflow is manually dispatched on main, it performs these steps in order:

1. Install the pinned Godot, Java and Android toolchain.
2. Import project resources from a clean checkout.
3. Verify generated English and Arabic translation resources.
4. Reopen the project so imported resources are resolved.
5. Run res://tests/test_runner.tscn and res://tests/smoke_check.tscn as project scenes so configured autoloads are initialized.
6. Export a non-release ARM64 debug APK and verify that it is non-empty.
7. Upload the speed-storm-debug-apk artifact.

A failed import, test, or export step must stop the workflow. A completed Android workflow without the named artifact is not considered successful APK delivery. PR QA success does not imply that an APK was exported.

## Local commands

Run these commands from the folder containing project.godot:

~~~bash
godot --version
python3 tools/qa/verify_repository_integrity.py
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

## V12-specific verification

The smoke suite checks:
- Three approved world zones and four subregions.
- Twelve unique chunk cells with loadable scenes.
- Region-to-zone coordinate mapping and the green connector.
- All landmark model references, including Android-exportable GLB paths.
- Streamed landmark spawn/despawn and world-scene wiring.
- Procedural builder and water/waterfall shader resources.
- The exact 40/15/15/30 design allocation.

The unit suite also checks the procedural lake mesh and winding-path generation.

## Remaining validation

CI export is not physical-device certification. Verify touch controls, Arabic/English text, pause/resume, save persistence, vehicle switching, chunk transitions, road boundary continuity, collision stability, loading hitches, memory use and thermal behavior on the target Android device.
