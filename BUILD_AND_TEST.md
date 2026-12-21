# SPEED STORM V10 — Build and Test Guide

## Toolchain

| Component | CI configuration |
|---|---|
| Engine | Godot 4.3.0 Standard |
| Android export templates | Godot 4.3 stable templates |
| Java | Temurin 17 |
| Android platform | API 34 |
| Android Build Tools | 34.0.0 |
| Target ABI | ARM64 (`arm64-v8a`) |
| Minimum Android SDK | 24 |

The package ID is intentionally retained as `com.aetherdrive.game` for compatibility with earlier installations.

## CI verification sequence

The workflow at `.github/workflows/android.yml` performs these steps in order:

1. Install the pinned Godot, Java and Android toolchain.
2. Import project resources from a clean checkout.
3. Verify the CSV importer generated both `translations.en.translation` and `translations.ar.translation`.
4. Reopen the project once so Godot resolves imported translations and resources.
5. Run `tests/test_runner.gd` and `tests/smoke_check.gd`.
6. Export a non-release ARM64 debug APK and verify that the file is non-empty.
7. Upload the `speed-storm-debug-apk` artifact.

A failed verification step must stop the workflow before export. A completed workflow without the named artifact is not considered a successful APK delivery.

## Local commands

Run these commands from the folder containing `project.godot`:

```bash
godot --version

godot --headless --editor --path . --import --quit
test -s data/localization/translations.en.translation
test -s data/localization/translations.ar.translation

godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/test_runner.gd
godot --headless --path . --script res://tests/smoke_check.gd

mkdir -p build/out
godot --headless --path . --export-debug "Android Debug ARM64" build/out/speed-storm-debug.apk
test -s build/out/speed-storm-debug.apk
```

The first import may print missing-translation messages because Godot 4.3 creates CSV translation resources during that import pass. The workflow checks that both generated files exist and starts a second editor pass before running tests.

## Remaining release validation

The CI build is not a substitute for installing the APK on a physical Android device. Before calling the game release-ready, test touch controls, Arabic/English text, pause/resume, save persistence, vehicle switching, streamed region transitions, loading hitches, memory use and thermal behavior on the target device.

A Play Store AAB and production keystore are not produced by this debug workflow. Never commit a keystore or signing password.
