#!/usr/bin/env python3
"""
Generate a workbook-derived 189-row Reference Guide screenshot manifest.

The output is intentionally honest about route readiness:
- workbook rows that can be matched to existing display-map-45 routes carry those keys;
- rows without a proven route get a fail-fast expected title so they cannot
  silently capture the wrong screen;
- every row carries a screen_map with static button/variable counts when a
  source XAML file can be resolved.
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import zipfile
from collections import Counter, defaultdict
from datetime import date
from pathlib import Path
from xml.etree import ElementTree as ET


WORKBOOK_DEFAULT = Path("/mnt/e/Clients/AnalyticsCreator/Project/SourceCode_Version_3_7_0_7/ReferenceGuideStructure.xlsx")
AUTOMATION_ROOT_DEFAULT = Path("/mnt/e/DDD/GitHub/AnalyticsCreator_UIAutomation")
FRONTEND_ROOT_DEFAULT = Path("/mnt/e/Clients/AnalyticsCreator/SourceCode_080426/AnalyticsCreator.Frontend")

BUTTON_TAGS = {
    "Button",
    "RibbonButton",
    "ToggleButton",
    "RepeatButton",
    "MenuItem",
}

VARIABLE_TAGS = {
    "CheckBox",
    "ComboBox",
    "DataGrid",
    "DataGridCheckBoxColumn",
    "DataGridComboBoxColumn",
    "DataGridTextColumn",
    "DatePicker",
    "ListBox",
    "PasswordBox",
    "RadioButton",
    "TextBox",
    "TreeView",
}

ENTITY_SCREEN_MAP = {
    "Connector types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailConnectors.xaml",
        "screen_group": "entity-types/connector-types/detail-connectors",
        "variant_field": "connector_type",
        "variant_control": "cboType",
        "variant_note": "Same connector detail page; only Connector type dropdown value changes.",
    },
    "Source types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailSource.xaml",
        "screen_group": "entity-types/source-types/detail-source",
        "variant_field": "source_type",
        "variant_control": "cboSourceType",
        "variant_note": "Same source detail page; only Source type dropdown value changes.",
    },
    "Table types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailObjects.xaml",
        "screen_group": "entity-types/table-types/detail-objects",
        "variant_field": "table_type",
        "variant_control": "cboTableType",
        "variant_note": "Same table detail page; only Table Type dropdown value changes.",
    },
    "Transformation types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailTransformations.xaml",
        "screen_group": "entity-types/transformation-types/detail-transformations",
        "variant_field": "transformation_type",
        "variant_control": "cboTransType",
        "variant_note": "Same transformation detail page; only transformation type value changes.",
    },
    "Transformation historization types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailTransformations.xaml",
        "screen_group": "entity-types/transformation-historization-types/detail-transformations",
        "variant_field": "transformation_historization_type",
        "variant_control": "cboHistType",
        "variant_note": "Same transformation detail page; only historization type value changes.",
    },
    "Join historization types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailReferences.xaml",
        "screen_group": "entity-types/join-historization-types/detail-references",
        "variant_field": "join_historization_type",
        "variant_control": "cboJoinHist",
        "variant_note": "Same table-reference detail page; only join historization value changes.",
    },
    "Package types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailPackages.xaml",
        "screen_group": "entity-types/package-types/detail-packages",
        "variant_field": "package_type",
        "variant_control": "txtType",
        "variant_note": "Same package detail page; package type value changes.",
    },
    "SQL Script types": {
        "source_path": "AnalyticsCreator.Frontend/DetailPages/DetailScript.xaml",
        "screen_group": "entity-types/sql-script-types/detail-script",
        "variant_field": "sql_script_type",
        "variant_control": "cboScriptType",
        "variant_note": "Same script detail page; only Script type dropdown value changes.",
    },
    "Schema types": {
        "source_path": "AnalyticsCreator.Frontend/SearchPages/ConfigSchemas.xaml",
        "screen_group": "entity-types/schema-types/config-schemas",
        "variant_field": "schema_type",
        "variant_control": "cboSchemaType",
        "variant_note": "Same schema configuration grid; only SchemaType value changes.",
    },
}

UI_SUB_SECTION_SCREEN_MAP = {
    "Toolbar": {
        "source_path": "AnalyticsCreator.Frontend/MainWindow.xaml",
        "screen_group": "user-interface/toolbar/main-window-ribbon",
        "variant_field": "toolbar_topic",
        "variant_control": "MainWindow ribbon",
        "variant_note": "Same main window/ribbon surface; workbook topic identifies the toolbar area/tab.",
    },
    "Navigation tree": {
        "source_path": "AnalyticsCreator.Frontend/MainWindow.xaml",
        "screen_group": "user-interface/navigation-tree/main-window-tree",
        "variant_field": "navigation_tree_topic",
        "variant_control": "tvRepository",
        "variant_note": "Same main window/navigation tree surface; workbook topic identifies the selected tree area.",
    },
    "Dataflow diagram": {
        "source_path": "AnalyticsCreator.Frontend/Architecture.xaml",
        "screen_group": "user-interface/dataflow-diagram/architecture",
        "variant_field": "diagram_topic",
        "variant_control": "Architecture page",
        "variant_note": "Same dataflow diagram surface; workbook topic identifies the diagram object or action focus.",
    },
}

UI_TOPIC_SOURCE_MAP = {
    "Pages": {
        "Connector": "AnalyticsCreator.Frontend/DetailPages/DetailConnectors.xaml",
        "Export": "AnalyticsCreator.Frontend/DetailPages/DetailExport.xaml",
        "OLAP Hierarchy": "AnalyticsCreator.Frontend/DetailPages/DetailHierarchies.xaml",
        "Historization": "AnalyticsCreator.Frontend/DetailPages/DetailHist.xaml",
        "Import": "AnalyticsCreator.Frontend/DetailPages/DetailImp.xaml",
        "Index": "AnalyticsCreator.Frontend/DetailPages/DetailIndexes.xaml",
        "Macro": "AnalyticsCreator.Frontend/DetailPages/DetailMacros.xaml",
        "Model Dimension": "AnalyticsCreator.Frontend/DetailPages/DetailModDimensions.xaml",
        "Model Fact": "AnalyticsCreator.Frontend/DetailPages/DetailModFacts.xaml",
        "Table": "AnalyticsCreator.Frontend/DetailPages/DetailObjects.xaml",
        "Object script": "AnalyticsCreator.Frontend/DetailPages/DetailObjectScripts.xaml",
        "Package": "AnalyticsCreator.Frontend/DetailPages/DetailPackages.xaml",
        "OLAP Partition": "AnalyticsCreator.Frontend/DetailPages/DetailPartitions.xaml",
        "Persisting": "AnalyticsCreator.Frontend/DetailPages/DetailPers.xaml",
        "Predefined transformation": "AnalyticsCreator.Frontend/DetailPages/DetailPredefinedTransformations.xaml",
        "Table reference": "AnalyticsCreator.Frontend/DetailPages/DetailReferences.xaml",
        "OLAP role": "AnalyticsCreator.Frontend/DetailPages/DetailRoles.xaml",
        "SQL Script": "AnalyticsCreator.Frontend/DetailPages/DetailScript.xaml",
        "Snapshot group": "AnalyticsCreator.Frontend/DetailPages/DetailSnapshotGroup.xaml",
        "Snapshot": "AnalyticsCreator.Frontend/DetailPages/DetailSnapshots.xaml",
        "Source": "AnalyticsCreator.Frontend/DetailPages/DetailSource.xaml",
        "Source refererence": "AnalyticsCreator.Frontend/DetailPages/DetailSrcReferences.xaml",
        "Star": "AnalyticsCreator.Frontend/DetailPages/DetailStars.xaml",
        "Transformation": "AnalyticsCreator.Frontend/DetailPages/DetailTransformations.xaml",
        "Users in user group": "AnalyticsCreator.Frontend/DetailPages/DetailUserRoles.xaml",
        "Deployment": "AnalyticsCreator.Frontend/DetailPages/NewSSIS.xaml",
    },
    "Lists": {
        "Encrypted strings": "AnalyticsCreator.Frontend/SearchPages/ConfigEncryptedStrings.xaml",
        "Galaxies": "AnalyticsCreator.Frontend/SearchPages/ConfigGalaxies.xaml",
        "Layers": "AnalyticsCreator.Frontend/SearchPages/ConfigLayers.xaml",
        "Models": "AnalyticsCreator.Frontend/SearchPages/ConfigModels.xaml",
        "Schemas": "AnalyticsCreator.Frontend/SearchPages/ConfigSchemas.xaml",
        "Connectors": "AnalyticsCreator.Frontend/SearchPages/SearchConnectors.xaml",
        "Deploymens": "AnalyticsCreator.Frontend/SearchPages/SearchDeployments.xaml",
        "Exports": "AnalyticsCreator.Frontend/SearchPages/SearchExports.xaml",
        "Object group content": "AnalyticsCreator.Frontend/SearchPages/SearchGroupObjects.xaml",
        "Hierarchies": "AnalyticsCreator.Frontend/SearchPages/SearchHierarchies.xaml",
        "Historizations": "AnalyticsCreator.Frontend/SearchPages/SearchHist.xaml",
        "Imports": "AnalyticsCreator.Frontend/SearchPages/SearchImports.xaml",
        "Indexes": "AnalyticsCreator.Frontend/SearchPages/SearchIndexes.xaml",
        "Macros": "AnalyticsCreator.Frontend/SearchPages/SearchMacros.xaml",
        "Tables": "AnalyticsCreator.Frontend/SearchPages/SearchObjects.xaml",
        "Object Scripts": "AnalyticsCreator.Frontend/SearchPages/SearchObjectScript.xaml",
        "Packages": "AnalyticsCreator.Frontend/SearchPages/SearchPackages.xaml",
        "Parameters": "AnalyticsCreator.Frontend/SearchPages/SearchParameter.xaml",
        "Partitions": "AnalyticsCreator.Frontend/SearchPages/SearchPartitions.xaml",
        "Predefined transformations": "AnalyticsCreator.Frontend/SearchPages/SearchPredifinedTransformations.xaml",
        "Table references": "AnalyticsCreator.Frontend/SearchPages/SearchReferences.xaml",
        "OLAP roles": "AnalyticsCreator.Frontend/SearchPages/SearchRoles.xaml",
        "SQL Script": "AnalyticsCreator.Frontend/SearchPages/SearchScripts.xaml",
        "Snapshot groups": "AnalyticsCreator.Frontend/SearchPages/SearchSnapshotGroups.xaml",
        "Snapshots": "AnalyticsCreator.Frontend/SearchPages/SearchSnapshots.xaml",
        "Sources": "AnalyticsCreator.Frontend/SearchPages/SearchSources.xaml",
        "Source references": "AnalyticsCreator.Frontend/SearchPages/SearchSrcReferences.xaml",
        "Datamart stars": "AnalyticsCreator.Frontend/SearchPages/SearchStars.xaml",
        "Transformations": "AnalyticsCreator.Frontend/SearchPages/SearchTransformations.xaml",
        "User groups": "AnalyticsCreator.Frontend/SearchPages/SearchUserGroups.xaml",
    },
    "Dialogs": {
        "About": "AnalyticsCreator.Frontend/Dialogs/About.xaml",
        "Interface settings": "AnalyticsCreator.Frontend/Dialogs/ACSettings.xaml",
        "DWH settings": "AnalyticsCreator.Frontend/Dialogs/DWHsettings.xaml",
        "Error description": "AnalyticsCreator.Frontend/Dialogs/ErrorWindow.xaml",
        "EULA": "AnalyticsCreator.Frontend/Dialogs/EULAWindow.xaml",
        "Input dialog": "AnalyticsCreator.Frontend/Dialogs/InputDialog.xaml",
        "Input dialog with dropbox": "AnalyticsCreator.Frontend/Dialogs/InputDialogCombo.xaml",
        "Open/save in cloud": "AnalyticsCreator.Frontend/Dialogs/ListFilesWindow.xaml",
        "Login": "AnalyticsCreator.Frontend/Dialogs/LoginWindow.xaml",
        "Preview source data": "AnalyticsCreator.Frontend/Dialogs/Preview.xaml",
        "Upgrade repository": "AnalyticsCreator.Frontend/Dialogs/PublishDatabase.xaml",
        "Refresh source metadata": "AnalyticsCreator.Frontend/Dialogs/RefreshSources.xaml",
        "Search": "AnalyticsCreator.Frontend/Dialogs/SearchDialog.xaml",
        "Object groups": "AnalyticsCreator.Frontend/Dialogs/SearchGroups.xaml",
        "Tumbnail diagram": "AnalyticsCreator.Frontend/Dialogs/SmallDiagram.xaml",
        "Source constraints": "AnalyticsCreator.Frontend/Dialogs/SourceConstraint.xaml",
        "Synchronize DWH": "AnalyticsCreator.Frontend/Dialogs/Synchronise.xaml",
    },
    "Wizards": {
        "Hash keys": "AnalyticsCreator.Frontend/Dialogs/Assistent_Hash.xaml",
        "Create calendar dimension": "AnalyticsCreator.Frontend/Assistents/Assistent_NewDateTrans.xaml",
        "DWH wizard": "AnalyticsCreator.Frontend/Assistents/Assistent_NewDWH.xaml",
        "Create export": "AnalyticsCreator.Frontend/Assistents/Assistent_NewExport.xaml",
        "Create historization": "AnalyticsCreator.Frontend/Assistents/Assistent_NewHist.xaml",
        "Create import": "AnalyticsCreator.Frontend/Assistents/Assistent_NewImp.xaml",
        "Persist transformation": "AnalyticsCreator.Frontend/Assistents/Assistent_NewPers.xaml",
        "Create snapshot dimension": "AnalyticsCreator.Frontend/Assistents/Assistent_NewSnapshotTrans.xaml",
        "Create source": "AnalyticsCreator.Frontend/Assistents/Assistent_NewSource.xaml",
        "Create time dimension": "AnalyticsCreator.Frontend/Assistents/Assistent_NewTimeTrans.xaml",
        "Create transformation": "AnalyticsCreator.Frontend/Assistents/Assistent_NewTransformation.xaml",
        "Create DataVault object": "AnalyticsCreator.Frontend/Assistents/Assistent_NewVault.xaml",
        "Run object script": "AnalyticsCreator.Frontend/Assistents/AssistentRunScript.xaml",
    },
}

KNOWN_SOURCE_GROUPS = {
    "SearchPages": "Lists",
    "Dialogs": "Dialogs",
    "Assistents": "Wizards",
    "DetailPages": "Pages",
}


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Reference Guide 189 screenshot manifest from workbook.")
    parser.add_argument("--workbook", type=Path, default=WORKBOOK_DEFAULT)
    parser.add_argument("--sheet", default="ReferenceGuide")
    parser.add_argument("--automation-root", type=Path, default=AUTOMATION_ROOT_DEFAULT)
    parser.add_argument("--frontend-root", type=Path, default=FRONTEND_ROOT_DEFAULT)
    parser.add_argument(
        "--output-manifest",
        type=Path,
        default=AUTOMATION_ROOT_DEFAULT / "ScreenshotAutomation.KeyboardDryRun/reference-guide-189-manifest.json",
    )
    parser.add_argument(
        "--output-inventory",
        type=Path,
        default=AUTOMATION_ROOT_DEFAULT / "ScreenshotAutomation.KeyboardDryRun/reference-guide-189-route-inventory.csv",
    )
    parser.add_argument(
        "--output-screen-map",
        type=Path,
        default=AUTOMATION_ROOT_DEFAULT / "ScreenshotAutomation.KeyboardDryRun/reference-guide-189-screen-map.md",
    )
    args = parser.parse_args()

    topics = load_workbook_topics(args.workbook, args.sheet)
    existing_routes = load_existing_routes(args.automation_root)
    control_counts = load_control_counts(args.frontend_root)

    known_route_by_row = match_existing_routes_to_workbook(topics, existing_routes)

    manifest_steps = []
    inventory_rows = []
    for topic in topics:
        row = topic["workbook_row"]
        known = known_route_by_row.get(row)
        screen_map = build_screen_map(topic, known, control_counts)
        step_name = f"rg-{row:03d}-{slug(topic['section'])}-{slug(topic['sub_section'])}-{slug(topic['topic'])}"
        route_status = "known_45_route" if known else "needs_route_recipe"
        expected_title = known["expected_window_title"] if known else f"__ROUTE_NOT_IMPLEMENTED_ROW_{row}__"

        step = {
            "name": step_name,
            "workbook": topic,
            "route_status": route_status,
            "screen_map": screen_map,
            "keys": known["keys"] if known else [],
            "expected_window_title": expected_title,
            "capture_filename": f"{step_name}.png",
            "close_after_capture": True,
            "timeout_ms": known["timeout_ms"] if known else 1000,
        }
        manifest_steps.append(step)
        inventory_rows.append(flatten_inventory_row(step))

    manifest = {
        "generated_on": date.today().isoformat(),
        "source_workbook": windows_path(args.workbook),
        "source_sheet": args.sheet,
        "target_topic_count": len(topics),
        "known_route_count": sum(1 for step in manifest_steps if step["route_status"] == "known_45_route"),
        "needs_route_recipe_count": sum(1 for step in manifest_steps if step["route_status"] == "needs_route_recipe"),
        "runner_safety": (
            "Rows without a proven route use an impossible expected_window_title and short timeout, "
            "so a full run fails instead of producing fake captures."
        ),
        "screen_map_contract": {
            "button_count": sorted(BUTTON_TAGS),
            "variable_count": sorted(VARIABLE_TAGS),
            "same_screen_rule": (
                "Rows with the same screen_signature are expected to be the same screen. "
                "Only variant_field and variant_value should change between those rows."
            ),
        },
        "screen_group_summary": summarize_screen_groups(manifest_steps),
        "steps": manifest_steps,
    }

    write_json(args.output_manifest, manifest)
    write_inventory_csv(args.output_inventory, inventory_rows)
    write_screen_map_markdown(args.output_screen_map, manifest)

    print(f"topics={len(topics)}")
    print(f"known_route_count={manifest['known_route_count']}")
    print(f"needs_route_recipe_count={manifest['needs_route_recipe_count']}")
    print(f"manifest={args.output_manifest}")
    print(f"inventory={args.output_inventory}")
    print(f"screen_map={args.output_screen_map}")
    return 0


def load_workbook_topics(path: Path, sheet_name: str) -> list[dict]:
    if not path.exists():
        raise FileNotFoundError(path)

    ns = {
        "a": "http://schemas.openxmlformats.org/spreadsheetml/2006/main",
        "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
    }
    with zipfile.ZipFile(path) as archive:
        shared_strings = []
        if "xl/sharedStrings.xml" in archive.namelist():
            root = ET.fromstring(archive.read("xl/sharedStrings.xml"))
            for item in root.findall("a:si", ns):
                shared_strings.append("".join(text.text or "" for text in item.findall(".//a:t", ns)))

        workbook = ET.fromstring(archive.read("xl/workbook.xml"))
        rels = ET.fromstring(archive.read("xl/_rels/workbook.xml.rels"))
        rid_to_target = {rel.attrib["Id"]: rel.attrib["Target"] for rel in rels}

        target = None
        for sheet in workbook.findall(".//a:sheet", ns):
            if sheet.attrib.get("name") == sheet_name:
                rid = sheet.attrib["{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"]
                target = rid_to_target[rid]
                break
        if target is None:
            raise ValueError(f"Sheet [{sheet_name}] was not found.")

        worksheet = ET.fromstring(archive.read("xl/" + target.lstrip("/")))
        rows = []
        for row in worksheet.findall(".//a:sheetData/a:row", ns):
            row_number = int(row.attrib.get("r", "0"))
            values = {}
            for cell in row.findall("a:c", ns):
                value = read_cell(cell, shared_strings, ns)
                values[column_index(cell.attrib["r"])] = value
            if values:
                rows.append((row_number, values))

    header = {
        value.strip(): column
        for row_number, values in rows
        if row_number == 1
        for column, value in values.items()
    }
    required = ["Categorie", "Section", "Sub-Section", "Topic"]
    missing = [name for name in required if name not in header]
    if missing:
        raise ValueError(f"Workbook missing required columns: {', '.join(missing)}")

    topics = []
    for row_number, values in rows:
        if row_number == 1:
            continue
        topic = values.get(header["Topic"], "").strip()
        if not topic:
            continue
        category = values.get(header["Categorie"], "").strip()
        section = values.get(header["Section"], "").strip()
        sub_section = values.get(header["Sub-Section"], "").strip()
        topics.append(
            {
                "workbook_row": row_number,
                "category": category,
                "section": section,
                "sub_section": sub_section,
                "topic": topic,
                "slug_path": "/".join(slug(part) for part in [category, section, sub_section, topic] if part),
            }
        )
    return topics


def read_cell(cell: ET.Element, shared_strings: list[str], ns: dict[str, str]) -> str:
    value = cell.find("a:v", ns)
    if cell.attrib.get("t") == "s" and value is not None:
        return shared_strings[int(value.text)]
    if cell.attrib.get("t") == "inlineStr":
        inline = cell.find("a:is", ns)
        if inline is not None:
            return "".join(text.text or "" for text in inline.findall(".//a:t", ns))
    if value is not None:
        return value.text or ""
    return ""


def column_index(cell_reference: str) -> int:
    match = re.match(r"([A-Z]+)", cell_reference)
    if not match:
        raise ValueError(f"Invalid cell reference: {cell_reference}")
    result = 0
    for char in match.group(1):
        result = result * 26 + ord(char) - 64
    return result


def load_existing_routes(automation_root: Path) -> list[dict]:
    runner_root = automation_root / "ScreenshotAutomation.KeyboardDryRun"
    manifest_path = runner_root / "display-map-45.json"
    checklist_path = runner_root / "capture-checklist-45.csv"

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    checklist_rows = list(csv.DictReader(checklist_path.open(encoding="utf-8-sig", newline="")))
    checklist_by_stem = {
        Path(row["capture_filename"]).stem: row
        for row in checklist_rows
    }

    routes = []
    for step in manifest["steps"]:
        stem = Path(step["capture_filename"]).stem
        checklist = checklist_by_stem.get(stem, {})
        routes.append(
            {
                "name": step["name"],
                "keys": step.get("keys", []),
                "expected_window_title": step.get("expected_window_title", ""),
                "timeout_ms": step.get("timeout_ms", 8000),
                "capture_filename": step["capture_filename"],
                "screen_name": checklist.get("screen_name", step.get("expected_window_title", "")),
                "source_path": checklist.get("source_path", ""),
                "source_caption": checklist.get("source_caption", ""),
                "kind": checklist.get("kind", ""),
            }
        )
    return routes


def match_existing_routes_to_workbook(topics: list[dict], routes: list[dict]) -> dict[int, dict]:
    topics_by_key = defaultdict(list)
    for topic in topics:
        topics_by_key[(topic["section"], topic["sub_section"], normalize(topic["topic"]))].append(topic)

    matched = {}
    for route in routes:
        route_group = group_from_source_path(route["source_path"])
        route_topic = normalize_route_screen_name(route["screen_name"], route_group)
        candidates = topics_by_key.get(("User interface", route_group, route_topic), [])
        if not candidates:
            candidates = find_special_route_candidates(route, topics)
        if not candidates:
            continue
        row = candidates[0]["workbook_row"]
        if row not in matched:
            matched[row] = route
    return matched


def find_special_route_candidates(route: dict, topics: list[dict]) -> list[dict]:
    name = normalize(route["screen_name"])
    source = route["source_path"]
    result = []
    for topic in topics:
        if topic["section"] != "User interface":
            continue
        if name == "flow diagram" and topic["sub_section"] == "Dataflow diagram" and topic["topic"] == "Common information":
            result.append(topic)
        elif "ListFilesWindow.xaml" in source and topic["sub_section"] == "Dialogs" and topic["topic"] == "Open/save in cloud":
            result.append(topic)
        elif name == "dwh settings" and topic["sub_section"] == "Dialogs" and topic["topic"] == "DWH settings":
            result.append(topic)
        elif name == "interface settings" and topic["sub_section"] == "Dialogs" and topic["topic"] == "Interface settings":
            result.append(topic)
        elif name == "encrypted strings" and topic["sub_section"] == "Lists" and topic["topic"] == "Encrypted strings":
            result.append(topic)
    return result


def group_from_source_path(source_path: str) -> str:
    for path_part, group in KNOWN_SOURCE_GROUPS.items():
        if f"/{path_part}/" in source_path or f"\\{path_part}\\" in source_path:
            return group
    return ""


def normalize_route_screen_name(screen_name: str, route_group: str) -> str:
    value = normalize(screen_name)
    if route_group == "Lists":
        value = re.sub(r"^list\s+", "", value)
    return singularize_known(value)


def singularize_known(value: str) -> str:
    replacements = {
        "deploymens": "deploymens",
        "deployments": "deploymens",
        "indices": "indexes",
        "olap roles": "olap roles",
        "object scripts": "object scripts",
        "parameters": "parameters",
        "schemas": "schemas",
        "sources": "sources",
        "user groups": "user groups",
    }
    return replacements.get(value, value)


def normalize(value: str) -> str:
    return re.sub(r"\s+", " ", (value or "").replace("-", " ").strip().lower())


def load_control_counts(frontend_root: Path) -> dict[str, dict]:
    counts = {}
    for xaml_path in frontend_root.rglob("*.xaml"):
        relative = "AnalyticsCreator.Frontend/" + xaml_path.relative_to(frontend_root).as_posix()
        counts[relative] = count_controls(xaml_path)
    return counts


def count_controls(path: Path) -> dict:
    text = path.read_text(encoding="utf-8-sig", errors="ignore")
    tags = [
        tag.split(".")[-1]
        for tag in re.findall(r"<\s*(?:[\w]+:)?([A-Za-z_][\w.]*)\b", text)
    ]
    counter = Counter(tags)
    button_breakdown = {tag: counter[tag] for tag in sorted(BUTTON_TAGS) if counter[tag]}
    variable_breakdown = {tag: counter[tag] for tag in sorted(VARIABLE_TAGS) if counter[tag]}
    return {
        "button_count": sum(button_breakdown.values()),
        "button_breakdown": button_breakdown,
        "variable_count": sum(variable_breakdown.values()),
        "variable_breakdown": variable_breakdown,
        "control_count_source": "xaml_static_count",
    }


def build_screen_map(topic: dict, known_route: dict | None, control_counts: dict[str, dict]) -> dict:
    entity = ENTITY_SCREEN_MAP.get(topic["sub_section"]) if topic["section"] == "Entity types" else None
    ui_topic_source = UI_TOPIC_SOURCE_MAP.get(topic["sub_section"], {}).get(topic["topic"])
    ui_sub_section = UI_SUB_SECTION_SCREEN_MAP.get(topic["sub_section"])
    if entity:
        source_path = entity["source_path"]
        counts = control_counts.get(source_path, unresolved_counts())
        variant_field = entity["variant_field"]
        variant_value = topic["topic"]
        screen_group = entity["screen_group"]
        source_resolution = "entity_type_inferred_from_sub_section"
        variant_control = entity["variant_control"]
        variant_note = entity["variant_note"]
    elif ui_sub_section:
        source_path = ui_sub_section["source_path"]
        counts = control_counts.get(source_path, unresolved_counts())
        variant_field = ui_sub_section["variant_field"]
        variant_value = topic["topic"]
        screen_group = ui_sub_section["screen_group"]
        source_resolution = "ui_sub_section_inferred_from_workbook"
        variant_control = ui_sub_section["variant_control"]
        variant_note = ui_sub_section["variant_note"]
    elif ui_topic_source:
        source_path = ui_topic_source
        counts = control_counts.get(source_path, unresolved_counts())
        variant_field = None
        variant_value = None
        screen_group = f"{slug(topic['section'])}/{slug(topic['sub_section'])}/{slug(topic['topic'])}"
        source_resolution = "ui_topic_inferred_from_workbook"
        variant_control = None
        variant_note = None
    elif known_route:
        source_path = normalize_source_path(known_route["source_path"])
        counts = control_counts.get(source_path, unresolved_counts())
        variant_field = None
        variant_value = None
        screen_group = f"{slug(topic['section'])}/{slug(topic['sub_section'])}/{slug(topic['topic'])}"
        source_resolution = "matched_existing_45_route"
        variant_control = None
        variant_note = None
    else:
        source_path = None
        counts = unresolved_counts()
        variant_field = None
        variant_value = None
        screen_group = f"{slug(topic['section'])}/{slug(topic['sub_section'])}/{slug(topic['topic'])}"
        source_resolution = "unresolved"
        variant_control = None
        variant_note = None

    signature_source = source_path or "unresolved"
    screen_signature = (
        f"{signature_source}|buttons={counts['button_count']}|variables={counts['variable_count']}|"
        f"variant_field={variant_field or 'none'}"
    )

    return {
        "screen_group": screen_group,
        "screen_signature": screen_signature,
        "source_path": source_path,
        "source_path_resolution": source_resolution,
        "button_count": counts["button_count"],
        "button_breakdown": counts["button_breakdown"],
        "variable_count": counts["variable_count"],
        "variable_breakdown": counts["variable_breakdown"],
        "control_count_source": counts["control_count_source"],
        "variant_field": variant_field,
        "variant_control": variant_control,
        "variant_value": variant_value,
        "variant_note": variant_note,
    }


def normalize_source_path(source_path: str) -> str | None:
    if not source_path:
        return None
    normalized = source_path.replace("\\", "/")
    if normalized.endswith(".xaml.cs"):
        normalized = normalized[:-3]
    return normalized


def unresolved_counts() -> dict:
    return {
        "button_count": None,
        "button_breakdown": {},
        "variable_count": None,
        "variable_breakdown": {},
        "control_count_source": "unresolved",
    }


def summarize_screen_groups(steps: list[dict]) -> list[dict]:
    grouped = defaultdict(list)
    for step in steps:
        grouped[step["screen_map"]["screen_signature"]].append(step)

    summary = []
    for signature, group_steps in sorted(grouped.items(), key=lambda item: (-len(item[1]), item[0])):
        first_map = group_steps[0]["screen_map"]
        summary.append(
            {
                "screen_signature": signature,
                "screen_group": first_map["screen_group"],
                "source_path": first_map["source_path"],
                "button_count": first_map["button_count"],
                "variable_count": first_map["variable_count"],
                "row_count": len(group_steps),
                "workbook_rows": [step["workbook"]["workbook_row"] for step in group_steps],
                "topics": [step["workbook"]["topic"] for step in group_steps],
                "variant_field": first_map["variant_field"],
            }
        )
    return summary


def flatten_inventory_row(step: dict) -> dict:
    workbook = step["workbook"]
    screen_map = step["screen_map"]
    return {
        "workbook_row": workbook["workbook_row"],
        "section": workbook["section"],
        "sub_section": workbook["sub_section"],
        "topic": workbook["topic"],
        "route_status": step["route_status"],
        "step_name": step["name"],
        "capture_filename": step["capture_filename"],
        "expected_window_title": step["expected_window_title"],
        "source_path": screen_map["source_path"] or "",
        "source_path_resolution": screen_map["source_path_resolution"],
        "screen_signature": screen_map["screen_signature"],
        "screen_group": screen_map["screen_group"],
        "button_count": "" if screen_map["button_count"] is None else screen_map["button_count"],
        "variable_count": "" if screen_map["variable_count"] is None else screen_map["variable_count"],
        "variant_field": screen_map["variant_field"] or "",
        "variant_control": screen_map["variant_control"] or "",
        "variant_value": screen_map["variant_value"] or "",
        "control_count_source": screen_map["control_count_source"],
    }


def write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def write_inventory_csv(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def write_screen_map_markdown(path: Path, manifest: dict) -> None:
    lines = [
        "# Reference Guide 189 Screen Map",
        "",
        f"Generated: {manifest['generated_on']}",
        "",
        "## Summary",
        "",
        f"- Workbook topics: `{manifest['target_topic_count']}`",
        f"- Known existing 45-lane routes matched: `{manifest['known_route_count']}`",
        f"- Needs route recipe: `{manifest['needs_route_recipe_count']}`",
        "",
        "## Screen Groups",
        "",
        "| Rows | Section | Source | Buttons | Variables | Variant field | Topics |",
        "|---:|---|---|---:|---:|---|---|",
    ]

    for group in manifest["screen_group_summary"]:
        rows = ", ".join(str(row) for row in group["workbook_rows"])
        topics = ", ".join(group["topics"])
        source = group["source_path"] or "unresolved"
        buttons = "" if group["button_count"] is None else str(group["button_count"])
        variables = "" if group["variable_count"] is None else str(group["variable_count"])
        variant = group["variant_field"] or ""
        lines.append(f"| {rows} | {group['screen_group']} | `{source}` | {buttons} | {variables} | {variant} | {topics} |")

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def windows_path(path: Path) -> str:
    text = str(path)
    if text.startswith("/mnt/") and len(text) > 6:
        drive = text[5].upper()
        rest = text[7:].replace("/", "\\")
        return f"{drive}:\\{rest}"
    return text


def slug(value: str) -> str:
    result = re.sub(r"[^a-z0-9]+", "-", (value or "").lower()).strip("-")
    return result or "untitled"


if __name__ == "__main__":
    raise SystemExit(main())
