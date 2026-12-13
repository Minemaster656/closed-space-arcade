extends HBoxContainer
class_name ResourceBar

## Тройной счётчик ресурсов: иконка + число, без текстовой подписи.
## Порядок: металл, графит, золотые сферы. При начислении счётчик подпрыгивает
## и вспыхивает цветом ресурса (juicy-эффект старого metal_counter).
## Строится целиком из кода: сцена подключает только этот узел.

const ICON_METAL: Texture2D = preload("res://assets/sprites/asteroids/metal_small.png")
const ICON_GRAPHITE: Texture2D = preload("res://assets/sprites/asteroids/graphite.png")
const ICON_GOLDEN: Texture2D = preload("res://assets/sprites/ui/golden_sphere.png")

const COLOR_METAL := Color(0.8, 0.88, 1.0)
const COLOR_GRAPHITE := Color(0.78, 0.72, 1.0)
const COLOR_GOLDEN := Color(1.0, 0.85, 0.35)

## Уменьшенный вариант для мета-экрана (магазин/главная).
@export var compact: bool = false
## Графит — валюта забега: в HUD он всегда виден, а на мета-экранах
## (меню/магазин) его счётчик выключен — забега там нет.
@export var show_graphite: bool = true
@export var punch_scale: float = 1.3

var _labels: Dictionary = {}
var _pills: Dictionary = {}
var _graphite_pill: Control
var _tweens: Dictionary = {}


func _ready() -> void:
	_build()
	GameState.metal_changed.connect(func(value: int) -> void: _refresh(&"metal", value))
	GameState.golden_spheres_changed.connect(func(value: int) -> void: _refresh(&"golden_sphere", value))
	GameState.graphite_changed.connect(func(value: int) -> void: _refresh(&"graphite", value))
	_set_count(&"metal", GameState.metal, false)
	_set_count(&"graphite", GameState.graphite, false)
	_set_count(&"golden_sphere", GameState.golden_spheres, false)
	_update_graphite_visibility()


func _build() -> void:
	var entries: Array = [
		{"id": &"metal", "icon": ICON_METAL, "color": COLOR_METAL, "name_key": "resource_metal_name"},
		{"id": &"graphite", "icon": ICON_GRAPHITE, "color": COLOR_GRAPHITE, "name_key": "resource_graphite_name"},
		{"id": &"golden_sphere", "icon": ICON_GOLDEN, "color": COLOR_GOLDEN, "name_key": "resource_golden_sphere_name"},
	]
	for entry in entries:
		var pill := HBoxContainer.new()
		pill.add_theme_constant_override("separation", 4 if compact else 6)
		pill.tooltip_text = tr(String(entry["name_key"]))
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var icon := TextureRect.new()
		icon.texture = entry["icon"]
		var icon_size := 22.0 if compact else 30.0
		icon.custom_minimum_size = Vector2(icon_size, icon_size)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(icon)

		var label := Label.new()
		label.text = "0"
		label.add_theme_font_size_override("font_size", 20 if compact else 26)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(label)

		add_child(pill)
		_labels[entry["id"]] = label
		_pills[entry["id"]] = pill
		if entry["id"] == &"graphite":
			_graphite_pill = pill
		pill.resized.connect(func() -> void: pill.pivot_offset = pill.size * 0.5)


func _update_graphite_visibility() -> void:
	if _graphite_pill != null:
		_graphite_pill.visible = show_graphite


func _refresh(id: StringName, value: int) -> void:
	_set_count(id, value, true)


func _set_count(id: StringName, value: int, punch: bool) -> void:
	var label := _labels.get(id) as Label
	var pill := _pills.get(id) as Control
	if label == null or pill == null:
		return
	label.text = str(value)
	if not punch:
		return

	pill.pivot_offset = pill.size * 0.5
	var old := _tweens.get(id) as Tween
	if old != null and old.is_valid():
		old.kill()
	var colors: Dictionary = {
		&"metal": COLOR_METAL,
		&"graphite": COLOR_GRAPHITE,
		&"golden_sphere": COLOR_GOLDEN,
	}
	pill.scale = Vector2.ONE * punch_scale
	pill.modulate = colors.get(id, Color.WHITE)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(pill, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(pill, "modulate", Color.WHITE, 0.4)
	_tweens[id] = tween
