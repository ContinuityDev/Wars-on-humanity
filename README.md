# Wars on Humanity

**Godot 4.7** side-view **RTS lane battler** — box-select units, right-click to move/attack, capture points, and place buildings across a tall 3-lane map with forest belts and crossings. Playable in the browser.

## Play in browser

**https://continuitydev.github.io/Wars-on-humanity/**

```bash
godot --headless --export-release "Web" build/web/index.html
```

## How to play

1. **Title** → **Play Battle** (or **Edit Loadout & Gear**). **Unit Gallery** is the unit/item viewer.
2. **Units** tab: deploy with `1`–`8`. Rally at your base or an owned capture (right-click with empty selection).
3. **Buildings** tab: place towers, barricades, mines, barracks near your base or owned captures.
4. Select and order your army; capture mid-map flags for income. Destroy the enemy base to win.

### Controls

| Input | Action |
|-------|--------|
| Left-drag | Box-select |
| Left-click | Select one |
| Shift + click/box | Add to selection |
| Double-click | Select all of that type |
| Ctrl+A | Select all |
| Right-click ground | Move (loose formation) |
| Right-click enemy / building / base | Attack |
| A then click | Attack-move |
| H | Hold |
| Buildings tab + click | Place building |
| Esc | Cancel / close help / pause |
| WASD / arrows / edge / middle-drag | Pan |
| Mouse wheel | Zoom |
| Minimap click/drag | Jump camera |
| `1`–`8` | Deploy |
| F1 / `?` | Toggle controls help |

### Map & systems

- **Tall 3-lane field** fills the view between HUD and bottom panel (no empty sky band). Dirt road tiles with edges match the pathing grid; thick tree/rock belts are impassable; crossings are clear gaps through the forest. Camera pans and zooms vertically and horizontally.
- **Capture points**: flag pole + owner-colored ring + progress arc (status text only on hover / while capturing).
- **Buildings** (`data/buildings/*.tres`): each references a swappable texture under `assets/buildings/`.
- **Enemy AI**: waves down lanes, captures/contests points, builds mines/towers near its side.
- Balance: `data/battle/battle_balance.tres`

### Building sprites (swap later)

Place art in `assets/buildings/` and point each `BuildingData` at it via `sprite` (inspector) or `sprite_path`.

| Asset | Expected size | Anchor (origin = feet) |
|-------|---------------|------------------------|
| `arrow_tower.png` | 64×64 | `sprite_offset = (-32, -64)` |
| `wall.png` | 64×48 | `sprite_offset = (-32, -48)` |
| `gold_mine.png` | 64×56 | `sprite_offset = (-32, -56)` |
| `barracks.png` | 64×64 | `sprite_offset = (-32, -64)` |
| `base_player.png` / `base_enemy.png` | 96×128 | bottom-center (`(-48, -128)`) |
| `assets/ui/capture_flag.png` | 32×48 | centered on pole |

Nearest-neighbor filtering is used so pixel art stays crisp.

### Default loadout

Goblin Wolf Rider · Dagger Rogue · Bow Archer · Spearman · Swordswoman · Crossbow Archer · Dwarf Axe · Stone Golem

## Headless

```bash
godot --path . --headless --scene res://scenes/battle.tscn -- --battle-sim
xvfb-run -a godot --path . --script res://scripts/capture_battle.gd
```
