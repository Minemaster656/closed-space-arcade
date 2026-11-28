extends Control
class_name PlayerHpBar

## Полоска здоровья игрока внизу экрана.

@onready var _bar: ProgressBar = $Bar
@onready var _value: Label = $Value


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(rocket: Rocket) -> void:
	if rocket == null:
		return
	rocket.health_changed.connect(_on_health_changed)
	_on_health_changed(rocket.hp, rocket.max_hp)


func _on_health_changed(current: float, maximum: float) -> void:
	var max_value := maxf(maximum, 0.001)
	_bar.max_value = max_value
	_bar.value = clampf(current, 0.0, max_value)
	if _value != null:
		_value.text = "%d / %d" % [int(round(current)), int(round(max_value))]
