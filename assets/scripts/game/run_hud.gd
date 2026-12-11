class_name RunHud
extends Node

## Обновляет счётчик дистанции и полоски прогресса из сигналов директора.

var _score_label: Label
var _wave_progress: ProgressBar
var _location_progress: ProgressBar


func setup(score_label: Label, wave_progress: ProgressBar, location_progress: ProgressBar) -> void:
	_score_label = score_label
	_wave_progress = wave_progress
	_location_progress = location_progress


func bind(director: DifficultyDirector) -> void:
	director.distance_changed.connect(_on_distance_changed)
	director.wave_progress_changed.connect(_on_wave_progress_changed)
	director.location_progress_changed.connect(_on_location_progress_changed)


func _on_distance_changed(distance: float, record: float) -> void:
	if _score_label == null:
		return
	var dist := int(distance)
	var best := int(record)
	var meter := tr("ui_meter")
	if dist > best:
		_score_label.text = tr("ui_distance") % [dist, meter]
	else:
		_score_label.text = tr("ui_distance_progress") % [dist, meter, best]


func _on_wave_progress_changed(value: float) -> void:
	if _wave_progress != null:
		_wave_progress.value = value


func _on_location_progress_changed(value: float) -> void:
	if _location_progress != null:
		_location_progress.value = value
