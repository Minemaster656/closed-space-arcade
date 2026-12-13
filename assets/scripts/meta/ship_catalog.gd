class_name ShipCatalog
extends RefCounted

## Каталог кораблей с автоподхватом ресурсов из папки.
##
## Игра не знает о конкретных кораблях: чтобы добавить новый, достаточно
## положить ShipDef .tres в SHIP_DIR. Порядок задаётся полем order, а при
## равенстве — id. Некорректные ресурсы пропускаются с предупреждением.

const SHIP_DIR: String = "res://assets/resources/ships"

static var _ships: Array[ShipDef] = []
static var _loaded: bool = false


## Все корабли в порядке витрины. Возвращает копию массива.
static func get_all() -> Array[ShipDef]:
	_ensure_loaded()
	return _ships.duplicate()


static func get_default() -> ShipDef:
	_ensure_loaded()
	if _ships.is_empty():
		return null
	return _ships[0]


static func get_by_id(id: StringName) -> ShipDef:
	if id == &"":
		return null
	_ensure_loaded()
	for ship in _ships:
		if ship != null and ship.id == id:
			return ship
	return null


## Индекс корабля в витрине или -1, если его нет.
static func get_index(id: StringName) -> int:
	_ensure_loaded()
	for i in _ships.size():
		if _ships[i] != null and _ships[i].id == id:
			return i
	return -1


## Перечитывает папку. Нужен только инструментам/тестам: в игре каталог
## загружается один раз при первом обращении.
static func reload() -> void:
	_loaded = false
	_ships.clear()
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_ships.clear()

	var dir := DirAccess.open(SHIP_DIR)
	if dir == null:
		push_warning("ShipCatalog: папка кораблей не найдена: %s" % SHIP_DIR)
		return

	for file_name in dir.get_files():
		var path := SHIP_DIR.path_join(_normalize_file_name(file_name))
		if not path.ends_with(".tres"):
			continue
		var res := load(path) as ShipDef
		if res == null:
			push_warning("ShipCatalog: %s не является ShipDef" % path)
			continue
		if res.id == &"":
			push_warning("ShipCatalog: у %s пустой id, корабль пропущен" % path)
			continue
		if res.visual_scene == null:
			push_warning("ShipCatalog: у корабля %s нет visual_scene" % res.id)
		_ships.append(res)

	_ships.sort_custom(_sort_ships)


## В экспортированной игре ресурсы лежат рядом с .remap-файлами.
static func _normalize_file_name(file_name: String) -> String:
	if file_name.ends_with(".remap"):
		return file_name.trim_suffix(".remap")
	return file_name


static func _sort_ships(a: ShipDef, b: ShipDef) -> bool:
	if a.order == b.order:
		return String(a.id) < String(b.id)
	return a.order < b.order
