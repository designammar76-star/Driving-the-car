# SPEED STORM V12 — QA and Verification Report

## Source inventory and world contract

| Item | V12 source state |
|---|---:|
| Active world zones | 3 |
| Subregions | 4 |
| Streamed chunks | 12 |
| Area allocation target | 40 / 15 / 15 / 30 |
| Existing vehicle GLB assets | 5 (4 selectable vehicles + 1 traffic vehicle) |
| Existing world GLB assets | 21 |
| Landmark placements | 12 |
| Localization | Arabic and English |

The area figures are design targets, not measured mesh coverage.

## V12 changes

- Added a chunk-scoped procedural world builder.
- Added an animated irregular lake-water shader and a waterfall-flow shader.
- Added fountain jet/mist particles, mountain and countryside heightfields, and static collision for generated terrain and road meshes.
- Added a natural connector chunk and road segments designed to meet at shared chunk boundaries.
- Replaced the excluded FBX landmark reference with an existing tracked GLB so the Android export filter does not remove a live landmark.
- Updated the world manifest, region tracker, fast-travel spawn positions and map selector to expose only the three approved zones.
- Updated Android project/export version to 0.12.1 (version code 13) while preserving the package ID and mobile asset exclusions.

## Verification status

| Check | Status |
|---|---|
| JSON and manifest structure | Static validation performed |
| Scene/resource paths | Static validation performed |
| GDScript syntax and Godot 4.3 import | Passed in the latest Godot 4.3 QA run |
| Unit test scene | Passed: 48 tests, 0 failures (latest QA run) |
| Smoke test scene | Passed: 17 checks, 0 failures (latest QA run) |
| ARM64 debug APK export | Not re-verified for 0.12.1; export remains manual and main-only |
| APK artifact inspection | Not re-verified for 0.12.1 |
| Physical Android driving/collision QA | Not yet verified |
| Full loop and all chunk-boundary drivability | Requires runtime testing |
| Area coverage against final geometry | Not yet measured |
| Bridge V5 import and collision QA | Headless structural checks passed; physical-device high-speed crossing still requires device QA |
| Thermal, memory and frame-time profiling | Not yet verified |
| Production AAB/signing | Not part of the debug workflow |

**Latest verified QA baseline:** Commit `7e75f7ee` on `feature/v12-complete-integration` completed the Godot 4.3 import, unit suite (48/48) and smoke suite (17/17) on 24 December 2026. Any subsequent commit must pass the PR QA workflow again.

**Release assessment:** V12 is an environment-development build, not a release certification. Do not call the world or APK production-ready until CI passes, the artifact is inspected, and physical-device QA is complete.
