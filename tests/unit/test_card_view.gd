extends GutTest

const CardViewScene = preload("res://assets/prefabs/card_view.tscn")
const CardDef = preload("res://assets/scripts/resources/card_def.gd")


func _make_view(category: StringName) -> CardView:
	var view := CardViewScene.instantiate() as CardView
	add_child_autofree(view)
	var card := CardDef.new()
	card.id = &"test"
	card.category = category
	view.setup(card)
	return view


func test_setup_applies_category_color_and_label():
	var view := _make_view(CardCategory.ATTACK)
	assert_eq(view._category.text, tr(CardCategory.title_key(CardCategory.ATTACK)).to_upper(), "category label is shown")
	var style := view.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(style, "card has flat normal style")
	var expected := CardCategory.color(CardCategory.ATTACK)
	assert_almost_eq(style.border_color.r, expected.r, 0.001, "border uses category red")
	assert_almost_eq(style.border_color.g, expected.g, 0.001, "border uses category green")
	assert_almost_eq(style.border_color.b, expected.b, 0.001, "border uses category blue")


func test_category_styleboxes_are_not_shared_between_cards():
	var attack := _make_view(CardCategory.ATTACK)
	var defense := _make_view(CardCategory.DEFENSE)
	var attack_style := attack.get_theme_stylebox("normal") as StyleBoxFlat
	var defense_style := defense.get_theme_stylebox("normal") as StyleBoxFlat
	assert_ne(attack_style, defense_style, "each card owns its stylebox copy")
	var attack_color := CardCategory.color(CardCategory.ATTACK)
	var defense_color := CardCategory.color(CardCategory.DEFENSE)
	assert_almost_eq(attack_style.border_color.g, attack_color.g, 0.001, "attack card keeps attack color")
	assert_almost_eq(defense_style.border_color.g, defense_color.g, 0.001, "defense card keeps defense color")


class FakeRunContext:
	extends Node

	func get_card_count(_id: StringName) -> int:
		return 2


func test_setup_formats_next_stack_count_in_description():
	var view := CardViewScene.instantiate() as CardView
	add_child_autofree(view)
	var card := CardDef.new()
	card.id = CardIds.RICOCHET
	card.description_key = "card_ricochet_desc"
	var context := FakeRunContext.new()
	add_child_autofree(context)
	view.setup(card, context)
	assert_eq(view._description.text, tr("card_ricochet_desc") % [3], "description shows the next stack count")


func test_reward_overlay_actions_show_cost_and_skip_reward():
	var overlay := preload("res://assets/prefabs/reward_overlay.tscn").instantiate() as RewardOverlay
	add_child_autofree(overlay)
	overlay.configure_actions(2, true, 5)
	assert_eq(overlay._reroll_label.text, tr("ui_reward_reroll") % 2, "reroll shows count before icon")
	assert_eq(overlay._skip_prefix.text, tr("ui_reward_skip") % 5, "skip shows count before icon")
	assert_eq(overlay._skip_suffix.text, ")", "closing bracket stays after graphite icon")
	assert_eq(overlay._reroll_label.get_index(), 0, "reroll count comes before icon")
	assert_eq(overlay._reroll_icon.get_index(), 1, "golden sphere icon follows reroll count")
	assert_eq(overlay._skip_prefix.get_index(), 0, "skip prefix comes before icon")
	assert_eq(overlay._skip_icon.get_index(), 1, "graphite icon follows skip count")
	assert_eq(overlay._skip_suffix.get_index(), 2, "closing bracket follows graphite icon")
	assert_false(overlay._reroll_button.disabled, "reroll enabled when affordable")
	overlay.configure_actions(3, false, 5)
	assert_true(overlay._reroll_button.disabled, "reroll disabled when not affordable")
	assert_eq(overlay._reroll_label.text, tr("ui_reward_reroll") % 3, "reroll cost updates after price growth")
	overlay.configure_actions(2, true, 5, false)
	assert_false(overlay._skip_button.visible, "skip hidden for comet offers")
	assert_true(overlay._skip_button.disabled, "skip disabled for comet offers")
	var emitted := []
	overlay.skip_requested.connect(func(): emitted.append(true))
	overlay._on_skip_pressed()
	assert_eq(emitted.size(), 0, "hidden skip does not emit skip_requested")
