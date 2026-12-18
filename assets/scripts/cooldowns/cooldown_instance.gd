extends RefCounted
class_name CooldownInstance

## Отображаемое состояние перезарядки способности: длительность цикла и
## оставшееся время. Таймером владеет сама способность (поведение карточки),
## а сюда она лишь зеркалит remaining и сообщает о перезапуске/готовности.
## Пока remaining > 0, способность перезаряжается; 0 — готова к срабатыванию.

signal restarted
signal ready

var def: CooldownDef
var duration: float = 0.0
var remaining: float = 0.0


func setup(cooldown_def: CooldownDef, cooldown_duration: float) -> void:
	def = cooldown_def
	duration = maxf(cooldown_duration, 0.001)
	remaining = duration


func set_remaining(value: float) -> void:
	var was_ready := is_ready()
	remaining = clampf(value, 0.0, duration)
	if not was_ready and is_ready():
		ready.emit()


## Начать новый цикл перезарядки (способность сработала).
func restart() -> void:
	remaining = duration
	restarted.emit()


func is_ready() -> bool:
	return remaining <= 0.0


## Доля заполненности кольца: 0 — только начали перезарядку, 1 — готово.
func get_progress() -> float:
	if duration <= 0.0:
		return 1.0
	return clampf(1.0 - remaining / duration, 0.0, 1.0)
