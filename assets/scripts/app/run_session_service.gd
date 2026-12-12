class_name RunSessionService
extends Node

## Application-интерфейс снимка забега для меню/UI.
## UI не разбирает структуру снимка сам — только спрашивает сводку.
##
## Графит — валюта одного забега: живёт в снимке забега (ключ "graphite"),
## поэтому переживает перезапуск игры внутри забега, но теряется вместе
## со снимком при завершении/уничтожении забега.

signal run_changed
signal graphite_changed(total: int)

var _runs: RunSnapshotStore
var _graphite: int = 0


func setup(runs: RunSnapshotStore) -> void:
	_runs = runs
	_runs.run_changed.connect(_on_runs_changed)


func has_run() -> bool:
	return _runs != null and _runs.has_run()


func get_snapshot() -> Dictionary:
	return _runs.get_snapshot() if _runs != null else {}


func get_distance() -> float:
	return float(get_snapshot().get("distance", 0.0))


func get_location_path() -> String:
	return String(get_snapshot().get("location", ""))


func get_graphite() -> int:
	return _graphite


## Установить графит с явным значением (восстановление забега).
func set_graphite(value: int) -> void:
	var clamped := maxi(value, 0)
	if clamped == _graphite:
		return
	_graphite = clamped
	graphite_changed.emit(_graphite)


func add_graphite(amount: int = 1) -> void:
	if amount <= 0:
		return
	_graphite += amount
	graphite_changed.emit(_graphite)
	if _runs != null and _runs.has_run():
		_runs.set_entry(&"graphite", _graphite)
		_runs.queue_save()


func destroy_run() -> void:
	if _runs != null:
		_runs.clear_snapshot(true)


func _on_runs_changed() -> void:
	_sync_graphite_from_snapshot()
	run_changed.emit()


func _sync_graphite_from_snapshot() -> void:
	var value := 0
	if _runs != null and _runs.has_run():
		value = int(_runs.get_snapshot().get("graphite", 0))
	set_graphite(value)
