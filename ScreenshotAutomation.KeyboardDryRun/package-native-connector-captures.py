#!/usr/bin/env python3
"""Package native Entity type fullscreen captures into Reference Guide status rows.

The live automation produces trustworthy fullscreen PNG evidence from the app.
This script wraps those PNGs in editable Snagit `.snagx` containers using the
same emergency packaging path already used by CaptureRunner, then merges the
rows into a new effective status file.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import re
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path


DEFAULT_BASE_STATUS = Path(
    "/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Output/reference-guide-ui/"
    "reference-guide-effective-status-20260603-189-snagit.json"
)
DEFAULT_NATIVE_ROOT = Path(
    "/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Output/reference-guide-ui/"
    "reference-guide-entity-types-native-live-20260606"
)
DEFAULT_RUN_ROOT = Path(
    "/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Output/reference-guide-ui/"
    "reference-guide-entity-types-native-packaged-20260606"
)
DEFAULT_STATUS_OUTPUT = Path(
    "/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Output/reference-guide-ui/"
    "reference-guide-effective-status-20260606-native-packaged.json"
)
DEFAULT_STATUS_MD = Path(
    "/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Output/reference-guide-ui/"
    "reference-guide-effective-status-20260606-native-packaged.md"
)
PACKAGER_PATH = Path("/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Tools/build_referenceguide_snagit_packages.py")


def load_packager():
    spec = importlib.util.spec_from_file_location("referenceguide_snagit_packager", PACKAGER_PATH)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Unable to load packager from {PACKAGER_PATH}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def wsl_to_win(path: Path) -> str:
    text = str(path.resolve())
    if text.startswith("/mnt/") and len(text) > 6:
        drive = text[5].upper()
        rest = text[7:].replace("/", "\\")
        return f"{drive}:\\{rest}"
    return text.replace("/", "\\")


def win_to_wsl(value: str | None) -> Path | None:
    if not value:
        return None
    normalized = value.replace("\\", "/")
    match = re.match(r"^([A-Za-z]):/(.*)$", normalized)
    if match:
        return Path("/mnt") / match.group(1).lower() / match.group(2)
    return Path(normalized)


def source_exists(row: dict) -> bool:
    source = win_to_wsl(row.get("source_snagx"))
    export = win_to_wsl(row.get("export_png"))
    return bool(source and source.exists() and export and export.exists())


def section_counts(matrix: list[dict]) -> dict[str, dict[str, int]]:
    counts: dict[str, Counter] = defaultdict(Counter)
    for row in matrix:
        counts[row.get("level3") or ""]["draft"] += 1
    return {section: dict(counter) for section, counter in sorted(counts.items())}


def load_native_targets(native_root: Path) -> list[dict]:
    targets = []
    for report_path in sorted(native_root.glob("reference-guide/entity-types/*/*/report.json")):
        report = json.loads(report_path.read_text(encoding="utf-8-sig"))
        row = int(report["workbook_row"])
        topic = report["topic"]
        sub_section = report["sub_section"]
        output_relative = report_path.parent.relative_to(native_root)
        targets.append(
            {
                "workbook_row": row,
                "level3": sub_section,
                "topic": topic,
                "readiness": "manual_entity_type_native_fullscreen",
                "description": topic,
                "output_relative_path": str(output_relative).replace("/", "\\"),
                "export_png": report["export_png"],
                "completion_source": "native_fullscreen_capture",
                "route_text": report.get("route"),
            }
        )
    return sorted(targets, key=lambda item: int(item["workbook_row"]))


def build_status(base_status: dict, package_reports: list[dict], run_root: Path, run_name: str) -> dict:
    matrix_by_row = {int(row["workbook_row"]): row for row in base_status["matrix"]}
    for report in package_reports:
        target = report["target"]
        workbook_row = int(target["workbook_row"])
        matrix_by_row[workbook_row] = {
            "workbook_row": workbook_row,
            "level3": target["level3"],
            "topic": target["topic"],
            "readiness": target.get("readiness"),
            "description": target.get("description"),
            "output_relative_path": target.get("output_relative_path"),
            "effective_status": "draft",
            "completion_source": "snagit_package_from_native_fullscreen_png",
            "run_name": run_name,
            "bundle_directory": report["bundle_directory"],
            "route_json": report["route_json"],
            "report_json": report["report_json"],
            "publication_review_json": report["publication_review_json"],
            "export_png": report["export_png"],
            "source_snagx": report["source_snagx"],
            "source_evidence_png": report["source_evidence_png"],
            "original_completion_source": report.get("original_completion_source"),
            "original_readiness": report.get("original_readiness"),
            "message": (
                "Editable Snagit package generated from a live native fullscreen AnalyticsCreator capture. "
                "This is reviewable evidence but is not a direct Snagit-recorder capture."
            ),
        }

    matrix = [matrix_by_row[key] for key in sorted(matrix_by_row)]
    missing_source = [row["workbook_row"] for row in matrix if not source_exists(row)]
    missing_export = [
        row["workbook_row"]
        for row in matrix
        if not (win_to_wsl(row.get("export_png")) and win_to_wsl(row.get("export_png")).exists())
    ]
    source_counts = Counter(row.get("completion_source") for row in matrix)

    return {
        "manifest_version": 1,
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "selection_rule": (
            "Rows must have source.snagx and export.png. Existing status rows are preserved; "
            "Entity type rows use Snagit packages generated from live native fullscreen PNG captures."
        ),
        "target_count": len(matrix),
        "draft_count": sum(1 for row in matrix if row.get("effective_status") == "draft"),
        "remaining_count": len(missing_source) + len(missing_export),
        "all_snagit_gate": {
            "rows_with_source_snagx": len(matrix) - len(missing_source),
            "rows_missing_source_snagx": missing_source,
            "rows_with_export_png": len(matrix) - len(missing_export),
            "rows_missing_export_png": missing_export,
        },
        "completion_source_counts": dict(sorted(source_counts.items())),
        "by_section": section_counts(matrix),
        "package_run": {
            "run_name": run_name,
            "output_root": wsl_to_win(run_root),
            "package_count": len(package_reports),
        },
        "matrix": matrix,
    }


def write_markdown(status: dict, path: Path) -> None:
    lines = [
        "# Reference Guide Effective Status - Native Entity Types Packaged",
        "",
        f"Generated UTC: `{status['generated_utc']}`",
        "",
        "## Summary",
        "",
        f"- Matrix rows: `{status['target_count']}`",
        f"- Rows with `source.snagx`: `{status['all_snagit_gate']['rows_with_source_snagx']}`",
        f"- Rows with `export.png`: `{status['all_snagit_gate']['rows_with_export_png']}`",
        f"- Missing package artifacts: `{status['remaining_count']}`",
        "",
        "## Completion Source Counts",
        "",
    ]
    for key, value in status["completion_source_counts"].items():
        lines.append(f"- `{key}`: `{value}`")

    lines.extend(
        [
            "",
            "## Provenance",
            "",
            "Rows with `snagit_package_from_native_fullscreen_png` were captured live from AnalyticsCreator "
            "as fullscreen PNGs, then wrapped into editable `.snagx` packages. They are reviewable, but "
            "they are not direct Snagit-recorder captures.",
            "",
            "## Native Rows Added",
            "",
            "| Row | Sub-section | Topic | Source Snagit | Export PNG |",
            "|---:|---|---|---|---|",
        ]
    )
    for row in status["matrix"]:
        if row.get("completion_source") == "snagit_package_from_native_fullscreen_png":
            lines.append(
                f"| {row['workbook_row']} | {row['level3']} | {row['topic']} | "
                f"{row['source_snagx']} | {row['export_png']} |"
            )

    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-status", type=Path, default=DEFAULT_BASE_STATUS)
    parser.add_argument("--native-root", type=Path, default=DEFAULT_NATIVE_ROOT)
    parser.add_argument("--run-root", type=Path, default=DEFAULT_RUN_ROOT)
    parser.add_argument("--run-name", default="reference-guide-entity-types-native-packaged-20260606")
    parser.add_argument("--status-output", type=Path, default=DEFAULT_STATUS_OUTPUT)
    parser.add_argument("--status-md", type=Path, default=DEFAULT_STATUS_MD)
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    packager = load_packager()
    base_status = json.loads(args.base_status.read_text(encoding="utf-8"))
    targets = load_native_targets(args.native_root)
    if not targets:
        raise RuntimeError(f"No native entity type reports found under {args.native_root}")

    reports = []
    for index, target in enumerate(targets, start=1):
        print(f"[{index:02}/{len(targets):02}] package row {target['workbook_row']}: {target['topic']}")
        reports.append(packager.build_bundle(args.run_root, args.run_name, target))

    summary = {
        "manifest_version": 1,
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "run_name": args.run_name,
        "native_root": wsl_to_win(args.native_root),
        "output_root": wsl_to_win(args.run_root),
        "package_count": len(reports),
        "bundles": reports,
    }
    write_json(args.run_root / "batch-summary.json", summary)

    status = build_status(base_status, reports, args.run_root, args.run_name)
    write_json(args.status_output, status)
    write_markdown(status, args.status_md)
    print(f"packaged={len(reports)}")
    print(f"status_output={args.status_output}")
    print(f"status_md={args.status_md}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
