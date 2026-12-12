class_name RunSnapshotStore
extends Node

## Снимок текущего забега. Отдельный сервис, чтобы прогрессия и UI
## не зависели от формата сохранения ракеты/врагов/карточек.

signal run_changed
signal save_requested(immediate: bool)
## Дешёвые изменения снимка (графит) пишутся пачкой.
signal save_queued

var snapshot: Dictionary = {}


func has_run() -> bool:
	return not snapshot.is_empty()


func get_snapshot() -> Dictionary:
	return snapshot.duplicate(true)


## immediate=true — сохранить немедленно (магазин, сворачивание).
func set_snapshot(data: Dictionary, immediate: bool = false) -> void:
	snapshot = data.duplicate(true)
	run_changed.emit()
	save_requested.emit(immediate)


## Точечно обновляет ключ снимка без сигнала run_changed (например, графит
## при подборе): вызывающий сам просит очередь сохранения через queue_save().
func set_entry(key: StringName, value: Variant) -> void:
	snapshot[key] = value


func queue_save() -> void:
	save_queued.emit()


func clear_snapshot(immediate: bool = true) -> void:
	if snapshot.is_empty():
		return
	snapshot.clear()
	run_changed.emit()
	save_requested.emit(immediate)


func apply_save_data(data: Dictionary) -> void:
	var run: Variant = data.get("run", {})
	snapshot = run.duplicate(true) if typeof(run) == TYPE_DICTIONARY else {}
	run_changed.emit()


func to_save_data() -> Dictionary:
	return {"run": snapshot}
