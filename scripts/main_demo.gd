extends Node2D
## Side-by-side demo of all four characters with shared animation controls.

@onready var characters_root: Node2D = $Characters
@onready var status_label: Label = $UI/StatusLabel

var _facing_right: bool = true
var _current_anim: String = "idle"


func _ready() -> void:
	_play_all("idle")
	_update_status()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("anim_idle"):
		_play_all("idle")
	elif event.is_action_pressed("anim_run"):
		_play_all("run")
	elif event.is_action_pressed("anim_attack"):
		_play_all("attack")
	elif event.is_action_pressed("anim_death"):
		_play_all("death")
	elif event.is_action_pressed("flip_facing"):
		_facing_right = not _facing_right
		for child in characters_root.get_children():
			if child.has_method("set_facing"):
				child.set_facing(_facing_right)
		_update_status()


func _play_all(anim_name: String) -> void:
	_current_anim = anim_name
	for child in characters_root.get_children():
		if child.has_method("play_anim"):
			child.play_anim(anim_name)
	_update_status()


func _update_status() -> void:
	var facing := "right" if _facing_right else "left"
	status_label.text = "Animation: %s  |  Facing: %s" % [_current_anim, facing]
