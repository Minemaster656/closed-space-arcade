extends GutTest

const StatSheet = preload("res://assets/scripts/run/stat_sheet.gd")
const StatModifier = preload("res://assets/scripts/resources/stat_modifier.gd")

func _new_modifier(stat: StringName, operation: String, value: float) -> StatModifier:
	var m := StatModifier.new()
	m.stat = stat
	m.operation = operation
	m.value = value
	return m

func test_base_value_is_returned():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	assert_eq(sheet.get_value(&"damage"), 10.0, "base damage returned")
	assert_eq(sheet.get_value(&"speed"), 0.0, "unknown stat defaults to 0")
	assert_eq(sheet.get_value(&"speed", 7.5), 7.5, "fallback returned")

func test_add_modifier():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	sheet.add_modifier(_new_modifier(&"damage", "add", 5.0))
	assert_eq(sheet.get_value(&"damage"), 15.0, "add modifier applied")
	# unrelated stat untouched
	sheet.set_base(&"hp", 100.0)
	assert_eq(sheet.get_value(&"hp"), 100.0, "hp untouched by damage modifier")

func test_mul_after_add():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	sheet.add_modifier(_new_modifier(&"damage", "add", 5.0))   # 15
	sheet.add_modifier(_new_modifier(&"damage", "mul", 2.0))   # 30
	assert_eq(sheet.get_value(&"damage"), 30.0, "mul applies after add")

func test_set_overrides():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	sheet.add_modifier(_new_modifier(&"damage", "add", 5.0))   # 15
	sheet.add_modifier(_new_modifier(&"damage", "set", 3.0))   # 3
	assert_eq(sheet.get_value(&"damage"), 3.0, "set overrides previous value")

func test_remove_modifier():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	var mod := _new_modifier(&"damage", "add", 5.0)
	sheet.add_modifier(mod)
	assert_eq(sheet.get_value(&"damage"), 15.0)
	sheet.remove_modifier(mod)
	assert_eq(sheet.get_value(&"damage"), 10.0, "removed modifier reverts to base")

func test_clear_modifiers():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	sheet.add_modifier(_new_modifier(&"damage", "add", 5.0))
	sheet.add_modifier(_new_modifier(&"damage", "mul", 2.0))
	assert_eq(sheet.get_value(&"damage"), 30.0)
	sheet.clear_modifiers()
	assert_eq(sheet.get_value(&"damage"), 10.0, "cleared modifiers revert to base")

func test_null_modifier_ignored():
	var sheet := StatSheet.new()
	sheet.set_base(&"damage", 10.0)
	sheet.add_modifier(null)
	assert_eq(sheet.get_value(&"damage"), 10.0, "null modifier ignored")
	sheet.remove_modifier(null)
	assert_eq(sheet.get_value(&"damage"), 10.0)
