# Wars on Humanity

**Godot 4.7** side-view **lane battle** (Battle Cats / Miragine-style first pass) with 16 pixel units and optional gear. Play in the browser — no download.

## Play in browser

**https://continuitydev.github.io/Wars-on-humanity/**

The Pages site is served under `/Wars-on-humanity/`. Godot’s Web export uses relative asset URLs (thread support OFF + GL Compatibility).

Local export:

```bash
godot --headless --export-release "Web" build/web/index.html
# then serve build/web over HTTP(S)
```

## How to play (lane battle)

1. **Title** → **Play Battle** (or **Edit Loadout & Gear** first).
2. **Deploy** units from the bottom bar (click or keys `1`–`8`). Each unit has a cost and deploy cooldown.
3. **Gold** ticks up over time. **Upgrade Economy** raises income and wallet cap (several levels).
4. Units walk the lane, stop at range, attack (ranged use simple projectiles). Kill enemies for bounty. Destroy the **enemy base** (right) to win; lose if your base falls.
5. **Pause**, drag / mouse-wheel / arrow keys (`A`/`D`) to pan the camera.
6. **Unit Gallery** on the title screen opens the old unit/item viewer.

### Default loadout (8)

Goblin Wolf Rider · Dagger Rogue · Bow Archer · Spearman · Swordswoman · Crossbow Archer · Dwarf Axe · Stone Golem

Edit the squad (max 8) and optional equipment on the loadout screen. Balance numbers live in `data/battle/battle_balance.tres`.

### Balance defaults (editable resource)

| Knob | Default |
|------|---------|
| Starting gold / max | 180 / 400 |
| Income | 12/s · upgrades ×1.35…×2.8 |
| Economy upgrade costs | 120 · 220 · 360 · 520 |
| Base HP | 1200 each |
| Lane width | 2800 px |
| Enemy budget | 80 start · +14/s (ramps) |
| Kill bounty | ~35% of unit cost (8–70) |

## Open & run (desktop)

1. Install [Godot 4.7.x](https://godotengine.org/download).
2. Open `project.godot` → **F5** (title → battle).

### Gallery controls (Unit Gallery)

| Key / UI | Action |
|----------|--------|
| `1`–`4` / `F` | Anims / flip |
| `A` / `Q` / `R` | Basic attack / special / reset |
| `Tab` / click unit | Select unit |
| On-screen buttons | Same actions for browser / mouse |
| Bag icons / `E` | Equip / use |
| `U` | Unequip all |

## Headless checks

```bash
godot --path . --headless --import --quit-after 3
godot --path . --headless --scene res://scenes/battle.tscn -- --battle-sim
godot --path . --script res://scripts/capture_battle.gd   # needs display/xvfb
```

Artifacts: `artifacts/battle_screenshot.png`, `artifacts/battle_sim.txt`.
