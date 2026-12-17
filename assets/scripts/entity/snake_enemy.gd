extends ShooterEnemy
class_name SnakeEnemy

## Сегментная змейка. Корень сцены — голова (наследник ShooterEnemy, чтобы
## работать с EnemyPool), сегменты и хвост — дочерние SnakePart.
##
## Движется вниз и одновременно ходит горизонтальной синусоиде. Все части
## идут по тому же пути с задержкой `lag`, поэтому тело укладывается волной.
## Уничтожение сегмента сокращает змейку: голова и части перед ним сдвигаются
## назад к хвосту. Смерть головы или хвоста убивает змейку целиком.

## Защита головы от входящего урона (15%).
const HEAD_DAMAGE_REDUCTION: float = 0.15

@export_group("Movement")
## Амплитуда горизонтальной синусоиды, пиксели.
@export var wave_amplitude: float = 70.0
## Длина волны по пройденному пути, пиксели.
@export var wave_length: float = 260.0
## Расстояние между соседними частями по пути, пиксели.
@export var part_spacing: float = 36.0

@export_group("Body")
## Минимальное число сегментов между головой и хвостом.
@export var min_segments: int = 2
## Максимальное число сегментов между головой и хвостом.
@export var max_segments: int = 5

## Все сегменты из сцены (включая неактивные) в порядке от головы к хвосту.
var _segments: Array[SnakePart] = []
## Активные сегменты в порядке от головы к хвосту.
var _active_segments: Array[SnakePart] = []
var _tail: SnakePart

var _start_x: float = 0.0
var _start_y: float = 0.0
var _traveled: float = 0.0
var _knockback_offset: Vector2 = Vector2.ZERO
var _head_lag: float = 0.0
var _wave_number: float = TAU / 260.0
var _wave_phase: float = 0.0


func _ready() -> void:
	super._ready()
	_collect_parts()
	_deactivate_all_parts()


## Готовит змейку к выдаче из пула: вызывает базовый setup, заново
## рандомизирует число сегментов и раскладывает тело по синусоиде.
func setup(
	new_type: EnemyType,
	scene: PackedScene,
	spawn_position: Vector2,
	hp_multiplier: float = 1.0,
	damage_multiplier: float = 1.0
) -> void:
	super.setup(new_type, scene, spawn_position, hp_multiplier, damage_multiplier)
	_start_x = spawn_position.x
	_start_y = spawn_position.y
	_traveled = 0.0
	_knockback_offset = Vector2.ZERO
	_wave_number = TAU / maxf(wave_length, 1.0)
	_wave_phase = randf_range(0.0, TAU)
	_reset_body()


func park() -> void:
	_deactivate_all_parts()
	super.park()


func take_damage(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	super.take_damage(amount * (1.0 - HEAD_DAMAGE_REDUCTION))


## Уничтожение части змейки (вызывается из SnakePart.take_damage).
## К этому моменту часть уже помечена неактивной.
func on_part_destroyed(part: SnakePart) -> void:
	if _dead or part == null:
		return

	_drop_part_loot(part.global_position)

	if part == _tail:
		_die()
		return

	var index := _active_segments.find(part)
	if index == -1:
		part.deactivate()
		return

	# Сдвигаем голову и все сегменты перед уничтоженным назад на один шаг,
	# чтобы разрыв закрылся, а длина змейки уменьшилась.
	_head_lag += part_spacing
	for i in index:
		_active_segments[i].lag += part_spacing
	_active_segments.remove_at(index)
	part.deactivate()
	_update_positions()


func _process(delta: float) -> void:
	if _dead or type == null:
		return

	var mult := 1.0
	if is_instance_valid(_pool):
		mult = _pool.speed_multiplier
	var speed := type.base_drift * mult * _nebula_speed_mult

	_traveled += speed * delta
	_knockback_offset += _velocity * delta
	if _velocity.length() > 0.01:
		_velocity = _velocity.move_toward(Vector2.ZERO, _knockback_friction * delta)
	else:
		_velocity = Vector2.ZERO

	_update_positions()

	_bounds_timer -= delta
	if _bounds_timer <= 0.0:
		_bounds_timer = 0.2
		if _is_out_of_bounds():
			_despawn_out_of_bounds()


func _die() -> void:
	if _dead:
		return

	# Дропаем лут за все ещё живые части, которые погибнут вместе со змейкой.
	for part in _active_segments:
		if part != null and part.is_active():
			_drop_part_loot(part.global_position)
	if _tail != null and _tail.is_active():
		_drop_part_loot(_tail.global_position)

	_deactivate_all_parts()
	super._die()


func _despawn_out_of_bounds() -> void:
	if _dead:
		return
	_deactivate_all_parts()
	super._despawn_out_of_bounds()


## Дроп головы. Вызывается базовым _die() через _drop_loot().
func _drop_loot() -> void:
	_drop_part_loot(global_position)


## Каждая уничтоженная часть дропает независимо по таблице типа змейки.
func _drop_part_loot(at: Vector2) -> void:
	if type == null or type.drops.is_empty():
		return
	if not is_instance_valid(_collectable_pool):
		_resolve_pools()
	if not is_instance_valid(_collectable_pool):
		return
	_collectable_pool.drop_at(
		type.drops,
		at,
		Vector2.DOWN * type.base_drift * 0.4
	)


func _shoot() -> void:
	# Змейка не стреляет.
	pass


func _collect_parts() -> void:
	_segments.clear()
	_tail = null
	for child in get_children():
		if child is not SnakePart:
			continue
		var part := child as SnakePart
		part.bind(self)
		if part.kind == SnakePart.Kind.TAIL:
			_tail = part
		else:
			_segments.append(part)


func _reset_body() -> void:
	_active_segments.clear()
	_head_lag = 0.0
	var count := clampi(randi_range(min_segments, max_segments), 0, _segments.size())
	for i in _segments.size():
		var part := _segments[i]
		if i < count:
			part.activate(_max_hp, part_spacing * float(i + 1))
			_active_segments.append(part)
		else:
			part.deactivate()
	if _tail != null:
		_tail.activate(_max_hp, part_spacing * float(count + 1))
	_update_positions()


func _deactivate_all_parts() -> void:
	_active_segments.clear()
	for part in _segments:
		if part != null:
			part.deactivate()
	if _tail != null:
		_tail.deactivate()


func _update_positions() -> void:
	global_position = _path_position(_head_lag)
	for part in _active_segments:
		if part != null and part.is_active():
			part.global_position = _path_position(part.lag)
	if _tail != null and _tail.is_active():
		_tail.global_position = _path_position(_tail.lag)


## Точка на пути змейки на расстоянии `lag` позади виртуального якоря.
func _path_position(lag: float) -> Vector2:
	var s := _traveled - lag
	var wave := sin(_wave_number * s + _wave_phase) - sin(_wave_phase)
	return Vector2(_start_x + wave_amplitude * wave, _start_y + s) + _knockback_offset
