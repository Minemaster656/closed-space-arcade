extends ShooterEnemy
class_name AimerEnemy

## Враг-прицел. В отличие от обычного стрелка медленно сближается с игроком
## по горизонтали и стреляет с небольшим доворотом пули в его сторону.
##
## Всё остальное (пул, урон, щит, смерть, дроп) наследуется от ShooterEnemy,
## поэтому новый враг не трогает поведение существующих стрелков.

## Скорость горизонтального сближения с игроком, пиксели в секунду.
@export var track_speed: float = 40.0
## Максимальный доворот пули к игроку, градусы (0 — стреляет строго вниз).
@export_range(0.0, 180.0, 0.5) var aim_degrees: float = 10.0

## Кэш игрока, чтобы не искать его каждый кадр.
var _player: Node2D


func _physics_process(delta: float) -> void:
	if _dead or type == null:
		return

	var player := _resolve_player()
	if player == null:
		return

	var dx := player.global_position.x - global_position.x
	if absf(dx) <= 1.0:
		return

	var mult := 1.0
	if is_instance_valid(_pool):
		mult = _pool.speed_multiplier
	global_position.x += signf(dx) * track_speed * mult * _nebula_speed_mult * delta


func _shoot() -> void:
	if _bullet_pool == null or _dead or type == null:
		return
	var origin := global_position + Vector2(0.0, type.bullet_offset)
	var bullet := _bullet_pool.spawn(origin, _shot_direction(origin))
	if bullet != null:
		bullet.damage *= _damage_multiplier


## Направление выстрела: вниз с доворотом к игроку не более чем на aim_degrees.
func _shot_direction(origin: Vector2) -> Vector2:
	var base := Vector2.DOWN
	if aim_degrees <= 0.0:
		return base

	var player := _resolve_player()
	if player == null:
		return base

	var to_player := player.global_position - origin
	if to_player.length_squared() <= 0.001:
		return base

	var max_angle := deg_to_rad(aim_degrees)
	var angle := clampf(base.angle_to(to_player), -max_angle, max_angle)
	return base.rotated(angle)


func _resolve_player() -> Node2D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(
			GameGroups.name(GameGroups.Group.PLAYER)
		) as Node2D
	return _player
