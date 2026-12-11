class_name DifficultyDirector
extends Node

## Считает дистанцию и опасность, разгоняет пулы и сообщает HUD/сессии
## о прогрессе волны и локации. Отделён от жизненного цикла забега.

signal distance_changed(distance: float, record: float)
signal wave_progress_changed(value: float)
signal location_progress_changed(value: float)
signal distance_bucket_reached(distance: float)

const RECORD_BUCKET_METERS: float = 10.0

var _rocket: Rocket
var _asteroid_spawner: AsteroidSpawner
var _asteroid_pool: AsteroidPool
var _nebula_pool: NebulaPool
var _speed_lines: SpeedLines
var _run_context: RunContext
var _meta: MetaProgressionService
var _enabled: bool = false

var distance: float = 0.0
var _record_bucket: int = 0


func setup(
	rocket: Rocket,
	asteroid_spawner: AsteroidSpawner,
	asteroid_pool: AsteroidPool,
	nebula_pool: NebulaPool,
	speed_lines: SpeedLines,
	run_context: RunContext,
	meta: MetaProgressionService
) -> void:
	_rocket = rocket
	_asteroid_spawner = asteroid_spawner
	_asteroid_pool = asteroid_pool
	_nebula_pool = nebula_pool
	_speed_lines = speed_lines
	_run_context = run_context
	_meta = meta


func start() -> void:
	_enabled = true


func stop() -> void:
	_enabled = false


func restore_distance(value: float) -> void:
	distance = value
	_record_bucket = int(distance / RECORD_BUCKET_METERS)


func _process(delta: float) -> void:
	if not _enabled:
		return
	if _rocket == null or not is_instance_valid(_rocket) or _rocket.is_dead():
		return

	var rect := Utils.get_visible_world_rect()
	var danger := clampf(
		inverse_lerp(rect.end.y, rect.position.y, _rocket.global_position.y),
		0.0,
		1.0
	)

	var mult := _danger_multiplier(danger)
	var world_mult := 1.0
	if _run_context != null:
		world_mult = _run_context.get_stat(GameStats.stat(GameStats.Stat.WORLD_SPEED), 1.0)

	_rocket.set_danger(mult)
	if _asteroid_spawner != null:
		_asteroid_spawner.difficulty = danger
		_asteroid_spawner.distance = distance
	if _asteroid_pool != null:
		_asteroid_pool.speed_multiplier = mult * world_mult
	if _nebula_pool != null:
		_nebula_pool.speed_multiplier = mult * world_mult
	if _speed_lines != null:
		_speed_lines.speed_multiplier = mult * world_mult

	distance += mult * world_mult * delta

	var record := _meta.record_distance if _meta != null else 0.0
	distance_changed.emit(distance, record)
	if _asteroid_spawner != null:
		wave_progress_changed.emit(_asteroid_spawner.get_wave_progress())
		location_progress_changed.emit(_asteroid_spawner.get_location_progress())

	var bucket := int(distance / RECORD_BUCKET_METERS)
	if bucket > _record_bucket:
		_record_bucket = bucket
		distance_bucket_reached.emit(distance)


func _danger_multiplier(danger: float) -> float:
	var d := clampf(danger, 0.0, 1.0)
	if d <= 0.5:
		return 0.5 + d
	return 1.0 + (d - 0.5) * 2.0
