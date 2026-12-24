extends GutTest

const FireBehaviorScript = preload("res://assets/scripts/cards/damaging_fire_behavior.gd")
const MissileScene = preload("res://assets/prefabs/homing_missile.tscn")
const FireBehaviorScene = preload("res://assets/prefabs/behaviors/damaging_fire_behavior.tscn")
const RocketsBehaviorScene = preload("res://assets/prefabs/behaviors/rockets_behavior.tscn")


func _pool_cards() -> Dictionary:
	var pool: CardPool = load("res://assets/resources/cards/card_pool.tres")
	var result: Dictionary = {}
	for card in pool.cards:
		if card != null:
			result[card.id] = card
	return result


func _comet_ids() -> Dictionary:
	var pool: CardPool = load("res://assets/resources/cards/card_pool.tres")
	var result: Dictionary = {}
	for card in pool.comet_cards:
		if card != null:
			result[card.id] = card
	return result


func test_new_cards_are_in_normal_pool():
	var cards := _pool_cards()
	var comets := _comet_ids()

	assert_true(cards.has(CardIds.DAMAGING_FIRE), "fire is a normal level-up card")
	assert_true(cards.has(CardIds.ROCKETS), "rockets are a normal level-up card")
	assert_false(comets.has(CardIds.DAMAGING_FIRE), "fire is not a comet card")
	assert_false(comets.has(CardIds.ROCKETS), "rockets are not a comet card")

	if cards.has(CardIds.DAMAGING_FIRE):
		assert_eq(cards[CardIds.DAMAGING_FIRE].max_stacks, 5, "fire max stacks")
	if cards.has(CardIds.ROCKETS):
		assert_eq(cards[CardIds.ROCKETS].max_stacks, 3, "rockets max stacks")


func test_behavior_scenes_have_ids_and_payloads():
	var fire := FireBehaviorScene.instantiate() as CardBehavior
	autofree(fire)
	assert_eq(fire.behavior_id, &"damaging_fire")

	var rockets := RocketsBehaviorScene.instantiate() as CardBehavior
	autofree(rockets)
	assert_eq(rockets.behavior_id, &"rockets")
	assert_not_null(rockets.get("missile_scene"), "rockets behavior has missile scene")


func test_fire_tick_damage_grows_with_stacks():
	assert_almost_eq(FireBehaviorScript.get_tick_damage(0), 0.0, 0.0001)
	assert_almost_eq(FireBehaviorScript.get_tick_damage(1), 0.5, 0.0001)
	assert_almost_eq(
		FireBehaviorScript.get_tick_damage(5),
		0.5 * pow(5.0, 1.15),
		0.0001
	)
	assert_gt(
		FireBehaviorScript.get_tick_damage(5),
		0.5 * 5.0,
		"exponent makes five stacks slightly stronger than linear"
	)
	var delta_4_5: float = FireBehaviorScript.get_tick_damage(5) - FireBehaviorScript.get_tick_damage(4)
	var delta_5_6: float = FireBehaviorScript.get_tick_damage(6) - FireBehaviorScript.get_tick_damage(5)
	assert_gt(delta_5_6, delta_4_5, "growth accelerates with stacks")


func test_target_score_prefers_close_fat_and_ahead_targets():
	var near := HomingMissile.target_score(Vector2(0.0, -100.0), 20.0)
	var far := HomingMissile.target_score(Vector2(0.0, -200.0), 20.0)
	assert_gt(near, far, "closer target wins")

	var thin := HomingMissile.target_score(Vector2(0.0, -100.0), 20.0)
	var fat := HomingMissile.target_score(Vector2(0.0, -100.0), 60.0)
	assert_gt(fat, thin, "fatter target wins")

	var ahead := HomingMissile.target_score(Vector2(0.0, -100.0), 20.0)
	var behind := HomingMissile.target_score(Vector2(0.0, 100.0), 20.0)
	assert_gt(ahead, behind, "ahead target has priority")
	assert_gt(behind, 0.0, "behind target is not excluded")


func test_missile_setup_orients_nose_to_direction():
	var missile := MissileScene.instantiate() as HomingMissile
	add_child_autofree(missile)
	missile.setup(Vector2(10.0, 20.0), Vector2.RIGHT, 3.0)

	assert_almost_eq(missile.global_position.x, 10.0, 0.001)
	assert_almost_eq(missile.global_position.y, 20.0, 0.001)
	assert_almost_eq(missile.direction.x, 1.0, 0.001)
	assert_almost_eq(missile.rotation, PI * 0.5, 0.001)
	assert_almost_eq(missile.damage, 3.0, 0.001)


func test_every_ship_visual_has_inactive_fire_cone():
	for path in [
		"res://assets/scenes/ships/rocket_visual.tscn",
		"res://assets/scenes/ships/tin_can_visual.tscn",
	]:
		var visual := (load(path) as PackedScene).instantiate() as ShipVisual
		add_child_autofree(visual)
		var cone := visual.get_fire_cone()
		assert_not_null(cone, "%s must define FireCone" % path)
		if cone != null:
			assert_false(cone.monitoring, "%s cone starts disabled" % path)
