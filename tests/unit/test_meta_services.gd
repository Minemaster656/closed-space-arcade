extends GutTest

## Сервисы метапрогресса и снимка забега: сохранение/восстановление,
## команды и блокировки на время незавершённого забега.

func _new_progress() -> PlayerProgress:
	var progress := PlayerProgress.new()
	add_child_autofree(progress)
	return progress


func _new_challenges() -> ChallengeSelection:
	var challenges := ChallengeSelection.new()
	add_child_autofree(challenges)
	return challenges


func _new_runs() -> RunSnapshotStore:
	var runs := RunSnapshotStore.new()
	add_child_autofree(runs)
	return runs


func _new_service(progress: PlayerProgress, challenges: ChallengeSelection, runs: RunSnapshotStore, reset_save: Callable = Callable(), unlocks: UnlockService = null) -> MetaProgressionService:
	var service := MetaProgressionService.new()
	add_child_autofree(service)
	service.setup(progress, challenges, runs, reset_save, unlocks)
	return service


func test_player_progress_roundtrip():
	var progress := _new_progress()
	progress.set_run_metal_multiplier(2.0)
	progress.add_metal(5)
	assert_eq(progress.metal, 10, "run multiplier applies to metal")
	progress.add_metal(3)
	assert_eq(progress.metal, 16, "fractional metal accumulates")
	progress.submit_distance(120.5)
	progress.add_metal(500)
	progress.add_golden_spheres(50)
	var metal_before_buy := progress.metal
	assert_true(progress.buy_upgrade_point(), "first point is affordable")
	assert_true(progress.buy_upgrade_point(), "second point is affordable")
	assert_eq(progress.metal, metal_before_buy, "points are bought with golden spheres, not metal")
	assert_eq(progress.upgrade_points, 2)
	assert_true(progress.allocate_upgrade_point(MetaCatalog.UPGRADE_DAMAGE))
	assert_true(progress.allocate_upgrade_point(MetaCatalog.UPGRADE_FIRE_RATE))
	assert_eq(progress.upgrade_points, 0)
	progress.unlock_card(CardIds.LASER)

	var data := progress.to_save_data()
	var restored := _new_progress()
	restored.apply_save_data(data)

	assert_eq(restored.metal, progress.metal)
	assert_eq(restored.golden_spheres, progress.golden_spheres, "golden spheres roundtrip")
	assert_eq(restored.record_distance, 120.5)
	assert_eq(restored.record_metal, progress.record_metal)
	assert_eq(restored.get_upgrade_level(MetaCatalog.UPGRADE_DAMAGE), 1)
	assert_eq(restored.get_upgrade_level(MetaCatalog.UPGRADE_FIRE_RATE), 1)
	assert_eq(restored.get_points_purchased(), 2)
	assert_true(restored.is_card_unlocked(CardIds.LASER))


func test_player_progress_deallocate_and_reset_keeps_audio():
	var progress := _new_progress()
	progress.add_golden_spheres(50)
	assert_true(progress.buy_upgrade_point())
	assert_true(progress.allocate_upgrade_point(MetaCatalog.UPGRADE_DAMAGE))
	assert_eq(progress.get_upgrade_level(MetaCatalog.UPGRADE_DAMAGE), 1)
	assert_true(progress.deallocate_upgrade_point(MetaCatalog.UPGRADE_DAMAGE))
	assert_eq(progress.get_upgrade_level(MetaCatalog.UPGRADE_DAMAGE), 0)
	assert_eq(progress.upgrade_points, 1)

	progress.set_music_muted(true)
	progress.set_sfx_muted(true)
	progress.reset_state()
	assert_eq(progress.metal, 0)
	assert_eq(progress.golden_spheres, 0)
	assert_eq(progress.upgrade_points, 0)
	assert_eq(progress.record_distance, 0.0)
	assert_true(progress.music_muted, "audio setting survives reset")
	assert_true(progress.sfx_muted, "audio setting survives reset")


func test_player_progress_selected_ship_roundtrip():
	var progress := _new_progress()
	assert_false(progress.set_selected_ship(&""), "empty ship id rejected")
	assert_true(progress.set_selected_ship(&"tin_can"))
	assert_false(progress.set_selected_ship(&"tin_can"), "same ship is not re-saved")

	var data := progress.to_save_data()
	assert_eq(String(data.get("selected_ship", "")), "tin_can")
	var restored := _new_progress()
	restored.apply_save_data(data)
	assert_eq(restored.selected_ship, &"tin_can")

	restored.reset_state()
	assert_eq(restored.selected_ship, &"", "reset clears ship selection")


func test_challenge_selection_roundtrip_filters_unknown():
	var challenges := _new_challenges()
	assert_true(challenges.toggle(MetaCatalog.CHALLENGE_LOW_HP, true))
	assert_true(challenges.toggle(MetaCatalog.CHALLENGE_MORE_ENEMIES, true))
	assert_false(challenges.toggle(&"unknown", true), "unknown challenge rejected")
	assert_eq(challenges.get_active_count(), 2)

	var data := challenges.to_save_data()
	challenges.reset_state()
	assert_eq(challenges.get_active_count(), 0)
	challenges.apply_save_data(data)
	assert_eq(challenges.get_active_count(), 2)
	assert_true(challenges.is_challenge_active(MetaCatalog.CHALLENGE_LOW_HP))

	challenges.apply_save_data({"active_challenges": ["low_hp", "bogus", "low_hp"]})
	assert_eq(challenges.get_active_count(), 1, "unknown and duplicate ids filtered")
	assert_true(challenges.is_challenge_active(MetaCatalog.CHALLENGE_LOW_HP))


func test_run_snapshot_store_isolates_data():
	var runs := _new_runs()
	assert_false(runs.has_run())
	var source := {"distance": 10.0, "rocket": {"hp": 5.0}}
	runs.set_snapshot(source)
	source["distance"] = 99.0
	assert_eq(float(runs.get_snapshot()["distance"]), 10.0, "input copied on write")

	var snapshot := runs.get_snapshot()
	snapshot["distance"] = 77.0
	assert_eq(float(runs.get_snapshot()["distance"]), 10.0, "output copied on read")
	assert_eq(float(runs.to_save_data()["run"]["distance"]), 10.0)

	runs.clear_snapshot(false)
	assert_false(runs.has_run())
	runs.apply_save_data({"run": {"distance": 42.0}})
	assert_true(runs.has_run())
	assert_eq(float(runs.get_snapshot()["distance"]), 42.0)
	runs.apply_save_data({"run": "not a dictionary"})
	assert_false(runs.has_run(), "invalid run data cleared")


func test_meta_service_commands_and_run_locks():
	var progress := _new_progress()
	var challenges := _new_challenges()
	var runs := _new_runs()
	var reset_calls := [0]
	var service := _new_service(progress, challenges, runs, func() -> void: reset_calls[0] += 1)

	progress.add_metal(1000)
	assert_eq(service.metal, 1000)
	progress.add_golden_spheres(100)
	assert_eq(service.golden_spheres, 100)
	assert_true(service.buy_point())
	assert_eq(service.upgrade_points, 1)
	assert_true(service.unlock_upgrade(MetaCatalog.UPGRADE_DAMAGE))
	assert_eq(service.get_upgrade_level(MetaCatalog.UPGRADE_DAMAGE), 1)
	assert_false(service.unlock_upgrade(MetaCatalog.UPGRADE_FIRE_RATE), "no free points left")

	assert_true(service.can_change_challenges())
	runs.set_snapshot({"distance": 1.0})
	assert_false(service.can_change_challenges(), "run locks challenge changes")
	assert_false(service.toggle_challenge(MetaCatalog.CHALLENGE_LOW_HP, true))
	assert_false(service.lock_upgrade(MetaCatalog.UPGRADE_CHALLENGES))

	service.destroy_run()
	assert_false(runs.has_run())
	assert_true(service.can_change_challenges(), "run destroyed unlocks challenges")
	assert_true(service.toggle_challenge(MetaCatalog.CHALLENGE_LOW_HP, true))
	assert_true(service.is_challenge_active(MetaCatalog.CHALLENGE_LOW_HP))

	service.reset_progress()
	assert_eq(reset_calls[0], 1, "reset delegates to save reset callback")


func test_meta_service_forwards_signals():
	var progress := _new_progress()
	var challenges := _new_challenges()
	var runs := _new_runs()
	var service := _new_service(progress, challenges, runs)

	var metal_events: Array[int] = []
	var challenge_events := [0]
	var run_events := [0]
	service.metal_changed.connect(func(value: int) -> void: metal_events.append(value))
	service.challenges_changed.connect(func() -> void: challenge_events[0] += 1)
	service.run_changed.connect(func() -> void: run_events[0] += 1)

	progress.add_metal(7)
	assert_eq(metal_events, [7])
	challenges.toggle(MetaCatalog.CHALLENGE_LOW_DAMAGE, true)
	assert_eq(challenge_events[0], 1)
	runs.set_snapshot({"distance": 5.0})
	assert_eq(run_events[0], 1)


func test_meta_service_ship_selection_locked_during_run():
	var progress := _new_progress()
	var unlocks := UnlockService.new()
	add_child_autofree(unlocks)
	unlocks.setup(progress)
	var challenges := _new_challenges()
	var runs := _new_runs()
	var service := _new_service(progress, challenges, runs, Callable(), unlocks)

	assert_true(service.can_change_ship())
	assert_eq(service.get_selected_ship_id(), &"tin_can", "tin can is the default ship")
	assert_false(service.select_ship(&"rocket"), "rocket is locked until bought")
	assert_false(service.select_ship(&"unknown"), "unknown ship rejected")
	assert_true(service.select_ship(&"tin_can"))
	assert_eq(service.get_selected_ship_id(), &"tin_can")
	assert_eq(service.get_selected_ship().id, &"tin_can")

	progress.add_metal(100)
	unlocks.visit_location(load("res://assets/resources/locations/asteroid_belt.tres") as LocationDef)
	unlocks.refresh()
	assert_true(service.is_ship_unlockable(&"rocket"))
	assert_true(service.can_buy_ship(&"rocket"))
	assert_true(service.buy_ship(&"rocket"))
	assert_eq(progress.metal, 0, "ship purchase spends metal")
	assert_true(service.select_ship(&"rocket"))
	assert_eq(service.get_selected_ship_id(), &"rocket")

	runs.set_snapshot({"distance": 1.0})
	assert_false(service.can_change_ship(), "run locks ship changes")
	assert_false(service.select_ship(&"tin_can"))
	assert_eq(service.get_selected_ship_id(), &"rocket", "ship stays locked to the run")

	service.destroy_run()
	assert_true(service.can_change_ship(), "run destroyed unlocks ship selection")
	assert_true(service.select_ship(&"tin_can"))
	assert_eq(service.get_selected_ship_id(), &"tin_can")
