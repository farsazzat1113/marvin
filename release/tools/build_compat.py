#!/usr/bin/env python3
"""Build release/package/MarvinFinderCompat.rbxmx (XML *model* file) from
release/src -- a compatibility distribution of the SAME unmodified sources.

Why a second artifact: MarvinFinderRelease.rbxlx is a full place file; opening
it in Studio loads it as a place, which is awkward for an owner who already
has their own place file. The .rbxmx model inserts into an existing place
(right-click an object -> Insert from File): one Folder whose children are
named after their destination services, so installation is three drags.

    MarvinFinder (Folder)
      |- ReplicatedStorage     (Folder) -> child Marvin -> ReplicatedStorage
      |- ServerScriptService   (Folder) -> child MarvinServer -> ServerScriptService
      |- StarterPlayerScripts  (Folder) -> child MarvinClient -> StarterPlayer.StarterPlayerScripts

Sources come from build_place.build_node, so the embedded scripts are
byte-identical to the .rbxlx package (and to release/src). Deterministic
output: sorted traversal, sequential referents, no timestamps.

Usage:
    python3 tools/build_compat.py            # write package/MarvinFinderCompat.rbxmx
    python3 tools/build_compat.py --verify   # regenerate in memory, byte-compare with
                                             # the package file and round-trip sources
    python3 tools/build_compat.py --extract DIR  # write every embedded source to DIR
"""
import hashlib
import os
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_place  # noqa: E402  (single source of truth for mappings/nodes)

ROOT = build_place.ROOT  # release/
OUT = os.path.join(ROOT, "package", "MarvinFinderCompat.rbxmx")


def emit(node, depth, counter):
    """Same emitter as build_place, minus the Script Disabled property noise
    (kept: it is identical, harmless, and keeps both artifacts aligned)."""
    return build_place.emit(node, depth, counter)


def service_node(service_name, trail_name):
    """(Folder named after the destination service) -> the mapped node."""
    mappings = {trail[-1]: dirpath for trail, dirpath in build_place.project_mappings()}
    dirpath = mappings[trail_name]
    child = build_place.build_node(dirpath, trail_name)
    return ("Folder", service_name, None, [child])


def render():
    counter = [0]
    package = ("Folder", "MarvinFinder", None, [
        service_node("ReplicatedStorage", "Marvin"),
        service_node("ServerScriptService", "MarvinServer"),
        service_node("StarterPlayerScripts", "MarvinClient"),
    ])
    lines = ['<?xml version="1.0" encoding="utf-8"?>',
             '<roblox version="4">',
             '\t<Meta name="ExplicitAutoJoints">true</Meta>',
             "\t<External>null</External>",
             "\t<External>nil</External>"]
    lines.extend(emit(package, 1, counter))
    lines.append("</roblox>")
    return "\n".join(lines) + "\n"


def embedded(xml_text):
    """[(class, name, source)] from a generated model document."""
    root = ET.fromstring(xml_text)
    out = []
    for item in root.iter("Item"):
        props = {p.get("name"): p for p in item.findall("./Properties/*")}
        source_prop = props.get("Source")
        if source_prop is not None:
            out.append((item.get("class"), props["Name"].text or "",
                        source_prop.text or ""))
    return out


def verify(xml_text):
    problems = []
    try:
        actual = embedded(xml_text)
    except ET.ParseError as exc:
        return ["XML not well-formed: %s" % exc]
    expected = set()
    for trail, (cls, source) in build_place.expected_sources().items():
        expected.add((cls, trail[-1], source))
    if expected != set(actual):
        missing = expected - set(actual)
        extra = set(actual) - expected
        for cls, name, _ in sorted(missing):
            problems.append("missing from model: %s %s" % (cls, name))
        for cls, name, _ in sorted(extra):
            problems.append("unexpected in model: %s %s" % (cls, name))
    return problems


def main():
    xml_text = render()
    problems = verify(xml_text)
    if problems:
        for problem in problems:
            print("FAIL:", problem)
        return 1
    if "--extract" in sys.argv:
        outdir = sys.argv[sys.argv.index("--extract") + 1]
        os.makedirs(outdir, exist_ok=True)
        for cls, name, source in embedded(xml_text):
            with open(os.path.join(outdir, "%s.%s.luau" % (cls, name)),
                      "w", encoding="utf-8") as fh:
                fh.write(source)
        print("extracted %d scripts to %s" % (len(embedded(xml_text)), outdir))
        return 0
    if "--verify" in sys.argv:
        if not os.path.isfile(OUT):
            print("FAIL: %s missing (run tools/build_compat.py)" % OUT)
            return 1
        with open(OUT, "rb") as fh:
            on_disk = fh.read()
        if on_disk != xml_text.encode("utf-8"):
            print("FAIL: package/MarvinFinderCompat.rbxmx differs from release/src;"
                  " rerun tools/build_compat.py")
            return 1
        print("compat model artifact verified against release/src")
        return 0
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "wb") as fh:
        fh.write(xml_text.encode("utf-8"))
    digest = hashlib.sha256(xml_text.encode("utf-8")).hexdigest()
    print("wrote %s" % os.path.relpath(OUT, ROOT))
    print("scripts/modules embedded: %d" % len(embedded(xml_text)))
    print("bytes: %d" % len(xml_text.encode("utf-8")))
    print("sha256: %s" % digest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
