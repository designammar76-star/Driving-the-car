# AETHER DRIVE — QA & Release Report (v5 Release Ready)

## Asset Inventory (14 Validated GLB 2.0 Models)
- **Player Vehicles (4):** `aether_gt_sedan.glb`, `dune_titan_4x4.glb`, `apex_coupe_r.glb`, `solaris_hyper.glb`
- **AI Traffic (1):** `traffic_sedan_lowpoly.glb`
- **World & Landmarks (9):** `city_tower_modern.glb`, `gas_station_module.glb`, `pine_tree_cluster.glb`, `streetlight_modern.glb`, `palm_tree_coast.glb`, `desert_outpost.glb`, `mountain_tunnel_arch.glb`, `marina_pier_dock.glb`, `checkpoint_gate.glb`

## CI Export Hardening (v5)
- Switched `gradle_build/use_gradle_build=false` in `export_presets.cfg` so GitHub Actions uses Godot's prebuilt Android debug export template directly (faster and avoids Gradle/NDK drift).
- Added `--import --quit` step prior to running `tests/test_runner.gd` and `--export-debug`.
- Connected live `RegionTracker` border-crossing signals inside `WorldStreamer`.

## Honest Verification Status
- **Verified in Sandbox:** All 14 GLB 2.0 models, ZIP archive integrity, `res://` reference audit, and GDScript balanced delimiters.
- **Not Verified in Sandbox:** Godot headless test execution, compiled APK/AAB binary, and physical Android device benchmarks (require GitHub Actions or local Godot 4.3/4.4 + Android SDK).
