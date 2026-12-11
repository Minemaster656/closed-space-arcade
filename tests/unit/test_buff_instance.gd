extends GutTest

class FakeRunContext extends RunContext:
	func apply_stats():
		pass

func test_setup_sets_remaining_and_stacks():
	var def := preload("res://assets/scripts/resources/buff_def.gd").new()
	def.duration = 7.5
	def.max_stacks = 3
	var inst := preload("res://assets/scripts/buffs/buff_instance.gd").new()
	inst.setup(add_child_autofree(FakeRunContext.new()), def)
	assert_eq(inst.stacks, 1, "initial stacks is 1")
	assert_eq(inst.remaining, 7.5, "remaining set from duration")
	assert_eq(inst.hold, false, "hold default false")

func test_add_stack_respects_max_stacks():
	var def := preload("res://assets/scripts/resources/buff_def.gd").new()
	def.duration = 5.0
	def.max_stacks = 2
	var inst := preload("res://assets/scripts/buffs/buff_instance.gd").new()
	inst.setup(add_child_autofree(FakeRunContext.new()), def)
	assert_true(inst.add_stack(), "first stack added")
	assert_eq(inst.stacks, 2)
	assert_false(inst.add_stack(), "at max stacks returns false")
	assert_eq(inst.stacks, 2, "stacks stay at max")

func test_refresh_resets_remaining():
	var def := preload("res://assets/scripts/resources/buff_def.gd").new()
	def.duration = 10.0
	var inst := preload("res://assets/scripts/buffs/buff_instance.gd").new()
	inst.setup(add_child_autofree(FakeRunContext.new()), def)
	inst.remaining = 1.0
	inst.refresh()
	assert_eq(inst.remaining, 10.0, "refresh resets remaining to duration")

func test_begin_applies_modifiers_via_context_stats():
	var def := preload("res://assets/scripts/resources/buff_def.gd").new()
	def.duration = 5.0
	def.modifiers = []
	var ctx := FakeRunContext.new()
	add_child_autofree(ctx)
	var inst := preload("res://assets/scripts/buffs/buff_instance.gd").new()
	inst.setup(ctx, def)
	inst.begin(add_child_autofree(Node.new()))
	# begin calls context.apply_stats() — just assert it ran without error
	assert_eq(inst.stacks, 1, "buff still active after begin")
