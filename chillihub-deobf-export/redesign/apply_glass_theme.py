#!/usr/bin/env python3
# Glass-theme remap for the deobfuscated Chilli Hub UI library + loading screen.
# Every replacement is an exact-match, counted, and asserted — nothing is
# silently skipped. Colors only; zero logic touched.
import sys

UI = "redesign/02_ui_library.lua"
LOAD = "redesign/01_loading.lua"

# old exact string -> new exact string
ui_map = [
    # --- theme constants ---
    ("local n = Z(58, 255, 55);", "local n = Z(56, 205, 255);"),          # accent: green -> cyan
    ("        Z(0, 36, 84)\n", "        Z(26, 30, 46)\n"),                 # window gradient top
    ("        Z(0, 31, 54)\n", "        Z(13, 15, 23)\n"),                 # window gradient bottom
    ("        Z(20, 109, 0)\n", "        Z(140, 110, 255)\n"),             # accent gradient end: green -> purple
    ("    local l = Z(0, 0, 0);", "    local l = Z(12, 14, 21);"),         # base black -> glass black-blue
    ("Z(198, 198, 198)", "Z(212, 220, 235)"),                              # secondary text gray -> cool gray
    # --- red gradient family (danger / errors) -> refined red-pink ---
    ("Z(255, 193, 194)", "Z(255, 160, 175)"),
    ("Z(255, 132, 123)", "Z(245, 90, 115)"),
    ("Z(239, 28, 28)", "Z(215, 45, 70)"),
    # --- window chrome ---
    ("B = Z(111, 0, 2),", "B = Z(16, 19, 29),"),                           # top bar
    ("ty(0.06, Z(58, 0, 0))", "ty(0.06, Z(56, 205, 255))"),                # top bar stroke -> cyan
    ("Z(253, 86, 89)", "Z(56, 205, 255)"),                                 # title gradient start -> cyan
    ("Z(255, 11, 15)", "Z(140, 110, 255)"),                                # title gradient end -> purple
    # --- elements ---
    ("Z(175, 0, 0)", "Z(160, 32, 48)"),                                    # dark red (toggle off etc.)
    ("Z(89, 89, 89)", "Z(44, 50, 68)"),                                    # button gray -> glass
    ("Z(255, 54, 54)", "Z(235, 60, 80)"),
    ("Z(126, 0, 0)", "Z(140, 28, 44)"),
    ("Z(76, 0, 0)", "Z(84, 18, 32)"),
    ("Z(255, 130, 130)", "Z(255, 145, 160)"),
    ("Z(255, 72, 72)", "Z(255, 95, 115)"),
    ("Z(39, 39, 39)", "Z(30, 34, 48)"),
    ("Z(17, 17, 21)", "Z(15, 18, 26)"),
    ("Z(70, 70, 78)", "Z(54, 60, 80)"),
    ("Z(32, 32, 38)", "Z(26, 30, 42)"),
    ("Z(44, 44, 52)", "Z(40, 46, 62)"),
    ("Z(190, 190, 190)", "Z(178, 188, 205)"),
    ("Z(92, 94, 106)", "Z(74, 82, 108)"),
    ("Z(70, 71, 82)", "Z(54, 60, 80)"),
    ("Z(38, 39, 46)", "Z(30, 35, 50)"),
    ("Z(24, 25, 30)", "Z(19, 22, 33)"),
    ("Z(170, 174, 184)", "Z(160, 170, 195)"),
    # gold Z(255,214,90), orange Z(255,176,120), whites -> kept on purpose
]

load_map = [
    ("BackgroundColor3 = U(18, 18, 22),", "BackgroundColor3 = U(13, 15, 23),"),
    ("    Color = U(255, 60, 60),", "    Color = U(56, 205, 255),"),
    ("Thickness = 1.5,", "Thickness = 1.4,"),
    ("Transparency = 0.2", "Transparency = 0.35"),
    ("U(255, 120, 90)", "U(140, 110, 255)"),                               # percent label -> purple
    ("U(170, 170, 185)", "U(165, 175, 195)"),
    ("BackgroundColor3 = U(42, 42, 50)", "BackgroundColor3 = U(26, 30, 42)"),
    ("Color = ColorSequence.new(U(255, 50, 50), U(255, 150, 60))",
     "Color = ColorSequence.new(U(56, 205, 255), U(140, 110, 255))"),      # progress bar: red-orange -> cyan-purple
    # U(255,170,90) warning + whites kept
]

def apply(path, mapping):
    src = open(path, encoding="utf-8").read()
    total = 0
    for old, new in mapping:
        n = src.count(old)
        if n == 0:
            print(f"MISSING in {path}: {old!r}")
            sys.exit(1)
        src = src.replace(old, new)
        total += n
        print(f"  {n}x  {old[:44]!r} -> {new[:44]!r}")
    open(path, "w", encoding="utf-8").write(src)
    print(f"{path}: {total} replacements applied\n")

print("== UI library ==")
apply(UI, ui_map)
print("== Loading screen ==")
apply(LOAD, load_map)
print("ALL OK")
