#!/usr/bin/env python3
"""Static preflight for the isolated GRAND LAGOON A/B preview integration."""
from __future__ import annotations
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
checks: list[tuple[str, bool, str]] = []


def check(name: str, ok: bool, detail: str) -> None:
    checks.append((name, bool(ok), detail))


def read(path: str) -> str:
    candidate = ROOT / path
    return candidate.read_text(encoding="utf-8") if candidate.is_file() else ""


controller = read("src/world/grand_lagoon_preview.gd")
scene_a = read("scenes/world/previews/grand_lagoon_preview_a.tscn")
scene_b = read("scenes/world/previews/grand_lagoon_preview_b.tscn")
runtime_test = read("tests/grand_lagoon_preview_check.gd")
android = read(".github/workflows/android.yml")
qa = read(".github/workflows/qa.yml")
project = read("project.godot")
metro = read("scenes/world/chunks/metro_center.tscn")
wrapper = read("scenes/world/landmarks/driveable_bridge_v5.tscn")
bridge_script = read("src/world/driveable_bridge_v5.gd")

check("controller", bool(controller), "preview controller exists")
check("A_B_scenes", bool(scene_a) and bool(scene_b), "both variants exist")
check("root_bootstrap", 'script = ExtResource("2_preview")' in scene_a and 'world_root_path = NodePath("MetropolisWorld")' in scene_a, "root enters before streamed world")
check("same_world", 'path="res://scenes/world/metropolis_world.tscn"' in scene_a and 'path="res://scenes/world/metropolis_world.tscn"' in scene_b, "both variants use the same streamed world")
check("variant_values", 'variant_id = "A"' in scene_a and 'variant_id = "B"' in scene_b, "selectors are distinct")

resource_paths = sorted(set(re.findall(r'"(res://[^"\n]+)"', controller)))
missing = [path for path in resource_paths if not (ROOT / path.removeprefix("res://")).is_file()]
check("resource_paths", not missing, ", ".join(missing) if missing else f"{len(resource_paths)} referenced resources exist")

check("V5_wrapper", 'path="res://scenes/world/landmarks/driveable_bridge_v5.tscn"' in metro and "FuturisticBridge_Main" in metro, "metro_center keeps the approved wrapper")
check("V5_script", 'path="res://src/world/driveable_bridge_v5.gd"' in wrapper and "futuristic_bridge_v5_v2.glb" in bridge_script, "wrapper resolves the approved GLB")
check("V5_transform", "position = Vector3(0, 0, -92)" in metro and "rotation_degrees = Vector3(0, 0, 0)" in metro and "scale = Vector3(0.85, 0.85, 0.85)" in metro, "protected transform unchanged")

legacy_v2_asset = ROOT / "assets/world" / ("futuristic_bridge_" + "v2.glb")
check("legacy_V2_asset_removed", not legacy_v2_asset.exists(), "obsolete V2 bridge model must not be tracked in the active project")

values = {name: float(value) for name, value in re.findall(r"const (LAKE_START_Z|LAKE_END_Z|LAKE_MAX_HALF_WIDTH|LAKE_SURFACE_Y|BRIDGE_CROSSING_Z) := (-?[0-9.]+)", controller)}
expected = {"LAKE_START_Z": -365.0, "LAKE_END_Z": -12.0, "LAKE_MAX_HALF_WIDTH": 120.0, "LAKE_SURFACE_Y": -0.08, "BRIDGE_CROSSING_Z": -92.0}
check("preview_footprint", values == expected, str(values))

if values == expected:
    t = (values["BRIDGE_CROSSING_Z"] - values["LAKE_START_Z"]) / (values["LAKE_END_Z"] - values["LAKE_START_Z"])
    n = 2.0 * t - 1.0
    wobble = 1.0 + 0.045 * math.sin(t * math.tau * 3.0 + 0.4) + 0.025 * math.cos(t * math.tau * 5.0)
    width = 2.0 * min(values["LAKE_MAX_HALF_WIDTH"] * math.sqrt(max(1.0 - n * n, 0.0)) * wobble, values["LAKE_MAX_HALF_WIDTH"])
else:
    width = 0.0
check("bridge_crossing_width", 210.0 <= width <= 211.0, f"{width:.2f} m")

check("fountain_model_mount", '"res://assets/world/modern_fountain.glb"' in controller and "ApprovedFountainGLB" in controller, "controller explicitly mounts approved GLB on Android")
check("runtime_test_wiring", bool(runtime_test) and "grand_lagoon_preview_check.tscn" in android and "grand_lagoon_preview_check.tscn" in qa, "Godot runtime test is wired into both workflows")
check("static_preflight_wiring", "verify_grand_lagoon_preview.py" in android and "verify_grand_lagoon_preview.py" in qa, "static preflight is wired")
check("android_manual_only", re.search(r"(?m)^on:\s*$", android) is not None and re.search(r"(?m)^  workflow_dispatch:\s*$", android) is not None and re.search(r"(?m)^  (?:push|pull_request):", android) is None, "Android APK workflow remains manual-only")
check("preview_export_choices", all(token in android for token in ("production", "- A", "- B")), "manual workflow offers production/A/B")
check("production_scene", 'run/main_scene="res://scenes/ui/main_menu.tscn"' in project, "project main scene remains production menu")

regions = json.loads(read("data/world/regions.json"))
chunk_map = {str(chunk.get("id", "")): (int(chunk.get("gx", 0)), int(chunk.get("gz", 0))) for region in regions.get("regions", []) for chunk in region.get("chunks", [])}
check("affected_chunks", chunk_map.get("metro_center") == (0, 0) and chunk_map.get("metro_north") == (0, -1), "the planned lake spans MetroCenter and MetroNorth")
check("mountain_regions_preserved", chunk_map.get("mountain_pass") == (-2, 0) and chunk_map.get("mountain_ridge") == (-2, -1), "mountain pass and ridge remain registered in the world map")

design = json.loads(read("data/world/world_design.json"))
bridge = design.get("bridge", {})
check("bridge_metadata", bridge.get("asset") == "res://assets/world/futuristic_bridge_v5_v2.glb" and bridge.get("scene") == "res://scenes/world/landmarks/driveable_bridge_v5.tscn" and bridge.get("position") == [0, 0, -92] and bridge.get("rotation_y_deg") == 0 and bridge.get("scale") == 0.85 and bridge.get("world_roadway_axis") == "X", "design metadata points only to the protected V5 bridge and matches its live scene")

check("A_B_branch_gate", "github.ref == 'refs/heads/feature/v12-complete-integration' || (github.ref == 'refs/heads/main' && inputs.preview_variant == 'production')" in android and "Enforce A/B source and scene lineage" in android, "A/B exports are blocked on main and require the active integration branch")
check("build_provenance", "Record APK source provenance" in android and "GITHUB_SHA" in android and "build/out/build-info.txt" in android, "every APK artifact records variant, branch and commit")

for name, ok, detail in checks:
    print(("PASS" if ok else "FAIL") + f" {name}: {detail}")
failed = [name for name, ok, _ in checks if not ok]
print(f"\nGRAND LAGOON STATIC PREFLIGHT — {len(checks) - len(failed)} passed, {len(failed)} failed")
sys.exit(1 if failed else 0)
