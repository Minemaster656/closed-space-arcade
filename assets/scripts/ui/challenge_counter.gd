extends Control
class_name ChallengeCounter

## Красный кружок с числом активных челленджей, закреплён в колонке баффов.

const RADIUS: float = 20.0
const FONT_SIZE: int = 20
## Небольшой подъём, чтобы цифра визуально стояла по центру круга.
const TEXT_Y_OFFSET: float = -1.0
const BG_COLOR := Color(0.82, 0.16, 0.18, 0.95)
const BORDER_COLOR := Color(1.0, 0.55, 0.55, 1.0)
const TEXT_COLOR := Color(1.0, 1.0, 1.0, 1.0)

var _label: Label
var _count: int = 0


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
    _label = Label.new()
    _label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _label.offset_top += TEXT_Y_OFFSET
    _label.offset_bottom += TEXT_Y_OFFSET
    _label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _label.add_theme_font_size_override("font_size", FONT_SIZE)
    _label.add_theme_color_override("font_color", TEXT_COLOR)
    add_child(_label)
    GameState.meta.challenges_changed.connect(_on_changed)
    _refresh()


func _on_changed() -> void:
    _refresh()


func _refresh() -> void:
    _count = GameState.meta.get_active_challenge_count()
    _label.text = str(_count) if _count > 0 else ""
    _label.visible = _count > 0
    queue_redraw()


func _draw() -> void:
    if _count <= 0:
        return
    var center := size * 0.5
    draw_circle(center, RADIUS, BG_COLOR)
    draw_arc(center, RADIUS - 1.0, 0.0, TAU, 32, BORDER_COLOR, 2.0, true)
