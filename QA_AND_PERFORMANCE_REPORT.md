# SPEED STORM V12 — QA and Verification Report

## Source inventory and world contract

| Item | V12 source state |
|---|---:|
| Active world zones | 3 |
| Subregions | 4 |
| Streamed chunks | 12 |
| Area allocation target | 40 / 15 / 15 / 30 |
| Existing vehicle GLB assets | 6 |
| Existing world GLB assets | 15 |
| Landmark placements | 6 |
| Localization | Arabic and English |

The area figures are design targets, not measured mesh coverage.

## V12 changes

- Added a chunk-scoped procedural world builder.
- Added an animated irregular lake-water shader and a waterfall-flow shader.
- Added fountain jet/mist particles, mountain and countryside heightfields, and static collision for generated terrain and road meshes.
- Added a natural connector chunk and road segments designed to meet at shared chunk boundaries.
- Replaced the excluded FBX landmark reference with an existing tracked GLB so the Android export filter does not remove a live landmark.
- Updated the world manifest, region tracker, fast-travel spawn positions and map selector to expose only the three approved zones.
- Updated Android project/export version to 0.12.0 while preserving the package ID and mobile asset exclusions.

## Verification status

| Check | Status |
|---|---|
| JSON and manifest structure | Static validation performed |
| Scene/resource paths | Static validation performed |
| GDScript syntax and Godot 4.3 import | Pending V12 GitHub Actions |
| Unit test scene | Pending V12 GitHub Actions |
| Smoke test scene | Pending V12 GitHub Actions |
| ARM64 debug APK export | Pending V12 GitHub Actions |
| APK artifact inspection | Pending V12 GitHub Actions |
| Physical Android driving/collision QA | Not yet verified |
| Full loop and all chunk-boundary drivability | Requires runtime testing |
| Area coverage against final geometry | Not yet measured |
| Bridge V3 import and collision QA | Not yet completed |
| Thermal, memory and frame-time profiling | Not yet verified |
| Production AAB/signing | Not part of the debug workflow |

**Release assessment:** V12 is an environment-development build, not a release certification. Do not call the world or APK production-ready until CI passes, the artifact is inspected, and physical-device QA is complete.
