extends GutTest

## Каталоги — единый источник строковых ключей. Здесь проверяем, что
## значения уникальны, непустые и совпадают с ресурсами.

func test_game_groups_are_unique_and_non_empty():
	var seen := {}
	var groups := [
		GameGroups.Group.APP_FRAME,
		GameGroups.Group.GAME_ROOT,
		GameGroups.Group.GAME_VIEWPORT,
		GameGroups.Group.PLAYER,
		GameGroups.Group.PLAYER_BULLET,
		GameGroups.Group.ENEMY,
		GameGroups.Group.ENEMY_BULLET,
		GameGroups.Group.COLLECTABLE,
		GameGroups.Group.DAMAGEABLE,
		GameGroups.Group.COLLISION_DAMAGE,
		GameGroups.Group.ASTEROID,
		GameGroups.Group.SHARD,
		GameGroups.Group.NEBULA,
		GameGroups.Group.LEGO_BREAK,
	]
	for group in groups:
		var group_name := GameGroups.name(group)
		assert_ne(String(group_name), "", "group name is not empty")
		assert_false(seen.has(group_name), "duplicate group name %s" % group_name)
		seen[group_name] = true
	assert_eq(seen.size(), groups.size(), "all group names are distinct")


func test_game_groups_helpers_add_and_remove():
	var node := Node.new()
	add_child_autofree(node)
	assert_false(GameGroups.has(node, GameGroups.Group.PLAYER), "not in group initially")
	GameGroups.add(node, GameGroups.Group.PLAYER)
	assert_true(GameGroups.has(node, GameGroups.Group.PLAYER), "added to group")
	GameGroups.remove(node, GameGroups.Group.PLAYER)
	assert_false(GameGroups.has(node, GameGroups.Group.PLAYER), "removed from group")
	assert_false(GameGroups.has(null, GameGroups.Group.PLAYER), "null has no group")
	GameGroups.add(null, GameGroups.Group.PLAYER)


func test_game_stats_map_to_stable_names():
	assert_eq(GameStats.stat(GameStats.Stat.DAMAGE), &"damage")
	assert_eq(GameStats.stat(GameStats.Stat.SHOOT_COOLDOWN), &"shoot_cooldown")
	assert_eq(GameStats.stat(GameStats.Stat.BULLET_SPEED), &"bullet_speed")
	assert_eq(GameStats.stat(GameStats.Stat.BULLET_PIERCE), &"bullet_pierce")
	assert_eq(GameStats.stat(GameStats.Stat.BULLET_RICOCHET), &"bullet_ricochet")
	assert_eq(GameStats.stat(GameStats.Stat.HP), &"hp")
	assert_eq(GameStats.stat(GameStats.Stat.MOVE_SPEED), &"move_speed")
	assert_eq(GameStats.stat(GameStats.Stat.WORLD_SPEED), &"world_speed")
	assert_eq(GameStats.modifier(GameStats.Modifier.HP), &"hp_multiplier")
	assert_eq(GameStats.modifier(GameStats.Modifier.DAMAGE), &"damage_multiplier")
	assert_eq(GameStats.modifier(GameStats.Modifier.ENEMY_SPAWN), &"enemy_spawn_multiplier")
	assert_eq(GameStats.modifier(GameStats.Modifier.METAL), &"metal_multiplier")
	assert_eq(GameStats.operation(GameStats.Operation.ADD), GameStats.OP_ADD)
	assert_eq(GameStats.operation(GameStats.Operation.MUL), GameStats.OP_MUL)
	assert_eq(GameStats.operation(GameStats.Operation.SET), GameStats.OP_SET)


func test_reward_sources_are_unique_and_non_empty():
	var seen := {}
	var types := [
		RewardSource.Type.NORMAL,
		RewardSource.Type.COMET,
		RewardSource.Type.LOCATION,
	]
	for type in types:
		var source_name := RewardSource.name(type)
		assert_ne(String(source_name), "", "reward source is not empty")
		assert_false(seen.has(source_name), "duplicate reward source %s" % source_name)
		seen[source_name] = true
	assert_eq(RewardSource.name(RewardSource.Type.NORMAL), RewardSource.NORMAL)
	assert_eq(RewardSource.name(RewardSource.Type.COMET), RewardSource.COMET)
	assert_eq(RewardSource.name(RewardSource.Type.LOCATION), RewardSource.LOCATION)


func test_meta_catalog_orders_match_defs():
	assert_eq(MetaCatalog.UPGRADE_ORDER.size(), MetaCatalog.UPGRADE_DEFS.size())
	assert_eq(MetaCatalog.CHALLENGE_ORDER.size(), MetaCatalog.CHALLENGE_DEFS.size())

	var upgrade_seen := {}
	for id in MetaCatalog.UPGRADE_ORDER:
		assert_false(upgrade_seen.has(id), "duplicate upgrade id %s" % id)
		upgrade_seen[id] = true
		var def := MetaCatalog.get_upgrade_def(id)
		assert_not_null(def, "missing upgrade def for %s" % id)
		if def != null:
			assert_eq(def.id, id, "upgrade def id matches catalog key")

	var challenge_seen := {}
	for id in MetaCatalog.CHALLENGE_ORDER:
		assert_false(challenge_seen.has(id), "duplicate challenge id %s" % id)
		challenge_seen[id] = true
		var def := MetaCatalog.get_challenge_def(id)
		assert_not_null(def, "missing challenge def for %s" % id)
		if def != null:
			assert_eq(def.id, id, "challenge def id matches catalog key")

	assert_null(MetaCatalog.get_upgrade_def(&"missing"))
	assert_null(MetaCatalog.get_challenge_def(&"missing"))


func test_card_categories_have_distinct_colors_and_titles():
	var seen_colors := {}
	for category in CardCategory.ALL:
		assert_false(seen_colors.has(CardCategory.color(category)), "duplicate category color for %s" % category)
		seen_colors[CardCategory.color(category)] = true
		assert_false(CardCategory.title_key(category).is_empty(), "category %s has title key" % category)
	assert_eq(CardCategory.normalize(&"unknown"), CardCategory.OTHER, "unknown category falls back to other")
	assert_eq(CardCategory.color(&"unknown"), CardCategory.color(CardCategory.OTHER), "unknown category uses other color")


func test_card_pool_cards_have_known_categories():
	var pool: CardPool = load("res://assets/resources/cards/card_pool.tres")
	assert_not_null(pool, "card pool resource loads")
	var all_cards: Array[CardDef] = []
	all_cards.append_array(pool.cards)
	all_cards.append_array(pool.comet_cards)
	assert_false(all_cards.is_empty(), "card pool is not empty")
	for card in all_cards:
		assert_true(CardCategory.ALL.has(card.category), "card %s has a known category" % card.id)


func test_ricochet_card_is_in_comet_pool_and_stacks_five_times():
	var pool: CardPool = load("res://assets/resources/cards/card_pool.tres")
	assert_not_null(pool, "card pool resource loads")
	var found: CardDef = null
	for card in pool.comet_cards:
		if card != null and card.id == CardIds.RICOCHET:
			found = card
			break
	assert_not_null(found, "ricochet is a comet card")
	if found == null:
		return
	assert_eq(found.max_stacks, 5, "at most five stacks")
	assert_eq(found.modifiers.size(), 1, "one stat modifier")
	if found.modifiers.size() == 1:
		assert_eq(found.modifiers[0].stat, GameStats.stat(GameStats.Stat.BULLET_RICOCHET))
		assert_almost_eq(found.modifiers[0].value, 1.0, 0.001)


func test_card_and_audio_keys_are_unique_and_non_empty():
	var card_seen := {}
	for id in CardIds.ALL:
		assert_ne(String(id), "", "card id is not empty")
		assert_false(card_seen.has(id), "duplicate card id %s" % id)
		card_seen[id] = true

	var sfx_seen := {}
	for key in AudioKeys.SFX:
		assert_ne(String(key), "", "sfx key is not empty")
		assert_false(sfx_seen.has(key), "duplicate sfx key %s" % key)
		sfx_seen[key] = true
	assert_ne(AudioKeys.TRACK_FLY, "", "fly track is not empty")
	assert_ne(AudioKeys.TRACK_PROGRESSION, "", "progression track is not empty")
