extends GutTest

const MultishotBehavior = preload("res://assets/scripts/cards/multishot_behavior.gd")
const ShotContext = preload("res://assets/scripts/combat/shot_context.gd")

func _assert_approx(actual: float, expected: float, message: String) -> void:
	assert_true(is_equal_approx(actual, expected), message)

func test_per_bullet_damage_table():
	_assert_approx(MultishotBehavior.per_bullet_damage_multiplier(0), 1.0, "no bullets keeps damage")
	_assert_approx(MultishotBehavior.per_bullet_damage_multiplier(1), 1.0, "one bullet keeps damage")
	_assert_approx(MultishotBehavior.per_bullet_damage_multiplier(2), 0.75, "two bullets: 0.75 each")
	_assert_approx(MultishotBehavior.per_bullet_damage_multiplier(3), 2.0 / 3.0, "three bullets: 0.67 each")
	_assert_approx(MultishotBehavior.per_bullet_damage_multiplier(4), 0.625, "four bullets: 0.625 each")
	_assert_approx(MultishotBehavior.per_bullet_damage_multiplier(5), 0.6, "five bullets: 0.6 each")

func test_total_ceiling_grows_but_stays_below_uncut():
	var previous_total := 1.0
	for count in range(2, 6):
		var total := MultishotBehavior.per_bullet_damage_multiplier(count) * float(count)
		assert_true(total > previous_total, "total ceiling grows with bullet count")
		assert_true(total < float(count), "total ceiling below uncut damage")
		previous_total = total

func test_handler_cuts_damage_per_bullet_but_keeps_other_modifiers():
	var behavior = autofree(MultishotBehavior.new())
	var ctx = autofree(RunContext.new())
	ctx.card_counts[CardIds.MULTISHOT] = 2
	behavior.context = ctx

	var shot = ShotContext.create(Vector2.ZERO, Vector2.UP)
	shot.specs[0].damage_multiplier = 2.0
	shot.specs[0].speed_multiplier = 1.1
	shot.specs[0].pierce_bonus = 1

	behavior._on_shot_requested({"context": shot})

	assert_eq(shot.specs.size(), 3, "two stacks fan out to three bullets")
	var total := 0.0
	for spec in shot.specs:
		_assert_approx(spec.damage_multiplier, 2.0 * 2.0 / 3.0, "each bullet cut by per-bullet multiplier")
		_assert_approx(spec.speed_multiplier, 1.1, "speed modifier untouched")
		assert_eq(spec.pierce_bonus, 1, "pierce modifier untouched")
		total += spec.damage_multiplier
	_assert_approx(total, 4.0, "all bullets hitting deals 2x base damage")

func test_handler_without_stacks_leaves_shot_untouched():
	var behavior = autofree(MultishotBehavior.new())
	var ctx = autofree(RunContext.new())
	behavior.context = ctx

	var shot = ShotContext.create(Vector2.ZERO, Vector2.UP)
	shot.specs[0].damage_multiplier = 2.0

	behavior._on_shot_requested({"context": shot})

	assert_eq(shot.specs.size(), 1, "single bullet stays single")
	_assert_approx(shot.specs[0].damage_multiplier, 2.0, "single bullet keeps full damage")
