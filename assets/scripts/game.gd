extends Node2D

## Композиция игровой сцены: связывает подсистемы забега, но не содержит
## их логику. Жизненный цикл — RunSessionController, дистанция/сложность —
## DifficultyDirector, HUD — RunHud, звёзды — StarfieldController.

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
@onready var cooldown_hud: CooldownHud = $UI/CooldownHud
@onready var pause_button: Button = $UI/PauseButton
@onready var start_platform: ColorRect = $StartPlatform
@onready var reward_overlay: RewardOverlay = $RewardOverlay
@onready var location_overlay: LocationOverlay = $LocationOverlay
@onready var pause_overlay: PauseOverlay = $PauseOverlay

var run_context: RunContext
var run_flow: RunFlow

var _session: RunSessionController
var _director: DifficultyDirector
var _hud: RunHud
var _starfield: StarfieldController


func _ready() -> void:
	add_to_group(PauseManager.FOCUS_PAUSE_GROUP)
	PauseManager.reset()
	Music.play(AudioKeys.TRACK_FLY)
	pause_button.tooltip_text = tr("ui_pause")
	pause_button.pressed.connect(_on_pause_pressed)
	pause_overlay.shop_requested.connect(_on_exit_to_shop_requested)

	var visible := Utils.get_visible_world_rect()
	var rect := visible.grow(-rocket_screen_margin)
	var follower := rocket.get_node_or_null("FingerFollower") as FollowFinger2D
	if follower != null:
		follower.area = rect

	_starfield = StarfieldController.new()
	_starfield.name = "StarfieldController"
	add_child(_starfield)
	_starfield.setup(starfield)
	_starfield.apply(visible)

	rocket.died.connect(_on_rocket_died)
	hp_bar.setup(rocket)
	ambient.color = ambient_color

	_session = RunSessionController.new()
	_session.name = "RunSessionController"
	add_child(_session)
	_session.setup(
		self,
		rocket,
		asteroid_spawner,
		comet_spawner,
		asteroid_pool,
		enemy_pool,
		nebula_pool,
		speed_lines,
		start_platform,
		pause_button,
		reward_overlay,
		location_overlay,
		card_pool,
		xp_bar,
		buff_hud,
		cooldown_hud,
		GameState.meta
	)
	_run_context()
	_session.apply_meta_upgrades()

	_director = DifficultyDirector.new()
	_director.name = "DifficultyDirector"
	add_child(_director)
	_director.setup(
		rocket,
		asteroid_spawner,
		asteroid_pool,
		nebula_pool,
		speed_lines,
		run_context,
		GameState.meta
	)
	_session.bind_director(_director)
	_director.distance_bucket_reached.connect(_on_distance_bucket_reached)

	_hud = RunHud.new()
	_hud.name = "RunHud"
	add_child(_hud)
	_hud.setup(score_label, wave_progress, location_progress)
	_hud.bind(_director)

	# Если есть снимок забега (выход в магазин/сворачивание) — продолжаем его,
	# иначе запускаем новый забег со стартовой платформы.
	var snapshot := GameState.get_run_snapshot()
	if snapshot.is_empty():
		_session.start_launch()
	else:
		_session.restore_run(snapshot)


func _run_context() -> void:
	run_context = _session.run_context
	run_flow = _session.run_flow


func _process(_delta: float) -> void:
	_starfield.sync()


func _on_distance_bucket_reached(_distance: float) -> void:
	_session.store_snapshot()


func _on_rocket_died() -> void:
	_session.on_rocket_died()


func _on_exit_to_shop_requested() -> void:
	_session.exit_to_shop()


func _on_pause_pressed() -> void:
	PauseManager.pause()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, \
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			_session.save_snapshot_now()
