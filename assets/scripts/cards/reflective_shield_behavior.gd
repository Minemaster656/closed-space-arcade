extends CardBehavior

## Отражающий щит (карта кометы).
##
## Раз в CYCLE_SECONDS секунд щит игрока становится фиолетовым и отражает
## снаряды в течение SECONDS_PER_STACK * (число стаков) секунд. Отражённая
## пуля меняет команду на игровую и летит обратно во врагов.
##
## behavior_id задан, поэтому в забеге живёт один экземпляр, а число стаков
## читается из контекста — так карточка масштабируется до 6 стаков.

const CYCLE_SECONDS: float = 60.0
const SECONDS_PER_STACK: float = 5.0
const CARD_ID: StringName = &"reflective_shield"

var _cycle_left: float = CYCLE_SECONDS
var _active_left: float = 0.0
var _active: bool = false


func _on_equip() -> void:
	set_process(true)


func _process(delta: float) -> void:
	var ctx := context as RunContext
	if ctx == null:
		return
	var rocket := ctx.rocket as Rocket
	if rocket == null or rocket.is_dead():
		return

	if _active:
		_active_left -= delta
		# Держим щит полным на всё окно отражения: иначе запас щита
		# колеблется у нуля, и свечение/полоска начинают мерцать.
		if rocket.get_shield() < rocket.get_max_shield():
			rocket.add_shield(rocket.get_max_shield())
		if _active_left <= 0.0:
			_set_reflective(rocket, false)

	_cycle_left -= delta
	if _cycle_left <= 0.0:
		_cycle_left = CYCLE_SECONDS
		_activate(rocket, ctx)


func _activate(rocket: Rocket, ctx: RunContext) -> void:
	var stacks: int = maxi(1, ctx.get_card_count(CARD_ID))
	_active = true
	_active_left = SECONDS_PER_STACK * float(stacks)
	# Без запаса щита отражать нечем — заполняем его на время отражения.
	if rocket.get_shield() <= 1.0:
		rocket.add_shield(rocket.get_max_shield())
	_set_reflective(rocket, true)


func _set_reflective(rocket: Rocket, value: bool) -> void:
	rocket.set_shield_reflective(value)
	if not value:
		_active = false