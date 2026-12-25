#!/usr/bin/env python3
"""Static repository integrity gate for SPEED STORM; no Godot runtime required."""
from __future__ import annotations

import csv
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FAILURES: list[str] = []
PASSES = 0


def check(label: str, ok: bool, detail: str = "") -> None:
    global PASSES
    if ok:
        PASSES += 1
        print(f"PASS {label}")
    else:
        FAILURES.append(label + (f": {detail}" if detail else ""))
        print(f"FAIL {label}" + (f": {detail}" if detail else ""))


def resource_exists(uri: str) -> bool:
    if not uri.startswith("res://"):
        return True
    relative = uri[6:].split("::", 1)[0]
    target = (ROOT / relative).resolve()
    try:
        target.relative_to(ROOT.resolve())
    except ValueError:
        return False
    return target.exists()


def collect_resource_uris(value: object, found: list[str]) -> None:
    if isinstance(value, dict):
        for child in value.values():
            collect_resource_uris(child, found)
    elif isinstance(value, list):
        for child in value:
            collect_resource_uris(child, found)
    elif isinstance(value, str) and value.startswith("res://"):
        found.append(value)


project_path = ROOT / "project.godot"
preset_path = ROOT / "export_presets.cfg"
android_workflow_path = ROOT / ".github/workflows/android.yml"
qa_workflow_path = ROOT / ".github/workflows/qa.yml"
ignore_path = ROOT / ".gitignore"
attributes_path = ROOT / ".gitattributes"

check("project.godot exists", project_path.is_file())
check("export_presets.cfg exists", preset_path.is_file())
check("Android and PR QA workflows exist", android_workflow_path.is_file() and qa_workflow_path.is_file())

project_text = project_path.read_text(encoding="utf-8") if project_path.is_file() else ""
preset_text = preset_path.read_text(encoding="utf-8") if preset_path.is_file() else ""

main_match = re.search(r'^run/main_scene="([^"]+)"', project_text, re.M)
main_scene = main_match.group(1) if main_match else ""
check("configured main scene resolves", bool(main_scene) and resource_exists(main_scene), main_scene)

project_version = re.search(r'^config/version="([^"]+)"', project_text, re.M)
export_version = re.search(r'^version/name="([^"]+)"', preset_text, re.M)
check(
    "project and Android preset versions match",
    bool(project_version and export_version and project_version.group(1) == export_version.group(1)),
    f"project={project_version.group(1) if project_version else 'missing'}, preset={export_version.group(1) if export_version else 'missing'}",
)

package_id = re.search(r'^package/unique_name="([^"]+)"', preset_text, re.M)
check("Android package ID is configured", bool(package_id and package_id.group(1) == "com.aetherdrive.game"))
check("Android preset targets ARM64 only", "architectures/arm64-v8a=true" in preset_text and "architectures/armeabi-v7a=false" in preset_text)

# Validate explicit resource paths in project settings, scenes and GDScript loaders.
resource_uris: list[str] = []
resource_uris.extend(re.findall(r'(?:path|run/main_scene)="(res://[^"]+)"', project_text))
for directory in (ROOT / "scenes", ROOT / "src", ROOT / "tests"):
    if not directory.exists():
        continue
    for source in directory.rglob("*"):
        if not source.is_file() or source.suffix not in {".tscn", ".gd"}:
            continue
        text = source.read_text(encoding="utf-8", errors="replace")
        if source.suffix == ".tscn":
            resource_uris.extend(re.findall(r'path="(res://[^"]+)"', text))
        else:
            resource_uris.extend(re.findall(r'(?:preload|load|load_threaded_request)\(\s*"(res://[^"]+)"', text))

json_ok = True
for json_path in sorted(ROOT.rglob("*.json")):
    if any(part in {".git", ".godot", "build"} for part in json_path.parts):
        continue
    try:
        payload = json.loads(json_path.read_text(encoding="utf-8"))
        collect_resource_uris(payload, resource_uris)
    except Exception as exc:
        json_ok = False
        check(f"valid JSON: {json_path.relative_to(ROOT)}", False, str(exc))
check("all JSON data and manifests parse", json_ok)

generated_translation_uris = {
    "res://data/localization/translations.en.translation",
    "res://data/localization/translations.ar.translation",
}
# Godot generates these resources from the tracked CSV on the first editor import.
missing_uris = sorted({
    uri for uri in resource_uris
    if not resource_exists(uri) and uri not in generated_translation_uris
})
check("all static res:// references resolve (allowing first-import translations)", not missing_uris, "; ".join(missing_uris[:12]))

# Translation CSV requires a unique key and consistent column count.
translation_path = ROOT / "data/localization/translations.csv"
try:
    with translation_path.open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.reader(handle))
    widths = {len(row) for row in rows if row}
    keys = [row[0].strip() for row in rows[1:] if row and row[0].strip()]
    translations_ok = bool(rows and len(rows[0]) >= 2 and widths == {len(rows[0])} and len(keys) == len(set(keys)))
    check("translation CSV has unique keys and consistent columns", translations_ok)
except Exception as exc:
    check("translation CSV is readable", False, str(exc))

# Guard the specifically approved V5 bridge model, wrapper and placement.
bridge_model = ROOT / "assets/world/futuristic_bridge_v5_v2.glb"
bridge_collision = ROOT / "assets/collision/futuristic_bridge_v5_roadway.json"
bridge_scene = ROOT / "scenes/world/landmarks/driveable_bridge_v5.tscn"
metro_scene = ROOT / "scenes/world/chunks/metro_center.tscn"
check("Bridge V5 authored model, collision data and wrapper exist", all(p.is_file() for p in (bridge_model, bridge_collision, bridge_scene)))
metro_text = metro_scene.read_text(encoding="utf-8") if metro_scene.is_file() else ""
bridge_marker = '[node name="FuturisticBridge_Main"'
start = metro_text.find(bridge_marker)
end = metro_text.find("\n[node ", start + 1) if start >= 0 else -1
bridge_block = metro_text[start:end] if start >= 0 and end > start else ""
bridge_transform_ok = all(token in bridge_block for token in (
    'instance=ExtResource("2_brg")',
    "position = Vector3(0, 0, -92)",
    "rotation_degrees = Vector3(0, 0, 0)",
    "scale = Vector3(0.85, 0.85, 0.85)",
))
check("approved Bridge V5 scene placement is unchanged", bridge_transform_ok)

# File hygiene: reject generated artifacts, copies, spaces and ambiguous suffixes.
protected_roots = ("assets", "data", "scenes", "src", "tests", "tools")
for relative_root in protected_roots:
    source_root = ROOT / relative_root
    bad_paths: list[str] = []
    if source_root.exists():
        for candidate in source_root.rglob("*"):
            if not candidate.is_file():
                continue
            lower_name = candidate.name.lower()
            if lower_name.endswith((".bak", ".tmp", ".patch", ".apk", ".aab", ".zip")) or ".bak_" in lower_name:
                bad_paths.append(str(candidate.relative_to(ROOT)))
            if any(char in candidate.name for char in (" ", "(", ")")):
                bad_paths.append(str(candidate.relative_to(ROOT)) + " [noncanonical filename]")
    check(f"clean names and no generated files in {relative_root}/", not bad_paths, "; ".join(bad_paths[:8]))

ignore_text = ignore_path.read_text(encoding="utf-8") if ignore_path.is_file() else ""
ignore_ok = all(token in ignore_text for token in (".godot/", "*.translation", "/build/", "*.jks", "*.keystore", ".env"))
check("Git ignores Godot caches, build outputs and local secrets", ignore_ok)
attributes_text = attributes_path.read_text(encoding="utf-8") if attributes_path.is_file() else ""
check("Git attributes keep GLB assets binary", "*.glb binary" in attributes_text)

# Android APK export remains manual. A/B previews are integration-only;
# the default main branch may export production builds only.
android_text = android_workflow_path.read_text(encoding="utf-8") if android_workflow_path.is_file() else ""
manual_only = bool(re.search(r'^\s*workflow_dispatch:\s*

qa_text = qa_workflow_path.read_text(encoding="utf-8") if qa_workflow_path.is_file() else ""
qa_ok = "pull_request:" in qa_text and "branches: [ main ]" in qa_text and "res://tests/test_runner.tscn" in qa_text and "res://tests/smoke_check.tscn" in qa_text and "--export-debug" not in qa_text
check("PR QA runs import and tests without exporting an APK", qa_ok)

print(f"\nREPOSITORY INTEGRITY — PASSED: {PASSES} | FAILED: {len(FAILURES)}")
if FAILURES:
    for failure in FAILURES:
        print(" - " + failure)
    sys.exit(1)
, android_text, re.M)) and not bool(
    re.search(r'^\s*(?:push|pull_request):\s*

qa_text = qa_workflow_path.read_text(encoding="utf-8") if qa_workflow_path.is_file() else ""
qa_ok = "pull_request:" in qa_text and "branches: [ main ]" in qa_text and "res://tests/test_runner.tscn" in qa_text and "res://tests/smoke_check.tscn" in qa_text and "--export-debug" not in qa_text
check("PR QA runs import and tests without exporting an APK", qa_ok)

print(f"\nREPOSITORY INTEGRITY — PASSED: {PASSES} | FAILED: {len(FAILURES)}")
if FAILURES:
    for failure in FAILURES:
        print(" - " + failure)
    sys.exit(1)
, android_text, re.M)
)
expected_branch_policy = (
    "if: github.ref == 'refs/heads/feature/v12-complete-integration' || "
    "(github.ref == 'refs/heads/main' && inputs.preview_variant == 'production')"
)
ab_guard = (
    "if: \${{ inputs.preview_variant == 'A' || inputs.preview_variant == 'B' }}" in android_text
    and 'GITHUB_REF" != "refs/heads/feature/v12-complete-integration"' in android_text
)
main_gate = expected_branch_policy in android_text and ab_guard
check(
    "Android APK export is manual; A/B are integration-only and main is production-only",
    manual_only and main_gate,
)

qa_text = qa_workflow_path.read_text(encoding="utf-8") if qa_workflow_path.is_file() else ""
qa_ok = "pull_request:" in qa_text and "branches: [ main ]" in qa_text and "res://tests/test_runner.tscn" in qa_text and "res://tests/smoke_check.tscn" in qa_text and "--export-debug" not in qa_text
check("PR QA runs import and tests without exporting an APK", qa_ok)

print(f"\nREPOSITORY INTEGRITY — PASSED: {PASSES} | FAILED: {len(FAILURES)}")
if FAILURES:
    for failure in FAILURES:
        print(" - " + failure)
    sys.exit(1)
