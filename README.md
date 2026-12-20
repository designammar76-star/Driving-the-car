# AETHER DRIVE — Android Open World Driving Game (Godot 4.3+)

Realistic mobile 3D open-world driving game built on **Godot 4.3+ (Mobile Vulkan + GLES3 fallback)** for **Android ARM64**, featuring full **Arabic (RTL) & English (LTR)** localization.

## Highlights
- **4 Unique Validated `.glb` Player Vehicles** with independent steering/spinning wheels, PBR textures, and dedicated `.json` physics curves:
  - `AETHER GT` (Sports Sedan — RWD, 6-speed, 480 Nm)
  - `Dune Titan 4x4` (Off-Road SUV — AWD, 6-speed, 610 Nm)
  - `Apex Coupe R` (Supercar — RWD, 7-speed, 650 Nm)
  - `Solaris Hyper` (Hypercar — AWD, 7-speed, 860 Nm)
- **5 Connected Open-World Regions (`13` streamed `250m × 250m` chunks):** Metropolis, Mountain Roads, Coastline, Desert, Countryside.
- **14 Validated `GLB 2.0` Assets:** 4 player cars + low-poly AI traffic sedan + 9 modular environment/landmark models.
- **Complete Gameplay Systems:** Custom 4-wheel `Raycast` suspension & tire slip physics (`SIMULATION` / `SPORT` / `ARCADE`), dynamic weather & 24h day/night cycle, wet asphalt shader, rain/drift VFX, procedural engine & wind audio, AI traffic + signals + pedestrians, Chapters 1–5 missions, persistent garage & economy, atomic SHA-256 save recovery.

## Cloud Build (GitHub Actions)
Push this repository root to `main`. `.github/workflows/android.yml` automatically imports assets, runs headless tests, exports an ARM64 debug APK using Godot's prebuilt Android template, and uploads **`aether-drive-debug-apk`** under **Actions → Artifacts**.

## Local Build & Tests
```bash
godot4 --headless --import --quit
godot4 --headless --script res://tests/test_runner.gd
godot4 --headless --script res://tests/smoke_check.gd
godot4 --headless --export-debug "Android Debug ARM64" build/out/aether-drive-debug.apk
```


## v7 — SPEED STORM (سرعة قصوى) Brand & 3D Environment Update
- Added approved app icon (`res://assets/ui/app_icon.png`), updated tactical world map (`res://assets/ui/world_map_art.jpg`), splash banner (`res://assets/ui/splash_banner.jpg`), and architectural concepts.
- Added 3 validated high-HD GLB 2.0 PBR models with emissive night lights:
  - `res://assets/world/speed_storm_apex_tower.glb`
  - `res://assets/world/speed_storm_terrace_tower.glb`
  - `res://assets/world/speed_storm_waterfront_park.glb`
- Added placement manifest `res://data/world/speed_storm_landmarks.json` targeting `metropolis_starter` (CENTRAL CITY) and `coastline` (MARINA BAY).
- Added soundtrack source `res://assets/audio/speed_storm_theme_source.mp4` (convert to `.ogg`/`.wav` before wiring into `AudioManager` for mobile looping).


## v8 — FBX 2K Architecture & Runtime Landmark Loader
- Integrated 3 ASCII FBX 7.4 skyscrapers (`res://assets/world/fbx_2k/`) with 21 PBR textures (`2048x2048` curtain walls, `1024x1024` titanium/granite/lawn).
- Added `res://assets/world/fbx_2k/speed_storm_helix_spire_2k.fbx` placement to `metro_south` in `res://data/world/speed_storm_landmarks.json`.
- Added `res://src/world/landmark_loader.gd` to dynamically spawn/despawn landmark placements per chunk and boost emissive night lights synced with time-of-day.


## v9 — Impact Physics, Collision Audio & Wind-Reactive Trees
- Added `res://src/physics/impact_damage_system.gd` (zone-based damage, visual tilt/deformation, power drop, steering pull, haptic hook).
- Added `res://src/audio/impact_audio_synth.gd` (procedural multi-layer collision audio scaled by severity via `AudioStreamGenerator`).
- Added `res://src/world/tree_physics_controller.gd` (continuous wind sway, spring-damper bending on hit, snap/fall above threshold).
- Added `res://assets/shaders/tree_wind_sway.gdshader` (lightweight GPU vertex wind sway for mobile performance).
- Added decoupled signals in `EventBus`: `vehicle_impact`, `vehicle_damage_updated`, `tree_impacted`, `wind_updated`.
