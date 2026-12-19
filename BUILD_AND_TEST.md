# AETHER DRIVE — Milestone 1 Build & Test Guide

## Project Status (Honest Verification Matrix)
- **Implemented (Source Authored):** Godot 4.3+ Android project scaffold, core singletons (`EventBus`, `GameManager`, `GraphicsManager`, `AudioManager`), atomic checksum `SaveManager`, `AndroidBridge`, EN/AR localization CSV, automotive HUD & menu scenes, test ground scene, headless unit tests, and CI APK workflow.
- **Not Yet Implemented:** Production hero vehicle `.glb` + custom raycast suspension physics (Milestone 2), Metropolis streaming region (Milestone 3), World expansion (Milestone 4), Missions/Garage/Economy (Milestone 5), Dynamic Weather/Day-Night (Milestone 6).
- **Not Executed in Sandbox:** APK compilation, Godot headless test run, and physical Android device testing (sandbox lacks Godot binary, Android SDK/NDK, and GPU).

## Option A — Build on Your Local Machine
1. Install **Godot 4.3 or 4.4 (Standard Edition)** and its **Android Export Templates**.
2. Install **OpenJDK 17** and **Android SDK (API 35)** via Android Studio or `sdkmanager`.
3. Open `project.godot` in Godot and verify zero parser errors.
4. Run headless unit tests:
   ```bash
   godot4 --headless --path . --import
   godot4 --headless --path . res://tests/test_runner.tscn
   ```
5. Export ARM64 Debug APK:
   ```bash
   mkdir -p build/out
   godot4 --headless --path . --install-android-build-template --export-debug "Android Debug ARM64" build/out/aether-drive-m1-debug.apk
   ```
6. Install on a connected Android phone:
   ```bash
   adb install -r build/out/aether-drive-m1-debug.apk
   ```

## Option B — Zero-Setup Cloud Build (GitHub Actions)
Push this repository to GitHub. `.github/workflows/android.yml` automatically runs the headless tests and produces a downloadable `aether-drive-m1-debug.apk` artifact.
