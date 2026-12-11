extends GutTest

const ShotSpec = preload("res://assets/scripts/combat/shot_spec.gd")
const ShotContext = preload("res://assets/scripts/combat/shot_context.gd")

func test_spec_defaults():
	var spec := ShotSpec.new()
	assert_eq(spec.direction, Vector2.UP, "default direction up")
	assert_eq(spec.position_offset, Vector2.ZERO, "default offset zero")
	assert_eq(spec.damage_multiplier, 1.0, "default damage multiplier")
	assert_eq(spec.speed_multiplier, 1.0, "default speed multiplier")
	assert_eq(spec.pierce_bonus, 0, "default pierce bonus")

func test_create_normalizes_direction():
	var spec := ShotSpec.create(Vector2(3, 4))
	assert_true(spec.direction.is_equal_approx(Vector2(3, 4).normalized()), "direction normalized")
	assert_eq(spec.direction.length(), 1.0, "direction is unit length")

func test_context_create_adds_default_spec():
	var ctx := ShotContext.create(Vector2(10, 20), Vector2(1, 0))
	assert_eq(ctx.origin, Vector2(10, 20), "origin set")
	assert_true(ctx.direction.is_equal_approx(Vector2.RIGHT), "direction normalized")
	assert_eq(ctx.specs.size(), 1, "one default spec added")
	assert_true(ctx.specs[0].direction.is_equal_approx(Vector2.RIGHT), "default spec direction matches")

func test_add_spec_appends_and_normalizes():
	var ctx := ShotContext.create(Vector2.ZERO, Vector2.UP)
	assert_eq(ctx.specs.size(), 1)
	var spec := ShotSpec.create(Vector2(1, 1))
	ctx.add_spec(spec)
	assert_eq(ctx.specs.size(), 2, "spec appended")
	assert_true(ctx.specs[1].direction.is_equal_approx(Vector2(1, 1).normalized()), "added spec direction normalized")

func test_add_spec_ignores_null():
	var ctx := ShotContext.create(Vector2.ZERO, Vector2.UP)
	ctx.add_spec(null)
	assert_eq(ctx.specs.size(), 1, "null spec not appended")
