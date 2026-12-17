extends GutTest

## Туманность должна замедлять игрока через Hurtbox корабля и врагов,
## а после вылета держать дебафф/замедление ещё debuff_linger_seconds.

const ROCKET_SCENE: PackedScene = preload("res://assets/prefabs/rocket.tscn")
const NEBULA_SCENE: PackedScene = preload("res://assets/prefabs/nebula.tscn")
const NEBULA_TYPE: NebulaType = preload("res://assets/resources/nebula/nebula.tres")
const SHOOTER_TYPE: EnemyType = preload("res://assets/resources/enemies/shooter.tres")

const TEST_POSITION := Vector2(32.0, 32.0)


func _spawn_rocket_with_context() -> Array:
	var rocket := ROCKET_SCENE.instantiate() as Rocket
	rocket.auto_shoot = false
	add_child_autofree(rocket)
	rocket.global_position = TEST_POSITION

	var game_root := Node.new()
	game_root.name = "TestGameRoot"
	game_root.add_to_group(GameGroups.name(GameGroups.Group.GAME_ROOT))
	add_child_autofree(game_root)
	var context := RunContext.new()
	context.name = "RunContext"
	game_root.add_child(context)
	context.setup(rocket, null, null, null, null)
	await get_tree().physics_frame
	return [rocket, context]


func _spawn_nebula() -> Nebula:
	var nebula := NEBULA_SCENE.instantiate() as Nebula
	add_child_autofree(nebula)
	nebula.setup(NEBULA_TYPE, null, NEBULA_SCENE, TEST_POSITION, Vector2.DOWN, 0.0)
	# В тестовом вьюпорте 64x64 не даём туманности уехать за границы.
	nebula._bounds_timer = 100.0
	return nebula


func test_player_hurtbox_inside_nebula_applies_slow() -> void:
	var pair: Array = await _spawn_rocket_with_context()
	var rocket := pair[0] as Rocket
	var context := pair[1] as RunContext
	var nebula := _spawn_nebula()

	await get_tree().physics_frame
	await get_tree().physics_frame

	assert_true(nebula._player_inside, "Hurtbox корабля под ShipVisual должен находиться туманностью")
	assert_true(context.buffs.has(&"motion_slow"), "дебафф туманности наложен на игрока")
	assert_almost_eq(rocket.move_speed_multiplier, 0.5, 0.001, "скорость игрока уменьшена вдвое")
	var buffs := context.buffs.get_active()
	assert_eq(buffs.size(), 1)
	assert_true(buffs[0].hold, "пока игрок внутри, дебафф удерживается")


func test_player_slow_lingers_after_exit_and_then_ends() -> void:
	var pair: Array = await _spawn_rocket_with_context()
	var rocket := pair[0] as Rocket
	var context := pair[1] as RunContext
	var nebula := _spawn_nebula()

	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(context.buffs.has(&"motion_slow"))

	rocket.global_position = Vector2(300.0, 300.0)
	await get_tree().physics_frame
	await get_tree().physics_frame

	assert_false(nebula._player_inside, "после вылета игрок больше не внутри")
	assert_true(context.buffs.has(&"motion_slow"), "дебафф остаётся на время linger")
	assert_almost_eq(rocket.move_speed_multiplier, 0.5, 0.001, "замедление ещё действует")
	var buffs := context.buffs.get_active()
	assert_eq(buffs.size(), 1)
	assert_false(buffs[0].hold, "удержание снято, пошёл таймер")

	buffs[0].remaining = 0.0
	await get_tree().process_frame
	await get_tree().process_frame

	assert_false(context.buffs.has(&"motion_slow"), "дебафф заканчивается после linger")
	assert_almost_eq(rocket.move_speed_multiplier, 1.0, 0.001, "скорость игрока восстановлена")


func test_enemy_inside_nebula_is_slowed_and_restored() -> void:
	var enemy := (load("res://assets/prefabs/shooter_enemy.tscn") as PackedScene).instantiate() as ShooterEnemy
	add_child_autofree(enemy)
	enemy.setup(SHOOTER_TYPE, enemy.pool_scene, TEST_POSITION, 1.0, 1.0)
	enemy._bounds_timer = 100.0
	var nebula := _spawn_nebula()

	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_almost_eq(enemy._nebula_speed_mult, 0.5, 0.001, "враг замедлен внутри туманности")

	enemy.global_position = Vector2(300.0, 300.0)
	enemy._bounds_timer = 100.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_almost_eq(enemy._nebula_speed_mult, 0.5, 0.001, "замедление врага держится linger")

	nebula._enemy_linger[enemy] = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(enemy._nebula_speed_mult, 1.0, 0.001, "после linger скорость врага восстановлена")
