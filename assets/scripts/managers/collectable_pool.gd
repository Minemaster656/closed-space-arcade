extends Node2D
class_name CollectablePool

## Пул всех подбираемых ресурсов мира. Одна общая сцена на все типы ресурсов:
## конкретная иконка задаётся при spawn через CollectableResource, поэтому
## новые ресурсы не требуют новых сцен и пулов.
## Источники дропа (астероиды, враги) зовут drop_at() со своей таблицей.

@export var default_scene: PackedScene
## Сколько экземпляров создать заранее.
@export var prewarm_count: int = 28

var _available: Array[Collectable] = []
var _active: Array[Collectable] = []

var active_count: int:
	get:
		return _active.size()


func _ready() -> void:
	if default_scene == null:
		push_error("CollectablePool: default_scene не задан")
		return
	for i in prewarm_count:
		var item := _create_collectable()
		if item != null:
			_available.append(item)


## Выдаёт иконку ресурса в мир. velocity — начальный разброс после выпадения.
func spawn(def: CollectableResource, spawn_position: Vector2, velocity: Vector2 = Vector2.ZERO) -> Collectable:
	if def == null:
		return null
	var item: Collectable
	if _available.is_empty():
		item = _create_collectable()
	else:
		item = _available.pop_back()
	if item == null:
		return null
	_active.append(item)
	item.setup(def, spawn_position, velocity)
	return item


## Выбрасывает лут по таблице источника: каждый CollectableDrop бросает
## количество иконок в своём диапазоне, разлетающихся вокруг точки.
func drop_at(drops: Array[CollectableDrop], drop_position: Vector2, base_velocity: Vector2 = Vector2.ZERO) -> void:
	for entry in drops:
		if entry == null:
			continue
		var count := entry.roll_amount()
		for i in count:
			var angle := randf() * TAU
			var speed := randf_range(50.0, 170.0)
			var velocity := base_velocity * 0.35 + Vector2.from_angle(angle) * speed
			var offset := Vector2.from_angle(angle) * randf_range(0.0, 14.0)
			spawn(entry.resource, drop_position + offset, velocity)


func _create_collectable() -> Collectable:
	if default_scene == null:
		return null
	var item := default_scene.instantiate() as Collectable
	if item == null:
		push_error("CollectablePool: сцена не является Collectable: %s" % default_scene.resource_path)
		return null
	add_child(item)
	item.despawned.connect(_on_collectable_despawned)
	item.park()
	return item


func _on_collectable_despawned(who: Area2D) -> void:
	var item := who as Collectable
	if item == null:
		return
	_active.erase(item)
	item.park()
	_available.append(item)
