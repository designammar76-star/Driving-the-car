# SPEED STORM — Driving, Physics & Open-World Development Plan

> Living project plan. Update the status checkboxes and evidence whenever work is merged or verified. Do not silently skip a milestone or mark a feature complete because its files merely exist.

## Current plan documents (2026-12-25)

The current execution baseline is indexed in [SPEED_STORM_CURRENT_PLAN.md](SPEED_STORM_CURRENT_PLAN.md). Detailed implementation contracts:
- [World environment, lake and roads](WORLD_ENVIRONMENT_PLAN.md)
- [GRAND LAGOON master plan](world/GRAND_LAGOON_MASTER_PLAN.md)
- [GRAND LAGOON A/B previews](world/GRAND_LAGOON_PHASE2_BLOCKOUT.md)
- [Unified physics architecture](UNIFIED_PHYSICS_PLAN.md)
- [Asset pipeline, performance and QA](ASSET_PIPELINE_QA_PLAN.md)

These documents supersede informal planning notes where they clarify current approved decisions. Preserve Bridge V5 and its collision implementation. Do not approve the lake/urban layout until both in-game prototypes have been reviewed.


## Project baseline

- Engine: Godot 4.3.0; Android ARM64; Mobile renderer / Vulkan.
- Target: stable mobile driving, 30 FPS baseline with 60 FPS target where device budget permits.
- World identity: realistic-future; connected and continuously driveable.
- World composition: 70% greenery, forests, gardens and water; 30% futuristic towers and facilities.
- World structure: urban core, nature/lake/forest region, rural mountain region. No desert biome.
- Road network: connected circular arterial plus branches, urban and rural roads.
- Bridges: two driveable bridges. The primary long bridge must have ground-connected approach/departure ramps; collision and deck continuity must be tested.
- Lake: hybrid implementation (real environment assets + reusable TSCN + water/reflection GDSHADER); fountain is a separate asset-backed landmark; mountain region includes a waterfall.
- Asset policy: GLB for realistic authored models; TSCN for reusable assembled scenes; GD for behavior, interaction and streaming; GDSHADER for water/reflections and visual effects; PNG/EXR for texture and data maps. Do not replace intended realistic assets with primitive block-built substitutes.

## Driving experience — active priority

### D1. Mobile steering and controls
- [x] Replace the temporary left/right arrow steering buttons with the supplied PNG reference as a touch-operated steering wheel (implemented on the integration branch; CI and phone validation pending).
- [x] Steering wheel supports drag input, proportional steering, return-to-center, and release/cancel handling (physical multi-touch validation pending).
- [x] Keep throttle, service brake and handbrake as independent hold controls with explicit press/release and HUD-focus cleanup (phone validation pending).
- [x] Prevent stuck pedal/steering inputs when touch is cancelled, focus is lost, or the HUD is hidden (automated validation pending).
- [ ] Keep camera, lights and pause controls reachable without overlapping the driving controls.
- [ ] Preserve keyboard input for desktop/headless QA.

### D2. Driving modes
- [x] SIMULATION / SPORT / ARCADE have progressively stronger steering, grip, TCS and ABS assistance; weight-transfer and recovery tuning remain subject to device testing.
- [x] The selected mode is loaded from SaveManager and visibly reflected in the HUD.
- [x] Mode changes update the live vehicle controller state and are persisted through SaveManager.

### D3. Vehicle dynamics and tire model
- [x] Existing baseline: RigidBody3D vehicle with four raycast suspension points, configurable vehicle specs, torque curve, automatic gears, basic tire forces, braking and handbrake.
- [ ] Validate wheel positions, wheel radius, wheelbase, track width, mass and center of mass against each supported GLB vehicle.
- [ ] Improve suspension response: per-wheel spring/damper tuning and travel limits remain pending. Front/rear anti-roll force is now implemented with per-vehicle stiffness values; uneven-terrain validation is pending.
- [x] Use slip-angle lateral response and a combined longitudinal/lateral friction-ellipse limit; avoid exceeding normal load × surface grip. Automated numeric checks are added; Godot QA is pending.
- [x] Add wheel-slip-based traction control (TCS) and anti-lock braking (ABS), with distinct intervention thresholds for Simulation, Sport and Arcade. Physical tuning remains pending.
- [x] Distribute drive torque using each wheel's driven flag and the actual driven-wheel count, supporting RWD/FWD/AWD configurations from vehicle specifications.
- [x] Integrate collider-specific surface grip metadata for authored asphalt roads and procedural dirt/rock terrain, combined with the weather grip multiplier. Physical tuning remains pending.
- [ ] Validate acceleration, braking distance, cornering, drift initiation, counter-steer and recovery.
- [ ] Keep physics at 60 Hz and profile CPU cost on the target Android device.

### D4. Camera, feedback and vehicle response
- [x] Implement velocity-aware chase-camera smoothing, position lead and look-ahead; physical camera tuning remains pending.
- [x] Add restrained speed-reactive FOV (62–75 degrees); road-impact feedback and physical jitter validation remain pending.
- [ ] Validate hood and cockpit camera placement against the actual vehicle model.
- [ ] Connect engine, tire, braking, collision and surface audio to measured vehicle state.
- [ ] Validate impact damage and recovery behavior without destabilizing the rigid body.

### D5. Driving HUD and accessibility
- [x] HUD exposes speed, gear, RPM, fuel and active driving mode; landscape ergonomics and RTL/LTR validation remain pending.
- [ ] Make touch targets large enough for landscape mobile use and avoid covering the road view.
- [x] Read the saved steering sensitivity setting and apply a configurable dead zone with rescaled proportional steering. A user-facing settings control remains pending.
- [ ] Verify Arabic RTL and English LTR layout behavior.

## Connected open world — after core driving validation

### W1. Streaming and world connectivity
- [x] Existing baseline: WorldStreamer, LandmarkLoader, region/chunk manifests and multiple world-area scenes are present in the repository.
- [ ] Verify seamless driveable transitions between urban, nature and rural mountain areas.
- [ ] Validate spawn positions, chunk activation/deactivation, delayed asset loading and landmark lifecycle.
- [ ] Add distance-based LOD and memory budgets; prevent visible pop-in and physics gaps.
- [ ] Profile draw calls, CPU/GPU time, memory and frame pacing on Android.

### W2. Roads, bridges and collisions
- [ ] Build a continuous connected road network with urban and rural branches.
- [x] Integrate the first realistic driveable bridge: V5 is wired into metro_center. Its authored lower-roadway GLB mesh includes two ramps ending at Y≈0; a second distinct bridge asset is still pending selection.
- [x] Verify the V5 lower asphalt deck and both approach ramps are part of one continuous collision mesh (450 vertices / 896 triangles; endpoint Y≈0). The wrapper excludes raised garden/upper-deck meshes. Physical high-speed crossing is still pending.
- [ ] Test high-speed crossings, edge transitions, suspension travel and camera clearance.

### W3. Nature, lake and landmarks
- [x] Keep the lake hybrid: authored lake-shore boardwalk GLB plus shader-driven water; Godot import and landmark-spawn smoke checks pass.
- [x] Add the approved Modern_fountain.glb as a separate asset-backed landmark in coast_marina; exact GLB import and landmark-spawn smoke checks pass. Android package and particle-render verification remain pending.
- [x] Place the circular futuristic park and two authored mountain-rock formations in the world manifest; smoke tests verify chunk placement and lifecycle. Visual fit/LOD validation remains pending.
- [ ] Keep the 70/30 green-water to futuristic-urban area allocation.

## Quality gates — mandatory

1. Inspect the current branch and existing diffs before editing; never overwrite unrelated local work.
2. Make focused changes on a feature branch and submit them through a pull request. Do not push unreviewed work directly to main.
3. Before merge: validate changed GDScript syntax/imports, run unit tests, smoke tests and targeted driving checks; inspect the complete diff.
4. Build Android ARM64 only after code and asset checks pass.
5. On a physical Android device, test touch steering, all pedals, mode differences, camera, braking, collision, bridge crossing and frame pacing.
6. Record device, build/commit, test conditions, observed FPS and defects. A CI pass proves build/test checks only; it does not prove realistic handling or successful physical-device play.

## Current execution record

- [x] Inspected the existing vehicle controller, camera rig, driving HUD, world streamer, landmark loader, chunk manifest and relevant chunk scenes.
- [x] Replaced arrow steering with the reference-based analog wheel; connected its axis to the live vehicle while preserving keyboard input.
- [x] Wired the saved steering-sensitivity setting into the touch wheel and added a small configurable dead zone with full-range rescaling.
- [x] Added a user-facing 0.50–1.50 steering-sensitivity slider to Settings with Arabic and English translation; changes persist immediately in SaveManager.
- [x] Added wheel angular-speed state, longitudinal slip-ratio tire force, mode-tuned TCS/ABS intervention and per-vehicle wheel inertia/longitudinal stiffness.
- [x] Added steering-axis and mode-profile unit checks; direct PNG asset replaced the previous Base64/JPEG decoding path that failed in Actions.
- [x] Added combined tire friction-ellipse limiting, actual driven-wheel count torque distribution, and corrected front/rear brake force split.
- [x] Added numeric unit checks for tire friction ellipse saturation and zero normal load.
- [x] Added velocity-aware camera smoothing/look-ahead and speed-reactive FOV with deterministic math tests.
- [x] Corrected garage catalog-to-spawner vehicle model mapping for AETHER GT and Solaris Hyper.
- [x] Corrected visual wheel-side mapping after the imported +Z-facing GLB is rotated 180 degrees to match the physics -Z forward axis.
- [x] Corrected visual wheel vertical placement for the model root's -0.05 m offset.
- [x] Verified bridge V5 complete lower-roadway geometry: X=[-166,166] m, both ramp ends Y=0 m, center deck height≈16.15 m; all 896 triangles are included in the collision shape.
- [x] Added per-vehicle front/rear anti-roll stiffness and force pairs to oppose body roll; automated force-direction checks added.
- [x] Added collider surface-grip metadata for asphalt and terrain, combined with weather and driving-mode grip.
- [x] Moved player region spawn height to 0.40 m to bring all four vehicle configurations into suspension-ray contact range.
- [x] Uploaded the exact approved Modern_fountain.glb, bridge V5, circular park, lake-shore boardwalk, two mountain-rock GLBs and steering-wheel PNG to this branch.
- [x] Added authored lake-shore, park and mountain-rock placements to the landmark manifest; LandmarkLoader now supports per-asset scale.
- [x] Removed procedural fountain/shoreline stand-ins from the lake builder; shader water remains part of the hybrid lake.
- [x] Replaced metro_center's V2 bridge instance with the reusable V5 scene; its collision is generated only from Lower_Roadway_Asphalt, including both authored ground-level ramps and excluding the raised upper garden deck.
- [x] Godot 4.3 QA passed on commit [latest pre-proxy]: 47 unit tests and 17 smoke tests, 0 failed. Headless landmark proxy validation is now added to remove renderer-only GLB instantiation noise; final re-run pending.
- [ ] Tune bridge/park/shore placements visually on Android; verify vehicle spawn and road continuity across chunk boundaries.
- [ ] Validate steering ergonomics, braking, drift, camera and FPS on the physical Android device.
- [ ] Select and integrate a second distinct driveable bridge asset; do not treat the previous faulty V2 bridge as a completed second bridge.

## Change log

- 2026-12-24: Created the living plan from the agreed SPEED STORM design and current repository inspection.
- 2026-12-24: Integrated the touch wheel, friction-ellipse tire limit, camera follow, vehicle asset mapping, approved asset manifests and selective-collision wrapper for bridge V5. Fountain jet origins now align with the authored nozzle ring. Godot QA and physical-device verification remain mandatory.


- 2026-12-25: Added the current plan index and detailed world, unified-physics, and asset/QA plans. Repository audit confirms default gravity 9.81 m/s², 60 Hz physics, existing RigidBody3D vehicle controller, and Z-longitudinal lake mesh. Spatial alignment of the marina Chunk relative to the protected V5 bridge remains an explicit mapping task.
