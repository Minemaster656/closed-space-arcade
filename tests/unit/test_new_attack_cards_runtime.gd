extends GutTest

## Рантайм-проверки новых карт: FireCone реально ловит Area2D и тикает урон,
## залп ракет не ограничен тройкой и наследует урон пули, ракета бьёт
## астероид двойным уроном.

const ROCKET_SCENE: PackedScene = preload("res://assets/prefabs/rocket.tscn")
const ASTEROID_SCENE: PackedScene = preload("res://assets/prefabs/asteroid.tscn")
const ICE_TYPE: AsteroidType = preload("res://assets/resources/asteroids/ice.tres")
const FIRE_BEHAVIOR_SCENE: PackedScene = preload(
	"res://assets/prefabs/behaviors/damaging_fire_behavior.tscn"
)
const ROCKETS_BEHAVIOR_SCENE: PackedScene = preload(
	"res://assets/prefabs/behaviors/rockets_behavior.tscn"
)
const MISSILE_SCENE: PackedScene = preload("res://assets/prefabs/homing_missile.tscn")
const FireBehaviorScript = preload("res://assets/scripts/cards/damaging_fire_behavior.gd")


class DummyTarget:
	extends Area2D

	var damage_taken: float = 0.0
	var dead: bool = false

	func _init() -> void:
		monitoring = false
		monitorable = true
		add_to_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
		add_to_group(GameGroups.name(GameGroups.Group.ENEMY))
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 12.0
		shape.shape = circle
		add_child(shape)

	func take_damage(amount: float) -> void:
		damage_taken += amount

	func is_damageable() -> bool:
		return not dead

	func is_dead() -> bool:
		return dead

	func get_max_hp() -> float:
		return 100.0


func _make_world() -> Node2D:
	var world := Node2D.new()
	add_child_autofree(world)
	return world


func _make_rocket(world: Node2D) -> Rocket:
	var rocket := ROCKET_SCENE.instantiate() as Rocket
	world.add_child(rocket)
	rocket.auto_shoot = false
	rocket.global_position = Vector2(360.0, 640.0)
	return rocket


func _make_context(rocket: Rocket) -> RunContext:
	var ctx := RunContext.new()
	ctx.rocket = rocket
	return ctx


func test_fire_cone_damages_overlap_on_tick_with_stack_scaling() -> void:
	var world := _make_world()
	var rocket := _make_rocket(world)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var cone := rocket.get_ship_visual().get_fire_cone()
	assert_not_null(cone)
	if cone == null:
		return
	var shape := cone.get_node_or_null("FireShape") as CollisionPolygon2D
	assert_not_null(shape)
	if shape == null:
		return
	var centroid := Vector2.ZERO
	for point in shape.polygon:
		centroid += point
	centroid /= float(shape.polygon.size())

	var target := DummyTarget.new()
	world.add_child(target)
	target.global_position = shape.to_global(centroid)

	var ctx := _make_context(rocket)
	autofree(ctx)
	ctx.card_counts[CardIds.DAMAGING_FIRE] = 2
	var behavior := FIRE_BEHAVIOR_SCENE.instantiate() as CardBehavior
	world.add_child(behavior)
	behavior.equip(ctx)
	behavior.set_process(false)
	behavior._process(0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	behavior._process(0.5)

	assert_almost_eq(
		target.damage_taken,
		FireBehaviorScript.get_tick_damage(2),
		0.001,
		"fire tick applies stack-scaled damage once per overlap"
	)


func test_rockets_launch_one_per_stack_without_upper_clamp() -> void:
	var world := _make_world()
	var rocket := _make_rocket(world)
	await get_tree().physics_frame
	rocket.damage = 4.0
	var ctx := _make_context(rocket)
	autofree(ctx)
	ctx.card_counts[CardIds.ROCKETS] = 5

	var behavior := ROCKETS_BEHAVIOR_SCENE.instantiate() as CardBehavior
	world.add_child(behavior)
	behavior.equip(ctx)
	behavior.set_process(false)
	behavior._process(5.1)

	var missiles: Array[HomingMissile] = []
	for child in world.get_children():
		if child is HomingMissile:
			missiles.append(child as HomingMissile)
	assert_eq(missiles.size(), 5, "five stacks launch five missiles even above old cap")
	for missile in missiles:
		assert_almost_eq(missile.damage, 4.0, 0.001, "missile inherits rocket damage")
		missile.set_physics_process(false)


func test_rockets_do_not_launch_before_five_seconds() -> void:
	var world := _make_world()
	var rocket := _make_rocket(world)
	await get_tree().physics_frame
	var ctx := _make_context(rocket)
	autofree(ctx)
	ctx.card_counts[CardIds.ROCKETS] = 2

	var behavior := ROCKETS_BEHAVIOR_SCENE.instantiate() as CardBehavior
	world.add_child(behavior)
	behavior.equip(ctx)
	behavior.set_process(false)
	behavior._process(4.9)

	for child in world.get_children():
		assert_false(child is HomingMissile, "no missiles before the 5s cycle")


func test_missile_deals_double_damage_to_asteroid() -> void:
	var world := _make_world()
	var asteroid := ASTEROID_SCENE.instantiate() as Asteroid
	world.add_child(asteroid)
	asteroid.setup(ICE_TYPE, null, null, Vector2(360.0, 500.0), Vector2.DOWN, 0.0, 100.0)
	var hp_before := asteroid._hp
	assert_almost_eq(hp_before, 100.0, 0.001, "asteroid test setup starts at 100 hp")

	var missile := MISSILE_SCENE.instantiate() as HomingMissile
	world.add_child(missile)
	missile.setup(Vector2(360.0, 600.0), Vector2.UP, 3.0)
	missile.set_physics_process(false)
	missile._on_area_entered(asteroid)

	assert_almost_eq(asteroid._hp, hp_before - 6.0, 0.001, "asteroid takes x2 missile damage")
	assert_true(missile._disposed, "missile is consumed on hit")


func test_missile_deals_base_damage_to_non_asteroid() -> void:
	var world := _make_world()
	var target := DummyTarget.new()
	world.add_child(target)
	target.global_position = Vector2(360.0, 500.0)

	var missile := MISSILE_SCENE.instantiate() as HomingMissile
	world.add_child(missile)
	missile.setup(Vector2(360.0, 600.0), Vector2.UP, 3.0)
	missile.set_physics_process(false)
	missile._on_area_entered(target)

	assert_almost_eq(target.damage_taken, 3.0, 0.001, "enemy takes normal missile damage")
	assert_true(missile._disposed, "missile is consumed on hit")
