class_name ShipVisual
extends Node2D

## Общий интерфейс визуала корабля.
##
## Верфь и Rocket работают только с этим типом, поэтому кораблю не важно,
## из скольких спрайтов/частей он собран: сцена-визуал сама решает, что
## показывать. В этой же сцене лежат ShootPoint и Hurtbox — у каждого
## корабля свои точка выстрела и форма столкновения.

const SHOOT_POINT_NAME: StringName = &"ShootPoint"
const HURTBOX_NAME: StringName = &"Hurtbox"
const FIRE_CONE_NAME: StringName = &"FireCone"

var _idle_tween: Tween
var _locked: bool = false


## Точка, из которой корабль стреляет. Должна быть в сцене корабля.
func get_shoot_point() -> Node2D:
	return get_node_or_null(NodePath(SHOOT_POINT_NAME)) as Node2D


## Область получения урона/подбора. Должна быть в сцене корабля.
func get_hurtbox() -> Area2D:
	return get_node_or_null(NodePath(HURTBOX_NAME)) as Area2D


## Триггер огненного конуса за кораблём. Необязателен: у скина может не быть
## карточки огня, тогда просто вернёт null.
func get_fire_cone() -> Area2D:
	return get_node_or_null(NodePath(FIRE_CONE_NAME)) as Area2D


## Мягкое покачивание на витрине верфи. В бою не запускается.
## Два крайних положения без промежуточного нуля: центр проходится на
## максимальной скорости, без остановки посередине.
func play_idle() -> void:
	stop_idle()
	_idle_tween = create_tween().set_loops()
	_idle_tween.tween_property(self, "rotation", deg_to_rad(2.2), 1.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(self, "rotation", deg_to_rad(-2.2), 1.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func stop_idle() -> void:
	if _idle_tween != null and _idle_tween.is_valid():
		_idle_tween.kill()
	_idle_tween = null
	rotation = 0.0


## Приглушает корабль, когда верфь заблокирована текущим забегом.
func set_locked(value: bool) -> void:
	_locked = value
	modulate = Color(0.62, 0.64, 0.72, 1.0) if value else Color.WHITE


func is_locked() -> bool:
	return _locked
