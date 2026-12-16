extends GutTest

## Каталог кораблей: ресурсы подхватываются из папки, а визуалы — это
## отдельные сцены с корнем ShipVisual, которые можно собирать вручную.

func test_ship_catalog_discovers_ship_resources():
	ShipCatalog.reload()
	var ships := ShipCatalog.get_all()

	assert_gte(ships.size(), 2, "rocket and tin can are discovered")
	assert_not_null(ShipCatalog.get_by_id(&"rocket"), "rocket resource exists")
	assert_not_null(ShipCatalog.get_by_id(&"tin_can"), "tin can resource exists")
	assert_eq(ShipCatalog.get_default().id, &"tin_can", "tin can is the default ship")
	assert_true(ShipCatalog.get_by_id(&"tin_can").unlocked_by_default, "tin can is unlocked from the start")
	assert_false(ShipCatalog.get_by_id(&"rocket").unlocked_by_default, "rocket is unlocked via progress")

	var seen := {}
	for i in ships.size():
		var ship := ships[i]
		assert_ne(ship.id, &"", "ship id is not empty")
		assert_false(seen.has(ship.id), "ship id %s is unique" % ship.id)
		seen[ship.id] = true
		assert_false(ship.title_key.is_empty(), "ship %s has title key" % ship.id)
		assert_not_null(ship.visual_scene, "ship %s has visual scene" % ship.id)
		assert_gt(ship.preview_scale, 0.0, "ship %s has preview scale" % ship.id)
		if i > 0:
			var prev := ships[i - 1]
			assert_true(prev.order < ship.order or (prev.order == ship.order and String(prev.id) < String(ship.id)),
				"ships are sorted by order then id")


func test_ship_visual_scenes_implement_interface():
	ShipCatalog.reload()
	for ship in ShipCatalog.get_all():
		var visual := ship.visual_scene.instantiate()
		assert_true(visual is ShipVisual, "visual root for %s implements ShipVisual" % ship.id)
		if visual is ShipVisual:
			var ship_visual := visual as ShipVisual
			assert_false(ship_visual.is_locked(), "visual starts unlocked")
			assert_not_null(ship_visual.get_shoot_point(), "ship %s has a ShootPoint" % ship.id)
			var hurtbox := ship_visual.get_hurtbox()
			assert_not_null(hurtbox, "ship %s has a Hurtbox" % ship.id)
			if hurtbox != null:
				assert_gt(hurtbox.get_child_count(), 0, "ship %s has a collision shape" % ship.id)
		visual.free()
