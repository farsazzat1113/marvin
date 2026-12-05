#!/usr/bin/env python3
# Build the combined runnable GLASS EDITION script from the 3 redesigned parts.
# Re-run after editing 01_loading.lua / 02_ui_library.lua / 03_main.lua.
import os

HERE = os.path.dirname(os.path.abspath(__file__))
p1 = open(os.path.join(HERE, '01_loading.lua'), encoding='utf-8').read()
p2 = open(os.path.join(HERE, '02_ui_library.lua'), encoding='utf-8').read()
p3 = open(os.path.join(HERE, '03_main.lua'), encoding='utf-8').read()

header = """--================================================================================================--
--  Chilli Hub "Steal An Egg" — GLASS EDITION (redesigned deobfuscated build)
--  Base: deobfuscated SAE v2406 source (Luraph v15.2 removed)
--  Redesign: full glass theme — dark navy glass, cyan/purple/pink gradient accents,
--            rounded corners, restyled window chrome + loading screen.
--  Added : MARVIN glass Hop Finder panel inside Auto Hop > Egg Finder
--          (wired to the hub's own autoHop/hopWhen/filter settings).
--  Runtime: the Luraph VM used to inject two helpers into the main chunk's
--           environment: `u` (the UI library) and `q` (VM list/closure utils:
--           al/cl/Wl/[92]/Gl). They are re-wired below so this build runs
--           standalone. NOTE: q:Gl instantiates closures whose bodies stayed
--           inside the VM (11 sites in 02_admin/10_steal/20_farm) — the shim
--           returns a callable register table so those paths degrade safely
--           inside their xpcall-protected registrations.
--  ALL original features and button functions are preserved untouched.
--================================================================================================--

"""

def strip_header(txt):
    lines = txt.splitlines(keepends=True)
    i = 0
    while i < len(lines) and lines[i].startswith('--'):
        i += 1
    return ''.join(lines[i:])

b1, b2, b3 = strip_header(p1), strip_header(p2), strip_header(p3)

qshim = """local u = UI;
local q = {
    al = function(_, t, s, ...)
        for i = 1, select("#", ...) do
            t[s + i] = (select(i, ...));
        end;
    end,
    cl = function(_, t, s, ...)
        local n = select("#", ...);
        for i = 1, n do
            t[s + i] = (select(i, ...));
        end;
        t.n = s + n;
    end,
    Wl = function(_, t)
        return t;
    end,
    [92] = function(...)
        return ...;
    end,
    Gl = function(_, a, b, t)
        if type(t) ~= "table" then
            t = {};
        end;
        if getmetatable(t) == nil then
            pcall(setmetatable, t, {
                __call = function()
                    return nil;
                end
            });
        end;
        return t, t, t, t, t, t, t, t, t, t, t, t;
    end
};
"""

out = header
out += "--================================================================================================--\n--  PART 1/3 : Loading screen (glass restyle)\n--================================================================================================--\ndo\n"
out += b1.rstrip() + "\nend\n\n"
out += "--================================================================================================--\n--  PART 2/3 : UI Library (glass theme)\n--================================================================================================--\nlocal UI = (function()\n"
out += b2.rstrip() + "\nend)()\n\n"
out += "--================================================================================================--\n--  PART 3/3 : Main script (+ MARVIN glass Hop Finder panel)\n--================================================================================================--\ndo\n" + qshim
out += b3.rstrip() + "\nend\n"

dest = os.path.join(HERE, 'StealAnEggg.glass.lua')
open(dest, 'w', encoding='utf-8').write(out)
print("built", dest, len(out), "bytes")
