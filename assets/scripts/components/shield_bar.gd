extends Node2D
class_name ShieldBar

## Полоска щита. Рисуется отдельно от HPBar, чтобы щит мог быть
## голубым (обычный) или фиолетовым (отражающий).

@export_group("Colors")
@export var bg_color: Color = Color(0.02, 0.03, 0.07, 0.72)
@export var fill_blue: Color = Color(0.25, 0.65, 1.0, 0.95)
@export var fill_purple: Color = Color(0.72, 0.38, 1.0, 0.95)
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 1.0)

@export_group("Geometry")
@export var size: Vector2 = Vector2(96, 5)

@export_group("Tween")
@export var fill_duration: float = 0.12
@export var flash_duration: float = 0.06

@onready var _bg: ColorRect = $BG
@onready var _fill: ColorRect = $Fill

var _maximum: float = 1.0
var _current: float = 1.0
var _reflective: bool = false
var _fill_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	_build()
	_update()


func reset(maximum: float, current: float, reflective: bool = false) -> void:
	_kill_tweens()
	_maximum = maxf(maximum, 0.001)
	_current = clampf(current, 0.0, _maximum)
	_reflective = reflective
	_build()
	_update()
	visible = maximum > 0.0 and current > 0.0


func set_values(maximum: float, current: float, reflective: bool = false) -> void:
	_maximum = maxf(maximum, 0.001)
	_current = clampf(current, 0.0, _maximum)
	_reflective = reflective
	_build()
	_update()
	visible = maximum > 0.0 and current > 0.0


func flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_fill.modulate = flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_property(_fill, "modulate", _fill_color(), flash_duration)


func _build() -> void:
	_bg.size = size
	_bg.modulate = bg_color
	_fill.size = size
	_fill.modulate = _fill_color()


func _update() -> void:
	var pct := clampf(_current / _maximum, 0.0, 1.0)
	_fill.size = Vector2(size.x * pct, size.y)


func _fill_color() -> Color:
	return fill_purple if _reflective else fill_blue


func _kill_tweens() -> void:
	for tween in [_fill_tween, _flash_tween]:
		if tween != null and tween.is_valid():
			tween.kill()
