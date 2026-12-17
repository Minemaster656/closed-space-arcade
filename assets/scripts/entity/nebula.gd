extends Area2D
class_name Nebula

## Туманность — новый тип препятствия. Просто существует и плывёт со скоростью
## движения мира (той, с которой прибавляются метры), поэтому игрок пролетает
## мимо неё, а за кадром она удаляется. Не получает и не наносит урон, не
## уничтожается обычными способами. Пока игрок/враг внутри неё (и ещё
## debuff_linger_seconds после вылета) — накладывает debuff из типа.

signal despawned(who: Area2D)

const BOUNDS_CHECK_INTERVAL := 0.2
const DUST_TEXTURE_PATH := "res://assets/sprites/asteroids/dust.png"

@export_group("Movement")
@export var despawn_margin: float = 0.15

var type: NebulaType
var pool: NebulaPool
var pool_scene: PackedScene

var _direction: Vector2 = Vector2.DOWN
var _speed: float = 100.0
var _dead: bool = false
var _bounds_timer: float = 0.0

var _player_inside: bool = false
## Активный дебафф игрока, пока он внутри (держим на максимальной длительности).
var _player_buff: BuffInstance
## Враги внутри туманности.
var _enemies_inside: Dictionary = {}
## Враги, покинувшие туманность: сколько секунд ещё держать замедление.
var _enemy_linger: Dictionary = {}

var _run_context: RunContext

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _dust_root: Node2D = $Dust


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


func setup(
	new_type: NebulaType,
	new_pool: NebulaPool,
	scene: PackedScene,
	spawn_position: Vector2,
	spawn_direction: Vector2,
	spawn_speed: float
) -> void:
	type = new_type
	pool = new_pool
	pool_scene = scene
	_direction = spawn_direction.normalized()
	if _direction == Vector2.ZERO:
		_direction = Vector2.DOWN
	_speed = spawn_speed
	_dead = false
	_player_inside = false
	_player_buff = null
	_enemies_inside.clear()
	_enemy_linger.clear()
	_bounds_timer = randf_range(0.0, BOUNDS_CHECK_INTERVAL)

	global_position = spawn_position
	_build_dust()

	var circle := _collision_shape.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		_collision_shape.shape = circle
	circle.radius = maxf(1.0, type.detection_radius)

	visible = true
	set_process(true)
	if not is_in_group(GameGroups.name(GameGroups.Group.NEBULA)):
		add_to_group(GameGroups.name(GameGroups.Group.NEBULA))
	set_deferred("monitorable", true)


func _process(delta: float) -> void:
	if _dead:
		return

	var speed_multiplier := 1.0
	if is_instance_valid(pool):
		speed_multiplier = pool.speed_multiplier

	global_position += _direction * _speed * speed_multiplier * delta

	if not _enemy_linger.is_empty():
		for enemy in _enemy_linger.keys():
			var remaining: float = float(_enemy_linger[enemy]) - delta
			if remaining <= 0.0:
				_enemy_linger.erase(enemy)
				_set_enemy_speed(enemy, 1.0)
			else:
				_enemy_linger[enemy] = remaining

	_bounds_timer -= delta
	if _bounds_timer <= 0.0:
		_bounds_timer = BOUNDS_CHECK_INTERVAL
		if _is_out_of_bounds():
			_dead = true
			despawned.emit(self)


func is_dead() -> bool:
	return _dead


func park() -> void:
	_dead = true
	visible = false
	set_process(false)
	_player_inside = false
	_release_player_debuff()
	for enemy in _enemies_inside.keys():
		_set_enemy_speed(enemy, 1.0)
	for enemy in _enemy_linger.keys():
		_set_enemy_speed(enemy, 1.0)
	_enemies_inside.clear()
	_enemy_linger.clear()
	remove_from_group(GameGroups.name(GameGroups.Group.NEBULA))
	set_deferred("monitorable", false)
	_clear_dust()
	global_position = Vector2(0.0, 100000.0)


func _on_area_entered(area: Area2D) -> void:
	if _dead or type == null:
		return

	var rocket := _as_rocket(area)
	if rocket != null:
		if type.affects_player:
			_player_inside = true
			_apply_player_debuff()
		return

	var enemy := _as_enemy(area)
	if enemy != null and type.affects_enemies:
		_enemies_inside[enemy] = true
		_enemy_linger.erase(enemy)
		_set_enemy_speed(enemy, _enemy_slow_factor())


func _on_area_exited(area: Area2D) -> void:
	if _dead or type == null:
		return

	var rocket := _as_rocket(area)
	if rocket != null:
		if _player_inside:
			_player_inside = false
			# Отпускаем дебафф: он уже на максимальной длительности и теперь
			# начинает отсчёт linger'а.
			_release_player_debuff()
		return

	var enemy := _as_enemy(area)
	if enemy != null and _enemies_inside.erase(enemy):
		_enemy_linger[enemy] = maxf(0.0, type.debuff_linger_seconds)


func _apply_player_debuff() -> void:
	if type == null or type.debuff == null:
		return
	var context := _get_run_context()
	if context == null:
		return
	_player_buff = context.apply_buff(type.debuff, { "source": self })
	# Пока игрок внутри — держим дебафф на максимальной длительности.
	if _player_buff != null:
		_player_buff.hold = true


## Отпускает дебафф: снимает удержание, и он начинает отсчёт linger'а.
func _release_player_debuff() -> void:
	if is_instance_valid(_player_buff):
		_player_buff.hold = false
	_player_buff = null


func _get_run_context() -> RunContext:
	if _run_context != null:
		return _run_context
	var root := Utils.get_game_root()
	if root != null:
		_run_context = root.get_node_or_null("RunContext") as RunContext
	return _run_context


func _set_enemy_speed(enemy: Node, multiplier: float) -> void:
	if not is_instance_valid(enemy):
		return
	if enemy.has_method("set_nebula_speed_mult"):
		enemy.set_nebula_speed_mult(multiplier)


## Множитель замедления врага берём из move_speed-модификатора дебаффа.
func _enemy_slow_factor() -> float:
	if type != null and type.debuff != null:
		for modifier in type.debuff.modifiers:
			if modifier != null and modifier.stat == GameStats.stat(GameStats.Stat.MOVE_SPEED) and modifier.operation == GameStats.OP_MUL:
				return clampf(modifier.value, 0.0, 1.0)
	return 0.5


func _as_rocket(area: Area2D) -> Rocket:
	# Hurtbox живёт внутри визуала корабля (ShipVisual -> ShakeRoot -> Rocket),
	# поэтому поднимаемся по предкам, а не проверяем только прямого родителя.
	var node: Node = area
	while node != null:
		if node is Rocket:
			return node as Rocket
		node = node.get_parent()
	return null


func _as_enemy(area: Area2D) -> Node:
	if area is ShooterEnemy:
		return area
	var parent := area.get_parent()
	if parent is ShooterEnemy:
		return parent
	return null


func _build_dust() -> void:
	_clear_dust()
	if type == null:
		return

	var texture: Texture2D = type.dust_texture
	if texture == null:
		texture = load(DUST_TEXTURE_PATH) as Texture2D

	var count := randi_range(type.dust_count_min, type.dust_count_max)
	for i in count:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		var angle := randf() * TAU
		var dist := randf() * type.dust_spread_radius
		sprite.position = Vector2.from_angle(angle) * dist
		sprite.rotation = randf() * TAU
		var dust_scale := randf_range(type.dust_scale_min, type.dust_scale_max)
		sprite.scale = Vector2.ONE * dust_scale
		sprite.modulate = _pick_dust_color()
		_dust_root.add_child(sprite)


func _pick_dust_color() -> Color:
	var base: Color
	if type.colors.is_empty():
		base = type.base_color
	else:
		base = type.colors[randi() % type.colors.size()]
	var factor := randf_range(1.0 - type.color_deviation, 1.0 + type.color_deviation)
	return Color(
		clampf(base.r * factor, 0.0, 1.0),
		clampf(base.g * factor, 0.0, 1.0),
		clampf(base.b * factor, 0.0, 1.0),
		base.a
	)


func _clear_dust() -> void:
	if _dust_root == null:
		return
	for child in _dust_root.get_children():
		_dust_root.remove_child(child)
		child.queue_free()


func _is_out_of_bounds() -> bool:
	var rect := Utils.get_visible_world_rect()
	var margin := rect.size * despawn_margin
	var bounds := rect.grow_individual(margin.x, margin.y, margin.x, margin.y)
	return not bounds.has_point(global_position)
