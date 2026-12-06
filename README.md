# Pixel Character Sprites (Godot 4)

**Godot 4.7** **2D / GDScript** roster of **16** AI pixel-art units with cleaned sheets, data-driven stats (Speed, Cost, specials), and an item/equip system for a future Miragine War–style lane battler. Demo shows all units; no full game loop yet.

## Open & run

1. Install [Godot 4.7.x](https://godotengine.org/download).
2. Open `project.godot` → **F5** (`scenes/main.tscn`).

### Demo controls

| Key | Action |
|-----|--------|
| `1`–`4` | Idle / Run / Attack anim / Death |
| `F` | Flip facing |
| `A` | All units basic-attack dummy (dummy hits back) |
| `Q` | All units fire specials |
| `R` | Reset combat |
| `Tab` / click | Select unit |
| `F1`–`F10` | Toggle bag item on selected unit |
| `U` | Unequip all on selected |

## Unit roster

**Speed** = lane move (px/s). **Attack CD** is separate. **Cost** = deploy price.

| Unit | HP | ATK | DEF | SDEF | Range | Speed | AtkCD | Cost | Special |
|------|----|-----|-----|------|-------|-------|-------|------|---------|
| Dwarf Axe | 180 | 22 | 18 | 10 | 70 melee | 85 | 1.05 | 120 | Cleave (phys + stun) |
| Skeleton Scythe | 90 | 20 | 6 | 8 | 110 melee | 150 | 0.70 | 65 | Soul Siphon (special + heal) |
| Crossbow Archer | 75 | 18 | 5 | 7 | 320 ranged | 110 | 1.15 | 80 | Piercing Bolt |
| Swordswoman | 120 | 18 | 12 | 12 | 80 melee | 125 | 0.85 | 90 | Parry Riposte |
| Dagger Rogue | 70 | 26 | 4 | 5 | 75 melee | 165 | 0.55 | 60 | Backstab (huge phys; + vs stun) |
| Stone Golem | 240 | 16 | 28 | 4 | 65 melee | 55 | 1.40 | 150 | Stone Slam (stun) |
| Hammer Soldier | 150 | 24 | 16 | 8 | 75 melee | 75 | 1.20 | 110 | Armor Break (DEF shred) |
| Feathered Shaman | 85 | 10 | 6 | 14 | 260 ranged | 100 | 1.10 | 95 | Spirit Blessing (heal/buff allies) |
| Bow Archer | 70 | 17 | 4 | 6 | 360 ranged | 115 | 1.00 | 75 | Aimed Shot |
| Goblin Wolf Rider | 85 | 16 | 5 | 5 | 85 melee | 175 | 0.65 | 55 | Wolf Pounce *(mounted)* |
| Hand Cannoneer | 95 | 28 | 8 | 6 | 300 ranged | 70 | 1.60 | 115 | Cannon Blast (splash) |
| Crystal Wizard | 80 | 8 | 4 | 12 | 280 ranged | 95 | 1.20 | 100 | Crystal Barrage (high pierce) |
| Spearman | 110 | 17 | 11 | 9 | 120 melee | 115 | 0.90 | 85 | Skewer (+ vs mounted) |
| Cleric | 100 | 12 | 8 | 16 | 90 melee | 100 | 1.00 | 90 | Holy Mend (heal + smite) |
| Cleaver Brute | 200 | 26 | 14 | 7 | 80 melee | 70 | 1.25 | 130 | Rampage (+ATK buff) |
| Horse Lancer | 110 | 20 | 9 | 7 | 100 melee | 160 | 0.95 | 105 | Lance Charge *(mounted)* |

### Speed & cost

- **Speed** replaces move speed as the Miragine lane-walk stat; attack cooldown stays independent.
- **Cost** from `UnitStats.suggest_cost()` then role-tuned (tank/ranged premium, glass discount). See code comments.

### Damage

```
physical = max(1, round((ATK − DEF×0.5×(1−pierce)) × mult))
special  = max(1, round((power − SDEF×0.5×(1−pierce)) × mult))
```

Combat uses **`EffectiveStats`** (base + items).

## Items

`data/items/*.tres` — slots **weapon / armour / accessory**. Passives: thorns, lifesteal_basic, first_hit_bonus. Restrictions: melee-only / ranged-only.

## Add a unit

1. Drop `assets/source/<name>.png` (4×4 sheet) → `python3 tools/preprocess_sprites.py --only <name>` → `python3 tools/generate_godot_resources.py`
2. Author `data/units/<name>.tres` (Speed, Cost, special `ability_id`).
3. Scene is generated; instance it in the demo if needed.
4. New specials: add a branch in `AbilityRunner`. Tags like `mounted` go on `UnitStats.tags`.

## Folder layout

```
assets/source/              Original sheets
assets/characters/<name>/   Processed sheet, frames, contact_sheet, SpriteFrames
data/units/                 UnitStats .tres (16)
data/items/                 ItemData .tres
scenes/characters/          One scene per unit
scenes/main.tscn            16-unit demo + equip panel + dummy
scripts/combat/             Damage, EffectiveStats, Equipment, AbilityRunner
tools/preprocess_sprites.py
artifacts/                  Contact sheets + demo_screenshot.png
```

## Headless

```bash
godot --path . --headless --import --quit-after 3
godot --path . --headless --quit-after 2
godot --path . --script res://scripts/capture_demo.gd
```
