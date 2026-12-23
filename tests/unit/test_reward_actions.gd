extends GutTest

## Действия выбора карточек: пропуск за графит и растущая цена реролла.


func test_skip_grants_graphite_and_reroll_cost_grows():
	var flow := RunFlow.new()
	add_child_autofree(flow)
	flow.state = RunFlow.State.REWARD

	var before := GameState.graphite
	flow._on_skip_requested()
	assert_eq(GameState.graphite, before + RunFlow.SKIP_GRAPHITE, "skip grants graphite")
	GameState.run.set_graphite(before)

	assert_eq(flow.get_reroll_cost(), 2, "first reroll costs 2 golden spheres")
	flow._reroll_count = 1
	assert_eq(flow.get_reroll_cost(), 3, "each reroll adds +1 cost")
	flow._reroll_count = 3
	assert_eq(flow.get_reroll_cost(), 5, "cost keeps growing by 1")


func test_skip_ignored_outside_reward_state():
	var flow := RunFlow.new()
	add_child_autofree(flow)
	flow.state = RunFlow.State.PLAYING
	var before := GameState.graphite
	flow._on_skip_requested()
	assert_eq(GameState.graphite, before, "skip does nothing outside reward state")
	GameState.run.set_graphite(before)


func test_skip_not_allowed_for_comet_cards():
	var flow := RunFlow.new()
	add_child_autofree(flow)
	flow.state = RunFlow.State.REWARD
	flow._current_source = RewardSource.COMET
	var before := GameState.graphite
	assert_false(flow.can_skip(), "comet offers cannot be skipped")
	flow._on_skip_requested()
	assert_eq(GameState.graphite, before, "comet skip grants no graphite")
	GameState.run.set_graphite(before)
