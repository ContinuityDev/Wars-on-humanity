# Wars on Humanity

**Godot 4.7** side-view **RTS lane battler** — box-select units, right-click to move/attack, capture points, and place / upgrade buildings across a tall 3-lane map. Playable in the browser.

## Play in browser

**https://continuitydev.github.io/Wars-on-humanity/**

```bash
godot --headless --export-release "Web" build/web/index.html
```

## How to play

1. **Title** → **Play Battle** (or **Edit Loadout & Gear**). **Unit Gallery** is the unit/item viewer.
2. **Units** tab: deploy with `1`–`8`. Rally at your base or an owned capture (right-click with empty selection).
3. **Buildings** tab: place towers, barricades, mines, barracks near your base or owned captures.
4. Click your **base** to open the bottom Units/Buildings panel (hidden by default). Click a building for its upgrade panel only. **Upgrade [U]** while selected. Esc deselects.
5. Destroy the enemy base to win.

### Controls

| Input | Action |
|-------|--------|
| Left-drag | Box-select |
| Left-click | Select unit / building / base; empty / non-friendly click deselects |
| Shift + click/box | Add to selection |
| Double-click | Select all of that type |
| Ctrl+A | Select all |
| Right-click ground | Move (frontline ahead, backline behind; group capped to slowest) |
| Right-click enemy / building / base | Attack |
| Right-drag / middle-drag | Pan camera |
| A then click | Attack-move |
| H | Hold |
| U | Upgrade selected building / base |
| Units / Buildings / Upgrades tabs | Deploy, place, or buy unit stat upgrades |
| Esc | Cancel / close help / pause |
| WASD / arrows / edge | Pan |
| Mouse wheel | Zoom |
| Minimap click/drag | Pan camera |
| `1`–`8` | Deploy |
| F1 / `?` | Toggle controls help |

### Map & systems

- **Tall organic map** (~5600×2160, ~2× previous length × ~3× viewport height): three winding dirt routes with forks, chokepoints, and clearings for captures; grass + irregular forest/rock masses; pathing grid matches the baked art (`map_seed` in balance). Camera pans freely and the minimap covers the full world.
- **Tight snowball economy**: start at **0 gold**, flat keep **+5/s** (does not scale with base level; enemy mirrored). No gold cap. Growth from Gold Mines + captures. Base upgrades are HP/DEF only.
- **Unit investment** (Units tab): per-type permanent upgrades — HP / ATK / SPD / (AS|RNG) / **BLD**, 5 levels (`data/battle/unit_upgrade_table.tres`). **BLD** is a separate `building_damage` stat (vs structures only; Attack hits units). Applies to living and future units; enemy AI buys them sometimes.
- **Capture points**: flag + owner ring + progress arc (label on hover / while capturing).
- **Buildings** have **4 levels** (3 upgrades). See defaults below.
- **Enemy AI**: waves, captures, builds, structure upgrades, and unit upgrades (blue-tinted art).
- Balance: `data/battle/battle_balance.tres`
- **Team colors** (edit in `battle_balance.tres` / `TeamColors`): player = maroon/red (HUD, captures, minimap; units keep natural art), enemy = medium blue tint on units/buildings plus matching HUD.

### Building art

Sheets live in `assets/buildings/source/*_sheet.png` (1254×1254, 2×2 levels: TL=1 TR=2 BL=3 BR=4).  
Sliced frames: `assets/buildings/<name>/level_1.png` … `level_4.png` (trimmed, bottom-center foot, nearest filter).

```bash
python3 tools/slice_building_sheets.py /path/to/sheets
```

| Folder | Building | Notes |
|--------|----------|-------|
| `barricade/` | Barricade / wall | wood → iron/stone |
| `arrow_tower/` | Arrow Tower | watchtower → keep tower |
| `base_castle/` | Player & enemy base | enemy uses same art, red tint + flip |
| `gold_mine/` | Gold Mine | entrance → watermill mine |
| `barracks.png` | Barracks | **placeholder only** — no sheet yet |

**Anchor:** origin = feet (bottom-center). In-game scale is `BuildingLevelStats.display_scale` (level 4 slightly larger).  
**Facing:** set `native_facing` on `BuildingData` (`LEFT` or `RIGHT` as the PNG faces). Player buildings face RIGHT, enemy LEFT — `flip_h` when desired ≠ native (castle native LEFT; tower/barricade/mine/barracks native LEFT).  
**To add art:** drop a new 2×2 sheet into `source/`, run the slicer, point `levels[i].texture_path` in the matching `.tres`.

### Default upgrade costs & stats

Build cost places **level 1**. Upgrade costs are gold to reach the next level. Upgrade times ≈ 2–3.5s.

**Arrow Tower** (build 120)

| Lv | HP | ATK | Range | Upgrade cost | Scale |
|----|-----|-----|-------|--------------|-------|
| 1 | 220 | 14 | 220 | — | 0.38 |
| 2 | 300 | 20 | 255 | 100 | 0.42 |
| 3 | 400 | 28 | 295 | 180 | 0.46 |
| 4 | 520 | 38 | 340 | 280 | 0.52 |

**Barricade** (build 60)

| Lv | HP | Upgrade cost | Scale |
|----|-----|--------------|-------|
| 1 | 320 | — | 0.34 |
| 2 | 450 | 80 | 0.38 |
| 3 | 620 | 140 | 0.42 |
| 4 | 850 | 220 | 0.48 |

**Gold Mine** (build 140)

| Lv | HP | Income/s | Upgrade cost | Scale |
|----|-----|----------|--------------|-------|
| 1 | 180 | 4.0 | — | 0.36 |
| 2 | 240 | 6.5 | 110 | 0.40 |
| 3 | 320 | 9.5 | 190 | 0.44 |
| 4 | 420 | 14.0 | 300 | 0.50 |

**Barracks** (build 160, placeholder art)

| Lv | HP | Deploy CD × | Upgrade cost |
|----|-----|-------------|--------------|
| 1 | 260 | 0.75 | — |
| 2 | 340 | 0.65 | 120 |
| 3 | 440 | 0.55 | 200 |
| 4 | 560 | 0.45 | 320 |

**Base / Upgrade Economy** (maps to keep level; also sets economy tier for income multiplier)

| Lv | HP | PassiveIncome/s | Upgrade cost | Scale |
|----|-----|-----------|--------------|-------|
| 1 | 1200 | 0 | — | 0.55 |
| 2 | 1600 | 3 | 120 | 0.62 |
| 3 | 2100 | 6 | 220 | 0.70 |
| 4 | 2800 | 10 | 360 | 0.78 |

Edit: `data/buildings/*.tres` (`BuildingLevelStats` per level).

### Default loadout

Goblin Wolf Rider · Dagger Rogue · Bow Archer · Spearman · Swordswoman · Crossbow Archer · Dwarf Axe · Stone Golem

## Headless

```bash
godot --path . --headless --scene res://scenes/battle.tscn -- --battle-sim
xvfb-run -a godot --path . --script res://scripts/capture_battle.gd
```
