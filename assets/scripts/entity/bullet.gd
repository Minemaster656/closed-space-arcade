extends Area2D
class_name Bullet

## Скорость полёта в пикселях в секунду.
@export var speed: float = 900.0

## Направление полёта (единичный вектор).
@export var direction: Vector2 = Vector2.UP

## Урон, который пуля передаст цели.
@export var damage: float = 1.0

## Сколько ещё целей пуля может пробить после текущей.
@export var pierce: int = 0

## Принадлежность снаряда: "player" или "enemy". Отражённая пуля меняет сторону.
@export var team: String = "player"

## Сила отталкивания цели при попадании (пиксели/сек). >0 только когда у
## стрелка активен отражающий щит — задаётся из rocket.gd при спавне.
@export var knockback: float = 0.0

## На сколько долей экрана пуля может вылететь за границы, прежде чем вернётся в пул.
@export_range(0.0, 1.0, 0.01) var despawn_margin: float = 0.25

signal disposed(who: Area2D)

var _disposed: bool = false


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	global_position += direction * speed * delta
	_check_out_of_screen()


func reset_state() -> void:
	_disposed = false


func _on_area_entered(area: Area2D) -> void:
	if _disposed:
		return
	if not area.is_in_group("damageable"):
		return
	if area.has_method("is_damageable") and not area.is_damageable():
		return
	if not area.has_method("take_damage"):
		return

	# Фиолетовый щит цели отражает снаряд до расчёта урона.
	if area.has_method("try_reflect_projectile") and area.try_reflect_projectile(self):
		return

	var hit_event := {
		"bullet": self,
		"target": area,
		"damage": damage,
		"position": global_position,
		"cancelled": false,
	}
	GameState.projectile_hit_meteor.emit(hit_event)
	if not hit_event.get("cancelled", false):
		area.take_damage(float(hit_event.get("damage", damage)))
		# Импульс цели при попадании — только если у стрелка активен отражающий щит.
		if knockback > 0.0 and area.has_method("apply_impulse"):
			var knockback_dir := (global_position - area.global_position).normalized()
			if knockback_dir == Vector2.ZERO:
				knockback_dir = direction
			area.apply_impulse(knockback_dir * knockback)
		hit_event["lethal"] = area.has_method("is_dead") and area.is_dead()
		GameState.projectile_hit_resolved.emit(hit_event)

	if pierce > 0:
		pierce -= 1
		return
	_dispose()


func _check_out_of_screen() -> void:
	if _disposed:
		return

	var rect := Utils.get_visible_world_rect()
	var margin := rect.size * despawn_margin
	var bounds := rect.grow_individual(margin.x, margin.y, margin.x, margin.y)

	if not bounds.has_point(global_position):
		_dispose()


## Публичный возврат пули в пул (например, при отражении щитом).
func dispose() -> void:
	_dispose()


func _dispose() -> void:
	if _disposed:
		return
	_disposed = true
	disposed.emit(self)
