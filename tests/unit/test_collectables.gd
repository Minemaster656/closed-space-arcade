extends GutTest

## Система коллектаблов и трёх валют: золотые сферы (персистентно),
## графит (только внутри забега), маршрутизация начисления по id ресурса.

func _new_progress() -> PlayerProgress:
	var progress := PlayerProgress.new()
	add_child_autofree(progress)
	return progress


func _new_runs() -> RunSnapshotStore:
	var runs := RunSnapshotStore.new()
	add_child_autofree(runs)
	return runs


func _new_run_service(runs: RunSnapshotStore) -> RunSessionService:
	var service := RunSessionService.new()
	add_child_autofree(service)
	service.setup(runs)
	return service


func test_golden_spheres_buy_points_and_roundtrip():
	var progress := _new_progress()
	assert_eq(progress.get_next_point_price(), 5, "first point costs 5 golden spheres")
	progress.add_golden_spheres(4)
	assert_false(progress.buy_upgrade_point(), "not enough golden spheres")
	progress.add_golden_spheres(1)
	assert_true(progress.buy_upgrade_point(), "exactly enough golden spheres")
	assert_eq(progress.golden_spheres, 0)
	assert_eq(progress.upgrade_points, 1)
	assert_eq(progress.metal, 0, "metal untouched by point purchase")

	var restored := _new_progress()
	progress.add_golden_spheres(7)
	restored.apply_save_data(progress.to_save_data())
	assert_eq(restored.golden_spheres, 7, "golden spheres survive save roundtrip")


func test_golden_spheres_can_be_spent():
	var progress := _new_progress()
	progress.add_golden_spheres(5)
	assert_false(progress.spend_golden_spheres(0), "non-positive spend rejected")
	assert_false(progress.spend_golden_spheres(-2), "negative spend rejected")
	assert_false(progress.spend_golden_spheres(6), "not enough spheres rejected")
	assert_eq(progress.golden_spheres, 5, "failed spend leaves balance untouched")
	assert_true(progress.spend_golden_spheres(2), "spend succeeds with enough spheres")
	assert_eq(progress.golden_spheres, 3, "balance decreases by spent amount")


func test_graphite_lives_in_run_snapshot_only():
	var runs := _new_runs()
	var service := _new_run_service(runs)
	var events: Array[int] = []
	service.graphite_changed.connect(func(value: int) -> void: events.append(value))

	assert_eq(service.get_graphite(), 0)
	service.add_graphite(3)
	assert_eq(service.get_graphite(), 3, "graphite accumulates before snapshot exists")
	assert_false(runs.has_run(), "graphite alone does not create a run")

	runs.set_snapshot({"distance": 1.0})
	# Снимок без ключа graphite обнуляет счётчик — он часть снимка забега.
	assert_eq(service.get_graphite(), 0)
	service.add_graphite(5)
	assert_eq(int(runs.get_snapshot().get("graphite", 0)), 5, "graphite written into snapshot")

	runs.set_snapshot({"distance": 2.0, "graphite": 9})
	assert_eq(service.get_graphite(), 9, "graphite restored from snapshot")
	runs.clear_snapshot(false)
	assert_eq(service.get_graphite(), 0, "graphite lost with the run")
	assert_true(events.size() >= 3, "graphite_changed emitted on changes")


func test_collectable_drop_rolls_within_bounds():
	var graphite := load("res://assets/resources/collectables/graphite.tres") as CollectableResource
	assert_not_null(graphite)
	assert_eq(graphite.id, &"graphite")

	var entry := CollectableDrop.new()
	entry.resource = graphite
	entry.min_amount = 0
	entry.max_amount = 1
	for i in 50:
		var rolled := entry.roll_amount()
		assert_true(rolled == 0 or rolled == 1, "roll within 0..1")

	var empty := CollectableDrop.new()
	empty.resource = graphite
	assert_eq(empty.roll_amount(), 0, "empty drop rolls zero")

	var no_resource := CollectableDrop.new()
	no_resource.min_amount = 1
	no_resource.max_amount = 2
	assert_eq(no_resource.roll_amount(), 0, "drop without resource rolls zero")
