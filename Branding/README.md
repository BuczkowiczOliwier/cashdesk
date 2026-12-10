# CashDesk – brand kit

Source files of the CashDesk identity. `Scripts/generate_assets.py` builds the app's
asset catalog (`CashDesk/Resources/Assets.xcassets`) from the SVGs and `07-Kolory/paleta.json`.
Folder and file names are in Polish (the original kit); the table below explains them.

## Folders

| Folder | Contents |
|---|---|
| `00-Panel-marki` | Brand sheet (PDF, 2 pages) and PNG previews |
| `01-Znak` | The "C" mark alone, SVG and PNG (256/512/1024 px); `SVG/male-rozmiary` = simplified small sizes |
| `02-Logo-poziome` | Horizontal logo (mark + wordmark) – the primary version |
| `03-Logo-pionowe` | Vertical logo (mark above the wordmark) |
| `04-Napis` | Wordmark only |
| `05-Ikona-aplikacji` | App icons: `macOS/AppIcon.appiconset` + `.icns`, `iOS/AppIcon.appiconset` |
| `06-Web-i-social` | Favicon, apple-touch-icon, 1080 px avatar, 1200×630 Open Graph image |
| `07-Kolory` | Palette: `paleta.json`, CSS variables, `BrandColors.swift`, `BrandColors.xcassets` |

## Colour variants (in every logo folder)

- `kolor-jasne-tlo` – colour, for light backgrounds (primary)
- `kolor-ciemne-tlo` – colour, for dark backgrounds
- `mono-granat` / `mono-czarny` / `mono-bialy` – single colour: navy / black / white

All SVG and PNG files have transparent backgrounds.

## Palette

| Name | HEX | Role |
|---|---|---|
| Ink | `#0F1B2D` | Primary navy |
| Ink light | `#1D2E4A` | Top of the icon gradient |
| Ink deep | `#0B1422` | Bottom of the icon gradient, dark backgrounds |
| Mint | `#2ED39A` | Accent on dark backgrounds |
| Mint dark | `#14B87E` | Accent on light backgrounds |
| Slate | `#4A5568` | Secondary text |
| Line | `#E2E6EB` | Borders and separators |
| Mist | `#F4F5F7` | Light background |
| White | `#FFFFFF` | Background, logo on dark |

## Typography

- Logo wordmark: Inter Display ExtraBold ("Cash") + Inter Display Medium ("Desk"), converted to outlines.
- App: the system font (SF Pro).

## Usage rules

- Keep clear space around the logo equal to half the height of the mark.
- Minimum size: horizontal logo 120 px wide, mark alone 24 px.
- Do not stretch, rotate, recolour or add effects; use a mono version on low-contrast backgrounds.
