class_name RunSessionService
extends Node

## Application-интерфейс снимка забега для меню/UI.
## UI не разбирает структуру снимка сам — только спрашивает сводку.

signal run_changed

var _runs: RunSnapshotStore


func setup(runs: RunSnapshotStore) -> void:
	_runs = runs
	_runs.run_changed.connect(func() -> void: run_changed.emit())


func has_run() -> bool:
	return _runs != null and _runs.has_run()


func get_snapshot() -> Dictionary:
	return _runs.get_snapshot() if _runs != null else {}


func get_distance() -> float:
	return float(get_snapshot().get("distance", 0.0))


func get_location_path() -> String:
	return String(get_snapshot().get("location", ""))


func destroy_run() -> void:
	if _runs != null:
		_runs.clear_snapshot(true)
