extends GutTest

const StatModifier = preload("res://assets/scripts/resources/stat_modifier.gd")

func test_defaults():
	var m := StatModifier.new()
	assert_eq(m.stat, &"damage", "default stat")
	assert_eq(m.operation, "add", "default operation")
	assert_eq(m.value, 0.0, "default value")

func test_fields_assignable():
	var m := StatModifier.new()
	m.stat = &"move_speed"
	m.operation = "mul"
	m.value = 1.5
	assert_eq(m.stat, &"move_speed")
	assert_eq(m.operation, "mul")
	assert_eq(m.value, 1.5)

func test_operation_enum_values():
	var m := StatModifier.new()
	for op in ["add", "mul", "set"]:
		m.operation = op
		assert_eq(m.operation, op, "operation %s assigned" % op)
