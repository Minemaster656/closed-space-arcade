extends CardBehavior

## «Раскалённое пламя»: триггерная зона-конус за кораблём жжёт врагов и
## астероиды раз в 0.5 секунды. Сама геометрия конуса живёт в сцене визуала
## корабля (FireCone), поэтому у каждого скина она своя; поведение только
## включает зону и тикает урон по пересекающимся с ней целям.

const CARD_ID: StringName = CardIds.DAMAGING_FIRE
const TICK_INTERVAL: float = 0.5
## Базовый урон за тик на один стак.
const BASE_DAMAGE_PER_STACK: float = 0.5
## Небольшая степень, чтобы урон рос чуть быстрее линейного с числом стаков.
const STACK_DAMAGE_EXPONENT: float = 1.15

var _cone: Area2D
var _cone_monitoring: bool = false
var _tick_left: float = TICK_INTERVAL


func _on_equip() -> void:
	_tick_left = TICK_INTERVAL
	set_process(true)


## Урон за один тик при заданном числе стаков.
static func get_tick_damage(stacks: int) -> float:
	if stacks <= 0:
		return 0.0
	return BASE_DAMAGE_PER_STACK * pow(float(stacks), STACK_DAMAGE_EXPONENT)


func _process(delta: float) -> void:
	var ctx := context as RunContext
	if ctx == null:
		return
	var rocket := ctx.rocket
	if rocket == null or not is_instance_valid(rocket) or rocket.is_dead():
		_set_cone_monitoring(false)
		return

	var cone := _resolve_cone(rocket)
	_set_cone_monitoring(true)

	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left += TICK_INTERVAL
	if _tick_left <= 0.0:
		_tick_left = TICK_INTERVAL

	_damage_overlaps(ctx, rocket)


func _resolve_cone(rocket: Rocket) -> Area2D:
	var visual := rocket.get_ship_visual()
	var cone: Area2D = visual.get_fire_cone() if visual != null else null
	if cone == _cone:
		return _cone

	if _cone != null and is_instance_valid(_cone) and not _cone.is_queued_for_deletion():
		_cone.monitoring = false
	_cone = cone
	_cone_monitoring = false
	return _cone


func _set_cone_monitoring(enabled: bool) -> void:
	if _cone == null or not is_instance_valid(_cone) or _cone.is_queued_for_deletion():
		_cone_monitoring = false
		return
	if _cone_monitoring == enabled and _cone.monitoring == enabled:
		return
	_cone_monitoring = enabled
	_cone.monitoring = enabled


func _damage_overlaps(ctx: RunContext, rocket: Rocket) -> void:
	if _cone == null or not is_instance_valid(_cone) or not _cone_monitoring:
		return

	var stacks := ctx.get_card_count(CARD_ID)
	if stacks <= 0:
		return
	var amount := get_tick_damage(stacks)
	if amount <= 0.0:
		return

	var seen: Dictionary = {}
	for node in _cone.get_overlapping_areas():
		var target := node as Area2D
		if target == null or not is_instance_valid(target):
			continue
		if seen.has(target):
			continue
		if not _is_fire_target(target, rocket):
			continue
		if not target.has_method("take_damage"):
			continue
		seen[target] = true
		target.take_damage(amount)


func _is_fire_target(target: Area2D, rocket: Rocket) -> bool:
	if target == rocket:
		return false
	if not target.is_in_group(GameGroups.name(GameGroups.Group.DAMAGEABLE)):
		return false
	if target.is_in_group(GameGroups.name(GameGroups.Group.PLAYER)):
		return false
	var is_enemy := target.is_in_group(GameGroups.name(GameGroups.Group.ENEMY))
	var is_asteroid := target.is_in_group(GameGroups.name(GameGroups.Group.ASTEROID))
	if not is_enemy and not is_asteroid:
		return false
	if target.has_method("is_damageable") and not target.is_damageable():
		return false
	if target.has_method("is_dead") and target.is_dead():
		return false
	return true
