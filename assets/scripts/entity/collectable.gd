extends Area2D
class_name Collectable

## Один подбираемый ресурс в мире: уменьшенная иконка CollectableResource.
## Дрейфует после выпадения, магнитится к ракете в радиусе ресурса и при
## подборе начисляет его value через GameState.apply_collectable.
## Живёт в пуле CollectablePool: при смерти не queue_free, а despawned -> park.

signal despawned(who: Area2D)

const BOUNDS_CHECK_INTERVAL := 0.2
## Скорость, с которой разбросанная иконка оседает в медленный дрейф вниз.
const SETTLE_SPEED := 26.0
const SETTLE_ACCEL := 140.0

@export var despawn_margin: float = 0.15

@onready var _sprite: Sprite2D = $Sprite
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

var def: CollectableResource

var _velocity: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _dead: bool = true
var _magnetized: bool = false
var _player: Node2D
var _age: float = 0.0
var _phase: float = 0.0
var _bounds_timer: float = 0.0
var _base_scale: Vector2 = Vector2.ONE
var _tween: Tween


func setup(new_def: CollectableResource, spawn_position: Vector2, spawn_velocity: Vector2 = Vector2.ZERO) -> void:
	_kill_tween()
	def = new_def
	_dead = def == null
	_magnetized = false
	_age = 0.0
	_phase = randf() * TAU
	_velocity = spawn_velocity
	_spin = randf_range(-1.4, 1.4)
	_bounds_timer = randf_range(0.0, BOUNDS_CHECK_INTERVAL)

	global_position = spawn_position
	rotation = 0.0

	if def != null:
		_sprite.texture = def.texture
		_sprite.modulate = def.tint
		_base_scale = Vector2.ONE * def.world_scale
		_sprite.scale = _base_scale
		_sprite.rotation = randf() * TAU
		_sprite.position = Vector2.ZERO
		var circle := _collision_shape.shape as CircleShape2D
		if circle == null:
			circle = CircleShape2D.new()
			_collision_shape.shape = circle
		circle.radius = def.collision_radius

	visible = true
	set_process(true)
	add_to_group(GameGroups.name(GameGroups.Group.COLLECTABLE))
	set_deferred("monitorable", true)

	scale = Vector2.ZERO
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Возвращает коллектабл в неактивное состояние (вызывается пулом).
func park() -> void:
	_dead = true
	_velocity = Vector2.ZERO
	_kill_tween()
	visible = false
	set_process(false)
	set_deferred("monitorable", false)
	scale = Vector2.ONE
	global_position = Vector2(0.0, 100000.0)


func is_dead() -> bool:
	return _dead


## Принудительный подбор (касание корпуса ракеты, группа collectable).
func collect() -> void:
	if _dead or def == null:
		return
	_collect()


func _process(delta: float) -> void:
	if _dead or def == null:
		return
	_age += delta

	if _magnetized:
		_update_magnet(delta)
	else:
		global_position += _velocity * delta
		_velocity = _velocity.move_toward(Vector2(0.0, SETTLE_SPEED), SETTLE_ACCEL * delta)
		_update_magnet(delta)

	# Лёгкое покачивание и пульс иконки; при магнитном притяжении — сжимается.
	var pulse := 1.0 + 0.05 * sin(_age * 5.0 + _phase)
	var shrink := 0.72 if _magnetized else 1.0
	_sprite.scale = _base_scale * pulse * shrink
	_sprite.position.y = sin(_age * 3.2 + _phase) * 2.5
	_sprite.rotation += _spin * delta * (3.0 if _magnetized else 1.0)

	_bounds_timer -= delta
	if _bounds_timer <= 0.0:
		_bounds_timer = BOUNDS_CHECK_INTERVAL
		if _is_out_of_bounds():
			_dead = true
			despawned.emit(self)


func _update_magnet(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(GameGroups.name(GameGroups.Group.PLAYER)) as Node2D
	if not is_instance_valid(_player) or def == null:
		return

	var distance := global_position.distance_to(_player.global_position)
	if distance > def.magnet_radius:
		return

	_magnetized = true
	var pull := 1.0 - clampf(distance / def.magnet_radius, 0.0, 1.0)
	var pull_speed := lerpf(def.magnet_speed_min, def.magnet_speed_max, pull)
	global_position = global_position.move_toward(_player.global_position, pull_speed * delta)

	if distance <= def.collect_radius:
		_collect()


func _collect() -> void:
	if _dead or def == null:
		return
	_dead = true
	GameState.apply_collectable(def.id, def.value, self)
	_kill_tween()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "scale", Vector2.ZERO, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(_sprite, "rotation", _sprite.rotation + 2.5, 0.12)
	_tween.finished.connect(_on_collect_finished)


func _on_collect_finished() -> void:
	despawned.emit(self)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _is_out_of_bounds() -> bool:
	var rect := Utils.get_visible_world_rect()
	var margin := rect.size * despawn_margin
	var bounds := rect.grow_individual(margin.x, margin.y, margin.x, margin.y)
	return not bounds.has_point(global_position)
