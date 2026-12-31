#!/usr/bin/env python3
"""Prints the breaking changes that an app can meet, out of what `swift package diagnose-api-breaking-changes` found.

  Scripts/api-breaks.py <log of that command> <its scratch folder> <commit of the baseline>

The tool also compares `package` declarations, which only Lumen's own modules can call. Its record of the
baseline marks them, so a change counts unless every declaration of that name was one of them.
"""
import json, re, sys
from pathlib import Path

log, scratch, commit = sys.argv[1:]
callable_by_apps, inside_the_package = set(), set()


def read(node: dict, owner: str = "", hidden: bool = False) -> None:
    for child in node.get("children", []) + node.get("accessors", []):
        if "declKind" not in child: continue  # a type in a signature
        name, inside = owner + child["printedName"], hidden or child.get("isInternal", False)
        (inside_the_package if inside else callable_by_apps).add(name)
        read(child, name + ".", inside)


records = [path for folder in ("out/apidiff", "*/debug/apidiff", "debug/apidiff")
           for path in Path(scratch).glob(f"{folder}/{commit}-baselines/*/ABI/*.json")]
for path in records:
    read(json.loads(path.read_text())["ABIRoot"])
if not callable_by_apps:
    sys.exit(f"error: no record of the baseline {commit[:10]} in {scratch}")
for line in sorted(set(re.findall(r"💔 (API breakage: .+)", Path(log).read_text()))):
    name = re.match(r"API breakage: \w+ (\S+)", line)
    if not name or name[1] in callable_by_apps or name[1] not in inside_the_package:
        print(line)
