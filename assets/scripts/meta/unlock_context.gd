class_name UnlockContext
extends RefCounted

## Read-only снимок состояния для условий разблокировки.
## Собирается один раз на проход проверки, поэтому условия не трогают ноды,
## сцены и сигналы напрямую.

var _stats: Dictionary
var _progress: PlayerProgress
var _unlocked: Dictionary


func _init(
	stats: Dictionary,
	progress: PlayerProgress = null,
	unlocked: Dictionary = {}
) -> void:
	_stats = stats
	_progress = progress
	_unlocked = unlocked


## Значение счётчика из unlocks_progress. Неизвестный ключ — 0.
func stat(key: StringName) -> float:
	return float(_stats.get(key, 0.0))


func has_stat(key: StringName) -> bool:
	return _stats.has(key)


func metal() -> int:
	return _progress.metal if _progress != null else 0


func upgrade_level(id: StringName) -> int:
	return _progress.get_upgrade_level(id) if _progress != null else 0


func is_unlocked(id: StringName) -> bool:
	return _unlocked.has(id)
