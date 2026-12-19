# AETHER DRIVE — Final QA & Performance Report (Release Candidate)

## Verification Matrix (Honest Status)
| System | Status | Verified Inside Sandbox | Next Verification on Host/Device |
| :--- | :--- | :--- | :--- |
| Engine Config & Android Presets (`project.godot`, `export_presets.cfg`) | Implemented | Static check OK | Open in Godot 4.3/4.4 & export ARM64 APK/AAB |
| Hero Vehicle (`assets/vehicles/aether_gt_sedan.glb`) | Implemented | **GLB 2.0 VALID** (`27,024` tris, `43` nodes, `10` PBR mats, `9` textures) | Visual lighting inspection in Vulkan Mobile |
| Custom Raycast Physics + Gearbox + ABS/TCS | Implemented | Syntax & JSON spec OK | Driving feel tuning on touch device |
| 5 Connected Open-World Regions (13 Chunks) | Implemented | All 13 `.tscn` files & `regions.json` verified | Seamless threaded streaming check |
| Mobile Traffic AI (`traffic_manager.gd`) | Implemented | Syntax OK | Frame-time profile @ 16 active cars |
| Missions Ch1–Ch5, Economy, Garage | Implemented | JSON schema & unit test authored | Run `godot4 --headless --script res://tests/test_runner.gd` |
| Weather & Day/Night + Wet Asphalt Shader | Implemented | Syntax OK | Visual transition & grip feel test |
| Atomic Checksum Save System | Implemented | Unit test authored | App kill/reopen test on Android |
| Arabic RTL / English LTR Localization | Implemented | CSV schema verified (`12` keys) | Font glyph & RTL alignment visual QA |
| **Compiled APK / AAB & Device Benchmarks** | **Not Built in Sandbox** | Sandbox lacks Godot, Android SDK/NDK, GPU | Build via local host or `.github/workflows/android.yml` |

## Release Build Commands (Play Store AAB)
```bash
# 1. Run headless automated checks
godot4 --headless --script res://tests/test_runner.gd

# 2. Export signed Android App Bundle (after configuring keystore in export_presets.cfg)
godot4 --headless --export-release "Android Debug ARM64" build/out/aether-drive-release.aab

# 3. Export debug APK for sideload testing
godot4 --headless --export-debug "Android Debug ARM64" build/out/aether-drive-debug.apk
```

## On-Device Profiling Checklist (Phase 17)
1. Verify 30 FPS lock on **MEDIUM** (Snapdragon 778G / Dimensity 1080 class) during a 30-minute thermal soak test.
2. Verify 60 FPS optional cap on **HIGH** flagship hardware.
3. Confirm safe-area margins on notched 20:9 displays.
4. Force-close app mid-drive and reopen to verify atomic save recovery.
