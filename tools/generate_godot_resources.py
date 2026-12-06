#!/usr/bin/env python3
"""Generate SpriteFrames .tres and character .tscn files from processed frames."""

from __future__ import annotations

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
CHARS_ROOT = REPO / "assets" / "characters"
SCENES_ROOT = REPO / "scenes" / "characters"
DATA_ROOT = REPO / "data" / "units"

DISPLAY = {
    "dwarf_axe": "DwarfAxe",
    "skeleton_scythe": "SkeletonScythe",
    "crossbow_archer": "CrossbowArcher",
    "swordswoman": "Swordswoman",
    "dagger_rogue": "DaggerRogue",
    "stone_golem": "StoneGolem",
    "hammer_soldier": "HammerSoldier",
    "feathered_shaman": "FeatheredShaman",
    "bow_archer": "BowArcher",
    "goblin_wolf_rider": "GoblinWolfRider",
    "hand_cannoneer": "HandCannoneer",
    "crystal_wizard": "CrystalWizard",
    "spearman": "Spearman",
    "cleric": "Cleric",
    "cleaver_brute": "CleaverBrute",
    "horse_lancer": "HorseLancer",
}

FPS = {
    "idle": 6.0,
    "run": 10.0,
    "attack": 10.0,
    "death": 8.0,
}

LOOP = {
    "idle": True,
    "run": True,
    "attack": False,
    "death": False,
}


def pretty_name(stem: str) -> str:
    return DISPLAY.get(stem, "".join(p.title() for p in stem.split("_")))


def write_sprite_frames(name: str) -> Path:
    out = CHARS_ROOT / name / "sprite_frames.tres"
    anims = ["idle", "run", "attack", "death"]
    lines: list[str] = []
    ext_ids: list[tuple[str, str]] = []
    n = 0
    for anim in anims:
        for i in range(4):
            n += 1
            path = f"res://assets/characters/{name}/frames/{anim}_{i}.png"
            ext_ids.append((str(n), path))

    load_steps = len(ext_ids) + 1
    lines.append(f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]\n')
    for rid, path in ext_ids:
        lines.append(f'[ext_resource type="Texture2D" path="{path}" id="{rid}"]\n')
    lines.append("\n[resource]\n")
    lines.append("animations = [")

    anim_blocks = []
    idx = 0
    for anim in anims:
        frames = []
        for _i in range(4):
            idx += 1
            duration = 8.0 if anim == "death" and _i == 3 else 1.0
            frames.append(
                "{\n"
                f'"duration": {duration},\n'
                f'"texture": ExtResource("{idx}")\n'
                "}"
            )
        block = (
            "{\n"
            '"frames": ['
            + ", ".join(frames)
            + "],\n"
            f'"loop": {"true" if LOOP[anim] else "false"},\n'
            f'"name": &"{anim}",\n'
            f'"speed": {FPS[anim]}\n'
            "}"
        )
        anim_blocks.append(block)
    lines.append(", ".join(anim_blocks))
    lines.append("]\n")
    out.write_text("".join(lines))
    return out


def write_character_scene(name: str) -> Path:
    scene_name = pretty_name(name)
    SCENES_ROOT.mkdir(parents=True, exist_ok=True)
    out = SCENES_ROOT / f"{scene_name}.tscn"
    stats_path = f"res://data/units/{name}.tres"
    has_stats = (DATA_ROOT / f"{name}.tres").exists()
    label = scene_name
    # Prefer display_name from tres if present (simple parse).
    if has_stats:
        text = (DATA_ROOT / f"{name}.tres").read_text()
        for line in text.splitlines():
            if line.startswith("display_name = "):
                label = line.split("=", 1)[1].strip().strip('"')
                break

    if has_stats:
        header = f"""[gd_scene load_steps=4 format=3]

[ext_resource type="SpriteFrames" path="res://assets/characters/{name}/sprite_frames.tres" id="1"]
[ext_resource type="Script" path="res://scripts/character_actor.gd" id="2"]
[ext_resource type="Resource" path="{stats_path}" id="3"]

[node name="{scene_name}" type="Node2D"]
script = ExtResource("2")
stats = ExtResource("3")
display_name = "{label}"
"""
    else:
        header = f"""[gd_scene load_steps=3 format=3]

[ext_resource type="SpriteFrames" path="res://assets/characters/{name}/sprite_frames.tres" id="1"]
[ext_resource type="Script" path="res://scripts/character_actor.gd" id="2"]

[node name="{scene_name}" type="Node2D"]
script = ExtResource("2")
display_name = "{label}"
"""

    body = f"""
[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]
sprite_frames = ExtResource("1")
animation = &"idle"
autoplay = "idle"
centered = true

[node name="SelectRing" type="ColorRect" parent="."]
visible = false
offset_left = -48.0
offset_top = -8.0
offset_right = 48.0
offset_bottom = 4.0
color = Color(0.95, 0.85, 0.35, 0.55)

[node name="HUD" type="Node2D" parent="."]
position = Vector2(0, 118)

[node name="HPBar" type="ProgressBar" parent="HUD"]
offset_left = -60.0
offset_top = 0.0
offset_right = 60.0
offset_bottom = 12.0
max_value = 100.0
value = 100.0
show_percentage = false

[node name="StatPanel" type="Label" parent="HUD"]
offset_left = -78.0
offset_top = 14.0
offset_right = 78.0
offset_bottom = 90.0
theme_override_colors/font_color = Color(0.86, 0.89, 0.93, 1)
theme_override_colors/font_outline_color = Color(0.05, 0.06, 0.08, 1)
theme_override_constants/outline_size = 3
theme_override_font_sizes/font_size = 11
text = "stats"
horizontal_alignment = 1

[node name="CooldownLabel" type="Label" parent="HUD"]
offset_left = -78.0
offset_top = 90.0
offset_right = 78.0
offset_bottom = 108.0
theme_override_colors/font_color = Color(0.7, 0.85, 0.95, 1)
theme_override_colors/font_outline_color = Color(0.05, 0.06, 0.08, 1)
theme_override_constants/outline_size = 3
theme_override_font_sizes/font_size = 10
text = "Atk ready | Spc ready"
horizontal_alignment = 1

[node name="Label" type="Label" parent="."]
offset_left = -80.0
offset_top = -150.0
offset_right = 80.0
offset_bottom = -128.0
theme_override_colors/font_color = Color(0.95, 0.9, 0.75, 1)
theme_override_colors/font_outline_color = Color(0.05, 0.06, 0.08, 1)
theme_override_constants/outline_size = 4
theme_override_font_sizes/font_size = 14
text = "{label}"
horizontal_alignment = 1
"""
    out.write_text(header + body)
    return out


def main() -> None:
    summary = json.loads((CHARS_ROOT / "preprocess_summary.json").read_text())
    for entry in summary["characters"]:
        name = entry["name"]
        sf = write_sprite_frames(name)
        sc = write_character_scene(name)
        print(f"{name}: {sf.relative_to(REPO)} + {sc.relative_to(REPO)}")


if __name__ == "__main__":
    main()
