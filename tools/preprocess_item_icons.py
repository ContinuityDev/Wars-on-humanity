#!/usr/bin/env python3
"""Slice 4x4 item icon sheets into clean, centred transparent icons."""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

REPO = Path(__file__).resolve().parents[1]
SOURCE = REPO / "assets" / "source" / "items"
OUT_ROOT = REPO / "assets" / "items"
CANVAS = 96  # consistent square canvas for all icons
WHITE_MIN = 235
ALPHA_BG = 48
DARK_MAX = 40
DARK_A = 160
HARDEN = 96

SHEETS = {
    "equipment": [
        "sword", "bow", "spear", "warhammer",
        "bronze_helmet", "steel_chestplate", "round_wooden_shield", "leather_boots",
        "curved_dagger", "crossbow", "battle_axe", "steel_gauntlet",
        "red_hood", "green_cloak", "chainmail_coif", "leather_belt",
    ],
    "trinkets": [
        "crystal_staff", "red_crystal_pendant", "sun_amulet", "crystal_cluster",
        "rune_stone", "leather_tome", "skull_charm", "green_gem_ring",
        "hourglass", "lantern", "feather_charm", "bone_flute",
        "dark_orb", "crown", "wooden_totem", "purple_gem_amulet",
    ],
    "consumables_materials": [
        "red_potion", "blue_potion", "green_potion", "amber_elixir",
        "bandage", "herb_bundle", "coin_pouch", "coins",
        "iron_ingot", "gold_ingot", "blue_ore", "purple_ore",
        "logs", "sealed_scroll", "wooden_crate", "leather_satchel",
    ],
}

SHEET_FILES = {
    "equipment": "items_equipment.png",
    "trinkets": "items_trinkets.png",
    "consumables_materials": "items_consumables_materials.png",
}


def find_splits(projection: np.ndarray, n_parts: int) -> list[int]:
    p = projection.astype(np.float64)
    k = 21
    pad = np.pad(p, (k // 2, k // 2), mode="edge")
    sm = np.convolve(pad, np.ones(k) / k, mode="valid")
    total = len(sm)
    centers = [(i + 0.5) * total / n_parts for i in range(n_parts)]
    splits: list[int] = []
    for i in range(n_parts - 1):
        span = centers[i + 1] - centers[i]
        lo = int(centers[i] + span * 0.25)
        hi = int(centers[i] + span * 0.75)
        lo = max(0, lo)
        hi = min(total - 1, max(lo + 1, hi))
        segment = sm[lo : hi + 1]
        splits.append(lo + int(np.argmin(segment)))
    return splits


def clean_edges(arr: np.ndarray) -> np.ndarray:
    out = arr.copy()
    rgb = out[..., :3].astype(np.int16)
    alpha = out[..., 3]
    near_white = (rgb[..., 0] >= WHITE_MIN) & (rgb[..., 1] >= WHITE_MIN) & (rgb[..., 2] >= WHITE_MIN)
    soft = alpha <= ALPHA_BG
    dark = (rgb[..., 0] <= DARK_MAX) & (rgb[..., 1] <= DARK_MAX) & (rgb[..., 2] <= DARK_MAX) & (alpha <= DARK_A)
    bg_like = soft | near_white | dark
    h, w = alpha.shape
    vis = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    def seed(y: int, x: int) -> None:
        if bg_like[y, x] and not vis[y, x]:
            vis[y, x] = True
            q.append((y, x))

    for x in range(w):
        seed(0, x)
        seed(h - 1, x)
    for y in range(h):
        seed(y, 0)
        seed(y, w - 1)
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not vis[ny, nx] and bg_like[ny, nx]:
                vis[ny, nx] = True
                q.append((ny, nx))
    out[vis, 3] = 0
    keep = out[..., 3] >= HARDEN
    out[..., 3] = np.where(keep, 255, 0).astype(np.uint8)
    # Remove border-connected near-white crumbs
    near_white = (out[..., 0] >= WHITE_MIN) & (out[..., 1] >= WHITE_MIN) & (out[..., 2] >= WHITE_MIN) & (out[..., 3] == 255)
    trans = out[..., 3] == 0
    vis2 = trans.copy()
    q2: deque[tuple[int, int]] = deque(zip(*np.where(trans)))
    rem = np.zeros_like(trans)
    while q2:
        y, x = q2.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not vis2[ny, nx] and near_white[ny, nx]:
                vis2[ny, nx] = True
                rem[ny, nx] = True
                q2.append((ny, nx))
    out[rem, 3] = 0
    out[out[..., 3] == 0, :3] = 0
    return out


def content_bbox(alpha: np.ndarray):
    ys, xs = np.where(alpha > 0)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def process_sheet(sheet_key: str, src_name: str, ids: list[str]) -> list[dict]:
    src = SOURCE / src_name
    arr = np.array(Image.open(src).convert("RGBA"))
    cleaned = clean_edges(arr)
    h, w = cleaned.shape[:2]
    # Prefer equal grid for icon sheets (gutters are usually clean).
    cw, ch = w // 4, h // 4
    # But refine with projection if helpful
    xs = [0] + find_splits(cleaned[..., 3].sum(axis=0), 4) + [w]
    ys = [0] + find_splits(cleaned[..., 3].sum(axis=1), 4) + [h]
    out_dir = OUT_ROOT / sheet_key
    out_dir.mkdir(parents=True, exist_ok=True)
    meta = []
    crops = []
    max_side = 0
    for row in range(4):
        for col in range(4):
            idx = row * 4 + col
            cell = cleaned[ys[row] : ys[row + 1], xs[col] : xs[col + 1]]
            bb = content_bbox(cell[..., 3])
            item_id = ids[idx]
            notes = ""
            if bb is None:
                crop = np.zeros((1, 1, 4), dtype=np.uint8)
                notes = "empty"
                print(f"WARN empty {sheet_key}/{item_id}")
            else:
                x0, y0, x1, y1 = bb
                if x0 <= 1 or y0 <= 1 or x1 >= cell.shape[1] - 2 or y1 >= cell.shape[0] - 2:
                    notes = "touches cell edge"
                    print(f"WARN edge {sheet_key}/{item_id} {bb}")
                crop = cell[y0 : y1 + 1, x0 : x1 + 1].copy()
                max_side = max(max_side, crop.shape[0], crop.shape[1])
            crops.append((item_id, crop, notes))

    # Shared scale: fit longest side into CANVAS with padding
    pad = 6
    inner = CANVAS - pad * 2
    for item_id, crop, notes in crops:
        canvas = np.zeros((CANVAS, CANVAS, 4), dtype=np.uint8)
        ch_, cw_ = crop.shape[0], crop.shape[1]
        scale = min(inner / max(ch_, 1), inner / max(cw_, 1), 1.0)
        # Keep native pixel scale (no upscale) for crisp icons; only downscale if needed.
        nh, nw = max(1, int(round(ch_ * scale))), max(1, int(round(cw_ * scale)))
        if (nh, nw) != (ch_, cw_):
            im = Image.fromarray(crop, "RGBA").resize((nw, nh), Image.NEAREST)
            crop = np.array(im)
            ch_, cw_ = nh, nw
        y = (CANVAS - ch_) // 2
        x = (CANVAS - cw_) // 2
        canvas[y : y + ch_, x : x + cw_] = crop
        path = out_dir / f"{item_id}.png"
        Image.fromarray(canvas, "RGBA").save(path)
        meta.append({"id": item_id, "path": str(path.relative_to(REPO)), "notes": notes, "content": [cw_, ch_]})
    return meta


def contact_sheet(all_meta: dict) -> Path:
    cols = 8
    rows = 6
    cell = CANVAS + 28
    img = Image.new("RGBA", (cols * cell + 20, rows * cell + 40), (36, 40, 48, 255))
    draw = ImageDraw.Draw(img)
    draw.text((10, 8), "Item icons — equipment / trinkets / consumables+materials", fill=(230, 230, 230, 255))
    flat = []
    for key in ("equipment", "trinkets", "consumables_materials"):
        for m in all_meta[key]:
            flat.append((key, m))
    for i, (key, m) in enumerate(flat):
        r, c = divmod(i, cols)
        x = 10 + c * cell
        y = 30 + r * cell
        icon = Image.open(REPO / m["path"]).convert("RGBA")
        # checker
        for yy in range(CANVAS):
            for xx in range(CANVAS):
                if ((xx // 8) + (yy // 8)) % 2 == 0:
                    img.putpixel((x + xx, y + yy), (48, 52, 60, 255))
                else:
                    img.putpixel((x + xx, y + yy), (40, 44, 52, 255))
        img.paste(icon, (x, y), icon)
        draw.text((x, y + CANVAS + 2), m["id"][:14], fill=(200, 200, 200, 255))
    out = REPO / "artifacts" / "item_icons_contact_sheet.png"
    out.parent.mkdir(exist_ok=True)
    img.save(out)
    return out


def main() -> None:
    SOURCE.mkdir(parents=True, exist_ok=True)
    # Ensure sources present
    for key, fname in SHEET_FILES.items():
        src = Path("/tmp/item_sheets") / fname
        dest = SOURCE / fname
        if src.exists():
            dest.write_bytes(src.read_bytes())
    summary = {}
    for key, ids in SHEETS.items():
        print(f"Processing {key} ...")
        summary[key] = process_sheet(key, SHEET_FILES[key], ids)
    (OUT_ROOT / "icons_summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    cs = contact_sheet(summary)
    print(f"Contact sheet: {cs}")


if __name__ == "__main__":
    main()
