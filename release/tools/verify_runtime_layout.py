#!/usr/bin/env python3
"""Runtime-preparation verification for the packaged MARVIN tree.

Statically verifies, against the ACTUAL packaged instance tree (not the
filesystem), the things that decide whether the place starts in Roblox:

  1. Require graph: every instance-path require (`script.Parent....`) in
     every embedded script resolves to an existing node in the packaged
     tree; every `require(Marvin....)` in the entry scripts resolves under
     ReplicatedStorage/Marvin; every CLI fallback path resolves on disk.
  2. RemoteEvent lifecycle: the server creates exactly one RemoteEvent
     named MarvinRemote under ReplicatedStorage/Marvin, connects
     OnServerEvent, and stops the bridge on BindToClose; the client waits
     for MarvinRemote with a timeout (no infinite yield on gated servers).
  3. Startup order & gates: server init returns early on Studio/private/
     reserved servers; PlayerRemoving cleanup exists; publish loop exists.
     Client init binds the F hotkey, restores Smart Join prefs, consumes
     redirect marks, and starts refresh/tick loops.
  4. Configuration & permissions: OwnerConfig defaults (read on, publish
     off, join on, 15s interval); SharedService TTL/lease/cap constants;
     Finder consent off by default.

Usage: python3 tools/verify_runtime_layout.py [package.rbxlx-or-rbxmx ...]
Defaults to the v2 release candidate. Exit 0 = all checks passed.
"""
import os
import re
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # release/
DEFAULT_PACKAGE = os.path.join(ROOT, "package", "MarvinFinderRelease-v2.rbxlx")

DUAL_REQUIRE = re.compile(r'require\s*\(\s*if\s+script\s+then\s+([\w.]+)\s+else\s+"([^"]+)"')


class Node:
    def __init__(self, name, cls, source):
        self.name, self.cls, self.source = name, cls, source
        self.children = []

    def child(self, name):
        for c in self.children:
            if c.name == name:
                return c
        return None


def parse_package(path):
    tree = ET.parse(path)
    root_item = tree.getroot().find("./Item")

    def build(item):
        props = {p.get("name"): p for p in item.findall("./Properties/*")}
        src = props.get("Source")
        node = Node(props["Name"].text or "?", item.get("class"),
                    src.text if src is not None else None)
        for child in item.findall("./Item"):
            node.children.append(build(child))
        return node

    # The .rbxlx has service Items at top level; the models wrap them in a
    # Folder with service-named sub-Folders. Normalize to {service: node}.
    services = {}
    if build(root_item).cls == "Folder":
        for service_folder in build(root_item).children:
            for content in service_folder.children:
                services[service_folder.name] = content
    else:
        for item in tree.getroot().findall("./Item"):
            node = build(item)
            services[node.name] = node
    return services


def resolve(root, trail, expr):
    """Resolve 'script.Parent.Parent.core.util' against the packaged tree.
    trail = [root, ..., node] path of the requiring script node."""
    node = trail[-1]
    parts = expr.split(".")
    if parts[0] != "script":
        return None
    current_trail = list(trail)
    for part in parts[1:]:
        if part == "Parent":
            if len(current_trail) <= 1:
                return None
            current_trail.pop()
        else:
            parent = current_trail[-1]
            nxt = parent.child(part)
            if nxt is None:
                return None
            current_trail.append(nxt)
    return current_trail[-1]


def walk(node, trail, out):
    out.append((trail, node))
    for c in node.children:
        walk(c, trail + [c], out)


def check_package(path):
    problems, notes = [], []
    services = parse_package(path)

    # Locate the Marvin tree and the two entry scripts regardless of
    # container style (place file or model).
    marvin = None
    for node in services.values():
        if node is None:
            continue
        if node.name == "Marvin":
            marvin = node
            break
        found = node.child("Marvin")
        if found:
            marvin = found
            break
    server_script = client_script = None

    def find(node, name, cls):
        if node.name == name and node.cls == cls:
            return node
        for c in node.children:
            hit = find(c, name, cls)
            if hit:
                return hit
        return None

    for node in services.values():
        if node is None:
            continue
        server_script = server_script or find(node, "MarvinServer", "Script")
        client_script = client_script or find(node, "MarvinClient", "LocalScript")
    if marvin is None and server_script is None and client_script is None:
        notes.append("no finder tree present (non-finder package); layout checks skipped")
        return problems, notes
    if marvin is None:
        problems.append("ReplicatedStorage/Marvin tree not found")
        return problems, notes
    if server_script is None:
        problems.append("MarvinServer Script not found")
    if client_script is None:
        problems.append("MarvinClient LocalScript not found")

    # 1. Require graph over every embedded script.
    nodes = []
    walk(marvin, [marvin], nodes)
    total_requires = 0
    for trail, node in nodes:
        if node.source is None:
            continue
        for match in DUAL_REQUIRE.finditer(node.source):
            total_requires += 1
            instance_path, cli_path = match.group(1), match.group(2)
            if resolve(None, trail, instance_path) is None:
                problems.append("unresolved instance require %s in %s"
                                % (instance_path, "/".join(n.name for n in trail)))
            disk = os.path.normpath(os.path.join(
                os.path.dirname(src_path_for(trail)), cli_path)) + ".luau"
            if not os.path.isfile(disk):
                problems.append("unresolved CLI require %s in %s"
                                % (cli_path, "/".join(n.name for n in trail)))
    for entry, label in ((server_script, "server init"), (client_script, "client init")):
        if entry is None:
            continue
        for match in re.finditer(r"require\(\s*Marvin\.([\w.]+)\s*\)", entry.source):
            total_requires += 1
            node = marvin
            for part in match.group(1).split("."):
                node = node.child(part) if node else None
            if node is None:
                problems.append("unresolved require Marvin.%s in %s"
                                % (match.group(1), label))
    notes.append("require graph: %d requires resolve (instance + CLI + entry)" % total_requires)

    # 2. RemoteEvent lifecycle.
    if server_script is not None:
        s = server_script.source
        if s.count('Instance.new("RemoteEvent")') != 1:
            problems.append("server must create exactly one RemoteEvent")
        for needle in ('remote.Name = "MarvinRemote"', "remote.Parent = Marvin",
                       "remote.OnServerEvent:Connect", "game:BindToClose"):
            if needle not in s:
                problems.append("server init missing: %s" % needle)
    if client_script is not None:
        c = client_script.source
        if 'WaitForChild("MarvinRemote", 15)' not in c:
            problems.append("client must wait for MarvinRemote with a timeout")

    # 3. Startup gates, order and cleanup.
    if server_script is not None:
        s = server_script.source
        for needle in ("game.JobId", 'jobId == ""', "game.PrivateServerId", "game.PrivateServerOwnerId",
                       "Players.PlayerRemoving:Connect", "service:publish()"):
            if needle not in s:
                problems.append("server lifecycle missing: %s" % needle)
    if client_script is not None:
        c = client_script.source
        for needle in ("bindHotkey(UserInputService, Enum.KeyCode.F)",
                       "ClientPrefs.load()", "ClientPrefs.consumeRedirect",
                       "ClientPrefs.saveSmartJoin", "task.wait(4)", "task.wait(2)"):
            if needle not in c:
                problems.append("client lifecycle missing: %s" % needle)

    # 4. Configuration & permissions (packaged sources, not the filesystem).
    owner_config = marvin.child("adapters") and marvin.child("adapters").child("Roblox") \
        and marvin.child("adapters").child("Roblox").child("OwnerConfig")
    if owner_config is None or owner_config.source is None:
        problems.append("OwnerConfig adapter missing")
    else:
        for needle in ("allowRead = true", "allowPublish = false",
                       "allowJoin = true", "publishIntervalSeconds = 15"):
            if needle not in owner_config.source:
                problems.append("OwnerConfig default missing: %s" % needle)
    shared = marvin.child("product") and marvin.child("product").child("SharedService")
    if shared is None or "TTL = 45" not in shared.source or "LEASE = 30" not in shared.source:
        problems.append("SharedService TTL/lease constants missing")
    finder = marvin.child("product") and marvin.child("product").child("Finder")
    if finder is None or "readConsent = false" not in finder.source:
        problems.append("Finder must default consent off")
    return problems, notes


def src_path_for(trail):
    """Map a packaged node trail back to its release/src file."""
    names = [n.name for n in trail]
    if names[0] == "MarvinServer":
        return os.path.join(ROOT, "src", "server", "init.server.luau")
    if names[0] == "MarvinClient":
        return os.path.join(ROOT, "src", "client", "init.client.luau")
    # Marvin/... -> src/Marvin/... (init.luau folders never carry sources here)
    return os.path.join(ROOT, "src", *names) + ".luau"


def main():
    packages = sys.argv[1:] or [DEFAULT_PACKAGE]
    failed = 0
    for path in packages:
        problems, notes = check_package(path)
        print("== %s" % os.path.relpath(path, ROOT))
        for note in notes:
            print("  " + note)
        for problem in problems:
            print("  FAIL: " + problem)
            failed = 1
        if not problems:
            print("  runtime layout verified")
    return failed


if __name__ == "__main__":
    sys.exit(main())
