extends Node2D

## Headless-тест туманности: пыль, движение, группы, дебафф-ресурс, замедление врага.

var _frames: int = 0
var _pool: NebulaPool
var _nebula: Nebula
var _fail: int = 0
var _start_pos: Vector2
var _enemy: ShooterEnemy
var _enemy_y0: float = 0.0
var _sub: SubViewport


func _ready() -> void:
	add_to_group(&"game_root")

	_sub = SubViewport.new()
	_sub.size = Vector2i(720, 1280)
	_sub.add_to_group(&"game_viewport")
	add_child(_sub)

	var mgr := Node2D.new()
	mgr.name = "Managers"
	_sub.add_child(mgr)

	_pool = NebulaPool.new()
	_pool.name = "NebulaPool"
	_pool.default_scene = load("res://assets/prefabs/nebula.tscn")
	mgr.add_child(_pool)

	var type: NebulaType = load("res://assets/resources/nebula/nebula.tres")
	_nebula = _pool.spawn(type, Vector2(360, 300), Vector2.DOWN, type.speed)
	_start_pos = _nebula.global_position

	# Пыль (до первого кадра, чтобы не зависеть от despawn).
	var dust := _nebula.get_node("Dust")
	var count := dust.get_child_count()
	_check(count >= 6 and count <= 10, "dust count 6..10 (got %d)" % count)
	for c in dust.get_children():
		var s := c as Sprite2D
		if s == null:
			continue
		_check(s.scale.x >= 1.7 and s.scale.x <= 2.2, "dust scale 1.7..2.2")
		_check(s.modulate.b > s.modulate.r, "dust blue-ish")

	_check(not _nebula.is_in_group("damageable"), "nebula must not be damageable")
	_check(not _nebula.is_in_group("collision_damage"), "nebula must not be collision_damage")

	# Дебафф-ресурс.
	var buff: BuffDef = load("res://assets/resources/buffs/motion_slow.tres")
	_check(buff != null, "motion_slow.tres must load")
	if buff != null:
		_check(buff.id == &"motion_slow", "buff id")
		_check(buff.is_debuff, "buff is_debuff")
		_check(is_equal_approx(buff.duration, 5.0), "buff duration 5s")
		_check(buff.icon != null, "buff icon present")
		var found := false
		for m in buff.modifiers:
			if m != null and m.stat == &"move_speed" and m.operation == "mul" and is_equal_approx(m.value, 0.5):
				found = true
		_check(found, "buff move_speed mul 0.5")

	# Враг: метод замедления (вдали от туманности, чтобы не пересекаться).
	var enemy_scene: PackedScene = load("res://assets/prefabs/shooter_enemy.tscn")
	_enemy = enemy_scene.instantiate() as ShooterEnemy
	_sub.add_child(_enemy)
	var etype: EnemyType = load("res://assets/resources/enemies/shooter.tres")
	_enemy.setup(etype, enemy_scene, Vector2(120, 600))
	_enemy.set_nebula_speed_mult(0.65)
	_check(_enemy.has_method("set_nebula_speed_mult"), "enemy has set_nebula_speed_mult")
	_enemy_y0 = _enemy.global_position.y

	_pool.speed_multiplier = 2.0
	print("TEST dust=", count, " start=", _start_pos)


func _process(_delta: float) -> void:
	_frames += 1

	if _frames == 60:
		var moved := _nebula.global_position.y - _start_pos.y
		_check(moved > 50.0, "nebula moved down (moved=%.1f)" % moved)
		print("TEST moved=%.1f" % moved)

	if _frames == 120 and is_instance_valid(_enemy):
		var drift: float = _enemy.type.base_drift
		var expected_full := drift * 1.0
		var actual := _enemy.global_position.y - _enemy_y0
		print("TEST enemy actual=%.2f expected_full~%.2f" % [actual, expected_full])
		_check(actual < expected_full, "enemy slowed")

		print("TEST RESULT fail=%d" % _fail)
		get_tree().quit()


func _check(cond: bool, label: String) -> void:
	if not cond:
		_fail += 1
		printerr("FAIL: ", label)