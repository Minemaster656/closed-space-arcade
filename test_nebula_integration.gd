extends Node2D

## Интеграционный тест: реальная игровая сцена, туманность на ракете -> дебафф + HUD + linger.

var _frames: int = 0
var _game: Node
var _rc: RunContext
var _rocket: Rocket
var _pool: NebulaPool
var _nebula: Nebula
var _fail: int = 0
var _hud: BuffHud


func _ready() -> void:
	var sub := SubViewport.new()
	sub.size = Vector2i(720, 1280)
	sub.add_to_group(&"game_viewport")
	add_child(sub)

	var packed: PackedScene = load("res://assets/scenes/game.tscn")
	_game = packed.instantiate()
	_game.add_to_group(&"game_root")
	sub.add_child(_game)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		_rc = _game.get_node_or_null("RunContext") as RunContext
		_rocket = _game.get_node_or_null("Rocket") as Rocket
		_pool = _game.get_node_or_null("Managers/NebulaPool") as NebulaPool
		_hud = _game.get_node_or_null("UI/BuffHud") as BuffHud
		_check(_rc != null, "RunContext exists")
		_check(_hud != null, "BuffHud exists")
		if _pool != null and _rocket != null:
			var type: NebulaType = load("res://assets/resources/nebula/nebula.tres")
			_nebula = _pool.spawn(type, _rocket.global_position, Vector2.DOWN, 0.0)

	if _frames == 40:
		_check(_rc.buffs.has(&"motion_slow"), "motion_slow applied")
		_check(_hud_icon_count() >= 1, "icon present")

	if _frames == 10 or _frames == 20 or _frames == 30 or _frames == 40 or _frames == 100:
		_dump_icons()

	if _frames == 60 and _nebula != null:
		# Уводим туманность -> ракета покидает её.
		_nebula.global_position = Vector2(5000, 5000)

	if _frames == 200:
		print("TEST f200 has=", _rc.buffs.has(&"motion_slow"), " icons=", _hud_icon_count())
		_dump_icons()
		_check(_hud_icon_count() >= 1, "icon present during linger")

	if _frames == 400:
		var rem := _rc.buffs.get_remaining(&"motion_slow")
		var inside := _nebula._player_inside if is_instance_valid(_nebula) else false
		var dead := _nebula.is_dead() if is_instance_valid(_nebula) else true
		print("TEST f400 has=", _rc.buffs.has(&"motion_slow"), " icons=", _hud_icon_count(), " rem=", rem, " inside=", inside, " dead=", dead)
		_check(not _rc.buffs.has(&"motion_slow"), "buff expired after linger")
		print("TEST RESULT fail=%d" % _fail)
		get_tree().quit()


func _hud_icon_count() -> int:
	if _hud == null:
		return -1
	var list := _hud.get_node_or_null("List")
	return list.get_child_count() if list != null else -1


func _dump_icons() -> void:
	if _hud == null:
		return
	var list := _hud.get_node_or_null("List")
	if list == null:
		return
	for ch in list.get_children():
		var iv := ch as BuffIconView
		if iv == null:
			continue
		print("TEST icon id=", iv._buff.def.id if iv._buff != null else "<null>", " size=", iv.size, " alpha=", iv.modulate.a, " visible=", iv.visible, " scale=", iv.scale)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_fail += 1
		printerr("FAIL: ", label)