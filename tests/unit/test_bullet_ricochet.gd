extends GutTest

## Рикошет: отскок тратит заряд и разворачивает пулю, а при пробитии
## первый пробитый враг делит снаряд на пробивающий оригинал и
## отпрыгнувшую копию без пробития с половиной урона.

const BULLET_SCENE: PackedScene = preload("res://assets/prefabs/bullet.tscn")


class DummyTarget:
	extends Area2D

	var damage_taken: float = 0.0

	func _init() -> void:
		add_to_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))

	func take_damage(amount: float) -> void:
		damage_taken += amount


func _make_pool() -> BulletPool:
	var pool := BulletPool.new()
	pool.bullet_scene = BULLET_SCENE
	pool.initial_size = 0
	add_child_autofree(pool)
	return pool


func _make_target() -> DummyTarget:
	var target := DummyTarget.new()
	add_child_autofree(target)
	return target


func test_ricochet_bounces_and_spends_charge():
	var pool := _make_pool()
	var bullet := pool.spawn(Vector2(360, 640), Vector2.UP)
	bullet.set_process(false)
	bullet.ricochet = 2
	bullet.pierce = 0
	bullet.damage = 10.0
	var target := _make_target()

	bullet._on_area_entered(target)

	assert_false(bullet._disposed, "bullet survives a bounce")
	assert_eq(bullet.ricochet, 1, "one charge is spent")
	assert_eq(bullet.team, "player", "team is kept")
	assert_almost_eq(target.damage_taken, 10.0, 0.001, "target takes full damage")
	assert_gt(bullet.direction.y, 0.9, "bullet flies roughly opposite to its course")


func test_ricochet_without_charges_disposes():
	var pool := _make_pool()
	var bullet := pool.spawn(Vector2(360, 640), Vector2.UP)
	bullet.set_process(false)
	bullet.ricochet = 0
	bullet.pierce = 0
	var target := _make_target()

	bullet._on_area_entered(target)

	assert_true(bullet._disposed, "plain bullet is disposed")


func test_first_pierce_splits_into_copy():
	var pool := _make_pool()
	var bullet := pool.spawn(Vector2(360, 640), Vector2.UP)
	bullet.set_process(false)
	bullet.ricochet = 3
	bullet.pierce = 2
	bullet.damage = 10.0
	var target := _make_target()

	bullet._on_area_entered(target)

	assert_false(bullet._disposed, "piercing bullet survives")
	assert_eq(bullet.pierce, 1, "pierce spent")
	assert_eq(bullet.ricochet, 0, "original stops ricocheting after split")
	assert_almost_eq(bullet.direction.y, -1.0, 0.001, "original keeps its direction")

	assert_eq(pool._active.size(), 2, "copy is spawned")
	var copy: Bullet = pool._active.back()
	assert_ne(copy, bullet, "copy is another bullet")
	assert_eq(copy.pierce, 0, "copy does not inherit pierce")
	assert_eq(copy.ricochet, 2, "split spends one ricochet charge")
	assert_almost_eq(copy.damage, 5.0, 0.001, "copy deals half damage")
	assert_almost_eq(copy.speed, bullet.speed, 0.001, "copy inherits speed")
	assert_gt(copy.direction.y, 0.0, "copy flies backwards")
	assert_almost_eq(copy.global_position.y, 652.0, 0.001, "copy is nudged off the target")


func test_second_pierce_does_not_spawn_another_copy():
	var pool := _make_pool()
	var bullet := pool.spawn(Vector2(360, 640), Vector2.UP)
	bullet.set_process(false)
	bullet.ricochet = 2
	bullet.pierce = 3

	bullet._on_area_entered(_make_target())
	assert_eq(pool._active.size(), 2, "first pierce splits")
	bullet._on_area_entered(_make_target())

	assert_eq(bullet.pierce, 1, "pierce still decreases")
	assert_eq(pool._active.size(), 2, "further pierces do not split")
	assert_eq(bullet.ricochet, 0, "original never bounces again")


func test_copy_bounces_and_then_disposes():
	var pool := _make_pool()
	var bullet := pool.spawn(Vector2(360, 640), Vector2.UP)
	bullet.set_process(false)
	bullet.ricochet = 1
	bullet.pierce = 1

	bullet._on_area_entered(_make_target())
	var copy: Bullet = pool._active.back()
	copy.set_process(false)
	assert_eq(copy.ricochet, 0, "one-charge split leaves copy without bounces")

	copy._on_area_entered(_make_target())
	assert_true(copy._disposed, "copy with no charges is disposed on hit")


func test_pool_spawn_resets_ricochet_state():
	var pool := _make_pool()
	var bullet := pool.spawn(Vector2(360, 640), Vector2.UP)
	bullet.ricochet = 4
	bullet.pierce = 3
	bullet.damage = 9.0
	bullet.team = "enemy"

	bullet.reset_state()

	assert_eq(bullet.pierce, 0, "pierce reset")
	assert_eq(bullet.ricochet, 0, "ricochet reset")
	assert_eq(bullet.damage, 1.0, "damage reset")
	assert_eq(bullet.team, "player", "team reset")
	assert_false(bullet._disposed, "bullet is live again")
