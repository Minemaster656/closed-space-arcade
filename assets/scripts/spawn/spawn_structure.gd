extends Node2D
class_name SpawnStructure

## Корень сцены-структуры спавна. По вызову spawn(origin) спавнит все дочерние
## SpawnNode относительно точки origin (их локальные позиции задаются в сцене)
## и удаляется — дальше жизнью заспавненных объектов управляют пулы.
##
## Пример: «враг, прячущийся за цепочкой из двух больших астероидов» — три
## SpawnNode со смещениями по Y.
##
## half_width ограничивает случайную точку спавна по X, чтобы широкая
## структура целиком помещалась на экране. 0 — не ограничивать.

## Половина ширины структуры от центра до внешнего края самого крайнего
## объекта. Используется для прижатия origin к видимой области.
@export var half_width: float = 0.0
## Отступ от краёв видимой области при ограничении по X.
@export var screen_padding: float = 24.0


func spawn(origin: Vector2, hp_multiplier: float = 1.0, damage_multiplier: float = 1.0) -> void:
	global_position = _fit_origin(origin)
	for child in get_children():
		if child is SpawnNode:
			(child as SpawnNode).spawn(hp_multiplier, damage_multiplier)
	queue_free()


func _fit_origin(origin: Vector2) -> Vector2:
	if half_width <= 0.0:
		return origin

	var rect := Utils.get_visible_world_rect()
	var min_x := rect.position.x + screen_padding + half_width
	var max_x := rect.end.x - screen_padding - half_width
	var fitted := origin
	if min_x > max_x:
		fitted.x = (rect.position.x + rect.end.x) * 0.5
	else:
		fitted.x = clampf(origin.x, min_x, max_x)
	return fitted
