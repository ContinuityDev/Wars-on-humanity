#!/usr/bin/env python3
"""Generate SpriteFrames .tres and character .tscn files from processed frames."""

from __future__ import annotations

import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
CHARS_ROOT = REPO / "assets" / "characters"
SCENES_ROOT = REPO / "scenes" / "characters"

# PascalCase scene names
DISPLAY = {
    "dwarf_axe": "DwarfAxe",
    "skeleton_scythe": "SkeletonScythe",
    "crossbow_archer": "CrossbowArcher",
    "swordswoman": "Swordswoman",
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


def write_sprite_frames(name: str, meta: dict) -> Path:
    out = CHARS_ROOT / name / "sprite_frames.tres"
    anims = ["idle", "run", "attack", "death"]
    # 16 frame textures
    lines: list[str] = []
    ext_ids: list[tuple[str, str]] = []  # (id, path)
    n = 0
    for anim in anims:
        for i in range(4):
            n += 1
            rid = f"{n}"
            path = f"res://assets/characters/{name}/frames/{anim}_{i}.png"
            ext_ids.append((rid, path))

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
        for i in range(4):
            idx += 1
            frames.append(
                "{\n"
                '"duration": 1.0,\n'
                f'"texture": ExtResource("{idx}")\n'
                "}"
            )
        # death holds last frame: duplicate last texture with longer duration
        if anim == "death":
            frames[-1] = (
                "{\n"
                '"duration": 8.0,\n'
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
    scene_name = DISPLAY[name]
    SCENES_ROOT.mkdir(parents=True, exist_ok=True)
    out = SCENES_ROOT / f"{scene_name}.tscn"
    content = f"""[gd_scene load_steps=3 format=3]

[ext_resource type="SpriteFrames" path="res://assets/characters/{name}/sprite_frames.tres" id="1"]
[ext_resource type="Script" path="res://scripts/character_actor.gd" id="2"]

[node name="{scene_name}" type="Node2D"]
script = ExtResource("2")
display_name = "{scene_name}"

[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]
sprite_frames = ExtResource("1")
animation = &"idle"
autoplay = "idle"
centered = true

[node name="Label" type="Label" parent="."]
offset_left = -80.0
offset_top = 140.0
offset_right = 80.0
offset_bottom = 166.0
theme_override_colors/font_color = Color(0.92, 0.93, 0.95, 1)
theme_override_colors/font_outline_color = Color(0.05, 0.06, 0.08, 1)
theme_override_constants/outline_size = 4
theme_override_font_sizes/font_size = 14
text = "{scene_name}"
horizontal_alignment = 1
"""
    out.write_text(content)
    return out


def main() -> None:
    summary = json.loads((CHARS_ROOT / "preprocess_summary.json").read_text())
    for entry in summary["characters"]:
        name = entry["name"]
        meta = json.loads((CHARS_ROOT / name / "meta.json").read_text())
        sf = write_sprite_frames(name, meta)
        sc = write_character_scene(name)
        print(f"{name}: {sf.relative_to(REPO)} + {sc.relative_to(REPO)}")


if __name__ == "__main__":
    main()
