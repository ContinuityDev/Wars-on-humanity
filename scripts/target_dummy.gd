extends Combatant
## Training dummy used by the demo combat test.

@onready var hp_bar: ProgressBar = $HUD/HPBar
@onready var name_label: Label = $Label
@onready var body: ColorRect = $Body


func _ready() -> void:
	display_name = "Target Dummy"
	max_hp = 500
	defence = 10
	special_defence = 10
	super._ready()
	if name_label:
		name_label.text = display_name
	_refresh()
	hp_changed.connect(func(c: int, m: int) -> void:
		if hp_bar:
			hp_bar.max_value = m
			hp_bar.value = c
		_refresh()
	)
	died.connect(func() -> void:
		if name_label:
			name_label.text = "Dummy (down)"
		modulate = Color(0.5, 0.5, 0.55)
	)


func reset_combat() -> void:
	modulate = Color.WHITE
	super.reset_combat()
	if name_label:
		name_label.text = display_name
	_refresh()


func _refresh() -> void:
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = hp
