extends GutTest

## Разблокировки: условия из кода, счётчики в сохранении и покупка корабля.

func _new_progress() -> PlayerProgress:
	var progress := PlayerProgress.new()
	add_child_autofree(progress)
	return progress


func _new_service(progress: PlayerProgress) -> UnlockService:
	var service := UnlockService.new()
	add_child_autofree(service)
	service.setup(progress)
	return service


func test_rocket_unlock_def_matches_requirements():
	var def := UnlockCatalog.get_def(UnlockCatalog.UNLOCK_SHIP_ROCKET)
	assert_not_null(def, "rocket unlock definition exists")
	assert_eq(def.id, &"ship.rocket")
	assert_eq(def.cost_metal, 100, "rocket costs 100 metal")
	assert_eq(UnlockCatalog.get_ship_unlock_id(&"rocket"), &"ship.rocket")
	assert_eq(UnlockCatalog.STAT_LOCATION_ASTEROID_BELT_VISITED, &"location.asteroids_belt.visited")
	assert_eq(UnlockCatalog.UNLOCK_SHIP_ROCKET_SAVE_KEY, "s.r", "short save code is stable")
	assert_eq(UnlockCatalog.STAT_LOCATION_ASTEROID_BELT_VISITED_SAVE_KEY, "lc.ab.v", "short stat code is stable")


func _asteroid_belt() -> LocationDef:
	return load("res://assets/resources/locations/asteroid_belt.tres") as LocationDef


func test_rocket_requires_asteroid_belt_visit_and_metal():
	var progress := _new_progress()
	var service := _new_service(progress)
	var belt := _asteroid_belt()
	progress.add_metal(100)

	assert_false(service.is_available(UnlockCatalog.UNLOCK_SHIP_ROCKET), "locked before visiting belt")
	assert_false(service.can_purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_false(service.purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_eq(progress.metal, 100, "failed purchase does not spend metal")

	assert_eq(belt.get_visit_stat_key(), &"location.asteroids_belt.visited")
	service.visit_location(belt)
	assert_eq(service.get_stat(&"location.asteroids_belt.visited"), 1.0)
	service.refresh()
	assert_true(service.is_available(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_false(service.is_unlocked(UnlockCatalog.UNLOCK_SHIP_ROCKET), "paid unlock waits for purchase")

	progress.spend_metal(1)
	service.refresh()
	assert_eq(progress.metal, 99)
	assert_false(service.can_purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET), "not enough metal")
	assert_false(service.purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_eq(progress.metal, 99)

	progress.add_metal(1)
	assert_true(service.can_purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_true(service.purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_eq(progress.metal, 0, "purchase spends 100 metal")
	assert_true(service.is_unlocked(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_false(service.is_available(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_false(service.purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET), "already unlocked")


func test_unlock_save_roundtrip_is_minified_and_reads_legacy_names():
	var progress := _new_progress()
	var service := _new_service(progress)
	progress.add_metal(100)
	service.visit_location(_asteroid_belt())
	service.refresh()
	assert_true(service.purchase(UnlockCatalog.UNLOCK_SHIP_ROCKET))

	var data := service.to_save_data()
	assert_eq(
		data.get("unlocks", []),
		[UnlockCatalog.UNLOCK_SHIP_ROCKET_SAVE_KEY],
		"save uses short unlock code instead of full id"
	)
	var stats: Dictionary = data.get("unlocks_progress", {})
	assert_true(
		stats.has(UnlockCatalog.STAT_LOCATION_ASTEROID_BELT_VISITED_SAVE_KEY),
		"save uses short progress key"
	)
	assert_false(
		stats.has(String(UnlockCatalog.STAT_LOCATION_ASTEROID_BELT_VISITED)),
		"full progress key is not written to save"
	)
	assert_eq(
		int(stats.get(UnlockCatalog.STAT_LOCATION_ASTEROID_BELT_VISITED_SAVE_KEY, 0)),
		1
	)

	var restored_progress := _new_progress()
	var restored := _new_service(restored_progress)
	restored.apply_save_data(data)
	assert_true(restored.is_unlocked(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_eq(restored.get_stat(&"location.asteroids_belt.visited"), 1.0)

	restored.apply_save_data({
		"unlocks": ["ship.rocket", "", 42],
		"unlocks_progress": {"location.asteroids_belt.visited": 1, "bad": "x", "neg": -5},
	})
	assert_true(restored.is_unlocked(UnlockCatalog.UNLOCK_SHIP_ROCKET), "legacy full unlock id loads")
	assert_eq(
		restored.get_stat(&"location.asteroids_belt.visited"),
		1.0,
		"legacy full progress key loads"
	)
	assert_eq(restored.get_stat(&"bad"), 0.0, "non-numeric stats ignored")
	assert_eq(restored.get_stat(&"neg"), 0.0, "non-positive stats ignored")

	restored.apply_save_data({
		"unlocks": [UnlockCatalog.UNLOCK_SHIP_ROCKET_SAVE_KEY],
		"unlocks_progress": {UnlockCatalog.STAT_LOCATION_ASTEROID_BELT_VISITED_SAVE_KEY: 1},
	})
	assert_true(restored.is_unlocked(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_eq(restored.get_stat(&"location.asteroids_belt.visited"), 1.0)

	restored.reset_state()
	assert_false(restored.is_unlocked(UnlockCatalog.UNLOCK_SHIP_ROCKET))
	assert_eq(restored.get_stat(&"location.asteroids_belt.visited"), 0.0)


func test_grant_and_auto_free_unlock():
	var progress := _new_progress()
	var service := _new_service(progress)
	assert_true(service.grant(&"custom.reward"))
	assert_true(service.is_unlocked(&"custom.reward"))
	assert_false(service.grant(&"custom.reward"), "grant is idempotent")
	assert_false(service.grant(&""), "empty id rejected")
