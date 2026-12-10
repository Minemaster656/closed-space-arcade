extends Node2D
class_name SpeedLines

## Динамичные линии скорости в духе аниме: штрих появляется растягиванием,
## мчится вниз по направлению потока мира и гаснет на выходе за экран.
## Всё (частота спауна, яркость, длина, толщина, скорость) интерполируется
## от speed_multiplier мира: на минимальной скорости линий нет совсем,
## на максимальной — частые, длинные и яркие. Задаётся игрой, как у пулов.

const TEXTURE: Texture2D = preload("res://assets/sprites/pixel.png")

## Границы множителя скорости мира: 0.5 — ракета внизу экрана,
## 2.0 — у верхнего края (см. Game._danger_multiplier).
@export var speed_min: float = 0.5
@export var speed_max: float = 2.0
## Как быстро проявление догоняет смену множителя (больше — резче).
@export var smoothing: float = 6.0
@export var pool_size: int = 56
## Линий в секунду на максимальной скорости.
@export var spawn_rate_max: float = 20.0
## Пиковая прозрачность одной линии на максимальной скорости.
@export var max_alpha: float = 0.33
@export var length_min: float = 40.0
@export var length_max: float = 190.0
@export var thickness_min: float = 0.9
@export var thickness_max: float = 1.7
@export var travel_speed_min: float = 450.0
@export var travel_speed_max: float = 1500.0
## Доля линий у краёв экрана — центр остаётся чище для геймплея.
@export_range(0.0, 1.0) var edge_bias: float = 0.65
@export var line_color: Color = Color(0.82, 0.9, 1.0, 1.0)

## Множитель скорости мира (danger × world_speed). Ставит игра каждый кадр.
var speed_multiplier: float = 1.0

var _intensity: float = 0.0
var _spawn_accumulator: float = 0.0
var _pool: Array[Sprite2D] = []
var _active: Array[Dictionary] = []


func _ready() -> void:
    for i in pool_size:
        var sprite := Sprite2D.new()
        sprite.texture = TEXTURE
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        sprite.visible = false
        add_child(sprite)
        _pool.append(sprite)


func get_intensity() -> float:
    return _intensity


func get_active_count() -> int:
    return _active.size()


func _process(delta: float) -> void:
    var target := _target_intensity()
    var blend := 1.0 if smoothing <= 0.0 else 1.0 - exp(-smoothing * delta)
    _intensity = lerpf(_intensity, target, clampf(blend, 0.0, 1.0))

    _update_spawning(delta)
    _update_active(delta)


func _target_intensity() -> float:
    if speed_max <= speed_min:
        return 0.0
    return clampf(inverse_lerp(speed_min, speed_max, speed_multiplier), 0.0, 1.0)


func _update_spawning(delta: float) -> void:
    if _intensity <= 0.01 or _pool.is_empty():
        _spawn_accumulator = 0.0
        return
    # Степень выше линейной: на малых скоростях линии почти не видны,
    # заметная плотность появляется ближе к максимуму.
    var rate := spawn_rate_max * float(pow(_intensity, 1.5))
    _spawn_accumulator += rate * delta
    while _spawn_accumulator >= 1.0 and not _pool.is_empty():
        _spawn_accumulator -= 1.0
        _spawn()


func _spawn() -> void:
    var rect := Utils.get_visible_world_rect()
    var intensity := _intensity
    # Длина растёт круче линейной: на низкой скорости линии короткие,
    # заметную длину набирают только ближе к максимуму.
    var length_factor := lerpf(0.12, 1.0, float(pow(intensity, 1.5)))
    var full_length := randf_range(length_min, length_max) * length_factor
    var thickness := lerpf(thickness_min, thickness_max, intensity) * randf_range(0.7, 1.3)
    var travel_speed := lerpf(travel_speed_min, travel_speed_max, intensity) * randf_range(0.85, 1.25)
    var y0 := rect.position.y - full_length * 0.5 - 8.0
    var y1 := rect.end.y + full_length * 0.5 + 8.0
    var sprite: Sprite2D = _pool.pop_back()
    sprite.visible = true
    sprite.position = Vector2(_pick_spawn_x(rect), y0)
    sprite.scale = Vector2(thickness, 0.01)
    sprite.modulate = Color(line_color, 0.0)
    _active.append({
        "sprite": sprite,
        "age": 0.0,
        "lifetime": (y1 - y0) / maxf(travel_speed, 1.0),
        "y0": y0,
        "y1": y1,
        "full_length": full_length,
        "thickness": thickness,
        "alpha_rand": randf_range(0.4, 1.0),
    })


func _pick_spawn_x(rect: Rect2) -> float:
    var edge_width := rect.size.x * 0.32
    if randf() < edge_bias:
        if randf() < 0.5:
            return randf_range(rect.position.x, rect.position.x + edge_width)
        return randf_range(rect.end.x - edge_width, rect.end.x)
    return randf_range(rect.position.x + edge_width, rect.end.x - edge_width)


func _update_active(delta: float) -> void:
    for i in range(_active.size() - 1, -1, -1):
        var streak: Dictionary = _active[i]
        streak["age"] = float(streak["age"]) + delta
        var progress := clampf(float(streak["age"]) / maxf(float(streak["lifetime"]), 0.001), 0.0, 1.0)
        if progress >= 1.0:
            _release(i)
            continue

        var sprite := streak["sprite"] as Sprite2D
        var length := float(streak["full_length"]) * _stretch_envelope(progress)
        sprite.position.y = lerpf(float(streak["y0"]), float(streak["y1"]), progress)
        sprite.scale = Vector2(float(streak["thickness"]), maxf(length, 0.01))
        var alpha := max_alpha * float(streak["alpha_rand"]) * _intensity * _fade_envelope(progress)
        sprite.modulate = Color(line_color, alpha)


func _release(index: int) -> void:
    var streak: Dictionary = _active[index]
    _active.remove_at(index)
    var sprite := streak["sprite"] as Sprite2D
    sprite.visible = false
    sprite.scale = Vector2.ONE
    _pool.append(sprite)


## Появление растягиванием и исчезновение сжатием в конце пути.
func _stretch_envelope(progress: float) -> float:
    var grow := clampf(progress / 0.22, 0.0, 1.0)
    var grow_eased := 1.0 - float(pow(1.0 - grow, 3.0))
    var shrink := float(smoothstep(0.82, 1.0, progress))
    return grow_eased * (1.0 - shrink)


func _fade_envelope(progress: float) -> float:
    var fade_in := float(smoothstep(0.0, 0.15, progress))
    var fade_out := 1.0 - float(smoothstep(0.72, 1.0, progress))
    return fade_in * fade_out
