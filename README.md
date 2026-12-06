# Wars on Humanity

**Godot 4.7** side-view **RTS lane battler** — box-select units, right-click to move/attack, capture points, and place buildings across a 3-lane map with forest belts and crossings. Playable in the browser.

## Play in browser

**https://continuitydev.github.io/Wars-on-humanity/**

```bash
godot --headless --export-release "Web" build/web/index.html
```

## How to play

1. **Title** → **Play Battle** (or **Edit Loadout & Gear**). **Unit Gallery** is the unit/item viewer.
2. **Deploy** units (`1`–`8`). They rally in front of your base (right-click base or an owned capture point to set rally).
3. **Select** and **order** your army. Capture mid-map points for income. Build towers, walls, mines, barracks from the build bar.
4. Destroy the enemy base to win.

### Controls

| Input | Action |
|-------|--------|
| Left-drag | Box-select |
| Left-click | Select one |
| Shift + click/box | Add to selection |
| Double-click | Select all of that type |
| Ctrl+A | Select all |
| Right-click ground | Move |
| Right-click enemy / building / base | Attack |
| A then click | Attack-move |
| H | Hold |
| Build bar + click | Place building (ghost shows valid/invalid) |
| Esc | Cancel build / attack-move / pause |
| Right-click your base | Set rally |
| WASD / arrows / edge / middle-drag | Pan |
| Mouse wheel | Zoom |
| `1`–`8` | Deploy |

### Map & systems

- **3 lanes** separated by impassable forest/rocks, with **crossings**; units path with `AStarGrid2D`.
- **Capture points**: stand uncontested ~4s; progress ring + owner color; passive gold; forward spawn chance.
- **Buildings** (`data/buildings/*.tres`): Arrow Tower, Barricade, Gold Mine, Barracks.
- **Enemy AI**: waves down lanes, captures/contests points, builds mines/towers near its side.
- Balance: `data/battle/battle_balance.tres`

### Default loadout

Goblin Wolf Rider · Dagger Rogue · Bow Archer · Spearman · Swordswoman · Crossbow Archer · Dwarf Axe · Stone Golem

## Headless

```bash
godot --path . --headless --scene res://scenes/battle.tscn -- --battle-sim
xvfb-run -a godot --path . --script res://scripts/capture_battle.gd
```
