# SPEED STORM — Branch and Repository Layout

## Branch ownership

| Branch | Role | Rule |
|---|---|---|
| `main` | Release/integration target | No direct feature work; accept reviewed pull requests only. |
| `feature/v12-complete-integration` | Active V12 integration PR | Single working branch for the current driving, physics and V5 world integration. Keep it synchronized with `main`. |
| `fix/v5-bridge-scene-and-ci` | V5 bridge/CI validation reference | Retain as a validation/reference branch. Do not develop a second copy of the V12 integration here. |
| `feature/<work-package>` | Future isolated work | Create from the updated integration branch; keep each package in one PR and run the same QA gate. |

Older experiment branches remain as history until their unique work has been reviewed. Do not delete, force-push or merge them wholesale just to reduce the branch list. Select individual commits or files through a reviewed PR.

## File ownership

- `assets/audio`, `assets/collision`, `assets/shaders`, `assets/ui`, `assets/vehicles`, `assets/world`: authored game assets, grouped by resource type.
- `data/customization`, `data/localization`, `data/missions`, `data/vehicles`, `data/world`: runtime data and manifests only.
- `scenes/ui`, `scenes/world/chunks`, `scenes/world/landmarks`: reusable Godot scenes.
- `src/<domain>`: GDScript behavior; keep physics, UI, traffic, world and core services in their existing domain folders.
- `tests`: Godot test scenes/scripts; `tools/qa`: deterministic static preflight tools.
- `docs`: architecture, work-package and release documentation.
- `.github/workflows`: one PR QA workflow; Android APK export remains a separate manual `main`-only gate.

## Naming and generated files

Use lowercase `snake_case` for new source/data/asset filenames. Do not use spaces, parentheses, duplicate suffixes such as `(1)`, or manually copied backup files. Use explicit semantic variants such as `mountain_rocks_variant_v2.glb` where a second authored variant is intentional.

Keep `.godot/`, import caches, generated `.translation` files, `build/`, APK/AAB outputs, local Android properties and signing keys out of Git. Never commit keystore files, passwords, `.env` files or local machine configuration.

Use the intended format for each responsibility: GLB for authored 3D assets, TSCN for reusable assembled scenes, GD for behavior, GDSHADER for rendering effects, and JSON/CSV for data. Do not replace authored environment assets with procedural placeholder primitives during visual integration.

## Required change sequence

1. Fetch the latest `main` and the selected feature branch; confirm the feature branch includes current `main` before editing.
2. Make changes in one feature/work-package branch. Preserve protected assets and transforms unless a separate approved task explicitly changes them.
3. Run `python3 tools/qa/verify_repository_integrity.py`, Godot 4.3 import, unit tests and smoke tests.
4. Review `git diff --check`, the changed-file list, resource-path changes and generated/untracked files.
5. Push once and use the PR QA result. Do not trigger Android export from feature branches; run the manual APK gate only after the release gate is approved.

The local stale branch `fix/activate-approved-bridge-v5` is not a remote source of truth. Preserve its dirty worktree before switching to the canonical remote integration branch; never reset or clean it before a backup has been verified.
