extends Control
class_name ChallengeCounter

## Красный кружок с числом активных челленджей, закреплён в колонке баффов.

const RADIUS: float = 20.0
const BG_COLOR := Color(0.82, 0.16, 0.18, 0.95)
const BORDER_COLOR := Color(1.0, 0.55, 0.55, 1.0)
const TEXT_COLOR := Color(1.0, 1.0, 1.0, 1.0)


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
    GameState.meta.challenges_changed.connect(_on_changed)
    queue_redraw()


func _on_changed() -> void:
    queue_redraw()


func _draw() -> void:
    var count := GameState.meta.get_active_challenge_count()
    if count <= 0:
        return
    var center := size * 0.5
    draw_circle(center, RADIUS, BG_COLOR)
    draw_arc(center, RADIUS - 1.0, 0.0, TAU, 32, BORDER_COLOR, 2.0, true)
    var font := ThemeDB.fallback_font
    var text := str(count)
    var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
    draw_string(
        font,
        Vector2(center.x - text_size.x * 0.5, center.y + text_size.y * 0.35),
        text,
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        20,
        TEXT_COLOR
    )