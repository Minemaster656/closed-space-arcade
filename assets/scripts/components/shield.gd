extends Node2D
class_name Shield

## Переиспользуемый компонент щита.
## Голубой щит поглощает урон и тратится, фиолетовый — отражает снаряды.
## Полоска показывается над HP-баром, а вокруг объекта рисуется мягкое свечение.

signal changed(current: float, maximum: float)
signal reflective_changed(reflective: bool)

@export_group("Bar")
@export var bar_visible: bool = true
@export var bar_offset: Vector2 = Vector2(-48, 17)
@export var bar_size: Vector2 = Vector2(96, 5)

@export_group("Glow")
@export var glow_radius: float = 36.0
@export var glow_blue: Color = Color(0.25, 0.65, 1.0, 1.0)
@export var glow_purple: Color = Color(0.72, 0.38, 1.0, 1.0)
@export var glow_strength: float = 0.9

## Сила импульса при отражении объектов щитом (коэффициент, 1.0 — без изменений).
## TODO: при балансировке — резать урон/скорость отражённых снарядов (отдельная задача).
@export var reflect_impulse: float = 1.0

## Сила отталкивания целей пулями стрелка, когда щит отражающий.
## Задаётся извне (rocket.gd) на основе уровня магазинного улучшения.
var bullet_knockback: float = 0.0

@onready var _bar: ShieldBar = $Bar
@onready var _glow: ColorRect = $Glow

var maximum: float = 0.0
var current: float = 0.0
var reflective: bool = false


func _ready() -> void:
	_duplicate_glow_material()
	_apply_geometry()
	_apply()


## Материал свечения — общий сабресурс сцены, поэтому по умолчанию все щиты
## делят один ShaderMaterial: смена цвета у одного перекрашивала все, а чужой
## _apply возвращал общий материал к синему. Делаем копию на каждый экземпляр.
func _duplicate_glow_material() -> void:
	if _glow == null:
		return
	var material := _glow.material as ShaderMaterial
	if material != null:
		_glow.material = material.duplicate() as ShaderMaterial


## Инициализирует щит под конкретную сущность.
func setup(maximum_value: float, current_value: float = -1.0, is_reflective: bool = false) -> void:
	maximum = maxf(maximum_value, 0.0)
	current = maximum if current_value < 0.0 else clampf(current_value, 0.0, maximum)
	reflective = is_reflective
	_apply()
	changed.emit(current, maximum)
	reflective_changed.emit(reflective)


## Добавляет щит, не превышая максимум.
func add(amount: float) -> void:
	if amount <= 0.0 or maximum <= 0.0:
		return
	current = minf(current + amount, maximum)
	_apply()
	changed.emit(current, maximum)


## Поглощает урон. Возвращает остаток, который должен пройти в HP.
func absorb(amount: float) -> float:
	if amount <= 0.0 or current <= 0.0:
		return amount
	var absorbed := minf(current, amount)
	current -= absorbed
	_apply()
	if _bar != null:
		_bar.flash()
	changed.emit(current, maximum)
	return amount - absorbed


## Меняет максимум щита. По умолчанию сохраняет процент заполнения.
func set_maximum(value: float, preserve_ratio: bool = true) -> void:
	var new_maximum := maxf(value, 0.0)
	var ratio := current / maximum if maximum > 0.0 else 0.0
	maximum = new_maximum
	if preserve_ratio:
		current = clampf(ratio * maximum, 0.0, maximum)
	else:
		current = minf(current, maximum)
	_apply()
	changed.emit(current, maximum)


func set_reflective(value: bool) -> void:
	if reflective == value:
		return
	reflective = value
	_apply()
	reflective_changed.emit(reflective)


func is_reflective() -> bool:
		return reflective


func can_reflect() -> bool:
		return reflective and not is_empty()


func is_empty() -> bool:
	return current <= 0.001


func has_shield() -> bool:
	return maximum > 0.0 and current > 0.001


func flash() -> void:
	if _bar != null:
		_bar.flash()


func hide_shield() -> void:
	visible = false


func show_shield() -> void:
	visible = true


func configure_geometry(offset: Vector2, size_value: Vector2, radius: float) -> void:
	bar_offset = offset
	bar_size = size_value
	glow_radius = radius
	_apply_geometry()
	_apply()


func _apply_geometry() -> void:
	if _bar != null:
		_bar.position = bar_offset
		_bar.size = bar_size
	if _glow != null:
		_glow.position = Vector2(-glow_radius, -glow_radius)
		_glow.size = Vector2(glow_radius * 2.0, glow_radius * 2.0)


func _apply() -> void:
	var active := has_shield()
	visible = active
	if _bar != null:
		_bar.set_values(maximum, current, reflective)
		_bar.visible = bar_visible and active
	if _glow != null:
		_glow.visible = active
		var material := _glow.material as ShaderMaterial
		if material != null:
			material.set_shader_parameter("glow_color", glow_purple if reflective else glow_blue)
			var ratio := current / maximum if maximum > 0.0 else 0.0
			material.set_shader_parameter("glow_strength", glow_strength * (0.35 + 0.65 * ratio))
