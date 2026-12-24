extends Area2D
class_name HomingMissile

## Снаряд карточки ROCKETS. Летит к выбранной цели, плавно доворачивая
## направление, и ударяет первый попавшийся damageable-объект. По астероидам
## урон умножается на asteroid_damage_multiplier.
##
## Цель выбирается детерминированно (без случайности и лишних аллокаций):
## один проход по damageable-целям, максимальный «вес» = близость * жирность
## * бонус за нахождение впереди.

const UP_DIRECTION: Vector2 = Vector2.UP
## Минимальная дистанция в формуле близости, чтобы цель вплотную не давала
## бесконечный вес.
const MIN_TARGET_DISTANCE: float = 80.0
## HP, при котором «жирность» цели даёт двукратный вес.
const HP_REFERENCE: float = 20.0
## Максимальный бонус к весу за цель прямо впереди корабля.
const AHEAD_WEIGHT: float = 2.0

@export var speed: float = 520.0
@export var turn_rate_degrees: float = 280.0
@export var lifetime: float = 8.0
## На сколько долей экрана ракета может вылететь за границы, прежде чем исчезнет.
@export_range(0.0, 1.0, 0.01) var despawn_margin: float = 0.25
@export var asteroid_damage_multiplier: float = 2.0

var direction: Vector2 = Vector2.UP
var damage: float = 1.0

var _target: Area2D
var _age: float = 0.0
var _disposed: bool = false


func _ready() -> void:
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)


## Задаёт старт и урон. Вызывается после add_child (нужен доступ к дереву
## для выбора первой цели).
func setup(spawn_position: Vector2, spawn_direction: Vector2, shot_damage: float) -> void:
	global_position = spawn_position
	if spawn_direction.length_squared() > 0.000001:
		direction = spawn_direction.normalized()
	else:
		direction = UP_DIRECTION
	damage = maxf(shot_damage, 0.0)
	_age = 0.0
	_disposed = false
	rotation = direction.angle() + PI * 0.5
	_target = _pick_target()


## Вес цели для выбора. offset — вектор от ракеты к цели.
static func target_score(offset: Vector2, target_max_hp: float) -> float:
	var raw_distance := offset.length()
	var distance := maxf(raw_distance, MIN_TARGET_DISTANCE)
	var proximity := 1.0 / distance
	var fatness := 1.0 + maxf(target_max_hp, 0.0) / HP_REFERENCE
	var ahead := 0.0
	if raw_distance > 0.0001:
		# UP — это (0, -1), поэтому «впереди» = отрицательный offset.y.
		ahead = clampf(-offset.y / raw_distance, 0.0, 1.0)
	return proximity * fatness * (1.0 + AHEAD_WEIGHT * ahead)


func _physics_process(delta: float) -> void:
	if _disposed:
		return

	_age += delta
	if _age >= lifetime:
		_dispose()
		return

	if not _is_valid_target(_target):
		_target = _pick_target()

	if _is_valid_target(_target):
		var to_target := _target.global_position - global_position
		if to_target.length_squared() > 0.0001:
			var desired := to_target.normalized()
			var max_turn := deg_to_rad(turn_rate_degrees) * delta
			var angle_diff := direction.angle_to(desired)
			direction = direction.rotated(clampf(angle_diff, -max_turn, max_turn)).normalized()

	global_position += direction * speed * delta
	rotation = direction.angle() + PI * 0.5

	if _is_out_of_bounds():
		_dispose()


func _pick_target() -> Area2D:
	if not is_inside_tree():
		return null

	var best_target: Area2D = null
	var best_score: float = -1.0
	for node in get_tree().get_nodes_in_group(GameGroups.name(GameGroups.Group.DAMAGEABLE)):
		var candidate := node as Area2D
		if not _is_valid_target(candidate):
			continue
		var target_max_hp := 0.0
		if candidate.has_method("get_max_hp"):
			target_max_hp = float(candidate.get_max_hp())
		var score := target_score(candidate.global_position - global_position, target_max_hp)
		if score > best_score:
			best_score = score
			best_target = candidate
	return best_target


func _is_valid_target(target: Area2D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not target.is_inside_tree() or target.is_queued_for_deletion():
		return false
	if not target.is_in_group(GameGroups.name(GameGroups.Group.DAMAGEABLE)):
		return false
	if target.is_in_group(GameGroups.name(GameGroups.Group.PLAYER)):
		return false
	var is_enemy := target.is_in_group(GameGroups.name(GameGroups.Group.ENEMY))
	var is_asteroid := target.is_in_group(GameGroups.name(GameGroups.Group.ASTEROID))
	if not is_enemy and not is_asteroid:
		return false
	if target.has_method("is_damageable") and not target.is_damageable():
		return false
	if target.has_method("is_dead") and target.is_dead():
		return false
	return true


func _on_area_entered(area: Area2D) -> void:
	if _disposed:
		return
	if not _is_valid_target(area):
		return
	if not area.has_method("take_damage"):
		return

	var amount := damage
	if area is Asteroid:
		amount *= asteroid_damage_multiplier

	var hit_event := {
		"missile": self,
		"target": area,
		"damage": amount,
		"position": global_position,
		"cancelled": false,
	}
	GameState.projectile_hit_meteor.emit(hit_event)
	if hit_event.get("cancelled", false):
		return

	area.take_damage(float(hit_event.get("damage", amount)))
	hit_event["lethal"] = area.has_method("is_dead") and area.is_dead()
	GameState.projectile_hit_resolved.emit(hit_event)
	_dispose()


func _is_out_of_bounds() -> bool:
	var rect := Utils.get_visible_world_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var margin := rect.size * despawn_margin
	var bounds := rect.grow_individual(margin.x, margin.y, margin.x, margin.y)
	return not bounds.has_point(global_position)


func _dispose() -> void:
	if _disposed:
		return
	_disposed = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	queue_free()
