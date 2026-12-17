extends GutTest

## Структуры спавна: SpawnGroup, загрузка сцен, множители и прижатие к экрану.

const ORBIT_LOCATION: LocationDef = preload("res://assets/resources/locations/orbit.tres")
const BELT_LOCATION: LocationDef = preload("res://assets/resources/locations/asteroid_belt.tres")
const ORBIT_GROUP: SpawnGroup = preload("res://assets/resources/spawn_groups/orbit_normal.tres")
const BELT_GROUP: SpawnGroup = preload("res://assets/resources/spawn_groups/asteroid_belt_normal.tres")
const LARGE_ASTEROID: AsteroidType = preload("res://assets/resources/asteroids/large.tres")
const MEDIUM_ASTEROID: AsteroidType = preload("res://assets/resources/asteroids/medium.tres")
const ENEMY_BEHIND_LARGE: PackedScene = preload("res://assets/scenes/spawn/structures/enemy_behind_large.tscn")
const WALL_WINDOW_1_CENTER: PackedScene = preload("res://assets/scenes/spawn/structures/wall_window_1_center.tscn")


func test_spawn_groups_contain_only_normal_spawn_types() -> void:
	for group in [ORBIT_GROUP, BELT_GROUP]:
		assert_gt(group.variants.size(), 0, "группа не пустая")
		for variant in group.variants:
			assert_not_null(variant)
			assert_not_null(variant.definition)
			assert_true(
				variant.definition is AsteroidType or variant.definition is EnemyType,
				"в SpawnGroup только астероиды/враги, без структур"
			)
			assert_gt(variant.weight, 0.0)


func test_spawn_group_pick_ignores_zero_weight_and_resolves() -> void:
	var group := SpawnGroup.new()
	var skipped := SpawnVariant.new()
	skipped.definition = LARGE_ASTEROID
	skipped.weight = 0.0
	var picked := SpawnVariant.new()
	picked.definition = MEDIUM_ASTEROID
	picked.weight = 1.0
	group.variants = [skipped, picked]

	for i in 20:
		assert_eq(group.pick(), MEDIUM_ASTEROID)
		assert_true(SpawnUtil.resolve_definition(group) is AsteroidType)
	assert_null(SpawnGroup.new().pick(), "пустая группа возвращает null")


func test_location_structures_are_wired_into_expected_waves() -> void:
	# orbit: Wave1 и Wave2; asteroid_belt: все волны.
	_assert_wave_has_structures(ORBIT_LOCATION, 1)
	_assert_wave_has_structures(ORBIT_LOCATION, 2)
	for wave_index in BELT_LOCATION.waves.size():
		_assert_wave_has_structures(BELT_LOCATION, wave_index)


func _assert_wave_has_structures(location: LocationDef, wave_index: int) -> void:
	var wave := location.waves[wave_index]
	var structure_count := 0
	for entry in wave.entries:
		if entry != null and entry.spawn is PackedScene:
			structure_count += 1
	assert_gt(structure_count, 0, "в волне %s[%d] есть структуры" % [location.id, wave_index])
	var total_weight := 0.0
	for entry in wave.entries:
		total_weight += maxf(0.0, entry.weight)
	assert_lt(structure_count, wave.entries.size(), "кроме структур в волне остаются обычные записи")
	assert_gt(total_weight, 0.0)


func test_structure_scenes_have_spawn_nodes_and_groups() -> void:
	var seen := {}
	for location in [ORBIT_LOCATION, BELT_LOCATION]:
		for wave in location.waves:
			for entry in wave.entries:
				if entry == null or not (entry.spawn is PackedScene):
					continue
				var packed := entry.spawn as PackedScene
				if seen.has(packed.resource_path):
					continue
				seen[packed.resource_path] = true
				var structure := packed.instantiate() as SpawnStructure
				assert_not_null(structure, "%s — SpawnStructure в корне" % packed.resource_path)
				if structure == null:
					continue
				assert_gt(structure.half_width, 0.0, "%s ограничивает ширину" % packed.resource_path)
				var spawn_nodes := 0
				for child in structure.get_children():
					if child is SpawnNode:
						spawn_nodes += 1
						var node := child as SpawnNode
						assert_true(
							node.definition != null or not node.variants.is_empty(),
							"%s: у SpawnNode задан definition/variants" % packed.resource_path
						)
				assert_gt(spawn_nodes, 0, "%s содержит SpawnNode" % packed.resource_path)
				structure.free()


func test_structure_propagates_multipliers_and_centers_wide_formation() -> void:
	var root := Node.new()
	root.name = "TestGameRoot"
	root.add_to_group(GameGroups.name(GameGroups.Group.GAME_ROOT))
	add_child_autofree(root)
	var managers := Node.new()
	managers.name = "Managers"
	root.add_child(managers)

	var asteroid_pool := AsteroidPool.new()
	asteroid_pool.name = "AsteroidPool"
	asteroid_pool.default_scene = preload("res://assets/prefabs/asteroid.tscn")
	asteroid_pool.prewarm_per_scene = 4
	managers.add_child(asteroid_pool)

	var enemy_pool := EnemyPool.new()
	enemy_pool.name = "EnemyPool"
	enemy_pool.default_scene = preload("res://assets/prefabs/shooter_enemy.tscn")
	enemy_pool.prewarm_per_scene = 2
	managers.add_child(enemy_pool)

	var structure := ENEMY_BEHIND_LARGE.instantiate() as SpawnStructure
	root.add_child(structure)
	structure.spawn(Vector2(120.0, -50.0), 2.5, 3.25)

	assert_eq(asteroid_pool.active_count, 1)
	assert_eq(enemy_pool.active_count(), 1)
	var asteroid := asteroid_pool._active[0]
	var enemy := enemy_pool._active[0]
	assert_almost_eq(asteroid._hp_multiplier, 2.5, 0.001)
	assert_almost_eq(asteroid._damage_multiplier, 3.25, 0.001)
	assert_almost_eq(enemy._hp_multiplier, 2.5, 0.001)
	assert_almost_eq(enemy._damage_multiplier, 3.25, 0.001)

	var wide := WALL_WINDOW_1_CENTER.instantiate() as SpawnStructure
	root.add_child(wide)
	wide.spawn(Vector2(-1000.0, -50.0), 1.0, 1.0)
	var rect := Utils.get_visible_world_rect()
	var min_x := rect.position.x + wide.screen_padding + wide.half_width
	var max_x := rect.end.x - wide.screen_padding - wide.half_width
	var expected_x := (rect.position.x + rect.end.x) * 0.5
	if min_x <= max_x:
		expected_x = clampf(-1000.0, min_x, max_x)
	assert_almost_eq(wide.global_position.x, expected_x, 0.01)
