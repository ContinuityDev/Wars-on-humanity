#!/usr/bin/env python3
"""Slice 2x2 building sheets into trimmed level_1..4.png with bottom-center feet.

Usage:
  python3 tools/slice_building_sheets.py [sheet_dir]

Expects sheets named barricade_sheet / arrow_tower_sheet / base_castle_sheet / gold_mine_sheet.
Writes originals to assets/buildings/source/ and slices to assets/buildings/<name>/level_N.png.
"""
from __future__ import annotations

import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "buildings"
SOURCE = OUT / "source"
SHEETS = {
    "barricade_sheet.png": "barricade",
    "arrow_tower_sheet.png": "arrow_tower",
    "base_castle_sheet.png": "base_castle",
    "gold_mine_sheet.png": "gold_mine",
}
MAX_DIM = 256
ALPHA_THRESH = 8


def content_bbox(im: Image.Image):
    a = im.split()[-1]
    mask = a.point(lambda p: 255 if p >= ALPHA_THRESH else 0)
    return mask.getbbox()


def slice_sheet(src: Path, out_name: str) -> None:
    SOURCE.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, SOURCE / src.name)
    im = Image.open(src).convert("RGBA")
    w, h = im.size
    cw, ch = w // 2, h // 2
    cells = [
        (1, (0, 0, cw, ch)),
        (2, (cw, 0, w, ch)),
        (3, (0, ch, cw, h)),
        (4, (cw, ch, w, h)),
    ]
    out_dir = OUT / out_name
    out_dir.mkdir(parents=True, exist_ok=True)
    for level, box in cells:
        cell = im.crop(box)
        bbox = content_bbox(cell)
        if bbox is None:
            print(f"WARN empty {out_name} L{level}")
            continue
        trimmed = cell.crop(bbox)
        tw, th = trimmed.size
        scale = min(1.0, MAX_DIM / max(tw, th))
        if scale < 1.0:
            nw = max(1, int(round(tw * scale)))
            nh = max(1, int(round(th * scale)))
            trimmed = trimmed.resize((nw, nh), Image.Resampling.NEAREST)
        out = out_dir / f"level_{level}.png"
        trimmed.save(out, "PNG")
        tw, th = trimmed.size
        print(f"{out_name} L{level}: {tw}x{th} foot=(-{tw // 2},{-th}) -> {out}")


def main() -> None:
    sheet_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else SOURCE
    for sheet, name in SHEETS.items():
        src = sheet_dir / sheet
        if not src.exists():
            # also allow already-copied source
            alt = SOURCE / sheet
            src = alt if alt.exists() else src
        if not src.exists():
            print(f"skip missing {sheet}")
            continue
        slice_sheet(src, name)


if __name__ == "__main__":
    main()
