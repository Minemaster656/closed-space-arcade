extends Node2D
class_name NebulaPool

## Пул туманностей. Хранит активные туманности и возвращает их в пул при
## вылете за экран. Множитель скорости задаётся игрой (скорость прироста метров).

## Сцена по умолчанию. Тип туманности может переопределить её полем scene.
@export var default_scene: PackedScene

## Сколько экземпляров на каждую сцену создать заранее.
@export var prewarm_per_scene: int = 8

## Множитель скорости всех активных туманностей (растёт, когда ракета поднимается).
var speed_multiplier: float = 1.0

var _available: Dictionary = {}
var _active: Array[Nebula] = []


func _ready() -> void:
	if default_scene == null:
		push_error("NebulaPool: default_scene не задан")
		return
	_ensure_pool(default_scene)


func spawn(
	type: NebulaType,
	spawn_position: Vector2,
	direction: Vector2,
	speed: float
) -> Nebula:
	if type == null:
		return null

	var scene := type.scene if type.scene != null else default_scene
	if scene == null:
		push_error("NebulaPool: не задана сцена для типа %s" % type.id)
		return null

	var available: Array = _ensure_pool(scene)
	var nebula: Nebula
	if available.is_empty():
		nebula = _create_nebula(scene)
	else:
		nebula = available.pop_back()
	if nebula == null:
		return null

	_active.append(nebula)
	nebula.setup(type, self, scene, spawn_position, direction, speed)
	return nebula


func _ensure_pool(scene: PackedScene) -> Array:
	if not _available.has(scene):
		var created: Array = []
		for i in prewarm_per_scene:
			var nebula := _create_nebula(scene)
			if nebula != null:
				created.append(nebula)
		_available[scene] = created
	return _available[scene]


func _create_nebula(scene: PackedScene) -> Nebula:
	var nebula := scene.instantiate() as Nebula
	if nebula == null:
		push_error("NebulaPool: сцена не является Nebula: %s" % scene.resource_path)
		return null

	nebula.pool_scene = scene
	add_child(nebula)
	nebula.despawned.connect(_on_nebula_despawned)
	nebula.park()
	return nebula


func _on_nebula_despawned(who: Area2D) -> void:
	var nebula := who as Nebula
	if nebula == null:
		return

	_active.erase(nebula)
	nebula.park()
	var available: Array = _ensure_pool(nebula.pool_scene)
	available.append(nebula)


## Снимок активных туманностей для сохранения забега.
func capture() -> Array:
	var out: Array = []
	for nebula in _active:
		if nebula == null or nebula.is_dead() or nebula.type == null:
			continue
		out.append({
			"type": nebula.type.resource_path,
			"x": nebula.global_position.x,
			"y": nebula.global_position.y,
			"dx": nebula._direction.x,
			"dy": nebula._direction.y,
			"speed": nebula._speed,
		})
	return out


## Восстанавливает туманности из снимка (после магазина/сворачивания).
func restore(list: Array) -> void:
	for item in list:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var type := load(String(item.get("type", ""))) as NebulaType
		if type == null:
			continue
		var dir := Vector2(float(item.get("dx", 0.0)), float(item.get("dy", 1.0)))
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		spawn(type, pos, dir, float(item.get("speed", 0.0)))