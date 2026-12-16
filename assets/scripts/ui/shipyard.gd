extends Control

## Верфь: витрина кораблей с переключением стрелками.
##
## Слева и справа — «сочные» кнопки-стрелки с idle-анимацией. При переключении
## старый корабль уменьшается, темнеет и уезжает за экран в сторону стрелки,
## а новый влетает с противоположной стороны. Выбор сразу сохраняется, но во
## время забега верфь заблокирована: корабль менять нельзя.

const META_SCENE: String = "res://assets/scenes/meta_progression.tscn"
const FADE_TIME: float = 0.35
const SWITCH_OUT_TIME: float = 0.30
const SWITCH_IN_TIME: float = 0.42
const ENTER_TIME: float = 0.50
const ARROW_PULSE_TIME: float = 0.70
const EXIT_MARGIN: float = 260.0

@onready var _title: Label = $Margin/VBox/TopBar/Title
@onready var _stage: Control = $Margin/VBox/Stage
@onready var _ship_holder: Node2D = $Margin/VBox/Stage/ShipHolder
@onready var _left_button: JuicyButton = $Margin/VBox/Stage/LeftButton
@onready var _right_button: JuicyButton = $Margin/VBox/Stage/RightButton
@onready var _hint: Label = $Margin/VBox/Stage/Hint
@onready var _name_label: Label = $Margin/VBox/Info/Name
@onready var _description_label: Label = $Margin/VBox/Info/Description
@onready var _dots: HBoxContainer = $Margin/VBox/Info/Dots
@onready var _locked_label: Label = $Margin/VBox/Info/Locked
@onready var _unlock_hint: Label = $Margin/VBox/Info/UnlockHint
@onready var _back_button: JuicyButton = $Margin/VBox/Bottom/BackButton
@onready var _buy_button: JuicyButton = $Margin/VBox/Bottom/BuyButton

var _ships: Array[ShipDef] = []
var _index: int = 0
var _current: ShipVisual
var _base_scale: Vector2 = Vector2.ONE
var _locked: bool = false
var _switching: bool = false
var _dot_marks: Array[Panel] = []


func _ready() -> void:
	PauseManager.reset()
	PauseManager.set_can_pause(false)
	Music.play(AudioKeys.TRACK_PROGRESSION)

	_title.text = tr("shipyard_title")
	_hint.text = tr("shipyard_hint")
	_locked_label.text = tr("shipyard_locked_run")
	_back_button.text = tr("shipyard_back")

	_ships = ShipCatalog.get_all()
	_locked = GameState.meta.has_run()

	_back_button.pressed.connect(_on_back_pressed)
	_buy_button.pressed.connect(_on_buy_pressed)
	_left_button.pressed.connect(_on_left_pressed)
	_right_button.pressed.connect(_on_right_pressed)
	_stage.resized.connect(_center_ship)
	GameState.metal_changed.connect(_on_metal_changed)
	call_deferred("_center_ship")

	_build_dots()
	_apply_lock_state()

	if _ships.is_empty():
		_show_empty()
		return

	var selected_index := ShipCatalog.get_index(GameState.meta.get_selected_ship_id())
	_index = selected_index if selected_index >= 0 else 0
	_ensure_selection()
	_update_info()
	_spawn_initial()


func _center_ship() -> void:
	_ship_holder.position = _stage.size * 0.5


func _spawn_initial() -> void:
	_switching = true
	var visual := _instantiate_ship(_ships[_index])
	if visual == null:
		_switching = false
		return

	visual.modulate.a = 0.0
	visual.scale = _base_scale * 0.7
	visual.position = Vector2.ZERO

	var tween := create_tween().set_parallel(true)
	tween.tween_property(visual, "modulate:a", 1.0, ENTER_TIME)
	tween.tween_property(visual, "scale", _base_scale, ENTER_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished

	if not is_inside_tree():
		return
	_switching = false
	visual.play_idle()
	_start_arrow_idle()


func _instantiate_ship(def: ShipDef) -> ShipVisual:
	if def == null or def.visual_scene == null:
		return null
	var node := def.visual_scene.instantiate()
	var visual := node as ShipVisual
	if visual == null:
		push_warning("Shipyard: корень визуала %s должен реализовывать ShipVisual" % def.id)
		node.queue_free()
		return null

	# Масштаб витрины умножается на игровой масштаб самой сцены (tin can — 1.6).
	_base_scale = visual.scale * def.preview_scale
	visual.scale = _base_scale
	visual.position = Vector2.ZERO
	visual.set_locked(_locked or not _is_ship_unlocked(def))
	_ship_holder.add_child(visual)
	_current = visual
	return visual


func _switch(direction: int) -> void:
	if _locked or _switching or _ships.size() <= 1:
		return
	if _current == null:
		return

	_switching = true
	_current.stop_idle()

	var outgoing := _current
	var distance := _stage.size.x * 0.85 + EXIT_MARGIN
	var tween := create_tween().set_parallel(true)
	tween.tween_property(outgoing, "position:x", distance * float(direction), SWITCH_OUT_TIME) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.tween_property(outgoing, "scale", _base_scale * 0.4, SWITCH_OUT_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(outgoing, "modulate:a", 0.0, SWITCH_OUT_TIME * 0.9)
	tween.tween_property(outgoing, "rotation", deg_to_rad(24.0) * float(direction), SWITCH_OUT_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

	outgoing.queue_free()
	_current = null
	_index = wrapi(_index + direction, 0, _ships.size())
	_update_info(true)
	_ensure_selection()
	_spawn_incoming(direction)


func _spawn_incoming(direction: int) -> void:
	var visual := _instantiate_ship(_ships[_index])
	if visual == null:
		_switching = false
		return

	var distance := _stage.size.x * 0.85 + EXIT_MARGIN
	visual.position = Vector2(-distance * float(direction), 0.0)
	visual.scale = _base_scale * 0.4
	visual.modulate.a = 0.0
	visual.rotation = deg_to_rad(-24.0) * float(direction)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(visual, "position", Vector2.ZERO, SWITCH_IN_TIME) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "scale", _base_scale, SWITCH_IN_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "modulate:a", 1.0, SWITCH_IN_TIME * 0.8)
	tween.tween_property(visual, "rotation", 0.0, SWITCH_IN_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished

	if not is_inside_tree():
		return
	_switching = false
	visual.play_idle()


func _is_ship_unlocked(def: ShipDef) -> bool:
	return def != null and GameState.meta.is_ship_unlocked(def.id)


func _ensure_selection() -> void:
	if _locked or _index < 0 or _index >= _ships.size():
		return
	if not _is_ship_unlocked(_ships[_index]):
		return
	GameState.meta.select_ship(_ships[_index].id)


func _update_info(animate_dots: bool = false) -> void:
	if _index < 0 or _index >= _ships.size():
		return
	var def := _ships[_index]
	_name_label.text = tr(def.title_key) if not def.title_key.is_empty() else String(def.id)
	_description_label.text = tr(def.description_key) if not def.description_key.is_empty() else ""
	_update_dots(animate_dots)
	_refresh_unlock_ui()


func _refresh_unlock_ui() -> void:
	if _index < 0 or _index >= _ships.size():
		return
	_unlock_hint.visible = false
	_buy_button.visible = false
	_buy_button.disabled = true
	if _locked:
		return

	var def := _ships[_index]
	if _is_ship_unlocked(def):
		return

	var unlock_def := GameState.meta.get_ship_unlock_def(def.id)
	if GameState.meta.is_ship_unlockable(def.id):
		var cost := GameState.meta.get_ship_unlock_cost(def.id)
		_buy_button.text = tr("shipyard_buy_button") % cost
		_buy_button.visible = true
		_buy_button.disabled = not GameState.meta.can_buy_ship(def.id)
		_buy_button.modulate.a = 1.0 if not _buy_button.disabled else 0.55
		_buy_button.tooltip_text = "" if not _buy_button.disabled else tr("shipyard_not_enough_metal")
		return

	var hint_key := unlock_def.locked_hint_key if unlock_def != null else ""
	_unlock_hint.text = tr(hint_key) if not hint_key.is_empty() else tr("shipyard_ship_locked")
	_unlock_hint.visible = true


func _on_metal_changed(_total: int) -> void:
	if not _locked:
		_refresh_unlock_ui()


func _on_buy_pressed() -> void:
	if _locked or _index < 0 or _index >= _ships.size():
		return
	var def := _ships[_index]
	if not GameState.meta.buy_ship(def.id):
		_buy_button.shake()
		return

	_buy_button.punch(1.12)
	if _current != null:
		_current.set_locked(_locked)
	_ensure_selection()
	_update_info()


func _build_dots() -> void:
	for child in _dots.get_children():
		child.queue_free()
	_dot_marks.clear()

	for i in _ships.size():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.3, 0.38, 0.52, 0.85)
		style.corner_radius_top_left = 12
		style.corner_radius_top_right = 12
		style.corner_radius_bottom_left = 12
		style.corner_radius_bottom_right = 12
		dot.add_theme_stylebox_override("panel", style)
		_dots.add_child(dot)
		_dot_marks.append(dot)


func _update_dots(animate: bool) -> void:
	for i in _dot_marks.size():
		var dot := _dot_marks[i]
		var active := i == _index
		var style := dot.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.bg_color = Color(1.0, 0.84, 0.35, 1.0) if active else Color(0.3, 0.38, 0.52, 0.85)
		dot.custom_minimum_size = Vector2(26 if active else 12, 12)
		if active and animate:
			dot.pivot_offset = dot.size * 0.5
			dot.scale = Vector2.ONE * 1.35
			var tween := create_tween()
			tween.tween_property(dot, "scale", Vector2.ONE, 0.3) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _start_arrow_idle() -> void:
	if _locked:
		return
	_animate_arrow(_left_button, -1.0)
	_animate_arrow(_right_button, 1.0)


func _animate_arrow(button: JuicyButton, direction: float) -> void:
	button.pivot_offset = button.size * 0.5
	var tween := create_tween().set_loops()
	tween.tween_property(button, "rotation", deg_to_rad(6.0) * direction, ARROW_PULSE_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(button, "modulate", Color(1.18, 1.24, 1.32, 1.0), ARROW_PULSE_TIME)
	tween.tween_property(button, "rotation", deg_to_rad(-3.0) * direction, ARROW_PULSE_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(button, "modulate", Color.WHITE, ARROW_PULSE_TIME)


func _apply_lock_state() -> void:
	_left_button.disabled = _locked
	_right_button.disabled = _locked
	_hint.visible = not _locked
	_locked_label.visible = _locked
	if _locked:
		var grey := Color(0.62, 0.65, 0.74, 1.0)
		_left_button.modulate = grey
		_right_button.modulate = grey
		_left_button.rotation = 0.0
		_right_button.rotation = 0.0


func _show_empty() -> void:
	_name_label.text = "—"
	_description_label.text = ""
	_left_button.disabled = true
	_right_button.disabled = true
	_hint.visible = false


func _on_left_pressed() -> void:
	_switch(-1)


func _on_right_pressed() -> void:
	_switch(1)


func _on_back_pressed() -> void:
	_back_button.disabled = true
	Transition.goto(META_SCENE, FADE_TIME, FADE_TIME)
