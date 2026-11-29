extends Node

## Временный тест механики щитов. Запуск:
## ROCKET_TEST_NODEATH=1 godot --headless --path . res://test_shield_tmp.tscn

var _failures: int = 0


func _ready() -> void:
	await _run()
	print("RESULT failures=", _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _run() -> void:
	var game: Variant = load("res://assets/scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout

	game.run_context.progression.xp = 0
	game.run_context.progression.xp_to_next = 999999

	_test_resources()
	await _test_shield_generator(game)
	await _test_reflective(game)


func _test_resources() -> void:
	var pool: CardPool = load("res://assets/resources/cards/card_pool.tres")
	var normal_ids: Dictionary = {}
	for c in pool.cards:
		normal_ids[c.id] = true
	var comet_ids: Dictionary = {}
	for c in pool.comet_cards:
		comet_ids[c.id] = true
	_check(normal_ids.has(&"shield_generator"), "shield_generator in normal pool")
	_check(comet_ids.has(&"reflective_shield"), "reflective_shield in comet pool")
	_check(GameState.get_upgrade_def(&"shield_generator") != null, "shield_generator upgrade def exists")
	_check(GameState.get_upgrade_def(&"shield_generator").max_level == 3, "shield_generator meta max 3")

	var shielded: EnemyType = load("res://assets/resources/enemies/shielded_shooter.tres")
	_check(shielded != null, "shielded_shooter loads")
	_check(is_equal_approx(shielded.shield_max_ratio, 0.5), "shielded_shooter max ratio 0.5")
	_check(is_equal_approx(shielded.shield_ratio, 0.5), "shielded_shooter start ratio 0.5")

	var belt: LocationDef = load("res://assets/resources/locations/asteroid_belt.tres")
	var wave0: WaveDef = belt.waves[0]
	_check(wave0.start_pool != null, "asteroid_belt wave0 has start pool")
	if wave0.start_pool != null:
		var rolled := wave0.start_pool.roll()
		var found := false
		for d in rolled:
			if d == shielded:
				found = true
		_check(found, "wave0 start pool spawns shielded_shooter")


func _test_shield_generator(game: Variant) -> void:
	var rocket: Rocket = game.rocket
	rocket.add_shield(-1.0)  # no-op guard
	# Сбрасываем щит в 0.
	while rocket.get_shield() > 0.0:
		rocket._shield.absorb(rocket.get_shield())
	var max_shield := rocket.get_max_shield()
	_check(max_shield > 0.0, "rocket has shield capacity")

	var card: CardDef = load("res://assets/resources/cards/shield_generator.tres")
	_check(game.run_context.apply_card(card), "shield_generator stack 1")
	_check(game.run_context.apply_card(card), "shield_generator stack 2")

	GameState.enemy_destroyed.emit({"enemy": null, "type": null, "type_id": &"", "position": Vector2.ZERO})
	await get_tree().process_frame
	var expected := max_shield * (2.0 * game.run_context.SHIELD_PER_KILL_PER_LEVEL / 100.0)
	_check(absf(rocket.get_shield() - expected) < 0.5, "shield gen gives 2 levels of shield on kill")


func _test_reflective(game: Variant) -> void:
	var rocket: Rocket = game.rocket
	# Убираем стаки генератора, чтобы не мешали.
	game.run_context.card_counts.erase(&"shield_generator")

	var card: CardDef = load("res://assets/resources/cards/reflective_shield.tres")
	_check(game.run_context.apply_card(card), "reflective_shield stack 1")
	var behavior: Node = game.run_context.behavior_root.get_child(0)
	_check(behavior != null, "reflective behavior spawned")
	if behavior == null:
		return
	_check(not rocket.is_shield_reflective(), "not reflective before cycle")

	behavior.set("_cycle_left", 0.0)
	await get_tree().process_frame
	_check(rocket.is_shield_reflective(), "reflective during window")
	_check(rocket.get_shield() > 0.0, "shield filled for reflection")

	behavior.set("_active_left", 0.0)
	await get_tree().process_frame
	_check(not rocket.is_shield_reflective(), "not reflective after window")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)