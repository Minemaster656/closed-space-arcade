extends Object
class_name SpawnUtil

## Единая точка спавна объектов локации. Понимает четыре вида spawn-объектов:
## AsteroidType, EnemyType, PackedScene со структурой спавна и SpawnGroup
## (взвешенный список обычного спавна локации).
## Используется и спавнером локации, и узлами SpawnNode внутри структур.

const ASTEROID_POOL_PATH := "Managers/AsteroidPool"
const ENEMY_POOL_PATH := "Managers/EnemyPool"
## Защита от случайной рекурсии, если SpawnGroup ссылается сама на себя.
const MAX_GROUP_DEPTH := 8


## Спавнит объект спавна в точке position. direction/speed учитываются только
## для астероидов; для врагов и структур они игнорируются.
static func spawn(
	spawn_object: Resource,
	position: Vector2,
	direction: Vector2 = Vector2.DOWN,
	speed: float = 0.0,
	hp_multiplier: float = 1.0,
	damage_multiplier: float = 1.0
) -> Node:
	var root := Utils.get_game_root()
	var asteroid_pool := root.get_node_or_null(ASTEROID_POOL_PATH) as AsteroidPool
	var enemy_pool := root.get_node_or_null(ENEMY_POOL_PATH) as EnemyPool
	return spawn_with_pools(
		spawn_object,
		position,
		direction,
		speed,
		asteroid_pool,
		enemy_pool,
		root,
		hp_multiplier,
		damage_multiplier
	)


## Разворачивает SpawnGroup в конкретный definition по весам.
static func resolve_definition(spawn_object: Resource) -> Resource:
	var current := spawn_object
	var depth := 0
	while current is SpawnGroup:
		if depth >= MAX_GROUP_DEPTH:
			push_error("SpawnUtil: слишком глубокая вложенность SpawnGroup")
			return null
		current = (current as SpawnGroup).pick()
		depth += 1
	return current


static func spawn_with_pools(
	spawn_object: Resource,
	position: Vector2,
	direction: Vector2,
	speed: float,
	asteroid_pool: AsteroidPool,
	enemy_pool: EnemyPool,
	host: Node,
	hp_multiplier: float = 1.0,
	damage_multiplier: float = 1.0
) -> Node:
	spawn_object = resolve_definition(spawn_object)
	if spawn_object == null:
		return null

	if spawn_object is AsteroidType:
		var asteroid_type := spawn_object as AsteroidType
		if asteroid_pool == null:
			push_error("SpawnUtil: AsteroidPool не найден")
			return null
		if speed <= 0.0:
			speed = randf_range(asteroid_type.min_speed, asteroid_type.max_speed)
		var dir := direction.normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.DOWN
		return asteroid_pool.spawn(asteroid_type, position, dir, speed, hp_multiplier, damage_multiplier)

	if spawn_object is EnemyType:
		var enemy_type := spawn_object as EnemyType
		if enemy_pool == null:
			push_error("SpawnUtil: EnemyPool не найден")
			return null
		return enemy_pool.spawn(enemy_type, position, hp_multiplier, damage_multiplier)

	if spawn_object is PackedScene:
		var packed := spawn_object as PackedScene
		var node := packed.instantiate()
		if node == null:
			return null
		var parent := host if host is Node else Utils.get_game_root()
		(parent as Node).add_child(node)
		if node is SpawnStructure:
			(node as SpawnStructure).spawn(position, hp_multiplier, damage_multiplier)
		else:
			node.queue_free()
		return node

	push_error("SpawnUtil: неизвестный объект спавна: %s" % spawn_object)
	return null
