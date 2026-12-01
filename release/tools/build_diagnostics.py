#!/usr/bin/env python3
"""Build release/package/MarvinDiagnostics.rbxmx (XML *model* file) from
release/diagnostics -- the opt-in runtime diagnostics overlay for a published
test place. Completely separate from the shipped packages: it embeds only
release/diagnostics sources and never touches release/src or the release
artifacts.

    MarvinDiagnostics (Folder)
      |- ServerScriptService   (Folder) -> MarvinDiagnostics (Script)
      |- StarterPlayerScripts  (Folder) -> MarvinDiagnosticsClient (LocalScript)

Deterministic output: fixed traversal, sequential referents, no timestamps.

Usage:
    python3 tools/build_diagnostics.py            # write the package
    python3 tools/build_diagnostics.py --verify   # regenerate, byte-compare, round-trip
    python3 tools/build_diagnostics.py --extract DIR  # dump embedded sources
"""
import hashlib
import os
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_place  # noqa: E402  (read_source/build_node/emit semantics)

ROOT = build_place.ROOT  # release/
DIAG = os.path.join(ROOT, "diagnostics")
OUT = os.path.join(ROOT, "package", "MarvinDiagnostics.rbxmx")

# (service folder name, diagnostics dir holding the init script)
MAPPINGS = (
    ("ServerScriptService", "MarvinDiagnostics", os.path.join(DIAG, "server")),
    ("StarterPlayerScripts", "MarvinDiagnosticsClient", os.path.join(DIAG, "client")),
)


def render():
    counter = [0]
    children = []
    for service, name, dirpath in MAPPINGS:
        node = build_place.build_node(dirpath, name)
        assert node[2] is not None, "diagnostics entry must carry a script: " + dirpath
        children.append(("Folder", service, None, [node]))
    package = ("Folder", "MarvinDiagnostics", None, children)
    lines = ['<?xml version="1.0" encoding="utf-8"?>',
             '<roblox version="4">',
             '\t<Meta name="ExplicitAutoJoints">true</Meta>',
             "\t<External>null</External>",
             "\t<External>nil</External>"]
    lines.extend(build_place.emit(package, 1, counter))
    lines.append("</roblox>")
    return "\n".join(lines) + "\n"


def embedded(xml_text):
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
    for _, name, dirpath in MAPPINGS:
        cls, _, source, _ = build_place.build_node(dirpath, name)
        expected.add((cls, name, source))
    if expected != set(actual):
        for cls, name, _ in sorted(expected - set(actual)):
            problems.append("missing from model: %s %s" % (cls, name))
        for cls, name, _ in sorted(set(actual) - expected):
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
            print("FAIL: %s missing (run tools/build_diagnostics.py)" % OUT)
            return 1
        with open(OUT, "rb") as fh:
            on_disk = fh.read()
        if on_disk != xml_text.encode("utf-8"):
            print("FAIL: package/MarvinDiagnostics.rbxmx differs from"
                  " release/diagnostics; rerun tools/build_diagnostics.py")
            return 1
        print("diagnostics artifact verified against release/diagnostics")
        return 0
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "wb") as fh:
        fh.write(xml_text.encode("utf-8"))
    digest = hashlib.sha256(xml_text.encode("utf-8")).hexdigest()
    print("wrote %s" % os.path.relpath(OUT, ROOT))
    print("scripts embedded: %d" % len(embedded(xml_text)))
    print("bytes: %d" % len(xml_text.encode("utf-8")))
    print("sha256: %s" % digest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
