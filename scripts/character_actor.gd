extends Node2D
## Reusable character actor driven by an AnimatedSprite2D + SpriteFrames.

@export var display_name: String = ""

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var label: Label = $Label


func _ready() -> void:
	if display_name != "":
		label.text = display_name
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
		play_anim("idle")


func play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim_name):
		push_warning("Missing animation: %s on %s" % [anim_name, name])
		return
	sprite.play(anim_name)


func set_facing(face_right: bool) -> void:
	sprite.flip_h = not face_right


func toggle_facing() -> void:
	sprite.flip_h = not sprite.flip_h
