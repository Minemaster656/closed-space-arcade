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

## Сколько ещё раз пуля может отскочить от цели. При наличии пробития
## первый пробитый враг делит снаряд: оригинал летит дальше насквозь,
## а отпрыгнувшая копия наследует оставшиеся отскоки.
@export var ricochet: int = 0

## Разброс направления отскока относительно противоположного курса, в градусах.
@export_range(0.0, 45.0, 1.0) var ricochet_spread_degrees: float = 14.0

## Принадлежность снаряда: "player" или "enemy". Отражённая пуля меняет сторону.
@export var team: String = "player"

## На сколько долей экрана пуля может вылететь за границы, прежде чем вернётся в пул.
@export_range(0.0, 1.0, 0.01) var despawn_margin: float = 0.25

signal disposed(who: Area2D)

## Доля урона, которую сохраняет отпрыгнувшая копия.
const RICOCHET_COPY_DAMAGE_RATIO: float = 0.5
## Насколько сдвинуть копию назад от точки попадания, чтобы она не задела
## цель повторно в кадре спавна.
const RICOCHET_COPY_OFFSET: float = 12.0

var _disposed: bool = false


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	global_position += direction * speed * delta
	_check_out_of_screen()


func reset_state() -> void:
	_disposed = false
	pierce = 0
	ricochet = 0
	damage = 1.0
	team = "player"


func _on_area_entered(area: Area2D) -> void:
	if _disposed:
		return
	if not area.is_in_group(GameGroups.name(GameGroups.Group.DAMAGEABLE)):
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
		hit_event["lethal"] = area.has_method("is_dead") and area.is_dead()
		GameState.projectile_hit_resolved.emit(hit_event)

	if pierce > 0:
		pierce -= 1
		# Первое пробитие при наличии отскоков делит снаряд: оригинал
		# продолжает лететь насквозь, а отпрыгнувшая копия забирает
		# оставшиеся отскоки. Дальнейшие пробития копий не создают.
		if ricochet > 0:
			_spawn_ricochet_copy()
			ricochet = 0
		return

	if ricochet > 0:
		ricochet -= 1
		direction = _bounce_direction()
		return

	_dispose()


## Направление отскока: противоположно текущему курсу с небольшим разбросом.
func _bounce_direction() -> Vector2:
	var base := -direction
	if base == Vector2.ZERO:
		base = Vector2.DOWN
	var spread := deg_to_rad(randf_range(-ricochet_spread_degrees, ricochet_spread_degrees))
	return base.rotated(spread).normalized()


## Создаёт отпрыгнувшую копию с оставшимися отскоками, без пробития
## и с половиной урона. Сама пуля больше отскакивать не будет.
func _spawn_ricochet_copy() -> void:
	var bullet_pool := _get_bullet_pool()
	if bullet_pool == null:
		return

	var copy := bullet_pool.spawn(
		global_position - direction * RICOCHET_COPY_OFFSET,
		_bounce_direction()
	)
	if copy == null:
		return

	copy.speed = speed
	copy.damage = damage * RICOCHET_COPY_DAMAGE_RATIO
	copy.pierce = 0
	copy.ricochet = maxi(ricochet - 1, 0)
	copy.team = team


## Пул, которому принадлежит пуля. В игре это родитель-пул; запасной
## путь через Managers/BulletPool нужен, если пуля создана вне пула.
func _get_bullet_pool() -> BulletPool:
	var parent_pool := get_parent() as BulletPool
	if parent_pool != null:
		return parent_pool
	var root := Utils.get_game_root()
	if root == null:
		return null
	return root.get_node_or_null("Managers/BulletPool") as BulletPool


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
