extends Node2D

const STARFIELD_MARGIN: float = 64.0
const STARFIELD_RESIZE_THRESHOLD: float = 48.0
const META_SCENE: String = "res://assets/scenes/meta_progression.tscn"

@export var shake_strength_min: float = 0.35
@export var shake_strength_max: float = 3.0
@export var asteroid_speed_multiplier_max: float = 2.4
@export var rocket_screen_margin: float = 40.0
@export var ambient_color: Color = Color(0.06, 0.05, 0.11, 1.0)
@export var card_pool: CardPool

@onready var rocket: Rocket = $Rocket
@onready var asteroid_pool: AsteroidPool = $Managers/AsteroidPool
@onready var nebula_pool: NebulaPool = $Managers/NebulaPool
@onready var enemy_pool: EnemyPool = $Managers/EnemyPool
@onready var asteroid_spawner: AsteroidSpawner = $Managers/AsteroidSpawner
@onready var comet_spawner: CometSpawner = $Managers/CometSpawner
@onready var starfield: GPUParticles2D = $Starfield
@onready var speed_lines: SpeedLines = $SpeedLines
@onready var ambient: CanvasModulate = $CanvasModulate
@onready var score_label: Label = $UI/ScoreCounter
@onready var wave_progress: ProgressBar = $UI/WaveProgress
@onready var location_progress: ProgressBar = $UI/LocationProgress
@onready var xp_bar: RunXpBar = $UI/XPBar
@onready var hp_bar: PlayerHpBar = $UI/PlayerHpBar
@onready var buff_hud: BuffHud = $UI/BuffHud
@onready var pause_button: Button = $UI/PauseButton
@onready var start_platform: ColorRect = $StartPlatform
@onready var reward_overlay: RewardOverlay = $RewardOverlay
@onready var location_overlay: LocationOverlay = $LocationOverlay
@onready var pause_overlay: PauseOverlay = $PauseOverlay

var run_context: RunContext
var run_flow: RunFlow

var _starfield_applied_size: Vector2 = Vector2.ZERO
var _distance: float = 0.0
var _launch_tween: Tween
var _play_position: Vector2
## Промежуточный шаг записи рекорда: сохраняем каждые 10 метров.
var _record_bucket: int = 0
## Забег завершается переходом в магазин — не реагируем на смерть/фокус.
var _leaving: bool = false


func _ready() -> void:
    add_to_group(PauseManager.FOCUS_PAUSE_GROUP)
    PauseManager.reset()
    Music.play("fly")
    pause_button.tooltip_text = tr("ui_pause")
    pause_button.pressed.connect(_on_pause_pressed)
    pause_overlay.shop_requested.connect(_on_exit_to_shop_requested)
    var visible := Utils.get_visible_world_rect()
    var rect := visible.grow(-rocket_screen_margin)
    var follower := rocket.get_node_or_null("FingerFollower") as FollowFinger2D
    if follower != null:
        follower.area = rect
    _apply_starfield(visible)
    rocket.died.connect(_on_rocket_died)
    hp_bar.setup(rocket)
    ambient.color = ambient_color
    _apply_meta_upgrades()
    _setup_run()
    # Если есть снимок забега (выход в магазин/сворачивание) — продолжаем его,
    # иначе запускаем новый забег со стартовой платформы.
    var snapshot := GameState.get_run_snapshot()
    if snapshot.is_empty():
        _start_launch()
    else:
        _restore_run(snapshot)


func _apply_meta_upgrades() -> void:
    rocket.damage += GameState.get_damage_bonus()
    rocket.shoot_cooldown /= GameState.get_shoot_rate_multiplier()
    rocket.bullet_speed *= GameState.get_bullet_speed_multiplier()
    rocket.bullet_pierce += GameState.get_bullet_pierce()
    rocket.set_max_hp(rocket.max_hp * GameState.get_max_hp_multiplier())
    rocket.set_move_speed(GameState.get_move_speed_multiplier())


func _setup_run() -> void:
    run_context = RunContext.new()
    run_context.name = "RunContext"
    add_child(run_context)
    run_context.setup(rocket, self, asteroid_spawner, comet_spawner, card_pool)
    ChallengeSystem.start_run(run_context)
    xp_bar.setup(run_context.progression)
    buff_hud.setup(run_context.buffs)
    comet_spawner.run_context = run_context

    run_flow = RunFlow.new()
    run_flow.name = "RunFlow"
    add_child(run_flow)
    run_flow.setup(run_context, reward_overlay, location_overlay, card_pool)
    comet_spawner.comet_collected.connect(run_flow.on_comet_collected)


func _apply_starfield(rect: Rect2) -> void:
    starfield.position = rect.get_center()
    var mat := starfield.process_material as ParticleProcessMaterial
    if mat != null:
        mat.emission_box_extents = Vector3(rect.size.x * 0.5 + STARFIELD_MARGIN, rect.size.y * 0.5 + STARFIELD_MARGIN, 1.0)
    _starfield_applied_size = rect.size


func _sync_starfield_size() -> void:
    var rect := Utils.get_visible_world_rect()
    var size := rect.size
    var applied := _starfield_applied_size
    if applied == Vector2.ZERO:
        _apply_starfield(rect)
        return
    if absf(size.x - applied.x) <= STARFIELD_RESIZE_THRESHOLD and absf(size.y - applied.y) <= STARFIELD_RESIZE_THRESHOLD:
        return
    _apply_starfield(rect)


func _process(_delta: float) -> void:
    if _leaving:
        return
    _sync_starfield_size()

    if not is_instance_valid(rocket) or rocket.is_dead():
        return

    var rect := Utils.get_visible_world_rect()
    var danger := clampf(
        inverse_lerp(rect.end.y, rect.position.y, rocket.global_position.y),
        0.0,
        1.0
    )

    var mult := _danger_multiplier(danger)
    var world_mult := 1.0
    if run_context != null:
        world_mult = run_context.get_stat(&"world_speed", 1.0)

    rocket.set_danger(mult)
    asteroid_spawner.difficulty = danger
    asteroid_spawner.distance = _distance
    asteroid_pool.speed_multiplier = mult * world_mult
    nebula_pool.speed_multiplier = mult * world_mult
    speed_lines.speed_multiplier = mult * world_mult

    _distance += mult * world_mult * _delta
    var dist := int(_distance)
    var record := int(GameState.record_distance)
    var meter := tr("ui_meter")
    if dist > record:
        score_label.text = tr("ui_distance") % [dist, meter]
    else:
        score_label.text = tr("ui_distance_progress") % [dist, meter, record]

    # Полоски прогресса до следующей волны и следующей локации.
    wave_progress.value = asteroid_spawner.get_wave_progress()
    location_progress.value = asteroid_spawner.get_location_progress()

    # Рекорд пишем каждые 10 метров; вместе с ним обновляем снимок забега,
    # чтобы облако/локаль всегда знали актуальную дистанцию.
    var bucket := int(_distance / 10.0)
    if bucket > _record_bucket:
        _record_bucket = bucket
        GameState.submit_distance(_distance)
        GameState.set_run_snapshot(_capture_run())


func _danger_multiplier(danger: float) -> float:
    var d := clampf(danger, 0.0, 1.0)
    if d <= 0.5:
        return 0.5 + d
    return 1.0 + (d - 0.5) * 2.0


func _start_launch() -> void:
    var rect := Utils.get_visible_world_rect()
    var platform_w := 170.0
    var platform_h := 18.0
    start_platform.size = Vector2(platform_w, platform_h)
    start_platform.position = Vector2(
        rect.get_center().x - platform_w * 0.5,
        rect.end.y - platform_h - 24.0
    )
    _play_position = rocket.global_position
    var platform_top := start_platform.global_position.y
    var platform_center_x := start_platform.global_position.x + platform_w * 0.5
    rocket.global_position = Vector2(platform_center_x, platform_top - 12.0)
    rocket.auto_shoot = false
    var follower := rocket.get_node_or_null("FingerFollower") as FollowFinger2D
    if follower != null:
        follower.set_process(false)
    asteroid_spawner.stop()
    comet_spawner.stop()
    _launch_tween = create_tween()
    _launch_tween.tween_property(rocket, "global_position", _play_position, 0.8) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _launch_tween.finished.connect(_on_launch_finished)


func _on_launch_finished() -> void:
    _launch_tween = null
    var follower := rocket.get_node_or_null("FingerFollower") as FollowFinger2D
    if follower != null:
        follower.set_process(true)
    rocket.auto_shoot = true
    asteroid_spawner.enabled = true
    comet_spawner.enabled = true
    PlatformIntegration.mark_game_ready()
    PlatformIntegration.gameplay_started()


func _on_rocket_died() -> void:
    if _leaving:
        return
    PauseManager.abort()
    PlatformIntegration.gameplay_stopped()
    ChallengeSystem.end_run()
    if run_flow != null:
        run_flow.on_run_dead()
    pause_button.disabled = true
    speed_lines.speed_multiplier = speed_lines.speed_min
    GameState.submit_distance(_distance)
    GameState.clear_run_snapshot()
    asteroid_spawner.stop()
    comet_spawner.stop()
    # Смерть — естественная пауза забега: показываем рекламу до магазина.
    PlatformIntegration.show_interstitial()
    _begin_meta_progression()


## Выход в магазин из паузы: не убиваем ракету, а сохраняем снимок забега
## (дистанция, ракета, враги, карточки), чтобы продолжить его позже.
func _on_exit_to_shop_requested() -> void:
    if _leaving:
        return
    _leaving = true
    PlatformIntegration.gameplay_stopped()
    PauseManager.abort()
    ChallengeSystem.end_run()
    GameState.submit_distance(_distance)
    GameState.set_run_snapshot(_capture_run(), true)
    # Магазин — явный момент: облако обновляем сразу и показываем рекламу.
    PlatformIntegration.show_interstitial()
    Transition.goto(META_SCENE, Transition.FADE_DURATION, Transition.FADE_DURATION, "progression")


## Снимок текущего забега для сохранения/продолжения.
func _capture_run() -> Dictionary:
    if run_context == null or rocket == null or rocket.is_dead():
        return {}
    var cards: Dictionary = {}
    for key in run_context.card_counts:
        cards[String(key)] = int(run_context.card_counts[key])
    var loc_path := ""
    if asteroid_spawner.location != null:
        loc_path = asteroid_spawner.location.resource_path
    return {
        "version": 1,
        "distance": _distance,
        "rocket": {
            "x": rocket.global_position.x,
            "y": rocket.global_position.y,
            "hp": rocket.hp,
            "shield": rocket.get_shield(),
            "shield_max": rocket.get_max_shield(),
        },
        "cards": cards,
        "level": run_context.progression.level,
        "xp": run_context.progression.xp,
        "location": loc_path,
        "base": asteroid_spawner.get_location_base_distance(),
        "asteroids": asteroid_pool.capture(),
        "enemies": enemy_pool.capture(),
        "nebulas": nebula_pool.capture(),
    }


## Продолжает забег из снимка: дистанция, ракета, карточки, прогрессия,
## локация и активные астероиды/враги.
func _restore_run(snapshot: Dictionary) -> void:
    _distance = float(snapshot.get("distance", 0.0))
    _record_bucket = int(_distance / 10.0)
    start_platform.visible = false

    var cards: Variant = snapshot.get("cards", {})
    run_context.restore_cards(cards if typeof(cards) == TYPE_DICTIONARY else {})
    run_context.progression.restore(int(snapshot.get("level", 1)), int(snapshot.get("xp", 0)))

    var r: Variant = snapshot.get("rocket", {})
    var rdata: Dictionary = r if typeof(r) == TYPE_DICTIONARY else {}
    var fallback := rocket.global_position
    var pos := Vector2(float(rdata.get("x", fallback.x)), float(rdata.get("y", fallback.y)))
    rocket.restore_state(
        float(rdata.get("hp", rocket.max_hp)),
        float(rdata.get("shield", 0.0)),
        float(rdata.get("shield_max", 0.0)),
        pos
    )

    var loc_path := String(snapshot.get("location", ""))
    var loc: LocationDef = load(loc_path) as LocationDef if not loc_path.is_empty() else asteroid_spawner.location
    asteroid_spawner.restore_progress(_distance, float(snapshot.get("base", 0.0)), loc)
    asteroid_pool.speed_multiplier = 1.0
    nebula_pool.speed_multiplier = 1.0
    speed_lines.speed_multiplier = 1.0

    var asteroids: Variant = snapshot.get("asteroids", [])
    asteroid_pool.restore(asteroids if typeof(asteroids) == TYPE_ARRAY else [])
    var enemies: Variant = snapshot.get("enemies", [])
    enemy_pool.restore(enemies if typeof(enemies) == TYPE_ARRAY else [])
    var nebulas: Variant = snapshot.get("nebulas", [])
    nebula_pool.restore(nebulas if typeof(nebulas) == TYPE_ARRAY else [])

    rocket.auto_shoot = true
    asteroid_spawner.enabled = true
    comet_spawner.enabled = true
    var follower := rocket.get_node_or_null("FingerFollower") as FollowFinger2D
    if follower != null:
        follower.set_process(true)
    PlatformIntegration.mark_game_ready()
    PlatformIntegration.gameplay_started()


func _exit_tree() -> void:
    ChallengeSystem.end_run()
    PlatformIntegration.gameplay_stopped()
    PauseManager.reset()


func _on_pause_pressed() -> void:
    PauseManager.pause()


## Явное сворачивание/закрытие приложения: сохраняем снимок забега немедленно,
## чтобы при следующем запуске продолжить с актуальной дистанции.
func _notification(what: int) -> void:
    match what:
        NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, \
        NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
            if _leaving or run_context == null or rocket == null or rocket.is_dead():
                return
            GameState.set_run_snapshot(_capture_run(), true)


func _begin_meta_progression() -> void:
    var delay := rocket.break_cleanup_delay + 0.1
    await get_tree().create_timer(delay).timeout
    Transition.goto(META_SCENE, Transition.FADE_DURATION, Transition.FADE_DURATION, "progression")
