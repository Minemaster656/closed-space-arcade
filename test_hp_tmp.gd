extends Node

func _ready() -> void:
	GameState.damage_taken.connect(func(event: Dictionary) -> void:
		var src = event.get("source")
		print("DAMAGE source=", src, " amount=", event.get("damage"))
		if src is Node:
			print("  name=", src.name, " parent=", src.get_parent().name,
				" groups=", src.get_groups(), " script=", src.get_script(),
				" pos=", src.global_position, " monitoring=", src.monitoring,
				" monitorable=", src.monitorable, " visible=", src.visible)
			print("  target pos=", event.get("target").global_position)
	)
	var game = load("res://assets/scenes/game.tscn").instantiate()
	add_child(game)
	var rocket_early := game.get_node("Rocket") as Rocket
	print("EARLY hp=", rocket_early.hp, "/", rocket_early.max_hp)
	await get_tree().process_frame

	var rocket := game.get_node("Rocket") as Rocket
	var pool := game.get_node("Managers/AsteroidPool") as AsteroidPool
	var enemy_pool := game.get_node("Managers/EnemyPool") as EnemyPool
	var bullet_pool := game.get_node("Managers/EnemyBulletPool") as EnemyBulletPool

	print("START hp=", rocket.hp, "/", rocket.max_hp)

	await _hit_asteroid(rocket, pool, "res://assets/resources/asteroids/ice.tres")
	await _hit_asteroid(rocket, pool, "res://assets/resources/asteroids/medium.tres")
	await _hit_asteroid(rocket, pool, "res://assets/resources/asteroids/large.tres")
	await _hit_bullet(rocket, bullet_pool)
	await _hit_enemy(rocket, enemy_pool, "res://assets/resources/enemies/shooter.tres")

	print("FINAL hp=", rocket.hp, "/", rocket.max_hp, " dead=", rocket.is_dead())
	get_tree().quit()


func _hit_asteroid(rocket: Rocket, pool: AsteroidPool, path: String) -> void:
	var type := load(path) as AsteroidType
	var asteroid := pool.spawn(type, rocket.global_position, Vector2.DOWN, 100.0)
	rocket._invulnerability_left = 0.0
	rocket._on_hurtbox_area_entered(asteroid)
	print(path.get_file(), " -> hp=", rocket.hp, "/", rocket.max_hp,
		" dead=", rocket.is_dead(), " broken=", asteroid.is_dead())
	await get_tree().process_frame


func _hit_enemy(rocket: Rocket, pool: EnemyPool, path: String) -> void:
	var type := load(path) as EnemyType
	var enemy := pool.spawn(type, rocket.global_position)
	rocket._invulnerability_left = 0.0
	rocket._on_hurtbox_area_entered(enemy)
	print(path.get_file(), " -> hp=", rocket.hp, "/", rocket.max_hp, " dead=", rocket.is_dead())
	await get_tree().process_frame


func _hit_bullet(rocket: Rocket, pool: EnemyBulletPool) -> void:
	var bullet := pool.spawn(rocket.global_position)
	rocket._invulnerability_left = 0.0
	rocket._on_hurtbox_area_entered(bullet)
	print("bullet -> hp=", rocket.hp, "/", rocket.max_hp, " dead=", rocket.is_dead())
	await get_tree().process_frame
