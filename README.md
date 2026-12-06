# Pixel Character Sprites (Godot 4)

A small **Godot 4.7** (latest stable 4.x) **2D / GDScript** project with four AI pixel-art characters, cleaned into transparent, feet-aligned sprite sheets and wired into reusable `AnimatedSprite2D` scenes.

## Open & run

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build, GDScript).
2. Open this folder in Godot (**Import** → select `project.godot`).
3. Press **F5** (or Play). The main scene is `scenes/main.tscn`.

### Demo controls

| Key | Action |
|-----|--------|
| `1` | Idle (loop) |
| `2` | Run (loop) |
| `3` | Attack (no loop) |
| `4` | Death (no loop, holds last frame) |
| `F` | Flip facing left/right |

## Folder layout

```
assets/source/              Original 1254×1254 sheets (committed)
assets/characters/<name>/
  sheet.png                 Evenly gridded transparent sheet
  frames/*.png              Individual frames (idle/run/attack/death × 4)
  sprite_frames.tres        Godot SpriteFrames resource
  contact_sheet.png         Labeled preview of all frames
  meta.json                 Frame size + warnings from preprocess
scenes/characters/          Reusable character scenes
scenes/main.tscn            Side-by-side demo (main scene)
scripts/                    Demo + character actor GDScript
tools/preprocess_sprites.py Background key, cut, align
tools/generate_godot_resources.py  Rebuild .tres / .tscn from frames
artifacts/                  Contact sheets + demo screenshot
```

## Characters & frame sizes

Processed frame canvas size (shared per character, feet anchored):

| Character | Folder | Frame size |
|-----------|--------|------------|
| Dwarf with axe | `dwarf_axe` | **308×299** |
| Skeleton with scythe | `skeleton_scythe` | **331×249** |
| Hooded crossbow archer | `crossbow_archer` | **281×229** |
| Helmeted swordswoman | `swordswoman` | **300×257** |

(Exact values also live in each character’s `meta.json` / `preprocess_summary.json`.)

Animations (row order on the source sheet):

1. **idle** — 4 frames, loop, 6 fps  
2. **run** — 4 frames, loop, 10 fps  
3. **attack** — 4 frames (wind-up → swing → strike → recover), no loop, 10 fps  
4. **death** — 4 frames ending on the ground, no loop, holds last frame, 8 fps  

Project defaults: **Nearest** texture filter, 2D pixel snap, window **1280×720**, stretch `canvas_items` + `keep`.

## Reprocess / add a new sheet

Dependencies: Python 3 + Pillow + NumPy (`pip install -r requirements.txt`).

1. Drop a new **4×4** RGBA PNG into `assets/source/<name>.png`  
   (same layout: idle / run / attack / death rows, character facing right).
2. Run:

```bash
python3 tools/preprocess_sprites.py
# optional: only one character
python3 tools/preprocess_sprites.py --only my_hero
python3 tools/generate_godot_resources.py
```

3. Duplicate a character scene under `scenes/characters/`, point it at the new `sprite_frames.tres`, and instance it in the demo if you want.

### What the preprocess script does

- Keys out **near-white (and soft/dark fringe) only when connected to the image border**, so light interior pixels (bones, metal highlights) are not punched out.
- Hardens coverage to **1-bit alpha** (no semi-transparent halo).
- Detects **uneven cell bounds** via opacity projections (not a blind equal slice).
- Aligns every frame of a character onto one canvas with a **shared feet / ground line** so idle/run/attack do not jitter vertically.
- Writes `sheet.png`, `frames/`, `contact_sheet.png`, and `meta.json`.

## Headless check

```bash
godot --path . --headless --import --quit-after 3
godot --path . --headless --quit-after 2
```
