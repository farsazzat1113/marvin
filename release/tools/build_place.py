#!/usr/bin/env python3
"""Build release/package/MarvinFinderRelease.rbxlx (XML place file) from release/src.

Single source of truth for the mapping is default.project.json, so the XML
place and the Rojo project can never drift apart. Rojo semantics are applied
to directories: init.server.luau -> Script, init.client.luau -> LocalScript,
init.luau -> ModuleScript (named after the directory), any other directory ->
Folder, any other *.luau -> ModuleScript.

Deterministic output: sorted traversal, sequential referents, no timestamps.

Usage:
    python3 tools/build_place.py            # write package/MarvinFinderRelease.rbxlx
    python3 tools/build_place.py --verify   # regenerate in memory, byte-compare
                                            # with the package file and round-trip
                                            # every embedded source against src/
    python3 tools/build_place.py --out NAME # build/verify package/NAME instead
                                            # (the frozen v1 artifact is preserved;
                                            #  current sources build to v2)
"""
import hashlib
import json
import os
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # release/
DEFAULT_OUT = "MarvinFinderRelease.rbxlx"

INITS = (("init.server.luau", "Script"), ("init.client.luau", "LocalScript"),
         ("init.luau", "ModuleScript"))


def project_mappings():
    """[(trail of instance names, filesystem dir)] from default.project.json."""
    with open(os.path.join(ROOT, "default.project.json"), encoding="utf-8") as fh:
        tree = json.load(fh)["tree"]
    mappings = []

    def walk(node, trail):
        for name in sorted(node):
            if name.startswith("$"):
                continue
            child = node[name]
            path = child.get("$path")
            if path:
                mappings.append((trail + [name], os.path.join(ROOT, path)))
            else:
                walk(child, trail + [name])

    walk(tree, [])
    return mappings


def read_source(path):
    with open(path, "rb") as fh:
        data = fh.read()
    text = data.decode("utf-8")
    # XML text normalises CR and forbids most control characters; the source
    # tree is expected to be clean LF-only UTF-8. Fail loudly rather than emit
    # a place file whose embedded sources differ from the repository.
    assert "\r" not in text, "CR line endings would not round-trip: " + path
    assert all(ord(ch) >= 32 or ch in "\n\t" for ch in text), "control chars: " + path
    return text


def build_node(dirpath, name):
    """(className, name, source|None, children) with Rojo init semantics."""
    source, cls = None, "Folder"
    entries = sorted(os.listdir(dirpath))
    for init_name, init_cls in INITS:
        init_path = os.path.join(dirpath, init_name)
        if os.path.isfile(init_path):
            cls, source = init_cls, read_source(init_path)
            entries.remove(init_name)
            break
    children = []
    for entry in entries:
        full = os.path.join(dirpath, entry)
        if os.path.isdir(full):
            children.append(build_node(full, entry))
        elif entry.endswith(".luau"):
            children.append(("ModuleScript", entry[:-len(".luau")], read_source(full), []))
    return cls, name, source, children


def emit(node, depth, counter):
    cls, name, source, children = node
    ind = "\t" * depth
    ref = "RBX%d" % counter[0]
    counter[0] += 1
    lines = ['%s<Item class="%s" referent="%s">' % (ind, cls, ref),
             ind + "\t<Properties>",
             '%s\t\t<string name="Name">%s</string>' % (ind, escape(name))]
    if source is not None:
        if cls in ("Script", "LocalScript"):
            lines.append(ind + '\t\t<bool name="Disabled">false</bool>')
        lines.append('%s\t\t<ProtectedString name="Source">%s</ProtectedString>'
                     % (ind, escape(source)))
    lines.append(ind + "\t</Properties>")
    for child in children:
        lines.extend(emit(child, depth + 1, counter))
    lines.append(ind + "</Item>")
    return lines


def render():
    counter = [0]
    lines = ['<?xml version="1.0" encoding="utf-8"?>',
             '<roblox version="4">',
             '\t<Meta name="ExplicitAutoJoints">true</Meta>',
             "\t<External>null</External>",
             "\t<External>nil</External>"]
    for trail, dirpath in project_mappings():
        # Re-emit the service containers from the project file so the XML
        # place mirrors the Rojo tree exactly.
        for depth, service in enumerate(trail[:-1], start=1):
            lines.append('\t' * depth + '<Item class="%s" referent="RBX%d">'
                         % (service, counter[0]))
            counter[0] += 1
            lines.append("\t" * (depth + 1) + "<Properties>")
            lines.append('\t' * (depth + 2)
                         + '<string name="Name">%s</string>' % escape(service))
            lines.append("\t" * (depth + 1) + "</Properties>")
        lines.extend(emit(build_node(dirpath, trail[-1]), len(trail), counter))
        for depth in range(len(trail) - 1, 0, -1):
            lines.append("\t" * depth + "</Item>")
    lines.append("</roblox>")
    return "\n".join(lines) + "\n"


def expected_sources():
    """{(trail tuple): (className, source)} for every script-bearing node."""
    expected = {}

    def collect(node, trail):
        cls, name, source, children = node
        if source is not None:
            expected[tuple(trail + [name])] = (cls, source)
        for child in children:
            collect(child, trail + [name])

    for trail, dirpath in project_mappings():
        collect(build_node(dirpath, trail[-1]), list(trail[:-1]))
    return expected


def verify(xml_text):
    problems = []
    try:
        root = ET.fromstring(xml_text)
    except ET.ParseError as exc:
        return ["XML not well-formed: %s" % exc]
    actual = {}
    for item in root.iter("Item"):
        props = {p.get("name"): p for p in item.findall("./Properties/*")}
        source_prop = props.get("Source")
        if source_prop is not None:
            name = props["Name"].text or ""
            actual.setdefault(name, []).append((item.get("class"), source_prop.text or ""))
    for trail, (cls, source) in expected_sources().items():
        matches = [entry for entry in actual.get(trail[-1], []) if entry == (cls, source)]
        if not matches:
            problems.append("round-trip mismatch: %s" % "/".join(trail))
    return problems


def main():
    out_name = DEFAULT_OUT
    if "--out" in sys.argv:
        out_name = sys.argv[sys.argv.index("--out") + 1]
        assert os.path.basename(out_name) == out_name, "--out takes a bare filename"
    out_path = os.path.join(ROOT, "package", out_name)
    xml_text = render()
    problems = verify(xml_text)
    if problems:
        for problem in problems:
            print("FAIL:", problem)
        return 1
    if "--verify" in sys.argv:
        if not os.path.isfile(out_path):
            print("FAIL: %s missing (run tools/build_place.py)" % out_path)
            return 1
        with open(out_path, "rb") as fh:
            on_disk = fh.read()
        if on_disk != xml_text.encode("utf-8"):
            print("FAIL: package/%s differs from release/src;"
                  " rerun tools/build_place.py --out %s" % (out_name, out_name))
            return 1
        print("distribution artifact %s verified against release/src" % out_name)
        return 0
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(xml_text.encode("utf-8"))
    count = len(expected_sources())
    digest = hashlib.sha256(xml_text.encode("utf-8")).hexdigest()
    print("wrote %s" % os.path.relpath(out_path, ROOT))
    print("scripts/modules embedded: %d" % count)
    print("bytes: %d" % len(xml_text.encode("utf-8")))
    print("sha256: %s" % digest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
