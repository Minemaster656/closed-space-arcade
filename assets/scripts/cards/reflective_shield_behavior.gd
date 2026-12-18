extends CardBehavior

## Отражающий щит (карта кометы).
##
## Раз в CYCLE_SECONDS секунд накладывает бафф «отражающий щит» длительностью
## SECONDS_PER_STACK * (число стаков) секунд. Само отражение, фиолетовый цвет
## и полоска в колонке баффов живут в BuffDef/обработчике, а поведение только
## держит цикл в 60 секунд и отдаёт его остаток в колонку перезарядок.
##
## behavior_id задан, поэтому в забеге живёт один экземпляр, а число стаков
## читается из контекста — так карточка масштабируется до 6 стаков.

const CYCLE_SECONDS: float = 60.0
const SECONDS_PER_STACK: float = 5.0
const CARD_ID: StringName = CardIds.REFLECTIVE_SHIELD

@export var buff_def: BuffDef
@export var cooldown_def: CooldownDef

var _cycle_left: float = CYCLE_SECONDS
var _cooldown: CooldownInstance


func _on_equip() -> void:
    var ctx_ref = context
    if is_instance_valid(ctx_ref):
        var ctx := ctx_ref as RunContext
        if ctx != null and ctx.cooldowns != null and cooldown_def != null:
            _cooldown = ctx.cooldowns.register(cooldown_def, CYCLE_SECONDS)
    set_process(true)


func _process(delta: float) -> void:
    var ctx_ref = context
    if not is_instance_valid(ctx_ref):
        return
    var ctx := ctx_ref as RunContext
    if ctx == null:
        return
    var rocket_ref = ctx.rocket
    if not is_instance_valid(rocket_ref):
        return
    var rocket := rocket_ref as Rocket
    if rocket == null or rocket.is_dead():
        return

    _cycle_left -= delta
    if _cooldown != null:
        _cooldown.set_remaining(_cycle_left)
    if _cycle_left <= 0.0:
        _cycle_left = CYCLE_SECONDS
        _activate(ctx)
        if _cooldown != null:
            _cooldown.restart()


func _activate(ctx: RunContext) -> void:
    if buff_def == null:
        return
    var stacks: int = maxi(1, ctx.get_card_count(CARD_ID))
    # Дублируем деф, чтобы выставить длительность под число стаков и не менять
    # общий ресурс: кольцо таймера в колонке баффов считает долю от def.duration.
    var def := buff_def.duplicate() as BuffDef
    def.duration = SECONDS_PER_STACK * float(stacks)
    ctx.apply_buff(def)
