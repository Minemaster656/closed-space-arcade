class_name UnlockService
extends Node

## Состояние разблокировок: выданные id, сырые счётчики прогресса и проверка
## условий из UnlockCatalog.
##
## Условия проверяются не в _process, а на чекпоинтах: после загрузки сейва,
## при изменении счётчиков (с отложенным объединением вызовов), при изменении
## апгрейдов/корабля и при явном refresh(). Уже выданные разблокировки не
## перепроверяются.

signal unlock_granted(id: StringName)
signal unlock_available(id: StringName)
signal save_requested(immediate: bool)
signal save_queued

var _progress: PlayerProgress
## Выданные навсегда разблокировки: StringName -> true.
var _unlocked: Dictionary = {}
## Условие выполнено, но разблокировка платная и ещё не куплена.
var _available: Dictionary = {}
## Career-счётчики: StringName -> float.
var _stats: Dictionary = {}

var _refresh_scheduled: bool = false
var _refreshing: bool = false
var _refresh_again: bool = false


func setup(progress: PlayerProgress) -> void:
	_progress = progress
	if _progress != null:
		_progress.upgrades_changed.connect(_schedule_refresh)


func is_unlocked(id: StringName) -> bool:
	return _unlocked.has(id)


## Условие выполнено, но разблокировка ещё не выдана (например, ждёт покупки).
func is_available(id: StringName) -> bool:
	var def := UnlockCatalog.get_def(id)
	if def == null or is_unlocked(id):
		return false
	return _condition_met(def, _make_context())


func can_purchase(id: StringName) -> bool:
	if _progress == null:
		return false
	var def := UnlockCatalog.get_def(id)
	if def == null or is_unlocked(id):
		return false
	if not _condition_met(def, _make_context()):
		return false
	return _progress.metal >= def.cost_metal


## Покупка разблокировки за металл. Бесплатные выдаются через refresh/grant.
func purchase(id: StringName) -> bool:
	if _progress == null:
		return false
	var def := UnlockCatalog.get_def(id)
	if def == null or is_unlocked(id):
		return false
	if not _condition_met(def, _make_context()):
		return false
	if def.cost_metal > 0:
		if not _progress.spend_metal(def.cost_metal, false):
			return false
	return _grant(id, true)


## Выдать разблокировку напрямую (покупка, награда, ручной анлок).
func grant(id: StringName) -> bool:
	if id == &"" or is_unlocked(id):
		return false
	return _grant(id, true)


## Увеличить накопительный счётчик.
func record_stat(key: StringName, amount: int = 1) -> void:
	if key == &"" or amount <= 0:
		return
	_set_stat(key, get_stat(key) + float(amount))


## Записать максимум значения (лучшая дистанция, факт посещения и т.п.).
func record_max(key: StringName, value: float) -> void:
	if key == &"" or value <= get_stat(key):
		return
	_set_stat(key, value)


## Отметить посещение локации: её счётчик посещения получает 1.
func visit_location(location: LocationDef) -> void:
	if location == null:
		return
	record_max(location.get_visit_stat_key(), 1.0)


func get_stat(key: StringName) -> float:
	return float(_stats.get(key, 0.0))


## Пересчитать условия всех ещё закрытых разблокировок.
## Бесплатные выдаются сразу, платные помечаются доступными для покупки.
func refresh() -> void:
	if _refreshing:
		_refresh_again = true
		return
	_refreshing = true
	var newly_granted: Array[StringName] = []
	var newly_available: Array[StringName] = []
	var changed := false

	while true:
		_refresh_again = false
		var ctx := _make_context()
		for def in UnlockCatalog.all():
			if def == null or def.id == &"":
				continue
			if is_unlocked(def.id):
				_available.erase(def.id)
				continue
			var met := _condition_met(def, ctx)
			if met and def.is_free():
				_unlocked[def.id] = true
				_available.erase(def.id)
				newly_granted.append(def.id)
				changed = true
			elif met:
				if not _available.has(def.id):
					_available[def.id] = true
					newly_available.append(def.id)
			else:
				_available.erase(def.id)
		if not _refresh_again:
			break

	_refreshing = false

	for id in newly_granted:
		unlock_granted.emit(id)
	for id in newly_available:
		unlock_available.emit(id)

	if changed:
		save_requested.emit(false)


func reset_state() -> void:
	_unlocked.clear()
	_available.clear()
	_stats.clear()
	_refresh_scheduled = false


func to_save_data() -> Dictionary:
	var ids: Array[String] = []
	for id in _unlocked.keys():
		var code := UnlockCatalog.to_save_unlock_id(id)
		if not code.is_empty():
			ids.append(code)
	ids.sort()

	var entries: Array = []
	for key in _stats.keys():
		var code := UnlockCatalog.to_save_stat_key(key)
		if code.is_empty():
			continue
		entries.append({"key": code, "value": _serialize_stat(float(_stats[key]))})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["key"]) < String(b["key"])
	)

	var stats: Dictionary = {}
	for entry in entries:
		stats[entry["key"]] = entry["value"]

	return {
		"unlocks": ids,
		"unlocks_progress": stats,
	}


func apply_save_data(data: Dictionary) -> void:
	_unlocked.clear()
	_available.clear()
	_stats.clear()

	var ids: Variant = data.get("unlocks", [])
	if typeof(ids) == TYPE_ARRAY or typeof(ids) == TYPE_PACKED_STRING_ARRAY:
		for entry in ids:
			if typeof(entry) != TYPE_STRING and typeof(entry) != TYPE_STRING_NAME:
				continue
			var id := UnlockCatalog.from_save_unlock_id(String(entry))
			if id != &"":
				_unlocked[id] = true

	var stats: Variant = data.get("unlocks_progress", {})
	if typeof(stats) == TYPE_DICTIONARY:
		for key in stats:
			var stat_key := UnlockCatalog.from_save_stat_key(String(key))
			if stat_key == &"":
				continue
			var value: Variant = stats[key]
			var number := 0.0
			if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
				number = float(value)
			elif typeof(value) == TYPE_BOOL:
				number = 1.0 if bool(value) else 0.0
			else:
				continue
			if is_nan(number) or is_inf(number) or number <= 0.0:
				continue
			_stats[stat_key] = number


func _grant(id: StringName, request_save: bool) -> bool:
	if id == &"" or is_unlocked(id):
		return false
	_unlocked[id] = true
	_available.erase(id)
	unlock_granted.emit(id)
	if request_save:
		save_requested.emit(false)
	return true


func _set_stat(key: StringName, value: float) -> void:
	_stats[key] = value
	_schedule_refresh()
	save_queued.emit()


func _make_context() -> UnlockContext:
	return UnlockContext.new(_stats, _progress, _unlocked)


func _condition_met(def: UnlockDef, ctx: UnlockContext) -> bool:
	if def == null or not def.condition.is_valid():
		return false
	return bool(def.condition.call(ctx))


func _schedule_refresh() -> void:
	if _refresh_scheduled:
		return
	_refresh_scheduled = true
	call_deferred(&"_deferred_refresh")


func _deferred_refresh() -> void:
	_refresh_scheduled = false
	refresh()


func _serialize_stat(value: float) -> Variant:
	if is_equal_approx(value, round(value)):
		return int(round(value))
	return value
