class_name UnlockCatalog
extends RefCounted

## Реестр разблокировок. Условия — обычный GDScript-код (Callable), поэтому
## новая разблокировка добавляется одной записью в _build_defs().
##
## В коде используются полные имена id и счётчиков. В сохранении они
## заменяются короткими стабильными кодами (save_key / *_SAVE_KEY), чтобы
## облачное сохранение оставалось компактным. Условия в сохранении не хранятся:
## только коды выданных разблокировок и накопительные счётчики.
##
## Формат кодов: стабильные префиксы по первым 1–3 буквам слов полного имени,
## разделённые точками (например `ship.rocket` -> `s.r`,
## `location.asteroids_belt.visited` -> `lc.ab.v`). Так строка хорошо сжимается
## lz-string, остаётся небольшой, по возможности без коллизий и хотя бы
## минимально читаемой. Коды, уже попавшие в сейвы, менять нельзя.

## Разблокировка корабля rocket: купить за металл после посещения пояса.
const UNLOCK_SHIP_ROCKET: StringName = &"ship.rocket"
const UNLOCK_SHIP_ROCKET_SAVE_KEY: String = "s.r"
const SHIP_ROCKET_COST: int = 100
const SHIP_UNLOCK_PREFIX: String = "ship."

## Счётчики, которые пишет игра.
const STAT_LOCATION_ASTEROID_BELT_VISITED: StringName = &"location.asteroids_belt.visited"
const STAT_LOCATION_ASTEROID_BELT_VISITED_SAVE_KEY: String = "lc.ab.v"

static var _defs: Dictionary = {}
static var _built: bool = false
static var _stat_save_keys: Dictionary = {}
static var _stat_keys_by_save_key: Dictionary = {}


static func get_def(id: StringName) -> UnlockDef:
	_ensure_built()
	return _defs.get(id) as UnlockDef


static func all() -> Array[UnlockDef]:
	_ensure_built()
	var result: Array[UnlockDef] = []
	for id in _defs:
		result.append(_defs[id] as UnlockDef)
	return result


static func get_ship_unlock_id(ship_id: StringName) -> StringName:
	return StringName(SHIP_UNLOCK_PREFIX + String(ship_id))


## Полный id -> короткий код для сохранения.
static func to_save_unlock_id(id: StringName) -> String:
	var def := get_def(id)
	if def != null and not def.save_key.is_empty():
		return def.save_key
	return String(id)


## Код из сохранения -> полный id. Понимает и старые сейвы с полными именами.
static func from_save_unlock_id(code: String) -> StringName:
	if code.is_empty():
		return &""
	var as_id := StringName(code)
	if _built and _defs.has(as_id):
		return as_id
	_ensure_built()
	if _defs.has(as_id):
		return as_id
	for id in _defs:
		var def := _defs[id] as UnlockDef
		if def != null and def.save_key == code:
			return def.id
	return as_id


## Полный ключ счётчика -> короткий код для сохранения.
static func to_save_stat_key(key: StringName) -> String:
	_ensure_built()
	var mapped: Variant = _stat_save_keys.get(key)
	if mapped != null:
		return String(mapped)
	return String(key)


## Код из сохранения -> полный ключ счётчика. Понимает старые сейвы с полными
## именами.
static func from_save_stat_key(code: String) -> StringName:
	if code.is_empty():
		return &""
	_ensure_built()
	var as_key := StringName(code)
	if _stat_save_keys.has(as_key):
		return as_key
	var mapped: Variant = _stat_keys_by_save_key.get(code)
	if mapped != null:
		return StringName(mapped)
	return as_key


## Пересобрать реестр. Нужен только тестам/инструментам.
static func reload() -> void:
	_built = false
	_defs.clear()
	_stat_save_keys.clear()
	_stat_keys_by_save_key.clear()
	_ensure_built()


static func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_save_key_maps()
	_build_defs()


static func _build_save_key_maps() -> void:
	_stat_save_keys = {
		STAT_LOCATION_ASTEROID_BELT_VISITED: STAT_LOCATION_ASTEROID_BELT_VISITED_SAVE_KEY,
	}
	_stat_keys_by_save_key = {}
	for key in _stat_save_keys:
		_stat_keys_by_save_key[String(_stat_save_keys[key])] = key


static func _build_defs() -> void:
	var rocket_condition := func(ctx: UnlockContext) -> bool:
		return ctx.stat(STAT_LOCATION_ASTEROID_BELT_VISITED) > 0.0

	_defs[UNLOCK_SHIP_ROCKET] = UnlockDef.new(
		UNLOCK_SHIP_ROCKET,
		rocket_condition,
		SHIP_ROCKET_COST,
		"unlock_ship_rocket_hint",
		Callable(),
		UNLOCK_SHIP_ROCKET_SAVE_KEY
	)
