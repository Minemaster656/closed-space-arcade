class_name ShipVisual
extends Node2D

## Общий интерфейс визуала корабля.
##
## Верфь и Rocket работают только с этим типом, поэтому кораблю не важно,
## из скольких спрайтов/частей он собран: сцена-визуал сама решает, что
## показывать. Базовые методы необязательны к переопределению.

var _idle_tween: Tween
var _locked: bool = false


## Мягкое покачивание на витрине верфи. В бою не запускается.
func play_idle() -> void:
	stop_idle()
	_idle_tween = create_tween().set_loops()
	_idle_tween.tween_property(self, "rotation", deg_to_rad(2.2), 1.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(self, "rotation", deg_to_rad(-2.2), 1.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(self, "rotation", 0.0, 1.15) \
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
