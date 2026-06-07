#!/usr/bin/env python3
"""Verify Reference Guide 189 route coverage against Snagit evidence.

The route recipe file is the execution source of truth. This verifier counts a
row as screenshot-complete only when the effective status matrix points to both
an existing source.snagx and an existing export.png.
"""

from __future__ import annotations

import argparse
import json
import re
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path


DEFAULT_ROUTES = Path(__file__).with_name("reference-guide-189-route-recipes.json")
DEFAULT_STATUS = Path(
    "/mnt/e/DDD/GitHub/gizmosql/CaptureRunner/Output/reference-guide-ui/"
    "reference-guide-effective-status-20260603-189-snagit.json"
)
DEFAULT_SNAGIT_SOURCE = Path("/mnt/c/Users/lainoborgo/Documents/Snagit")
DEFAULT_JSON = Path(__file__).with_name("reference-guide-189-evidence-status.json")
DEFAULT_MD = Path(__file__).with_name("reference-guide-189-evidence-status.md")


def win_to_wsl(value: str | None) -> Path | None:
    if not value:
        return None

    normalized = value.replace("\\", "/")
    match = re.match(r"^([A-Za-z]):/(.*)$", normalized)
    if match:
        drive = match.group(1).lower()
        return Path("/mnt") / drive / match.group(2)

    return Path(normalized)


def slug(value: str) -> str:
    text = value.strip().lower()
    text = re.sub(r"[^a-z0-9]+", "-", text)
    return text.strip("-")


def load_routes(path: Path) -> list[dict]:
    with path.open(encoding="utf-8") as handle:
        payload = json.load(handle)
    return payload["routes"]


def load_status_rows(path: Path) -> dict[int, dict]:
    with path.open(encoding="utf-8") as handle:
        payload = json.load(handle)
    rows: dict[int, dict] = {}
    for row in payload.get("matrix", []):
        workbook_row = row.get("workbook_row")
        if isinstance(workbook_row, int):
            rows[workbook_row] = row
    return rows


def expected_recording_name(route: dict, extension: str) -> str:
    return f" Row {route['workbook_row']} - {route['sub_section']} -  {route['topic']}.{extension}"


def classify(routes: list[dict], status_rows: dict[int, dict], snagit_source: Path) -> dict:
    required = []
    exceptions = []
    completed = []
    missing = []

    for route in sorted(routes, key=lambda item: item["workbook_row"]):
        is_exception = (
            route.get("screenshot_required") is False
            or route.get("route_status") == "no_screenshot_required"
        )
        if is_exception:
            exceptions.append(route)
            continue

        required.append(route)
        status = status_rows.get(route["workbook_row"])
        source = win_to_wsl(status.get("source_snagx") if status else None)
        export = win_to_wsl(status.get("export_png") if status else None)
        has_source = bool(source and source.exists())
        has_export = bool(export and export.exists())

        evidence = {
            "workbook_row": route["workbook_row"],
            "reference_path": route["reference_path"],
            "sub_section": route["sub_section"],
            "topic": route["topic"],
            "source_snagx": str(source) if source else None,
            "export_png": str(export) if export else None,
            "has_source_snagx": has_source,
            "has_export_png": has_export,
            "completion_source": status.get("completion_source") if status else None,
        }

        if has_source and has_export:
            completed.append(evidence)
            continue

        raw_snagx = snagit_source / expected_recording_name(route, "snagx")
        raw_snagxa = snagit_source / expected_recording_name(route, "snagxa")
        raw_mht = snagit_source / expected_recording_name(route, "mht")
        evidence.update(
            {
                "raw_snagit_recording_snagx": str(raw_snagx) if raw_snagx.exists() else None,
                "raw_snagit_recording_snagxa": str(raw_snagxa) if raw_snagxa.exists() else None,
                "raw_context_mht": str(raw_mht) if raw_mht.exists() else None,
                "route_recipe_steps": route.get("proposed_steps"),
            }
        )
        missing.append(evidence)

    return {
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "total_workbook_rows": len(routes),
        "screenshots_required": len(required),
        "screenshots_completed": len(completed),
        "no_screenshot_exceptions": len(exceptions),
        "missing_required_screenshots": len(missing),
        "completed_by_sub_section": dict(Counter(item["sub_section"] for item in completed)),
        "missing_by_sub_section": dict(Counter(item["sub_section"] for item in missing)),
        "raw_recordings_waiting_import": [
            item
            for item in missing
            if item["raw_snagit_recording_snagx"] or item["raw_snagit_recording_snagxa"]
        ],
        "exceptions": [
            {
                "workbook_row": item["workbook_row"],
                "reference_path": item["reference_path"],
                "reason": item.get("reason"),
            }
            for item in exceptions
        ],
        "completed": completed,
        "missing": missing,
    }


def write_markdown(status: dict, path: Path) -> None:
    lines = [
        "# Reference Guide 189 Evidence Status",
        "",
        f"Generated UTC: `{status['generated_utc']}`",
        "",
        "## Summary",
        "",
        f"- Workbook rows: `{status['total_workbook_rows']}`",
        f"- Screenshots required: `{status['screenshots_required']}`",
        f"- Screenshots completed with `source.snagx` and `export.png`: `{status['screenshots_completed']}`",
        f"- No-screenshot exceptions: `{status['no_screenshot_exceptions']}`",
        f"- Missing required screenshots: `{status['missing_required_screenshots']}`",
        f"- Raw Snagit recordings waiting import: `{len(status['raw_recordings_waiting_import'])}`",
        "",
        "## Missing By Sub-Section",
        "",
        "| Sub-section | Missing |",
        "|---|---:|",
    ]
    for sub_section, count in sorted(status["missing_by_sub_section"].items()):
        lines.append(f"| {sub_section} | {count} |")

    lines.extend(["", "## No-Screenshot Exceptions", "", "| Row | Reference path | Reason |", "|---:|---|---|"])
    for item in status["exceptions"]:
        lines.append(f"| {item['workbook_row']} | {item['reference_path']} | {item.get('reason') or ''} |")

    lines.extend(["", "## Missing Required Screenshots", "", "| Row | Reference path | Route recipe |", "|---:|---|---|"])
    for item in status["missing"]:
        lines.append(f"| {item['workbook_row']} | {item['reference_path']} | {item.get('route_recipe_steps') or ''} |")

    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--routes", type=Path, default=DEFAULT_ROUTES)
    parser.add_argument("--status", type=Path, default=DEFAULT_STATUS)
    parser.add_argument("--snagit-source", type=Path, default=DEFAULT_SNAGIT_SOURCE)
    parser.add_argument("--output-json", type=Path, default=DEFAULT_JSON)
    parser.add_argument("--output-md", type=Path, default=DEFAULT_MD)
    args = parser.parse_args()

    routes = load_routes(args.routes)
    status_rows = load_status_rows(args.status)
    report = classify(routes, status_rows, args.snagit_source)

    args.output_json.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    write_markdown(report, args.output_md)

    print(f"workbook_rows={report['total_workbook_rows']}")
    print(f"screenshots_required={report['screenshots_required']}")
    print(f"screenshots_completed={report['screenshots_completed']}")
    print(f"no_screenshot_exceptions={report['no_screenshot_exceptions']}")
    print(f"missing_required_screenshots={report['missing_required_screenshots']}")
    print(f"raw_recordings_waiting_import={len(report['raw_recordings_waiting_import'])}")
    print(f"output_json={args.output_json}")
    print(f"output_md={args.output_md}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
