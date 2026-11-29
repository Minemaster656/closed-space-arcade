extends Control
class_name PlayerHpBar

## Полоска здоровья игрока внизу экрана. Над HP-баром показывается щит.

@onready var _bar: ProgressBar = $Bar
@onready var _value: Label = $Value
@onready var _shield_bar: ProgressBar = $ShieldBar

var _shield_fill_blue: StyleBoxFlat
var _shield_fill_purple: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_bar.visible = false
	var base := _shield_bar.get_theme_stylebox("fill")
	if base is StyleBoxFlat:
		_shield_fill_blue = base.duplicate() as StyleBoxFlat
		_shield_fill_purple = _shield_fill_blue.duplicate() as StyleBoxFlat
		_shield_fill_purple.bg_color = Color(0.72, 0.38, 1.0, 0.95)
		_shield_bar.add_theme_stylebox_override("fill", _shield_fill_blue)


func setup(rocket: Rocket) -> void:
	if rocket == null:
		return
	rocket.health_changed.connect(_on_health_changed)
	rocket.shield_changed.connect(_on_shield_changed)
	rocket.shield_reflective_changed.connect(_on_shield_reflective_changed)
	_on_health_changed(rocket.hp, rocket.max_hp)
	_on_shield_changed(rocket.get_shield(), rocket.get_max_shield())
	_on_shield_reflective_changed(rocket.is_shield_reflective())


func _on_health_changed(current: float, maximum: float) -> void:
	var max_value := maxf(maximum, 0.001)
	_bar.max_value = max_value
	_bar.value = clampf(current, 0.0, max_value)
	if _value != null:
		_value.text = "%d / %d" % [int(round(current)), int(round(max_value))]


func _on_shield_changed(current: float, maximum: float) -> void:
	var max_value := maxf(maximum, 0.001)
	_shield_bar.max_value = max_value
	_shield_bar.value = clampf(current, 0.0, max_value)
	_shield_bar.visible = maximum > 0.0 and current > 0.001


func _on_shield_reflective_changed(reflective: bool) -> void:
	var style := _shield_fill_purple if reflective else _shield_fill_blue
	if style != null:
		_shield_bar.add_theme_stylebox_override("fill", style)
