extends CardBehavior

## Отражающий щит (карта кометы).
##
## Раз в CYCLE_SECONDS секунд накладывает бафф «отражающий щит» длительностью
## SECONDS_PER_STACK * (число стаков) секунд. Само отражение, фиолетовый цвет
## и полоска в колонке баффов живут в BuffDef/обработчике, а поведение только
## держит цикл в 60 секунд.
##
## behavior_id задан, поэтому в забеге живёт один экземпляр, а число стаков
## читается из контекста — так карточка масштабируется до 6 стаков.

const CYCLE_SECONDS: float = 60.0
const SECONDS_PER_STACK: float = 5.0
const CARD_ID: StringName = &"reflective_shield"

@export var buff_def: BuffDef

var _cycle_left: float = CYCLE_SECONDS


func _on_equip() -> void:
	set_process(true)


func _process(delta: float) -> void:
	var ctx := context as RunContext
	if ctx == null:
		return
	var rocket := ctx.rocket as Rocket
	if rocket == null or rocket.is_dead():
		return

	_cycle_left -= delta
	if _cycle_left <= 0.0:
		_cycle_left = CYCLE_SECONDS
		_activate(ctx)


func _activate(ctx: RunContext) -> void:
	if buff_def == null:
		return
	var stacks: int = maxi(1, ctx.get_card_count(CARD_ID))
	# Дублируем деф, чтобы выставить длительность под число стаков и не менять
	# общий ресурс: кольцо таймера в колонке баффов считает долю от def.duration.
	var def := buff_def.duplicate() as BuffDef
	def.duration = SECONDS_PER_STACK * float(stacks)
	ctx.apply_buff(def)