# Pixel Character Sprites (Godot 4)

**Godot 4.7** **2D / GDScript** — 16 pixel units + **48 item icons** (equipment, trinkets, consumables, materials), data-driven stats/equip, demo with live icon bag. No full game loop yet.

## Play in browser

**https://continuitydev.github.io/Wars-on-humanity/**

1. Push / merge this project to the repo’s `main` branch (or run **Actions → Deploy Godot Web to GitHub Pages → Run workflow**).
2. In the GitHub repo: **Settings → Pages → Source: GitHub Actions** (if not already set).
3. Wait for the workflow to finish; the game opens at the URL above (no download).

The Pages site is served under the `/Wars-on-humanity/` subpath. Godot’s Web export uses relative asset URLs, so no extra base-path rewrite is required.

The Web export uses **thread support OFF** (GitHub Pages cannot send the COOP/COEP headers SharedArrayBuffer needs) and the **GL Compatibility** renderer for broad browser support. Local export:

```bash
godot --headless --export-release "Web" build/web/index.html
# then serve build/web over HTTP(S)
```

## Open & run (desktop)

1. Install [Godot 4.7.x](https://godotengine.org/download).
2. Open `project.godot` → **F5** (main scene is the demo).

### Demo controls

| Key / UI | Action |
|----------|--------|
| `1`–`4` / `F` | Anims / flip |
| `A` / `Q` / `R` | Basic attack / special / reset |
| `Tab` / click unit | Select unit |
| On-screen buttons | Same actions for browser / mouse |
| `Z` / `X` / Gear·Consume·Mats | Item category |
| `[` / `]` / bag icons | Page / pick icon |
| `E` / Equip/Use | Equip / unequip / use consumable |
| `U` / Unequip | Unequip all |

Stretch mode: `canvas_items` + keep aspect (fits typical browser windows).

## Items (48)

Icons: `assets/items/<sheet>/<id>.png` · Sources: `assets/source/items/` · Resources: `data/items/*.tres`

**Kinds:** Equipment (weapon/armour/accessory) · Consumable · Material  
**Restrictions:** melee-only, ranged-only, caster-only (`caster` tag on wizard/shaman/cleric)

### Equipment (weapons & armour)

| Item | Slot | Effect |
|------|------|--------|
| Sword | Weapon | +5 ATK (melee) |
| Longbow | Weapon | +4 ATK, +50 range (ranged) |
| Spear | Weapon | +4 ATK, +25 range (melee; mounted OK) |
| Warhammer | Weapon | +7 ATK, −8 SPD (melee) |
| Curved Dagger | Weapon | +3 ATK, +18 SPD, −8% atk CD (melee) |
| Crossbow | Weapon | +5 ATK, +30 range, +0.1 atk CD (ranged) |
| Battle Axe | Weapon | +6 ATK, +10 HP (melee) |
| Crystal Staff | Weapon | +3 ATK, +5 SDEF, +20 range (**caster**) |
| Bronze Helmet | Armour | +20 HP, +3 DEF |
| Steel Chestplate | Armour | +40 HP, +6 DEF, −12 SPD |
| Wooden Shield | Armour | +5 DEF, +15 HP |
| Leather Boots | Armour | +28 SPD, +2 DEF |
| Steel Gauntlet | Armour | +3 ATK, +3 DEF |
| Red Hood | Armour | +12 SPD, +10 HP, +2 SDEF |
| Green Cloak | Armour | +4 SDEF, +2 DEF, +10% HP |
| Chainmail Coif | Armour | +25 HP, +4 DEF |
| Leather Belt | Armour | +8 SPD, +8 HP, +1 ATK |

### Trinkets (accessory)

| Item | Effect |
|------|--------|
| Red Crystal Pendant | +3 ATK, +2 SDEF |
| Sun Amulet | +4 SDEF, +10 HP |
| Crystal Cluster | +3 SDEF, +15 range |
| Rune Stone | +2 ATK, +2 SDEF, −5% special CD |
| Leather Tome | +3 SDEF, −10% special CD (**caster**) |
| Skull Charm | +1 ATK, **lifesteal 18%** |
| Green-Gem Ring | +12 SPD, +2 DEF |
| Hourglass | **−18% special CD** |
| Lantern | +20 range, +1 SDEF |
| Feather Charm | +22 SPD, −6% atk CD |
| Bone Flute | +6 SPD, **first-hit +30%** |
| Dark Orb | +2 DEF, **thorns 25%** |
| Crown | +2 DEF, **−12% cost** |
| Wooden Totem | +15 HP, +2 SDEF |
| Purple-Gem Amulet | +5 SDEF, +5% HP |

### Consumables

| Item | Effect |
|------|--------|
| Red Potion | Heal 50 |
| Blue Potion | Ready special instantly |
| Green Potion | Cure + heal 20 |
| Amber Elixir | +8 ATK / 10s |
| Bandage | Heal 35 |
| Herb Bundle | Regen heal 30 |
| Coin Pouch | +4 DEF / 6s |
| Coins | Heal 5 |

### Materials (stackable, shop/craft later)

Iron Ingot (12) · Gold Ingot (40) · Blue Ore (18) · Purple Ore (28) · Logs (6) · Sealed Scroll (15) · Wooden Crate (10) · Leather Satchel (14)

### Add an item

Create `ItemData` in the inspector → save `data/items/<id>.tres` with icon under `assets/items/...`. Equip passives: `thorns`, `lifesteal_basic`, `first_hit_bonus`. Consumable effects: `heal`, `restore_special`, `buff_attack`, `buff_defence`, `regen`, `cure`.

## Units

16 units in `data/units/` — see prior roster / inspector. Tags: `mounted`, `caster`.

## Headless

```bash
godot --path . --headless --import --quit-after 3
godot --path . --headless --quit-after 2
godot --path . --script res://scripts/capture_demo.gd
```

Artifacts: `artifacts/item_icons_contact_sheet.png`, `artifacts/demo_screenshot.png`.
