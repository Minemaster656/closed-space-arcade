extends CardBehavior

## «Ракеты»: раз в 5 секунд выпускает самонаводящиеся ракеты в количестве,
## равном числу стаков карточки. Верхней границы здесь нет: если позже
## поднять max_stacks у карты, залп сам вырастет. Отдельного кулдауна в HUD
## карточка не регистрирует.

const CARD_ID: StringName = CardIds.ROCKETS
const CYCLE_SECONDS: float = 5.0

@export var missile_scene: PackedScene
## Смещение точки старта залпа относительно центра корабля.
@export var spawn_offset: Vector2 = Vector2(0.0, -18.0)
## Расстояние между ракетами залпа по горизонтали.
@export var lateral_spacing: float = 22.0
## Шаг веера: крайние ракеты залпа отклоняются на slot * этот угол.
@export var fan_step_degrees: float = 10.0

var _time_left: float = CYCLE_SECONDS


func _on_equip() -> void:
	_time_left = CYCLE_SECONDS
	set_process(true)


func _process(delta: float) -> void:
	var ctx := context as RunContext
	if ctx == null:
		return
	var rocket := ctx.rocket
	if rocket == null or not is_instance_valid(rocket) or rocket.is_dead():
		return

	_time_left -= delta
	if _time_left > 0.0:
		return
	_time_left += CYCLE_SECONDS
	if _time_left <= 0.0:
		_time_left = CYCLE_SECONDS

	_launch(ctx, rocket)


func _launch(ctx: RunContext, rocket: Rocket) -> void:
	if missile_scene == null:
		return
	var count := ctx.get_card_count(CARD_ID)
	if count <= 0:
		return
	var world := rocket.get_parent()
	if world == null:
		return

	var center := (float(count) - 1.0) * 0.5
	for i in count:
		var slot := float(i) - center
		var spawn_position := (
			rocket.global_position
			+ spawn_offset
			+ Vector2(slot * lateral_spacing, 0.0)
		)
		var launch_direction := Vector2.UP.rotated(deg_to_rad(slot * fan_step_degrees))
		var missile := missile_scene.instantiate() as HomingMissile
		if missile == null:
			continue
		world.add_child(missile)
		missile.setup(spawn_position, launch_direction, rocket.damage)
