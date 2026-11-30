extends Button
class_name JuicySwitch

## Juicy-переключатель: красный в выключенном состоянии, зелёный во включённом.
## Плавный скользящий кружок, hover/press-скейл и punch при переключении.

const SIZE := Vector2(88.0, 46.0)
const KNOB_RADIUS: float = 15.0
const PADDING: float = 7.0
const CORNER_RADIUS: int = 12
const OFF_COLOR := Color(0.72, 0.16, 0.18, 1.0)
const OFF_BORDER := Color(1.0, 0.45, 0.48, 1.0)
const ON_COLOR := Color(0.18, 0.62, 0.32, 1.0)
const ON_BORDER := Color(0.42, 0.95, 0.58, 1.0)
const KNOB_COLOR := Color(1.0, 1.0, 1.0, 1.0)

var _knob_ratio: float = 0.0
var _knob_punch: float = 0.0
var _knob_tween: Tween
var _punch_tween: Tween
var _scale_tween: Tween
var _bg_off: StyleBoxFlat
var _bg: StyleBoxFlat
var _hovered: bool = false


func _ready() -> void:
    toggle_mode = true
    # Переключаем состояние на нажатии, а не на отпускании: твин кружка и цвета
    # проигрывается, пока палец ещё держит кнопку, без ощущения «залипания».
    action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
    flat = true
    text = ""
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    custom_minimum_size = SIZE
    resized.connect(_update_pivot)
    mouse_entered.connect(_on_mouse_entered)
    mouse_exited.connect(_on_mouse_exited)
    button_down.connect(_on_button_down)
    button_up.connect(_on_button_up)
    toggled.connect(_on_toggled)
    _build_styles()
    _update_pivot()
    _set_knob_ratio(1.0 if button_pressed else 0.0)


func _build_styles() -> void:
    _bg_off = StyleBoxFlat.new()
    _bg_off.bg_color = OFF_COLOR
    _bg_off.border_width_left = 2
    _bg_off.border_width_top = 2
    _bg_off.border_width_right = 2
    _bg_off.border_width_bottom = 2
    _bg_off.border_color = OFF_BORDER
    _bg_off.corner_radius_top_left = CORNER_RADIUS
    _bg_off.corner_radius_top_right = CORNER_RADIUS
    _bg_off.corner_radius_bottom_right = CORNER_RADIUS
    _bg_off.corner_radius_bottom_left = CORNER_RADIUS
    _bg_off.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
    _bg_off.shadow_size = 4
    _bg_off.shadow_offset = Vector2(0.0, 2.0)

    _bg = _bg_off.duplicate() as StyleBoxFlat


func _draw() -> void:
    if _bg != null:
        draw_style_box(_bg, Rect2(Vector2.ZERO, size))
    var min_x := PADDING + KNOB_RADIUS
    var max_x := size.x - PADDING - KNOB_RADIUS
    var knob_x := lerpf(min_x, max_x, clampf(_knob_ratio, 0.0, 1.0))
    var punch := 1.0 + 0.35 * clampf(_knob_punch, 0.0, 1.0)
    draw_circle(Vector2(knob_x, size.y * 0.5), (KNOB_RADIUS + 1.0) * punch, Color(0.0, 0.0, 0.0, 0.18))
    draw_circle(Vector2(knob_x, size.y * 0.5), KNOB_RADIUS * punch, KNOB_COLOR)


func _set_knob_punch(value: float) -> void:
    _knob_punch = value
    queue_redraw()


func _set_knob_ratio(value: float) -> void:
    _knob_ratio = value
    var ratio := clampf(value, 0.0, 1.0)
    if _bg != null:
        _bg.bg_color = OFF_COLOR.lerp(ON_COLOR, ratio)
        _bg.border_color = OFF_BORDER.lerp(ON_BORDER, ratio)
    queue_redraw()


func _on_toggled(value: bool) -> void:
    if _knob_tween != null and _knob_tween.is_valid():
        _knob_tween.kill()
    _knob_tween = create_tween()
    _knob_tween.tween_method(_set_knob_ratio, _knob_ratio, 1.0 if value else 0.0, 0.26) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _animate_punch()
    _animate_scale(1.08, 0.08)


func _animate_punch() -> void:
    if _punch_tween != null and _punch_tween.is_valid():
        _punch_tween.kill()
    _set_knob_punch(1.0)
    _punch_tween = create_tween()
    _punch_tween.tween_method(_set_knob_punch, 1.0, 0.0, 0.3) \
        .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_mouse_entered() -> void:
    _hovered = true
    if not disabled:
        _animate_scale(1.04, 0.12)


func _on_mouse_exited() -> void:
    _hovered = false
    _animate_scale(1.0, 0.12)


func _on_button_down() -> void:
    _animate_scale(0.94, 0.08)


func _on_button_up() -> void:
    _animate_scale(1.04 if _hovered and not disabled else 1.0, 0.2)


func _animate_scale(target: float, duration: float) -> void:
    if _scale_tween != null and _scale_tween.is_valid():
        _scale_tween.kill()
    _update_pivot()
    _scale_tween = create_tween()
    _scale_tween.tween_property(self, "scale", Vector2.ONE * target, duration) \
        .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _update_pivot() -> void:
    pivot_offset = size * 0.5