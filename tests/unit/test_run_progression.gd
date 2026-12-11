extends GutTest

const RunProgression = preload("res://assets/scripts/run/run_progression.gd")

func test_xp_curve_grows_with_level():
	var p := RunProgression.new()
	var prev := p._xp_for_level(1)
	for lvl in range(2, 11):
		var cur := p._xp_for_level(lvl)
		assert_gt(cur, prev, "xp for level %d > level %d" % [lvl, lvl - 1])
		prev = cur
	p.free()

func test_initial_state():
	var p := RunProgression.new()
	assert_eq(p.level, 1, "starts at level 1")
	assert_eq(p.xp, 0, "starts with 0 xp")
	assert_eq(p.xp_to_next, 18, "base xp to next is BASE_XP")
	p.free()

func test_add_xp_levels_up_multiple_times():
	var p := RunProgression.new()
	p.add_xp(100)
	assert_gte(p.level, 2, "leveled up after 100 xp")
	assert_lt(p.xp, p.xp_to_next, "remainder carried into next level")
	assert_gte(p.xp_to_next, p._xp_for_level(p.level), "xp_to_next matches curve")
	p.free()

func test_add_xp_ignores_non_positive():
	var p := RunProgression.new()
	var before_level := p.level
	var before_xp := p.xp
	p.add_xp(0)
	p.add_xp(-5)
	assert_eq(p.level, before_level, "level unchanged for non-positive xp")
	assert_eq(p.xp, before_xp, "xp unchanged for non-positive xp")
	p.free()

func test_restore_clamps_values():
	var p := RunProgression.new()
	p.restore(-5, -10)
	assert_eq(p.level, 1, "negative level clamped to 1")
	assert_eq(p.xp, 0, "negative xp clamped to 0")
	p.restore(50, 12345)
	assert_eq(p.level, 50, "restored level")
	assert_eq(p.xp, 12345, "restored xp")
	p.free()
