extends GutTest

## Перезарядки способностей: состояние для HUD, реестр и привязка
## отражающего щита (его существующий цикл в 60 секунд).

const ROCKET_SCENE: PackedScene = preload("res://assets/prefabs/rocket.tscn")
const BEHAVIOR_SCENE: PackedScene = preload("res://assets/prefabs/behaviors/reflective_shield_behavior.tscn")


func test_instance_tracks_progress_and_emits_ready():
	var def := CooldownDef.new()
	def.id = &"dash"
	var instance := CooldownInstance.new()
	var events: Array[String] = []
	instance.ready.connect(func() -> void: events.append("ready"))
	instance.restarted.connect(func() -> void: events.append("restarted"))
	instance.setup(def, 10.0)

	assert_almost_eq(instance.remaining, 10.0, 0.001)
	assert_almost_eq(instance.get_progress(), 0.0, 0.001)
	assert_false(instance.is_ready())

	instance.set_remaining(2.5)
	assert_almost_eq(instance.get_progress(), 0.75, 0.001)
	assert_false(instance.is_ready())

	instance.set_remaining(0.0)
	assert_true(instance.is_ready())
	assert_almost_eq(instance.get_progress(), 1.0, 0.001)
	assert_eq(events, ["ready"], "ready emitted once on reaching zero")

	instance.set_remaining(-1.0)
	assert_eq(events, ["ready"], "no duplicate ready while already ready")

	instance.restart()
	assert_almost_eq(instance.remaining, 10.0, 0.001)
	assert_eq(events, ["ready", "restarted"])


func test_system_registers_and_reuses_instance_by_id():
	var system := CooldownSystem.new()
	add_child_autofree(system)
	var def := CooldownDef.new()
	def.id = &"dash"
	var registered: Array[CooldownInstance] = []
	system.cooldown_registered.connect(func(i: CooldownInstance) -> void: registered.append(i))

	var instance := system.register(def, 5.0)
	assert_eq(registered.size(), 1)
	assert_true(system.has(&"dash"))
	assert_eq(system.get_instance(&"dash"), instance)
	assert_eq(system.get_active().size(), 1)

	var again := system.register(def, 8.0)
	assert_eq(again, instance, "same id reuses the instance")
	assert_eq(registered.size(), 1, "no duplicate registration")
	assert_almost_eq(instance.duration, 8.0, 0.001)
	assert_almost_eq(instance.remaining, 8.0, 0.001, "repeat register restarts cooldown")


func test_reflective_shield_behavior_mirrors_existing_cycle():
	var rocket := ROCKET_SCENE.instantiate() as Rocket
	rocket.auto_shoot = false
	add_child_autofree(rocket)
	var game_root := Node.new()
	game_root.add_to_group(GameGroups.name(GameGroups.Group.GAME_ROOT))
	add_child_autofree(game_root)
	var context := RunContext.new()
	game_root.add_child(context)
	context.setup(rocket, null, null, null, null)

	var behavior := BEHAVIOR_SCENE.instantiate() as CardBehavior
	context.behavior_root.add_child(behavior)
	behavior.equip(context)

	var cooldown := context.cooldowns.get_instance(&"reflective_shield")
	assert_not_null(cooldown, "behavior registers its cooldown for the HUD")
	assert_almost_eq(cooldown.remaining, 60.0, 0.001)
	assert_false(context.buffs.has(&"reflective_shield"), "buff not applied yet")

	behavior._process(59.0)
	assert_almost_eq(cooldown.remaining, 1.0, 0.001, "HUD mirrors the behavior's timer")
	assert_false(context.buffs.has(&"reflective_shield"))

	behavior._process(1.5)
	assert_true(context.buffs.has(&"reflective_shield"), "buff applied when cycle ends")
	assert_almost_eq(cooldown.remaining, 60.0, 0.001, "cooldown restarts for next cycle")
