#!/usr/bin/env python3
"""
Generate Apple AppIntents metadata (Metadata.appintents/version.json and
extract.actionsdata) for a Swift WidgetKit extension compiled without Xcode.

Usage:
    gen_appintents_metadata.py <widget_binary> <output_metadata_dir>
"""

import json
import re
import subprocess
import sys
from pathlib import Path
from typing import Dict, Tuple

INTENT_SPECS = [
    ("NextCardIntent", "Next Subscription Card"),
    ("SelectBackCard1Intent", "Select Middle Stack Card"),
    ("SelectBackCard2Intent", "Select Top Stack Card"),
    ("ResetFrontCardIntent", "Reset Subscription Card"),
]


def extract_mangled_types(binary_path: Path) -> Dict[str, Tuple[str, str]]:
    """
    Run `nm` on the compiled widget binary and extract (module_name, mangled_type_name)
    for each target AppIntent struct/class.
    """
    out = subprocess.check_output(["nm", str(binary_path)], text=True, errors="replace")
    found: Dict[str, Tuple[str, str]] = {}

    for intent_name, _ in INTENT_SPECS:
        # Match Swift mangled type symbol: _$s<modLen><ModuleName><typeLen><IntentName>[VC]
        pattern = re.compile(
            rf"_\$s((\d+)([A-Za-z_][A-Za-z0-9_]*)({len(intent_name)}){re.escape(intent_name)}[VC])"
        )
        for match in pattern.finditer(out):
            mangled_full = match.group(1)
            mod_len = int(match.group(2))
            mod_name = match.group(3)
            if len(mod_name) == mod_len:
                found[intent_name] = (mod_name, mangled_full)
                break

    return found


def build_action_entry(module_name: str, intent_name: str, mangled_type: str, title: str) -> dict:
    return {
        "assistantDefinedSchemaTraits": [],
        "assistantDefinedSchemas": [],
        "authenticationPolicy": 0,
        "availabilityAnnotations": {
            "LNPlatformNameWildcard": {
                "introducedVersion": "*",
            }
        },
        "effectiveBundleIdentifiers": [],
        "fullyQualifiedTypeName": f"{module_name}.{intent_name}",
        "identifier": intent_name,
        "isAuthPolExplicit": False,
        "isDiscoverable": False,
        "mangledTypeName": mangled_type,
        "mangledTypeNameByBundleIdentifier": {},
        "mangledTypeNameByBundleIdentifierV2": {},
        "mangledTypeNameV2": mangled_type,
        "openAppWhenRun": False,
        "outputFlags": 0,
        "parameters": [],
        "presentationStyle": 0,
        "requiredCapabilities": [],
        "supportedModes": 1,
        "systemProtocolMetadata": [],
        "systemProtocolMetadataV2": [],
        "systemProtocols": [],
        "title": {
            "alternatives": [],
            "key": title,
        },
        "typeSpecificMetadata": [],
        "visibilityMetadata": {
            "assistantOnly": False,
            "isDiscoverable": False,
        },
    }


def main() -> None:
    if len(sys.argv) != 3:
        print(f"Usage: {sys.argv[0]} <widget_binary> <output_metadata_dir>", file=sys.stderr)
        sys.exit(2)

    binary_path = Path(sys.argv[1])
    output_dir = Path(sys.argv[2])

    if not binary_path.is_file():
        print(f"Error: widget binary not found: {binary_path}", file=sys.stderr)
        sys.exit(1)

    extracted = extract_mangled_types(binary_path)
    missing = [name for name, _ in INTENT_SPECS if name not in extracted]
    if missing:
        print(
            f"Error: could not locate mangled Swift symbols in {binary_path} for: {', '.join(missing)}",
            file=sys.stderr,
        )
        sys.exit(1)

    actions = {}
    for intent_name, title in INTENT_SPECS:
        module_name, mangled_type = extracted[intent_name]
        actions[intent_name] = build_action_entry(module_name, intent_name, mangled_type, title)

    actions_data = {
        "actions": actions,
        "assistantEntities": [],
        "assistantIntentNegativePhrases": [],
        "assistantIntents": [],
        "autoShortcuts": [],
        "entities": {},
        "enums": [],
        "generator": {
            "name": "xcode-tools",
            "version": "27B52",
        },
        "negativePhrases": [],
        "queries": {},
        "shortcutTileColor": 14,
        "version": 1,
    }

    version_data = {
        "toolsVersion": "27B52",
        "version": "3.0",
    }

    output_dir.mkdir(parents=True, exist_ok=True)
    (output_dir / "version.json").write_text(
        json.dumps(version_data, indent=2) + "\n", encoding="utf-8"
    )
    (output_dir / "extract.actionsdata").write_text(
        json.dumps(actions_data, separators=(",", ":")), encoding="utf-8"
    )

    summary = ", ".join(f"{k}={v[1]}" for k, v in extracted.items())
    print(f"Generated AppIntents metadata ({summary}) -> {output_dir}")


if __name__ == "__main__":
    main()
