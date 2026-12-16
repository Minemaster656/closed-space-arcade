extends GutTest

const CardPool = preload("res://assets/scripts/run/card_pool.gd")
const CardDef = preload("res://assets/scripts/resources/card_def.gd")

class FakeContext extends Node:
	var counts: Dictionary = {}
	func get_card_count(id: StringName) -> int:
		return int(counts.get(id, 0))

func _card(id: StringName, weight: float = 1.0, max_stacks: int = 0, unlocked: bool = true, category: StringName = CardCategory.OTHER) -> CardDef:
	var c := CardDef.new()
	c.id = id
	c.weight = weight
	c.max_stacks = max_stacks
	c.unlocked_by_default = unlocked
	c.category = category
	c.repeat_falloff = 1.0
	return c

func test_pick_offers_capped_by_eligible_size():
	var pool := CardPool.new()
	pool.cards = [_card(&"a"), _card(&"b")]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	var offers := pool.pick_offers(5, ctx)
	assert_eq(offers.size(), 2, "capped to eligible card count")

func test_pick_offers_no_duplicates():
	var pool := CardPool.new()
	pool.cards = [_card(&"a"), _card(&"b"), _card(&"c")]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	var offers := pool.pick_offers(10, ctx)
	var ids := []
	for c in offers:
		ids.append(c.id)
	var seen := {}
	for id in ids:
		assert_false(seen.has(id), "duplicate offer %s" % id)
		seen[id] = true

func test_pick_offers_clamps_count():
	var pool := CardPool.new()
	pool.cards = [_card(&"a")]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	assert_eq(pool.pick_offers(-3, ctx).size(), 0, "negative count yields none")
	assert_eq(pool.pick_offers(0, ctx).size(), 0, "zero count yields none")
	assert_eq(pool.pick_offers(100, ctx).size(), 1, "oversized count capped to pool")

func test_max_stacks_excludes_maxed_card():
	var pool := CardPool.new()
	var c := _card(&"stacky", 1.0, 1)
	pool.cards = [c]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	ctx.counts[&"stacky"] = 1
	assert_eq(pool.pick_offers(3, ctx).size(), 0, "maxed stack card excluded")

	# fresh context -> eligible
	ctx.counts.clear()
	assert_eq(pool.pick_offers(3, ctx).size(), 1, "non-maxed stack card eligible")

func test_repeat_falloff_reduces_eligibility_weight():
	var pool := CardPool.new()
	var c := _card(&"a", 10.0)
	c.repeat_falloff = 0.0
	pool.cards = [c]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	# with one stack, weight -> 10 * 0.0^1 = 0 -> not eligible
	ctx.counts[&"a"] = 1
	assert_eq(pool.pick_offers(3, ctx).size(), 0, "zero falloff weight excludes repeated card")

func test_offers_spread_categories_when_possible():
	var pool := CardPool.new()
	pool.cards = [
		_card(&"a1", 1.0, 0, true, CardCategory.ATTACK),
		_card(&"a2", 1.0, 0, true, CardCategory.ATTACK),
		_card(&"d1", 1.0, 0, true, CardCategory.DEFENSE),
		_card(&"u1", 1.0, 0, true, CardCategory.UTILITY),
	]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	for i in 20:
		var offers := pool.pick_offers(3, ctx)
		assert_eq(offers.size(), 3, "all three cards offered")
		var categories := {}
		for card in offers:
			categories[CardCategory.normalize(card.category)] = true
		assert_eq(categories.size(), 3, "three offers use three distinct categories")

func test_offers_repeat_category_only_when_unavoidable():
	var pool := CardPool.new()
	pool.cards = [
		_card(&"a1", 1.0, 0, true, CardCategory.ATTACK),
		_card(&"a2", 1.0, 0, true, CardCategory.ATTACK),
	]
	var ctx := FakeContext.new()
	add_child_autofree(ctx)
	var offers := pool.pick_offers(2, ctx)
	assert_eq(offers.size(), 2, "both cards offered")
	for card in offers:
		assert_eq(CardCategory.normalize(card.category), CardCategory.ATTACK, "duplicate category only when unavoidable")
