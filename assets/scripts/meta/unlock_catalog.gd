class_name UnlockCatalog
extends RefCounted

## Реестр разблокировок. Условия — обычный GDScript-код (Callable), поэтому
## новая разблокировка добавляется одной записью в _build_defs().
##
## В сохранении условия не хранятся: только id выданных разблокировок и
## накопительные счётчики, которые читает UnlockContext.

## Разблокировка корабля rocket: купить за металл после посещения пояса.
const UNLOCK_SHIP_ROCKET: StringName = &"ship.rocket"
const SHIP_ROCKET_COST: int = 100
const SHIP_UNLOCK_PREFIX: String = "ship."

## Счётчики, которые пишет игра (ключи стабильны и попадают в сохранение).
const STAT_LOCATION_ASTEROID_BELT_VISITED: StringName = &"location.asteroids_belt.visited"

static var _defs: Dictionary = {}
static var _built: bool = false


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


## Пересобрать реестр. Нужен только тестам/инструментам.
static func reload() -> void:
	_built = false
	_defs.clear()
	_ensure_built()


static func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_defs()


static func _build_defs() -> void:
	var rocket_condition := func(ctx: UnlockContext) -> bool:
		return ctx.stat(STAT_LOCATION_ASTEROID_BELT_VISITED) > 0.0

	_defs[UNLOCK_SHIP_ROCKET] = UnlockDef.new(
		UNLOCK_SHIP_ROCKET,
		rocket_condition,
		SHIP_ROCKET_COST,
		"unlock_ship_rocket_hint"
	)
