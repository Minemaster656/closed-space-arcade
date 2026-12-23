extends GutTest

## Действия выбора карточек: пропуск за процент от опыта уровня и растущая цена реролла.


func _make_flow(level: int) -> RunFlow:
	var progression := RunProgression.new()
	add_child_autofree(progression)
	progression.restore(level, 0)
	var context := RunContext.new()
	add_child_autofree(context)
	context.progression = progression
	var flow := RunFlow.new()
	add_child_autofree(flow)
	flow._context = context
	flow.state = RunFlow.State.REWARD
	return flow


func test_skip_grants_level_xp_percent_and_reroll_cost_grows():
	var flow := _make_flow(2)
	assert_eq(flow.get_skip_graphite(), 2, "skip is 10% of 24 XP needed at level 2")

	var before := GameState.graphite
	flow._on_skip_requested()
	assert_eq(GameState.graphite, before + 2, "skip grants level-scaled graphite")
	GameState.run.set_graphite(before)

	assert_eq(flow.get_reroll_cost(), 2, "first reroll costs 2 golden spheres")
	flow._reroll_count = 1
	assert_eq(flow.get_reroll_cost(), 3, "each reroll adds +1 cost")
	flow._reroll_count = 3
	assert_eq(flow.get_reroll_cost(), 5, "cost keeps growing by 1")


func test_skip_graphite_grows_with_level():
	var low_flow := _make_flow(2)
	var high_flow := _make_flow(8)
	assert_gt(high_flow.get_skip_graphite(), low_flow.get_skip_graphite(), "skip reward grows with level")
	assert_eq(low_flow.get_skip_graphite(), 2, "level 2 gives 10% of 24 XP")
	assert_eq(high_flow.get_skip_graphite(), 15, "level 8 gives 10% of 147 XP")


func test_skip_ignored_outside_reward_state():
	var flow := RunFlow.new()
	add_child_autofree(flow)
	flow.state = RunFlow.State.PLAYING
	var before := GameState.graphite
	flow._on_skip_requested()
	assert_eq(GameState.graphite, before, "skip does nothing outside reward state")
	GameState.run.set_graphite(before)


func test_skip_not_allowed_for_comet_cards():
	var flow := _make_flow(2)
	flow._current_source = RewardSource.COMET
	var before := GameState.graphite
	assert_false(flow.can_skip(), "comet offers cannot be skipped")
	flow._on_skip_requested()
	assert_eq(GameState.graphite, before, "comet skip grants no graphite")
	GameState.run.set_graphite(before)
