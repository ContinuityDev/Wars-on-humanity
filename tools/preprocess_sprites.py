#!/usr/bin/env python3
"""Preprocess AI pixel-art character sheets for Godot.

Reads 4x4 sprite sheets from assets/source/, keys out border-connected
background (near-white or soft/transparent fringe), hardens alpha to 1-bit,
detects per-cell sprite bounds, aligns frames on a shared feet/ground anchor,
and writes clean sheets + individual frames under assets/characters/<name>/.
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import deque
from dataclasses import dataclass, asdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ANIMATIONS = ("idle", "run", "attack", "death")
COLS = 4
ROWS = 4

# Near-white used for border-connected keying (won't punch interior lights).
WHITE_RGB_MIN = 235
# Soft fringe / already-transparent cleanup.
ALPHA_BG_MAX = 48
# Harden remaining coverage to 1-bit.
ALPHA_HARDEN = 96
# Extra near-black soft fringe (AI edge glow) when connected to bg.
DARK_RGB_MAX = 45
DARK_ALPHA_MAX = 160
PADDING = 4
GROUND_MARGIN = 2


@dataclass
class FrameInfo:
    animation: str
    index: int
    row: int
    col: int
    content_w: int
    content_h: int
    source_bbox: tuple[int, int, int, int]
    empty: bool
    notes: str = ""


@dataclass
class CharacterResult:
    name: str
    frame_w: int
    frame_h: int
    sheet_path: str
    frames_dir: str
    contact_sheet_path: str
    frames: list[FrameInfo]
    warnings: list[str]


def _smooth(x: np.ndarray, k: int = 21) -> np.ndarray:
    k |= 1
    pad = np.pad(x.astype(np.float64), (k // 2, k // 2), mode="edge")
    return np.convolve(pad, np.ones(k) / k, mode="valid")


def find_splits(projection: np.ndarray, n_parts: int) -> list[int]:
    """Find n_parts-1 cut positions at low-opacity valleys between bands."""
    p = _smooth(projection, 21)
    total = len(p)
    centers = [(i + 0.5) * total / n_parts for i in range(n_parts)]
    splits: list[int] = []
    for i in range(n_parts - 1):
        span = centers[i + 1] - centers[i]
        lo = int(centers[i] + span * 0.25)
        hi = int(centers[i] + span * 0.75)
        lo = max(0, lo)
        hi = min(total - 1, max(lo + 1, hi))
        segment = p[lo : hi + 1]
        thresh = float(segment.min() + 0.05 * (segment.max() - segment.min() + 1e-6))
        low = segment <= thresh
        best: tuple[int, int] | None = None
        start: int | None = None
        for j, is_low in enumerate(low):
            if is_low and start is None:
                start = j
            if (not is_low or j == len(low) - 1) and start is not None:
                end = j if not is_low else j
                if best is None or (end - start) > (best[1] - best[0]):
                    best = (start, end)
                start = None
        if best is not None:
            mid = lo + (best[0] + best[1]) // 2
        else:
            mid = lo + int(np.argmin(segment))
        splits.append(int(mid))
    return splits


def detect_grid(alpha: np.ndarray) -> tuple[list[int], list[list[int]]]:
    """Detect row bands globally, then column cuts per row (cells are uneven)."""
    h, w = alpha.shape
    row_bounds = [0] + find_splits(alpha.sum(axis=1), ROWS) + [h]
    col_bounds_per_row: list[list[int]] = []
    for r in range(ROWS):
        band = alpha[row_bounds[r] : row_bounds[r + 1]]
        cols = [0] + find_splits(band.sum(axis=0), COLS) + [w]
        col_bounds_per_row.append(cols)
    return row_bounds, col_bounds_per_row


def is_near_white(rgb: np.ndarray) -> np.ndarray:
    return (
        (rgb[..., 0] >= WHITE_RGB_MIN)
        & (rgb[..., 1] >= WHITE_RGB_MIN)
        & (rgb[..., 2] >= WHITE_RGB_MIN)
    )


def border_background_mask(arr: np.ndarray) -> np.ndarray:
    """Flood-fill from the image border into bg-like pixels only.

    Near-white / soft / dark fringe connected to the border becomes background.
    Light interior pixels (bones, metal highlights) stay untouched because the
    flood cannot cross solid character coverage.
    """
    h, w = arr.shape[:2]
    rgb = arr[..., :3].astype(np.int16)
    alpha = arr[..., 3]

    near_white = is_near_white(rgb)
    soft = alpha <= ALPHA_BG_MAX
    dark_fringe = (
        (rgb[..., 0] <= DARK_RGB_MAX)
        & (rgb[..., 1] <= DARK_RGB_MAX)
        & (rgb[..., 2] <= DARK_RGB_MAX)
        & (alpha <= DARK_ALPHA_MAX)
    )
    bg_like = soft | near_white | dark_fringe

    visited = np.zeros((h, w), dtype=bool)
    out = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    def try_seed(y: int, x: int) -> None:
        if bg_like[y, x] and not visited[y, x]:
            visited[y, x] = True
            out[y, x] = True
            q.append((y, x))

    for x in range(w):
        try_seed(0, x)
        try_seed(h - 1, x)
    for y in range(h):
        try_seed(y, 0)
        try_seed(y, w - 1)

    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and bg_like[ny, nx]:
                visited[ny, nx] = True
                out[ny, nx] = True
                q.append((ny, nx))
    return out


def clean_edges(arr: np.ndarray) -> np.ndarray:
    """Key border-connected background and harden to 1-bit alpha with no halo."""
    out = arr.copy()
    bg = border_background_mask(out)
    out[bg, 3] = 0

    alpha = out[..., 3]
    keep = alpha >= ALPHA_HARDEN
    out[..., 3] = np.where(keep, 255, 0).astype(np.uint8)

    # Despill residual near-white crumbs still stuck to transparent neighbors.
    rgb = out[..., :3]
    alpha = out[..., 3]
    near_white = is_near_white(rgb) & (alpha == 255)
    if near_white.any():
        # Transparent neighbor via shift checks.
        trans = alpha == 0
        touches_bg = np.zeros_like(near_white)
        touches_bg[1:, :] |= near_white[1:, :] & trans[:-1, :]
        touches_bg[:-1, :] |= near_white[:-1, :] & trans[1:, :]
        touches_bg[:, 1:] |= near_white[:, 1:] & trans[:, :-1]
        touches_bg[:, :-1] |= near_white[:, :-1] & trans[:, 1:]
        # Only remove near-white that is itself border-connected through near-white.
        # Re-flood from current transparent into near-white edge crumbs.
        h, w = alpha.shape
        vis = trans.copy()
        q: deque[tuple[int, int]] = deque(zip(*np.where(trans)))
        remove = np.zeros_like(trans)
        while q:
            y, x = q.popleft()
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < h and 0 <= nx < w and not vis[ny, nx] and near_white[ny, nx]:
                    vis[ny, nx] = True
                    remove[ny, nx] = True
                    q.append((ny, nx))
        out[remove, 3] = 0

    # Clear RGB under transparent pixels for cleaner PNGs / filtering.
    out[out[..., 3] == 0, :3] = 0
    return out


def content_bbox(alpha: np.ndarray) -> tuple[int, int, int, int] | None:
    ys, xs = np.where(alpha > 0)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def extract_aligned_frames(cleaned: np.ndarray, name: str) -> tuple[list[Image.Image], list[FrameInfo], int, int, list[str]]:
    h, w = cleaned.shape[:2]
    row_bounds, col_bounds_per_row = detect_grid(cleaned[..., 3])
    warnings: list[str] = []
    raw_crops: list[np.ndarray] = []
    infos: list[FrameInfo] = []
    max_w = 0
    max_h = 0

    for row in range(ROWS):
        xs = col_bounds_per_row[row]
        for col in range(COLS):
            anim = ANIMATIONS[row]
            idx = col
            cell = cleaned[row_bounds[row] : row_bounds[row + 1], xs[col] : xs[col + 1]]
            bbox = content_bbox(cell[..., 3])
            notes = ""
            if bbox is None:
                warnings.append(f"{name} {anim}_{idx}: empty cell")
                notes = "empty"
                crop = np.zeros((1, 1, 4), dtype=np.uint8)
                info = FrameInfo(anim, idx, row, col, 0, 0, (0, 0, 0, 0), True, notes)
            else:
                x0, y0, x1, y1 = bbox
                # Flag cells that still touch the detected cell edge (possible bleed).
                if x0 <= 1 or y0 <= 1 or x1 >= cell.shape[1] - 2 or y1 >= cell.shape[0] - 2:
                    notes = "touches cell edge"
                    warnings.append(f"{name} {anim}_{idx}: content touches cell edge {bbox}")
                crop = cell[y0 : y1 + 1, x0 : x1 + 1].copy()
                cw, ch = crop.shape[1], crop.shape[0]
                max_w = max(max_w, cw)
                max_h = max(max_h, ch)
                abs_bbox = (
                    xs[col] + x0,
                    row_bounds[row] + y0,
                    xs[col] + x1,
                    row_bounds[row] + y1,
                )
                info = FrameInfo(anim, idx, row, col, cw, ch, abs_bbox, False, notes)
            raw_crops.append(crop)
            infos.append(info)

    frame_w = max_w + PADDING * 2
    frame_h = max_h + PADDING + GROUND_MARGIN + 2
    # Ground line: place standing feet here.
    ground_y = frame_h - GROUND_MARGIN - 1

    frames: list[Image.Image] = []
    for crop, info in zip(raw_crops, infos):
        canvas = np.zeros((frame_h, frame_w, 4), dtype=np.uint8)
        if info.empty:
            frames.append(Image.fromarray(canvas, "RGBA"))
            continue
        ch, cw = crop.shape[0], crop.shape[1]
        x = (frame_w - cw) // 2
        # Anchor feet / lowest pixel to the shared ground line.
        y = ground_y - (ch - 1)
        y = max(0, min(y, frame_h - ch))
        x = max(0, min(x, frame_w - cw))
        canvas[y : y + ch, x : x + cw] = crop
        frames.append(Image.fromarray(canvas, "RGBA"))

    return frames, infos, frame_w, frame_h, warnings


def compose_sheet(frames: list[Image.Image], frame_w: int, frame_h: int) -> Image.Image:
    sheet = Image.new("RGBA", (frame_w * COLS, frame_h * ROWS), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        row, col = i // COLS, i % COLS
        sheet.paste(fr, (col * frame_w, row * frame_h), fr)
    return sheet


def compose_contact_sheet(frames: list[Image.Image], frame_w: int, frame_h: int, name: str) -> Image.Image:
    label_h = 22
    gap = 4
    sheet_w = COLS * frame_w + (COLS + 1) * gap
    sheet_h = ROWS * (frame_h + label_h) + (ROWS + 1) * gap + 28
    # Checkerboard so transparency is visible in the artifact.
    contact = Image.new("RGBA", (sheet_w, sheet_h), (40, 44, 52, 255))
    px = contact.load()
    for y in range(sheet_h):
        for x in range(sheet_w):
            if ((x // 8) + (y // 8)) % 2 == 0:
                px[x, y] = (48, 52, 60, 255)
            else:
                px[x, y] = (36, 40, 48, 255)

    draw = ImageDraw.Draw(contact)
    draw.text((gap, 6), f"{name}  —  idle / run / attack / death", fill=(230, 230, 230, 255))
    for i, fr in enumerate(frames):
        row, col = i // COLS, i % COLS
        x = gap + col * (frame_w + gap)
        y = 28 + gap + row * (frame_h + label_h + gap)
        draw.rectangle([x - 1, y - 1, x + frame_w, y + frame_h], outline=(90, 96, 110, 255))
        contact.paste(fr, (x, y), fr)
        label = f"{ANIMATIONS[row]}_{col}"
        draw.text((x, y + frame_h + 2), label, fill=(200, 200, 200, 255))
    return contact


def process_character(src: Path, out_root: Path) -> CharacterResult:
    name = src.stem
    out_dir = out_root / name
    frames_dir = out_dir / "frames"
    frames_dir.mkdir(parents=True, exist_ok=True)

    original = Image.open(src).convert("RGBA")
    arr = np.array(original)
    cleaned = clean_edges(arr)
    frames, infos, frame_w, frame_h, warnings = extract_aligned_frames(cleaned, name)

    for fr, info in zip(frames, infos):
        fr.save(frames_dir / f"{info.animation}_{info.index}.png")

    sheet = compose_sheet(frames, frame_w, frame_h)
    sheet_path = out_dir / "sheet.png"
    sheet.save(sheet_path)

    contact = compose_contact_sheet(frames, frame_w, frame_h, name)
    contact_path = out_dir / "contact_sheet.png"
    contact.save(contact_path)

    meta = {
        "name": name,
        "source": str(src).replace("\\", "/"),
        "frame_width": frame_w,
        "frame_height": frame_h,
        "columns": COLS,
        "rows": ROWS,
        "animations": {
            "idle": {"frames": 4, "loop": True, "fps": 6},
            "run": {"frames": 4, "loop": True, "fps": 10},
            "attack": {"frames": 4, "loop": False, "fps": 10},
            "death": {"frames": 4, "loop": False, "fps": 8},
        },
        "frames": [asdict(i) for i in infos],
        "warnings": warnings,
    }
    (out_dir / "meta.json").write_text(json.dumps(meta, indent=2) + "\n")

    return CharacterResult(
        name=name,
        frame_w=frame_w,
        frame_h=frame_h,
        sheet_path=str(sheet_path),
        frames_dir=str(frames_dir),
        contact_sheet_path=str(contact_path),
        frames=infos,
        warnings=warnings,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    repo = Path(__file__).resolve().parents[1]
    parser.add_argument(
        "--source-dir",
        type=Path,
        default=repo / "assets" / "source",
        help="Directory of original sprite sheets",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=repo / "assets" / "characters",
        help="Output root for processed characters",
    )
    parser.add_argument(
        "--only",
        nargs="*",
        default=None,
        help="Optional character stem names to process",
    )
    args = parser.parse_args()

    sources = sorted(args.source_dir.glob("*.png"))
    if args.only:
        wanted = set(args.only)
        sources = [p for p in sources if p.stem in wanted]
    if not sources:
        print("No source PNGs found.", file=sys.stderr)
        return 1

    args.out_dir.mkdir(parents=True, exist_ok=True)
    results = []
    for src in sources:
        print(f"Processing {src.name} ...")
        result = process_character(src, args.out_dir)
        results.append(result)
        print(f"  frame size: {result.frame_w}x{result.frame_h}")
        if result.warnings:
            for w in result.warnings:
                print(f"  WARN: {w}")
        else:
            print("  OK: all frames cut cleanly")

    summary = {
        "characters": [
            {
                "name": r.name,
                "frame_width": r.frame_w,
                "frame_height": r.frame_h,
                "warnings": r.warnings,
            }
            for r in results
        ]
    }
    summary_path = args.out_dir / "preprocess_summary.json"
    summary_path.write_text(json.dumps(summary, indent=2) + "\n")
    print(f"\nWrote summary to {summary_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
