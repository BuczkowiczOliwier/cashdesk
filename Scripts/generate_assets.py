#!/usr/bin/env python3
"""Generates CashDesk/Resources/Assets.xcassets from the brand kit in Branding/.

All colours are derived from Branding/07-Kolory/paleta.json (Ink + Mint) and tuned
for WCAG AA. Re-run after changing the palette:  python3 Scripts/generate_assets.py
"""
import json, shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BRAND = ROOT / "Branding"
XC = ROOT / "CashDesk" / "Resources" / "Assets.xcassets"

INFO = {"info": {"author": "xcode", "version": 1}}

# name: (light hex, dark hex, light alpha, dark alpha)
COLORS = {
    # Brand
    "AccentColor":        ("#0B8458", "#139C6C", 1, 1),   # controls with white glyphs (≥4.5:1 light)
    "BrandPrimary":       ("#14B87E", "#2ED39A", 1, 1),   # Mint – fills, chart bars, goal ring
    "BrandPrimaryText":   ("#0A7D53", "#2ED39A", 1, 1),   # Mint for text / key numbers (AA)
    "BrandSecondary":     ("#0F1B2D", "#E8EDF4", 1, 1),   # Ink
    "BrandTertiary":      ("#4A5568", "#A3AEBE", 1, 1),   # Slate
    "BrandSoft":          ("#14B87E", "#2ED39A", 0.12, 0.16),
    "BrandOnPrimary":     ("#0F1B2D", "#0B1422", 1, 1),   # label on mint buttons (6.7:1 / 9:1)
    # Charts
    "ChartPalette1": ("#14B87E", "#2ED39A", 1, 1),
    "ChartPalette2": ("#2C4A73", "#8AA4CC", 1, 1),
    "ChartPalette3": ("#0A8FB0", "#4CC3E0", 1, 1),
    "ChartPalette4": ("#6346CF", "#B8A8FF", 1, 1),
    "ChartPalette5": ("#D99A0B", "#F2C14E", 1, 1),
    # Pipeline stages (text-safe on their own 12–16 % tint)
    "StageNew":         ("#5B6577", "#B4BDCB", 1, 1),
    "StageContacted":   ("#2560C4", "#8AB4FF", 1, 1),
    "StageOffer":       ("#6346CF", "#B8A8FF", 1, 1),
    "StageNegotiation": ("#7F5A00", "#F2C14E", 1, 1),
    "StageInProgress":  ("#086B47", "#2ED39A", 1, 1),
    "StageDone":        ("#086D86", "#4CC3E0", 1, 1),
    "StageLost":        ("#B82B30", "#FF8A8C", 1, 1),
    # Statuses
    "StatusOverdue":  ("#B82B30", "#FF8A8C", 1, 1),
    "StatusToday":    ("#9A4C00", "#FFA94D", 1, 1),
    "StatusPaid":     ("#086B47", "#2ED39A", 1, 1),
    "StatusPastDue":  ("#B82B30", "#FF8A8C", 1, 1),
    "StatusUpcoming": ("#5B6577", "#B4BDCB", 1, 1),
    # Surfaces
    "CardBorder":     ("#E2E6EB", "#FFFFFF", 1, 0.08),
}

def comp(hexstr, alpha):
    h = hexstr.lstrip("#")
    return {"color-space": "srgb", "components": {
        "red": f"0x{h[0:2]}", "green": f"0x{h[2:4]}", "blue": f"0x{h[4:6]}", "alpha": f"{alpha:.3f}"}}

def write(path: Path, data: dict):
    path.mkdir(parents=True, exist_ok=True)
    (path / "Contents.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")

def color_set(name, light, dark, la, da):
    write(XC / f"{name}.colorset", {"colors": [
        {"idiom": "universal", "color": comp(light, la)},
        {"idiom": "universal", "appearances": [{"appearance": "luminosity", "value": "dark"}], "color": comp(dark, da)},
    ], **INFO})

def svg_set(name, light_svg: Path, dark_svg: Path | None = None, template=False):
    folder = XC / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    shutil.copy(light_svg, folder / light_svg.name)
    images.append({"filename": light_svg.name, "idiom": "universal"})
    if dark_svg:
        shutil.copy(dark_svg, folder / dark_svg.name)
        images.append({"appearances": [{"appearance": "luminosity", "value": "dark"}],
                       "filename": dark_svg.name, "idiom": "universal"})
    props = {"preserves-vector-representation": True}
    if template:
        props["template-rendering-intent"] = "template"
    write(folder, {"images": images, **INFO, "properties": props})

def main():
    if XC.exists():
        shutil.rmtree(XC)
    write(XC, INFO)
    for name, (l, d, la, da) in COLORS.items():
        color_set(name, l, d, la, da)

    sign, horiz, vert = BRAND / "01-Znak/SVG", BRAND / "02-Logo-poziome/SVG", BRAND / "03-Logo-pionowe/SVG"
    svg_set("LogoHorizontal", horiz / "cashdesk-logo-poziome-kolor-jasne-tlo.svg", horiz / "cashdesk-logo-poziome-kolor-ciemne-tlo.svg")
    svg_set("LogoVertical", vert / "cashdesk-logo-pionowe-kolor-jasne-tlo.svg", vert / "cashdesk-logo-pionowe-kolor-ciemne-tlo.svg")
    svg_set("LogoMark", sign / "cashdesk-znak-kolor-jasne-tlo.svg", sign / "cashdesk-znak-kolor-ciemne-tlo.svg")
    svg_set("LogoMarkSmall", sign / "male-rozmiary/cashdesk-znak-kolor-jasne-tlo-medium.svg", sign / "male-rozmiary/cashdesk-znak-kolor-ciemne-tlo-medium.svg")
    svg_set("MenuBarIcon", sign / "male-rozmiary/cashdesk-znak-mono-granat-tiny.svg", template=True)

    # Menu bar extras use the image's intrinsic size: 18 pt is the macOS menu bar glyph size.
    menu_svg = XC / "MenuBarIcon.imageset/cashdesk-znak-mono-granat-tiny.svg"
    menu_svg.write_text(menu_svg.read_text().replace('width="64" height="64"', 'width="18" height="18"', 1))

    icon_src = BRAND / "05-Ikona-aplikacji/macOS/AppIcon.appiconset"
    shutil.copytree(icon_src, XC / "AppIcon.appiconset")
    print(f"Wrote {XC}")

if __name__ == "__main__":
    main()
