# Pixel Character Sprites (Godot 4)

A small **Godot 4.7** (latest stable 4.x) **2D / GDScript** project with four AI pixel-art characters, cleaned into transparent, feet-aligned sprite sheets, wired into reusable `AnimatedSprite2D` scenes, and backed by a data-driven **unit stats / combat** layer.

## Open & run

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build, GDScript).
2. Open this folder in Godot (**Import** → select `project.godot`).
3. Press **F5** (or Play). The main scene is `scenes/main.tscn`.

### Demo controls

| Key | Action |
|-----|--------|
| `1` | Idle (loop) |
| `2` | Run (loop) |
| `3` | Attack animation only |
| `4` | Death animation |
| `F` | Flip facing left/right |
| `A` | All units **basic-attack** the target dummy |
| `Q` | All units fire their **special ability** at the dummy |
| `R` | Reset unit + dummy HP / cooldowns |

Floating damage numbers and a combat log (top-right) show the results. Each unit also has an HP bar and a small stat panel.

## Unit stats (data-driven)

**Choice: one `UnitStats` custom Resource (`.tres`) per unit under `data/units/`.**

Why not a single JSON file? Godot’s inspector edits `@export` fields on Resources natively (spinners, toggles, nested `SpecialAbility`), with undo and `.tres` diffs that stay readable. JSON would need a custom editor dock or hand-editing outside the engine. For designers tuning numbers inside Godot, `.tres` is the better fit. Adding a unit later is: new sprite sheet + new `data/units/<id>.tres` + scene that references it.

| File | Role |
|------|------|
| `scripts/data/unit_stats.gd` | `UnitStats` resource (`class_name`) |
| `scripts/data/special_ability.gd` | Nested `SpecialAbility` resource |
| `data/units/*.tres` | Per-unit editable sheets |
| `scripts/combat/damage_formula.gd` | Shared damage math |
| `scripts/combat/ability_runner.gd` | Maps `ability_id` → gameplay effect |

### Current roster

| Unit | HP | ATK | DEF | SDEF | Range | Move | Atk CD | Special |
|------|----|-----|-----|------|-------|------|--------|---------|
| **Dwarf Axe** | 180 | 22 | 18 | 10 | 70 melee | 90 | 1.05s | **Cleave** — 140% physical + 1.25s stun (CD 7s) |
| **Skeleton Scythe** | 90 | 20 | 6 | 8 | 110 melee | 145 | 0.70s | **Soul Siphon** — special dmg (pwr 26), heal 50% (CD 6s) |
| **Crossbow Archer** | 75 | 18 | 5 | 7 | 320 ranged | 110 | 1.15s | **Piercing Bolt** — special dmg (pwr 28), 50% SDEF pierce (CD 5.5s) |
| **Swordswoman** | 120 | 18 | 12 | 12 | 80 melee | 120 | 0.85s | **Parry Riposte** — +12 DEF / 2.5s then 125% physical riposte (CD 6.5s) |

### Damage formula

Documented in code (`DamageFormula`) and used by basic attacks + abilities:

```
physical_damage = max(1, round((attack - defence * 0.5 * (1 - pierce)) * multiplier))
special_damage  = max(1, round((power  - special_defence * 0.5 * (1 - pierce)) * multiplier))
```

- **Basic attacks** use `physical_damage(attack, target.defence)`.
- **Special / magic** hits (Soul Siphon, Piercing Bolt) use `special_damage(ability.power, target.special_defence)`.
- **Physical specials** (Cleave, Parry Riposte) still use the physical formula, optionally with a multiplier.
- `pierce` is `0..1` and ignores that fraction of the relevant defence (used by Piercing Bolt).

Dummy baseline: **500 HP**, DEF 10, SDEF 10.

### Upcoming units (sheets not in repo yet)

When those sprites arrive, add a sheet + `data/units/<id>.tres` only — no combat-code changes unless you invent a new `ability_id`.

| Planned unit | Suggested role | Suggested special |
|--------------|----------------|-------------------|
| Wizard (staff) | Squishy mage, long cast range | **Arc Bolt** — high special power, small AoE radius param |
| Bazooka soldier | Slow heavy ranged | **Rocket** — huge physical burst, long cooldown, splash radius |
| Spearman | Mid-range poke melee | **Skewer** — extended range strike + brief slow |
| Cleric (mace + book) | Support hybrid | **Blessed Mend** — heal ally / self; smite uses special defence |
| Horned brute (cleaver) | High HP brawler | **Rampage** — damage + self ATK buff for a few seconds |
| Mounted lancer | Mobile charge melee | **Lance Charge** — dash distance + bonus damage vs stunned |

## Folder layout

```
assets/source/              Original 1254×1254 sheets (committed)
assets/characters/<name>/   Processed sheets, frames, SpriteFrames
data/units/                 UnitStats .tres (edit in inspector)
scenes/characters/          Reusable character scenes
scenes/target_dummy.tscn    Combat test dummy
scenes/main.tscn            Side-by-side demo (main scene)
scripts/data/               UnitStats + SpecialAbility
scripts/combat/             Damage formula, AbilityRunner, Combatant
scripts/ui/                 Floating combat text
tools/preprocess_sprites.py Background key, cut, align
tools/generate_godot_resources.py  Rebuild SpriteFrames / scenes
artifacts/                  Contact sheets + demo screenshot
```

## Characters & frame sizes

| Character | Folder | Frame size |
|-----------|--------|------------|
| Dwarf with axe | `dwarf_axe` | **308×299** |
| Skeleton with scythe | `skeleton_scythe` | **331×249** |
| Hooded crossbow archer | `crossbow_archer` | **281×229** |
| Helmeted swordswoman | `swordswoman` | **300×257** |

Animations (row order on the source sheet): idle / run / attack / death (4 frames each).

Project defaults: **Nearest** texture filter, 2D pixel snap, window **1280×720**, stretch `canvas_items` + `keep`.

## Add a new unit (sheet + stats)

1. Drop a **4×4** RGBA PNG into `assets/source/<name>.png` and run:

```bash
pip install -r requirements.txt
python3 tools/preprocess_sprites.py --only <name>
python3 tools/generate_godot_resources.py
```

2. In Godot: **Create Resource → UnitStats**, fill stats / special, save as `data/units/<name>.tres`.
3. Duplicate a character scene, point `stats` at the new `.tres` and `SpriteFrames` at the new sheet.
4. If the special needs new behaviour, add a branch in `AbilityRunner` for that `ability_id` (existing ids: `cleave`, `soul_siphon`, `piercing_bolt`, `parry_riposte`).

### What the preprocess script does

- Keys out near-white / soft / dark fringe **only when connected to the image border** (protects bones & metal highlights).
- Hardens to **1-bit alpha**, detects uneven cells via opacity projections, aligns frames on a shared feet/ground line.

## Headless check

```bash
godot --path . --headless --import --quit-after 3
godot --path . --headless --quit-after 2
godot --path . --script res://scripts/capture_demo.gd
```
