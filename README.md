# Pixel Character Sprites (Godot 4)

A small **Godot 4.7** **2D / GDScript** project with four AI pixel-art characters, cleaned sprite sheets, reusable scenes, and data-driven **unit stats, deploy cost, equipment, and combat** systems a future Miragine War–style lane loop can plug into. The demo shows them live (no full game loop yet).

## Open & run

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard / GDScript).
2. Open this folder (`project.godot`).
3. Press **F5**. Main scene: `scenes/main.tscn`.

### Demo controls

| Key | Action |
|-----|--------|
| `1`–`4` | Idle / Run / Attack anim / Death |
| `F` | Flip facing |
| `A` | All units basic-attack the dummy (dummy then hits back — shows thorns) |
| `Q` | All units fire specials |
| `R` | Reset combat |
| `Tab` | Select next unit |
| Click | Select a unit |
| `F1`–`F10` | Toggle equip bag item on the selected unit |
| `U` | Unequip all on selected unit |

Each unit shows an HP bar + live effective-stat panel. The **Equip** panel (left) lists slots, bag items, and effective ATK/DEF/SDEF/SPD/Cost. Combat log is top-right.

## Unit stats (data-driven)

**One `UnitStats` `.tres` per unit in `data/units/`** (inspector-friendly). Nested `SpecialAbility` is edited on the same resource.

### Speed design (Miragine-style)

**`speed` is the lane movement stat (pixels/second).** It **replaces** the old `move_speed` field.

**Attack cooldown stays separate.** In a lane battler, a dwarf should walk slowly without being forced into a molasses swing rate, and a skeleton can be both fast on the lane *and* quick on the swing. Coupling both into one “Speed” number fights role design.

| Stat | Meaning |
|------|---------|
| **Speed** | How fast the unit walks the lane (future game loop). Shown as SPD. |
| **Attack cooldown** | Seconds between basic attacks. Items can shorten it via `% attack cooldown`. |

### Deploy cost

**`cost`** is the Miragine-style gold/mana price to spawn the unit.

Suggested formula (`UnitStats.suggest_cost()`):

```
range_term = range_px/40   if ranged else range_px/100
score = HP/15 + ATK*2 + DEF*1.5 + SDEF + Speed/30 + range_term
raw   = round_to_5(score)   # clamp 40..200
```

Then apply light **role multipliers** when authoring the `.tres`:

- Tank / elite ≈ ×1.2  
- Ranged premium ≈ ×1.2  
- Glass cannon ≈ ×0.95  

Hand-tuned costs below follow that reasoning so new units stay consistent.

### Current roster

| Unit | HP | ATK | DEF | SDEF | Range | **Speed** | Atk CD | **Cost** | Special |
|------|----|-----|-----|------|-------|-----------|--------|----------|---------|
| **Dwarf Axe** | 180 | 22 | 18 | 10 | 70 melee | **85** | 1.05s | **120** | Cleave — 140% phys + stun |
| **Skeleton Scythe** | 90 | 20 | 6 | 8 | 110 melee | **150** | 0.70s | **65** | Soul Siphon — special drain + heal |
| **Crossbow Archer** | 75 | 18 | 5 | 7 | 320 ranged | **110** | 1.15s | **80** | Piercing Bolt — 50% SDEF pierce |
| **Swordswoman** | 120 | 18 | 12 | 12 | 80 melee | **125** | 0.85s | **90** | Parry Riposte — +DEF then riposte |

### Damage formula

```
physical = max(1, round((ATK − DEF × 0.5 × (1 − pierce)) × mult))
special  = max(1, round((power − SDEF × 0.5 × (1 − pierce)) × mult))
```

Combat always reads **`EffectiveStats`** (base + items), computed in `scripts/combat/effective_stats.gd`.

## Items & equipment

Editable **`ItemData`** resources in `data/items/*.tres`.

**Slots per unit:** `weapon` · `armour` · `accessory`  
**API:** `Equipment.equip` / `unequip_slot` / `unequip_all` on each character; effective stats refresh automatically.

Modifiers: flat + percent for HP, ATK, DEF, SDEF, range, speed, attack cooldown, and cost.  
Formula: `(base + flat) * (1 + percent)` (attack cooldown percent **shortens** the interval).

Optional **restrictions:** melee-only / ranged-only.

### Starter items

| Item | Slot | Mods | Passive / notes |
|------|------|------|----------------|
| Iron Cleaver | Weapon | +6 ATK | Melee only |
| Bodkin Bolts | Weapon | +4 ATK, +40 range | Ranged only |
| Swift Dagger | Weapon | +3 ATK, +20 SPD, −10% atk CD | — |
| Oak Plate | Armour | +35 HP, +5 DEF, −10 SPD | — |
| Soft Leather | Armour | +15 HP, +2 DEF, +25 SPD | — |
| Warded Cloak | Armour | +6 SDEF, +2 DEF, +10% HP | — |
| Thorn Band | Accessory | +2 DEF | **thorns** — reflect 30% physical taken |
| Leech Charm | Accessory | +2 ATK | **lifesteal_basic** — heal 20% of basic damage |
| First Strike Sigil | Accessory | +10 SPD | **first_hit_bonus** — first basic +35% dmg / combat |
| Mercenary Badge | Accessory | +8 SPD, −15% cost | Cheaper deploy |

### Add an item

1. Create Resource → `ItemData` in the inspector (or duplicate a `.tres`).  
2. Save under `data/items/<id>.tres` with an icon under `assets/items/icons/`.  
3. Set `passive_id` only if `AbilityRunner` / character already handles it (`thorns`, `lifesteal_basic`, `first_hit_bonus`) — or extend those hooks.

## Add a new unit later

Only need a **sprite sheet + stats entry** (plus a scene that points at them):

1. `assets/source/<name>.png` → `python3 tools/preprocess_sprites.py --only <name>` → `generate_godot_resources.py`  
2. Create `data/units/<name>.tres` (`UnitStats`: include **Speed** + **Cost**).  
3. Character scene references the new `sprite_frames.tres` + stats. Equip system works with no extra code unless you add a new `ability_id` or `passive_id`.

### Upcoming sheets (not in repo yet)

| Unit | Suggested role | Notes |
|------|----------------|-------|
| Dagger rogue | Fast glass melee | High Speed, low Cost/HP |
| Stone golem | Ultra-tank | High HP/DEF, very low Speed, high Cost |
| Hammer soldier | Mid melee bruiser | Between dwarf and swordswoman |
| Feathered shaman | Support / special caster | High SDEF interaction |
| Bow archer | Mid-long ranged | Cheaper/faster than crossbow |
| Goblin wolf rider | High Speed charge melee | Mobile, fragile |

## Folder layout

```
data/units/                 UnitStats .tres
data/items/                 ItemData .tres
assets/items/icons/         Placeholder item icons
assets/characters/<name>/   Processed sheets + SpriteFrames
scripts/data/               UnitStats, SpecialAbility, ItemData, ItemCatalog
scripts/combat/             DamageFormula, EffectiveStats, Equipment, AbilityRunner, Combatant
scenes/characters/          Unit scenes (stats + HUD)
scenes/main.tscn            Demo with equip panel + dummy
artifacts/demo_screenshot.png
```

## Headless check

```bash
godot --path . --headless --import --quit-after 3
godot --path . --headless --quit-after 2
godot --path . --script res://scripts/capture_demo.gd
```
