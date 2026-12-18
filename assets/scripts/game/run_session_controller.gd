class_name RunSessionController
extends Node

## Управляет жизненным циклом забега: создание контекста, запуск/восстановление,
## смерть, выход в магазин и снимки для сохранения.

signal run_ended

const META_SCENE: String = "res://assets/scenes/meta_progression.tscn"

var _host: Node
var _rocket: Rocket
var _asteroid_spawner: AsteroidSpawner
var _comet_spawner: CometSpawner
var _asteroid_pool: AsteroidPool
var _enemy_pool: EnemyPool
var _nebula_pool: NebulaPool
var _speed_lines: SpeedLines
var _start_platform: ColorRect
var _pause_button: Button
var _card_pool: CardPool
var _meta: MetaProgressionService
var _director: DifficultyDirector

var run_context: RunContext
var run_flow: RunFlow

var _launch_tween: Tween
var _play_position: Vector2
var _leaving: bool = false


func setup(
	host: Node,
	rocket: Rocket,
	asteroid_spawner: AsteroidSpawner,
	comet_spawner: CometSpawner,
	asteroid_pool: AsteroidPool,
	enemy_pool: EnemyPool,
	nebula_pool: NebulaPool,
	speed_lines: SpeedLines,
	start_platform: ColorRect,
	pause_button: Button,
	reward_overlay: RewardOverlay,
	location_overlay: LocationOverlay,
	card_pool: CardPool,
	xp_bar: RunXpBar,
	buff_hud: BuffHud,
	cooldown_hud: CooldownHud,
	meta: MetaProgressionService
) -> void:
	_host = host
	_rocket = rocket
	_asteroid_spawner = asteroid_spawner
	_comet_spawner = comet_spawner
	_asteroid_pool = asteroid_pool
	_enemy_pool = enemy_pool
	_nebula_pool = nebula_pool
	_speed_lines = speed_lines
	_start_platform = start_platform
	_pause_button = pause_button
	_card_pool = card_pool
	_meta = meta

	run_context = RunContext.new()
	run_context.name = "RunContext"
	host.add_child(run_context)
	run_context.setup(rocket, host, asteroid_spawner, comet_spawner, card_pool)
	ChallengeSystem.start_run(run_context)
	xp_bar.setup(run_context.progression)
	buff_hud.setup(run_context.buffs)
	cooldown_hud.setup(run_context.cooldowns)
	comet_spawner.run_context = run_context

	run_flow = RunFlow.new()
	run_flow.name = "RunFlow"
	add_child(run_flow)
	run_flow.setup(run_context, reward_overlay, location_overlay, card_pool)
	comet_spawner.comet_collected.connect(run_flow.on_comet_collected)


func bind_director(director: DifficultyDirector) -> void:
	_director = director


func is_leaving() -> bool:
	return _leaving


func apply_meta_upgrades() -> void:
	if _meta == null or _rocket == null:
		return
	_rocket.damage += _meta.get_damage_bonus()
	_rocket.shoot_cooldown /= _meta.get_shoot_rate_multiplier()
	_rocket.bullet_speed *= _meta.get_bullet_speed_multiplier()
	_rocket.bullet_pierce += _meta.get_bullet_pierce()
	_rocket.set_max_hp(_rocket.max_hp * _meta.get_max_hp_multiplier())
	_rocket.set_move_speed(_meta.get_move_speed_multiplier())


func start_launch() -> void:
	var visible := Utils.get_visible_world_rect()
	var platform_w := 170.0
	var platform_h := 18.0
	_start_platform.size = Vector2(platform_w, platform_h)
	_start_platform.position = Vector2(
		visible.get_center().x - platform_w * 0.5,
		visible.end.y - platform_h - 24.0
	)
	_play_position = _rocket.global_position
	var platform_top := _start_platform.global_position.y
	var platform_center_x := _start_platform.global_position.x + platform_w * 0.5
	_rocket.global_position = Vector2(platform_center_x, platform_top - 12.0)
	_rocket.auto_shoot = false
	var follower := _rocket.get_node_or_null("FingerFollower") as FollowFinger2D
	if follower != null:
		follower.set_process(false)
	_asteroid_spawner.stop()
	_comet_spawner.stop()
	if _director != null:
		_director.start()

	_launch_tween = create_tween()
	_launch_tween.tween_property(_rocket, "global_position", _play_position, 0.8) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_launch_tween.finished.connect(_on_launch_finished)


func _on_launch_finished() -> void:
	_launch_tween = null
	var follower := _rocket.get_node_or_null("FingerFollower") as FollowFinger2D
	if follower != null:
		follower.set_process(true)
	_rocket.auto_shoot = true
	_asteroid_spawner.enabled = true
	_comet_spawner.enabled = true
	PlatformIntegration.mark_game_ready()
	PlatformIntegration.gameplay_started()


func capture_run() -> Dictionary:
	if run_context == null or _rocket == null or _rocket.is_dead():
		return {}
	var cards: Dictionary = {}
	for key in run_context.card_counts:
		cards[String(key)] = int(run_context.card_counts[key])
	var loc_path := ""
	if _asteroid_spawner.location != null:
		loc_path = _asteroid_spawner.location.resource_path
	return {
		"version": 1,
		"distance": _director.distance if _director != null else 0.0,
		"rocket": {
			"x": _rocket.global_position.x,
			"y": _rocket.global_position.y,
			"hp": _rocket.hp,
			"shield": _rocket.get_shield(),
			"shield_max": _rocket.get_max_shield(),
		},
		"cards": cards,
		"level": run_context.progression.level,
		"xp": run_context.progression.xp,
		"location": loc_path,
		"base": _asteroid_spawner.get_location_base_distance(),
		"asteroids": _asteroid_pool.capture(),
		"enemies": _enemy_pool.capture(),
		"nebulas": _nebula_pool.capture(),
		"graphite": GameState.graphite,
	}


## Периодическое сохранение снимка во время забега.
func store_snapshot() -> void:
	var data := capture_run()
	if data.is_empty():
		return
	if _director != null:
		GameState.submit_distance(_director.distance)
	GameState.set_run_snapshot(data)


## Явное сворачивание/закрытие приложения: сохраняем снимок немедленно.
func save_snapshot_now() -> void:
	if _leaving or run_context == null or _rocket == null or _rocket.is_dead():
		return
	GameState.set_run_snapshot(capture_run(), true)


func restore_run(snapshot: Dictionary) -> void:
	var distance := float(snapshot.get("distance", 0.0))
	if _director != null:
		_director.restore_distance(distance)
		_director.start()
	_start_platform.visible = false

	var cards: Variant = snapshot.get("cards", {})
	run_context.restore_cards(cards if typeof(cards) == TYPE_DICTIONARY else {})
	run_context.progression.restore(int(snapshot.get("level", 1)), int(snapshot.get("xp", 0)))

	var r: Variant = snapshot.get("rocket", {})
	var rdata: Dictionary = r if typeof(r) == TYPE_DICTIONARY else {}
	var fallback := _rocket.global_position
	var pos := Vector2(float(rdata.get("x", fallback.x)), float(rdata.get("y", fallback.y)))
	_rocket.restore_state(
		float(rdata.get("hp", _rocket.max_hp)),
		float(rdata.get("shield", 0.0)),
		float(rdata.get("shield_max", 0.0)),
		pos
	)

	var loc_path := String(snapshot.get("location", ""))
	var loc: LocationDef = load(loc_path) as LocationDef if not loc_path.is_empty() else _asteroid_spawner.location
	_asteroid_spawner.restore_progress(distance, float(snapshot.get("base", 0.0)), loc)
	if loc != null:
		GameState.visit_location(loc)
	_asteroid_pool.speed_multiplier = 1.0
	_nebula_pool.speed_multiplier = 1.0
	_speed_lines.speed_multiplier = 1.0

	GameState.run.set_graphite(int(snapshot.get("graphite", 0)))

	var asteroids: Variant = snapshot.get("asteroids", [])
	_asteroid_pool.restore(asteroids if typeof(asteroids) == TYPE_ARRAY else [])
	var enemies: Variant = snapshot.get("enemies", [])
	_enemy_pool.restore(enemies if typeof(enemies) == TYPE_ARRAY else [])
	var nebulas: Variant = snapshot.get("nebulas", [])
	_nebula_pool.restore(nebulas if typeof(nebulas) == TYPE_ARRAY else [])

	_rocket.auto_shoot = true
	_asteroid_spawner.enabled = true
	_comet_spawner.enabled = true
	var follower := _rocket.get_node_or_null("FingerFollower") as FollowFinger2D
	if follower != null:
		follower.set_process(true)
	PlatformIntegration.mark_game_ready()
	PlatformIntegration.gameplay_started()


func on_rocket_died() -> void:
	if _leaving:
		return
	_leaving = true
	run_ended.emit()
	if _director != null:
		_director.stop()
	PauseManager.abort()
	PlatformIntegration.gameplay_stopped()
	ChallengeSystem.end_run()
	if run_flow != null:
		run_flow.on_run_dead()
	if _pause_button != null:
		_pause_button.disabled = true
	if _speed_lines != null:
		_speed_lines.speed_multiplier = _speed_lines.speed_min
	var distance := _director.distance if _director != null else 0.0
	GameState.submit_distance(distance)
	GameState.clear_run_snapshot()
	_asteroid_spawner.stop()
	_comet_spawner.stop()
	PlatformIntegration.show_interstitial()
	_begin_meta_progression()


func exit_to_shop() -> void:
	if _leaving:
		return
	_leaving = true
	run_ended.emit()
	if _director != null:
		_director.stop()
	PlatformIntegration.gameplay_stopped()
	PauseManager.abort()
	ChallengeSystem.end_run()
	if _director != null:
		GameState.submit_distance(_director.distance)
	GameState.set_run_snapshot(capture_run(), true)
	PlatformIntegration.show_interstitial()
	Transition.goto(META_SCENE, Transition.FADE_DURATION, Transition.FADE_DURATION, "progression")


func _begin_meta_progression() -> void:
	var delay := _rocket.break_cleanup_delay + 0.1
	await get_tree().create_timer(delay).timeout
	Transition.goto(META_SCENE, Transition.FADE_DURATION, Transition.FADE_DURATION, "progression")


func _exit_tree() -> void:
	ChallengeSystem.end_run()
	PlatformIntegration.gameplay_stopped()
	PauseManager.reset()
