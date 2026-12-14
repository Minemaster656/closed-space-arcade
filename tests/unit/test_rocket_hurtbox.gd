extends GutTest

## Регрессия: свои пули не должны задевать Hurtbox корабля.
## У консервной банки ShootPoint стоит вплотную к Hurtbox, поэтому пуля
## при спавне пересекает её и раньше наносила урон владельцу.

const ROCKET_SCENE: PackedScene = preload("res://assets/prefabs/rocket.tscn")
const BULLET_SCENE: PackedScene = preload("res://assets/prefabs/bullet.tscn")
const ENEMY_BULLET_SCENE: PackedScene = preload("res://assets/prefabs/enemy_bullet.tscn")


func _spawn_rocket() -> Rocket:
	var rocket := ROCKET_SCENE.instantiate() as Rocket
	rocket.shield_max_ratio = 0.0
	rocket.invulnerability_time = 0.0
	add_child_autofree(rocket)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return rocket


func test_player_bullet_does_not_damage_rocket() -> void:
	var rocket: Rocket = await _spawn_rocket()
	var hp_before := rocket.hp

	var bullet := BULLET_SCENE.instantiate() as Bullet
	bullet.speed = 0.0
	bullet.team = "player"
	add_child_autofree(bullet)
	bullet.global_position = rocket.global_position

	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	assert_almost_eq(rocket.hp, hp_before, 0.001, "own bullet must not hurt the rocket")


func test_enemy_bullet_still_damages_rocket() -> void:
	var rocket: Rocket = await _spawn_rocket()
	var hp_before := rocket.hp

	var bullet := ENEMY_BULLET_SCENE.instantiate() as EnemyBullet
	bullet.speed = 0.0
	bullet.direction = Vector2.ZERO
	bullet.team = "enemy"
	add_child_autofree(bullet)
	bullet.global_position = rocket.global_position

	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	assert_lt(rocket.hp, hp_before, "enemy bullet must still hurt the rocket")
