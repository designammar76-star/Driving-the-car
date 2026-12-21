# SPEED STORM V10 — QA and Verification Report

## Repository inventory

| Area | Current source inventory |
|---|---:|
| Selectable garage vehicles | 4 |
| Vehicle GLB files | 6 |
| World GLB files | 15 |
| Regions | 5 |
| Streamed chunks | 13 |
| Data-driven landmark placements | 6 |
| Localization languages | English and Arabic |

The inventory is based on the current repository structure. Asset presence alone does not certify visual quality, runtime stability or device performance.

## Issues addressed in V10 maintenance

- Reconnected the landmark manifest loader to chunk spawn/unload so landmark instances follow streamed chunk lifetime.
- Added the missing day/night event signal and initialized headlight state on the first lighting update.
- Connected the garage-selected vehicle spawner to the metropolis driving scene.
- Corrected the AETHER GT and Solaris Hyper model paths to match the vehicle catalog.
- Centralized vehicle physics configuration so mass, center of mass, fuel, RPM and wheel references are refreshed after vehicle selection.
- Expanded smoke checks for chunk scenes, vehicle models, landmark references, scene wiring, imported translations and landmark lifecycle.
- Made the CI import/test/export sequence explicit and verified generated English/Arabic translation resources before testing.

## Verification status

| Check | Status |
|---|---|
| ZIP archive integrity and static GLB loading | Checked during source-package inspection |
| GitHub source edits | Awaiting verification of the new commit |
| Godot 4.3 clean import | Must be confirmed by the new Actions run |
| Unit tests | Must be confirmed by the new Actions run |
| Expanded smoke tests | Must be confirmed by the new Actions run |
| ARM64 debug APK export | Must be confirmed by a non-empty `speed-storm-debug-apk` artifact |
| Physical Android device QA | Not yet verified |
| Performance, thermal and memory profiling | Not yet verified |
| Production AAB/signing and Play Store compliance | Not yet verified |

**Release assessment:** this report is not a release certification. Do not label V10 release-ready until CI, artifact inspection and physical-device QA have passed.
