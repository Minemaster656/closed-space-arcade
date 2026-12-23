extends Node

## Тонкий фасад автолоада: связывает application-сервисы, событийную шину
## геймплея и репозиторий сохранений. Доменная логика — в meta/* и app/*.

# --- Сигналы прогресса (проброшены из PlayerProgress) ----------------------
signal metal_changed(total: int)
signal golden_spheres_changed(total: int)
signal graphite_changed(total: int)
signal record_distance_changed(value: float)
signal record_metal_changed(value: int)
signal upgrades_changed
signal free_points_changed(value: int)
signal challenges_changed
signal upgrade_point_allocated(id: StringName)
signal upgrade_point_deallocated(id: StringName)
signal unlock_granted(id: StringName)
signal unlock_available(id: StringName)
signal loaded

# Gameplay events (interceptable/modifiable by perks via listeners)
signal damage_taken(event: Dictionary)
signal shot_requested(event: Dictionary)
signal shot_fired(event: Dictionary)
signal projectile_hit_meteor(event: Dictionary)
signal projectile_hit_resolved(event: Dictionary)
signal meteor_shatter_requested(event: Dictionary)
signal asteroid_destroyed(event: Dictionary)
signal asteroid_broken(event: Dictionary)
signal enemy_destroyed(event: Dictionary)
signal shard_collected(event: Dictionary)
signal collectable_collected(event: Dictionary)
signal comet_collected(event: Dictionary)
signal xp_granted(amount: int)
## Запрос на наложение временного баффа/дебаффа.
signal buff_requested(buff: BuffDef, event: Dictionary)

const SAVE_VERSION := 7

var progress: PlayerProgress
var unlocks: UnlockService
var challenge_selection: ChallengeSelection
var runs: RunSnapshotStore
var saves: SaveRepository
var meta: MetaProgressionService
var run: RunSessionService

## Совместимые представления для мест, которые ещё читают состояние напрямую.
var metal: int:
    get:
        return progress.metal if progress != null else 0

var golden_spheres: int:
    get:
        return progress.golden_spheres if progress != null else 0

## Графит текущего забега (0 вне забега; теряется вместе со снимком забега).
var graphite: int:
    get:
        return run.get_graphite() if run != null else 0

var record_distance: float:
    get:
        return progress.record_distance if progress != null else 0.0

var upgrade_points: int:
    get:
        return progress.upgrade_points if progress != null else 0

var music_muted: bool:
    get:
        return progress.music_muted if progress != null else false
    set(value):
        if progress != null:
            progress.set_music_muted(value)

var sfx_muted: bool:
    get:
        return progress.sfx_muted if progress != null else false
    set(value):
        if progress != null:
            progress.set_sfx_muted(value)

var active_challenges: Array[StringName]:
    get:
        return challenge_selection.active_challenges if challenge_selection != null else []

var run_metal_multiplier: float:
    get:
        return progress.run_metal_multiplier if progress != null else 1.0
    set(value):
        if progress != null:
            progress.set_run_metal_multiplier(value)


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _build_services()
    saves.load_save()


func _build_services() -> void:
    progress = PlayerProgress.new()
    progress.name = "Progress"
    add_child(progress)

    unlocks = UnlockService.new()
    unlocks.name = "Unlocks"
    add_child(unlocks)
    unlocks.setup(progress)

    challenge_selection = ChallengeSelection.new()
    challenge_selection.name = "ChallengeSelection"
    add_child(challenge_selection)

    runs = RunSnapshotStore.new()
    runs.name = "Runs"
    add_child(runs)

    meta = MetaProgressionService.new()
    meta.name = "Meta"
    add_child(meta)
    meta.setup(progress, challenge_selection, runs, Callable(self, "reset_save"), unlocks)

    run = RunSessionService.new()
    run.name = "Run"
    add_child(run)
    run.setup(runs)

    saves = SaveRepository.new()
    saves.name = "Saves"
    add_child(saves)
    saves.data_provider = _build_save_data
    saves.loaded.connect(_on_save_loaded)

    _connect_progress_signals()
    progress.save_requested.connect(_on_save_requested)
    progress.save_queued.connect(queue_save)
    unlocks.save_requested.connect(_on_save_requested)
    unlocks.save_queued.connect(queue_save)
    unlocks.unlock_granted.connect(_on_unlock_granted)
    unlocks.unlock_available.connect(_on_unlock_available)
    challenge_selection.save_requested.connect(_on_save_requested)
    runs.save_requested.connect(_on_save_requested)
    runs.save_queued.connect(queue_save)


func _connect_progress_signals() -> void:
    progress.metal_changed.connect(_on_metal_changed)
    progress.golden_spheres_changed.connect(_on_golden_spheres_changed)
    run.graphite_changed.connect(_on_graphite_changed)
    progress.record_distance_changed.connect(_on_record_distance_changed)
    progress.record_metal_changed.connect(_on_record_metal_changed)
    progress.upgrades_changed.connect(_on_upgrades_changed)
    progress.free_points_changed.connect(_on_free_points_changed)
    progress.upgrade_point_allocated.connect(_on_upgrade_point_allocated)
    progress.upgrade_point_deallocated.connect(_on_upgrade_point_deallocated)
    challenge_selection.challenges_changed.connect(_on_challenges_changed)


func _notification(what: int) -> void:
    # Не теряем металл/снимок забега при сворачивании или закрытии игры.
    match what:
        NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, \
        NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
            save(true)


func is_loaded() -> bool:
    return saves != null and saves.is_loaded()


func add_metal(amount: int = 1) -> void:
    if progress != null:
        progress.add_metal(amount)


## Подбор иконки ресурса в мире: начисляет валюту по id ресурса
## (см. CollectableResource.ID_*). Неизвестный id — предупреждение и пропуск,
## чтобы будущие ресурсы не падали молча.
func apply_collectable(id: StringName, amount: int, source: Node2D = null) -> void:
    if amount <= 0:
        return
    match id:
        CollectableResource.ID_METAL:
            add_metal(amount)
        CollectableResource.ID_GRAPHITE:
            add_graphite(amount)
        CollectableResource.ID_GOLDEN_SPHERE:
            add_golden_spheres(amount)
        _:
            push_warning("GameState.apply_collectable: неизвестный ресурс %s" % id)
            return
    var position := source.global_position if source != null else Vector2.ZERO
    var event := {
        "id": id,
        "amount": amount,
        "position": position,
        "source": source,
    }
    collectable_collected.emit(event)
    # Совместимость: VFX взрыва подбора слушает именно shard_collected.
    shard_collected.emit(event)


func add_graphite(amount: int = 1) -> void:
    if run != null:
        run.add_graphite(amount)


func add_golden_spheres(amount: int = 1) -> void:
    if progress != null:
        progress.add_golden_spheres(amount)


func spend_golden_spheres(amount: int) -> bool:
    return progress != null and progress.spend_golden_spheres(amount)


func reset_metal() -> void:
    if progress != null:
        progress.reset_metal()


## Полностью удаляет сохранение и сбрасывает прогресс в памяти.
## Настройки звука сохраняются.
func reset_save() -> void:
    if progress != null:
        progress.reset_state()
    if unlocks != null:
        unlocks.reset_state()
    if challenge_selection != null:
        challenge_selection.reset_state()
    if runs != null:
        runs.clear_snapshot(false)
    if saves != null:
        saves.delete_save()


func submit_distance(distance: float) -> void:
    if progress != null:
        progress.submit_distance(distance)


func get_run_snapshot() -> Dictionary:
    return runs.get_snapshot() if runs != null else {}


func set_run_snapshot(data: Dictionary, immediate: bool = false) -> void:
    if runs != null:
        runs.set_snapshot(data, immediate)


func clear_run_snapshot() -> void:
    if runs != null:
        runs.clear_snapshot(true)


# --- Каталог улучшений -----------------------------------------------------

func get_upgrade_def(id: StringName) -> UpgradeDef:
    return progress.get_upgrade_def(id) if progress != null else null


func get_upgrade_level(id: StringName) -> int:
    return progress.get_upgrade_level(id) if progress != null else 0


func get_points_purchased() -> int:
    return progress.get_points_purchased() if progress != null else 0


func get_next_point_price() -> int:
    return progress.get_next_point_price() if progress != null else 0


func has_upgrade_capacity() -> bool:
    return progress != null and progress.has_upgrade_capacity()


func can_buy_upgrade_point() -> bool:
    return progress != null and progress.can_buy_upgrade_point()


func is_upgrade_maxed(id: StringName) -> bool:
    return progress == null or progress.is_upgrade_maxed(id)


func buy_upgrade_point() -> bool:
    return progress != null and progress.buy_upgrade_point()


func allocate_upgrade_point(id: StringName) -> bool:
    return progress != null and progress.allocate_upgrade_point(id)


## Снять очко с улучшения. «Челленджи» нельзя трогать во время забега.
func deallocate_upgrade_point(id: StringName) -> bool:
    return meta != null and meta.lock_upgrade(id)


func is_card_unlocked(id: StringName) -> bool:
    return progress != null and progress.is_card_unlocked(id)


func unlock_card(id: StringName) -> void:
    if progress != null:
        progress.unlock_card(id)


# --- Разблокировки ---------------------------------------------------------

func is_unlocked(id: StringName) -> bool:
    return unlocks != null and unlocks.is_unlocked(id)


func get_unlock_def(id: StringName) -> UnlockDef:
    return UnlockCatalog.get_def(id)


func record_unlock_stat(key: StringName, amount: int = 1) -> void:
    if unlocks != null:
        unlocks.record_stat(key, amount)


func record_unlock_max(key: StringName, value: float) -> void:
    if unlocks != null:
        unlocks.record_max(key, value)


## Отметить, что игрок добрался до локации (её visit_stat_key в unlocks_progress).
func visit_location(location: LocationDef) -> void:
    if unlocks != null:
        unlocks.visit_location(location)


# --- Челленджи -------------------------------------------------------------

func get_challenge_def(id: StringName) -> ChallengeDef:
    return challenge_selection.get_challenge_def(id) if challenge_selection != null else null


func is_challenge_active(id: StringName) -> bool:
    return challenge_selection != null and challenge_selection.is_challenge_active(id)


func get_active_challenge_count() -> int:
    return challenge_selection.get_active_count() if challenge_selection != null else 0


func can_change_challenges() -> bool:
    return meta == null or meta.can_change_challenges()


func toggle_challenge(id: StringName, enabled: bool) -> bool:
    return meta != null and meta.toggle_challenge(id, enabled)


# --- Мета-множители --------------------------------------------------------

func get_damage_bonus() -> float:
    return progress.get_damage_bonus() if progress != null else 0.0


func get_shoot_rate_multiplier() -> float:
    return progress.get_shoot_rate_multiplier() if progress != null else 1.0


func get_bullet_speed_multiplier() -> float:
    return progress.get_bullet_speed_multiplier() if progress != null else 1.0


func get_move_speed_multiplier() -> float:
    return progress.get_move_speed_multiplier() if progress != null else 1.0


func get_bullet_pierce() -> int:
    return progress.get_bullet_pierce() if progress != null else 0


func get_metal_multiplier() -> float:
    return progress.get_metal_multiplier() if progress != null else 1.0


func get_max_hp_multiplier() -> float:
    return progress.get_max_hp_multiplier() if progress != null else 1.0


func get_regen_per_kill() -> int:
    return progress.get_regen_per_kill() if progress != null else 0


func get_shield_generator_level() -> int:
    return progress.get_shield_generator_level() if progress != null else 0


func set_music_muted(value: bool) -> void:
    if progress != null:
        progress.set_music_muted(value)


func set_sfx_muted(value: bool) -> void:
    if progress != null:
        progress.set_sfx_muted(value)


# --- Сохранения ------------------------------------------------------------

func save(immediate: bool = false) -> void:
    if saves != null:
        saves.save(immediate)


func queue_save(delay: float = 1.0) -> void:
    if saves != null:
        saves.queue_save(delay)


func _build_save_data(include_run: bool = true) -> Dictionary:
    var data: Dictionary = {"version": SAVE_VERSION}
    if progress != null:
        data.merge(progress.to_save_data(), true)
    if unlocks != null:
        data.merge(unlocks.to_save_data(), true)
    if challenge_selection != null:
        data.merge(challenge_selection.to_save_data(), true)
    if include_run and runs != null:
        data.merge(runs.to_save_data(), true)
    return data


func _on_save_loaded(data: Dictionary) -> void:
    if progress != null:
        progress.apply_save_data(data)
    if unlocks != null:
        unlocks.apply_save_data(data)
    if challenge_selection != null:
        challenge_selection.apply_save_data(data)
    if runs != null:
        runs.apply_save_data(data)
    if unlocks != null:
        unlocks.refresh()
    loaded.emit()


func _on_save_requested(immediate: bool) -> void:
    save(immediate)


# --- Проброс сигналов ------------------------------------------------------

func _on_metal_changed(value: int) -> void:
    metal_changed.emit(value)


func _on_golden_spheres_changed(value: int) -> void:
    golden_spheres_changed.emit(value)


func _on_graphite_changed(value: int) -> void:
    graphite_changed.emit(value)


func _on_record_distance_changed(value: float) -> void:
    record_distance_changed.emit(value)


func _on_record_metal_changed(value: int) -> void:
    record_metal_changed.emit(value)


func _on_upgrades_changed() -> void:
    upgrades_changed.emit()


func _on_free_points_changed(value: int) -> void:
    free_points_changed.emit(value)


func _on_upgrade_point_allocated(id: StringName) -> void:
    upgrade_point_allocated.emit(id)


func _on_upgrade_point_deallocated(id: StringName) -> void:
    upgrade_point_deallocated.emit(id)


func _on_challenges_changed() -> void:
    challenges_changed.emit()


func _on_unlock_granted(id: StringName) -> void:
    unlock_granted.emit(id)


func _on_unlock_available(id: StringName) -> void:
    unlock_available.emit(id)
