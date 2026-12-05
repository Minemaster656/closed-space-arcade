extends Node

signal metal_changed(total: int)
signal record_distance_changed(value: float)
signal record_metal_changed(value: int)
signal upgrades_changed
signal free_points_changed(value: int)
signal challenges_changed
signal upgrade_point_allocated(id: StringName)
signal upgrade_point_deallocated(id: StringName)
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
signal comet_collected(event: Dictionary)
signal xp_granted(amount: int)
## Запрос на наложение временного баффа/дебаффа.
signal buff_requested(buff: BuffDef, event: Dictionary)

const SAVE_PATH := "user://save.cfg"
const SAVE_SECTION := "records"
const UPGRADES_SECTION := "upgrades"
const UNLOCKS_SECTION := "unlocks"
const CHALLENGES_SECTION := "challenges"
const SETTINGS_SECTION := "settings"

## Один ключ на весь прогресс. На вебе он читается и пишется только через
## Bridge.storage, чтобы Яндекс/Playgama могли хранить сохранение в облаке.
const STORAGE_KEY := "closed_space_arcade_save"
const SAVE_VERSION := 4

## Минимальный интервал между выгрузками сохранения в облако (Bridge.storage).
## Частые локальные сохранения (металл, рекорд каждые 10 м) не спамят облако:
## оно обновляется не чаще раза в CLOUD_MIN_INTERVAL секунд. Исключение —
## явные моменты (сворачивание приложения, смерть, выход в магазин), которые
## вызывают save(true) и обходят троттлинг.
const CLOUD_MIN_INTERVAL: float = 30.0

## Цена следующего очка: ceil(BASE + GROWTH * n^EXPONENT),
## где n — количество уже купленных очков (свободные + распределённые).
const POINT_PRICE_BASE: int = 200
const POINT_PRICE_GROWTH: float = 8.0
const POINT_PRICE_EXPONENT: float = 1.5

const UPGRADE_DAMAGE: StringName = &"damage"
const UPGRADE_FIRE_RATE: StringName = &"fire_rate"
const UPGRADE_PROJECTILE_SPEED: StringName = &"projectile_speed"
const UPGRADE_MOVE_SPEED: StringName = &"move_speed"
const UPGRADE_PIERCING: StringName = &"piercing"
const UPGRADE_MORE_METAL: StringName = &"more_metal"
const UPGRADE_MAX_HEALTH: StringName = &"max_health"
const UPGRADE_REGENERATION: StringName = &"regeneration"
const UPGRADE_SHIELD_GENERATOR: StringName = &"shield_generator"
const UPGRADE_BULLET_KNOCKBACK: StringName = &"bullet_knockback"
const UPGRADE_BIG_SELECTION: StringName = &"big_selection"
const UPGRADE_CHALLENGES: StringName = &"challenges"

const UPGRADE_ORDER: Array[StringName] = [
    UPGRADE_DAMAGE,
    UPGRADE_FIRE_RATE,
    UPGRADE_PROJECTILE_SPEED,
    UPGRADE_MOVE_SPEED,
    UPGRADE_PIERCING,
    UPGRADE_MORE_METAL,
    UPGRADE_MAX_HEALTH,
    UPGRADE_REGENERATION,
    UPGRADE_SHIELD_GENERATOR,
    UPGRADE_BULLET_KNOCKBACK,
    UPGRADE_BIG_SELECTION,
    UPGRADE_CHALLENGES,
]

const UPGRADE_DEFS: Dictionary = {
    UPGRADE_DAMAGE: preload("res://assets/resources/upgrades/damage.tres"),
    UPGRADE_FIRE_RATE: preload("res://assets/resources/upgrades/fire_rate.tres"),
    UPGRADE_PROJECTILE_SPEED: preload("res://assets/resources/upgrades/projectile_speed.tres"),
    UPGRADE_MOVE_SPEED: preload("res://assets/resources/upgrades/move_speed.tres"),
    UPGRADE_PIERCING: preload("res://assets/resources/upgrades/piercing.tres"),
    UPGRADE_MORE_METAL: preload("res://assets/resources/upgrades/more_metal.tres"),
    UPGRADE_MAX_HEALTH: preload("res://assets/resources/upgrades/max_health.tres"),
    UPGRADE_REGENERATION: preload("res://assets/resources/upgrades/regeneration.tres"),
    UPGRADE_SHIELD_GENERATOR: preload("res://assets/resources/upgrades/shield_generator.tres"),
    UPGRADE_BULLET_KNOCKBACK: preload("res://assets/resources/upgrades/bullet_knockback.tres"),
    UPGRADE_BIG_SELECTION: preload("res://assets/resources/upgrades/big_selection.tres"),
    UPGRADE_CHALLENGES: preload("res://assets/resources/upgrades/challenges.tres"),
}

## Список челленджей в порядке отображения. Логика — в ChallengeHandler.
const CHALLENGE_LOW_HP: StringName = &"low_hp"
const CHALLENGE_LOW_DAMAGE: StringName = &"low_damage"
const CHALLENGE_MORE_ENEMIES: StringName = &"more_enemies"

const CHALLENGE_ORDER: Array[StringName] = [
    CHALLENGE_LOW_HP,
    CHALLENGE_LOW_DAMAGE,
    CHALLENGE_MORE_ENEMIES,
]

const CHALLENGE_DEFS: Dictionary = {
    CHALLENGE_LOW_HP: preload("res://assets/resources/challenges/low_hp.tres"),
    CHALLENGE_LOW_DAMAGE: preload("res://assets/resources/challenges/low_damage.tres"),
    CHALLENGE_MORE_ENEMIES: preload("res://assets/resources/challenges/more_enemies.tres"),
}

var metal: int = 0
var record_distance: float = 0.0
var record_metal: int = 0
var upgrade_levels: Dictionary = {}
## Купленные, но ещё не распределённые очки улучшений.
var upgrade_points: int = 0
var unlocked_cards: Dictionary = {}
## Включённые челленджи. Сохраняются, но менять их можно только вне забега.
var active_challenges: Array[StringName] = []
var music_muted: bool = false
var sfx_muted: bool = false

## Множитель металла от активных челленджей. Не сохраняется: выставляется
## ChallengeSystem на время забега и сбрасывается в 1.0 при выходе.
var run_metal_multiplier: float = 1.0

## Снимок текущего забега (дистанция, ракета, враги, карточки и т.д.).
## Пустой словарь — забега нет. Сохраняется вместе с прогрессом и позволяет
## продолжить забег после выхода в магазин или сворачивания приложения.
var run_snapshot: Dictionary = {}

## Накопленная дробная часть бонуса металла, чтобы +10% не терялись на мелких дропах.
var _metal_fraction: float = 0.0

var _loaded: bool = false
var _loading: bool = false
var _web_storage: bool = false
var _save_in_flight: bool = false
var _save_pending: bool = false
var _save_countdown: float = -1.0
## Осталось секунд до следующей разрешённой выгрузки в облако.
var _cloud_cooldown: float = 0.0
## Есть невыгруженные изменения, ждущие облака.
var _cloud_dirty: bool = false
## Запрошено немедленное сохранение (обход троттлинга), ждёт завершения.
var _immediate_pending: bool = false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _web_storage = OS.has_feature(&"web")
    load_save()


func _process(delta: float) -> void:
    if _cloud_cooldown > 0.0:
        _cloud_cooldown = maxf(0.0, _cloud_cooldown - delta)
        if _cloud_cooldown <= 0.0 and _cloud_dirty and not _save_in_flight:
            _try_upload_cloud()

    if _save_countdown < 0.0:
        return
    _save_countdown -= delta
    if _save_countdown <= 0.0:
        _save_countdown = -1.0
        save()


func _notification(what: int) -> void:
    # Не теряем металл, если игрок свернул вкладку или закрыл игру сразу
    # после подобранного дропа, не дождавшись отложенного сохранения.
    # Это явный момент — облако обновляем немедленно, без троттлинга.
    match what:
        NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, \
        NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
            save(true)


func is_loaded() -> bool:
    return _loaded


func add_metal(amount: int = 1) -> void:
    if amount <= 0:
        return

    _metal_fraction += float(amount) * get_metal_multiplier()
    var whole := int(floor(_metal_fraction))
    if whole <= 0:
        return
    _metal_fraction -= float(whole)
    metal += whole
    metal_changed.emit(metal)
    _update_record_metal(metal)
    # Дропы приходят часто; пишем их пачкой, но обязательно сохраняем
    # прогресс, даже если рекорд по металлу не обновился.
    queue_save(1.0)


func reset_metal() -> void:
    metal = 0
    _metal_fraction = 0.0
    metal_changed.emit(metal)


## Полностью удаляет сохранение и сбрасывает прогресс в памяти.
## Нужно для отладки «с нуля». Настройки звука не сбрасываются.
func reset_save() -> void:
    var keep_music_muted := music_muted
    var keep_sfx_muted := sfx_muted

    metal = 0
    record_distance = 0.0
    record_metal = 0
    _metal_fraction = 0.0
    upgrade_levels.clear()
    upgrade_points = 0
    unlocked_cards.clear()
    active_challenges.clear()
    run_metal_multiplier = 1.0
    run_snapshot.clear()
    music_muted = keep_music_muted
    sfx_muted = keep_sfx_muted

    metal_changed.emit(metal)
    record_distance_changed.emit(record_distance)
    record_metal_changed.emit(record_metal)
    free_points_changed.emit(upgrade_points)
    upgrades_changed.emit()
    challenges_changed.emit()

    if _web_storage:
        Bridge.storage.delete(STORAGE_KEY, _on_web_storage_deleted)
    else:
        _delete_local_save()
        _save_after_reset()


func submit_distance(distance: float) -> void:
    if distance <= record_distance:
        return
    record_distance = distance
    record_distance_changed.emit(record_distance)
    save()


## Снимок текущего забега для продолжения после магазина/сворачивания.
func get_run_snapshot() -> Dictionary:
    return run_snapshot.duplicate(true)


## Обновляет снимок забега. immediate=true — сохранить немедленно (магазин,
## сворачивание), иначе облако обновится по троттлингу.
func set_run_snapshot(data: Dictionary, immediate: bool = false) -> void:
    run_snapshot = data.duplicate(true)
    save(immediate)


## Забывает забег (например, после смерти) и сразу сохраняет.
func clear_run_snapshot() -> void:
    if run_snapshot.is_empty():
        return
    run_snapshot.clear()
    save(true)


func get_upgrade_def(id: StringName) -> UpgradeDef:
    return UPGRADE_DEFS.get(id) as UpgradeDef


func get_upgrade_level(id: StringName) -> int:
    return int(upgrade_levels.get(id, 0))


## Сколько очков улучшений уже куплено всего. Распределение очков
## по строкам не меняет это число, поэтому цена не «сбрасывается»
## при перекидывании очков между улучшениями.
func get_points_purchased() -> int:
    var total := upgrade_points
    for id in UPGRADE_ORDER:
        total += get_upgrade_level(id)
    return total


## Цена следующего очка. n — уже купленные очки, поэтому первое очко
## стоит 200, второе — 208 и т.д.
func get_next_point_price() -> int:
    var n := float(get_points_purchased())
    var price := float(POINT_PRICE_BASE) + POINT_PRICE_GROWTH * pow(n, POINT_PRICE_EXPONENT)
    return maxi(1, int(ceil(price)))


func has_upgrade_capacity() -> bool:
    for id in UPGRADE_ORDER:
        if not is_upgrade_maxed(id):
            return true
    return false


func can_buy_upgrade_point() -> bool:
    return has_upgrade_capacity() and metal >= get_next_point_price()


func is_upgrade_maxed(id: StringName) -> bool:
    var def := get_upgrade_def(id)
    if def == null:
        return true
    return def.is_maxed(get_upgrade_level(id))


func buy_upgrade_point() -> bool:
    if not can_buy_upgrade_point():
        return false
    metal -= get_next_point_price()
    upgrade_points += 1
    metal_changed.emit(metal)
    free_points_changed.emit(upgrade_points)
    upgrades_changed.emit()
    save()
    return true


func allocate_upgrade_point(id: StringName) -> bool:
    if upgrade_points <= 0 or is_upgrade_maxed(id):
        return false
    var def := get_upgrade_def(id)
    if def == null:
        return false

    var level := get_upgrade_level(id)
    upgrade_levels[id] = level + 1
    upgrade_points -= 1
    if def.unlock_card != null:
        unlocked_cards[def.unlock_card.id] = true

    free_points_changed.emit(upgrade_points)
    upgrade_point_allocated.emit(id)
    upgrades_changed.emit()
    save()
    return true


func deallocate_upgrade_point(id: StringName) -> bool:
    # Нельзя снять очко с улучшения «Челленджи», пока забег активен.
    if id == UPGRADE_CHALLENGES and not run_snapshot.is_empty():
        return false
    var level := get_upgrade_level(id)
    if level <= 0:
        return false

    if level <= 1:
        upgrade_levels.erase(id)
    else:
        upgrade_levels[id] = level - 1
    upgrade_points += 1

    free_points_changed.emit(upgrade_points)
    upgrade_point_deallocated.emit(id)
    upgrades_changed.emit()
    save()
    return true


func is_card_unlocked(id: StringName) -> bool:
    return bool(unlocked_cards.get(id, false))


func unlock_card(id: StringName) -> void:
    if id == &"" or is_card_unlocked(id):
        return
    unlocked_cards[id] = true
    upgrades_changed.emit()
    save()


func get_challenge_def(id: StringName) -> ChallengeDef:
    return CHALLENGE_DEFS.get(id) as ChallengeDef


func is_challenge_active(id: StringName) -> bool:
    return active_challenges.has(id)


func get_active_challenge_count() -> int:
    return active_challenges.size()


## Смена челленджей запрещена, пока забег не уничтожен (есть снимок).
func can_change_challenges() -> bool:
    return run_snapshot.is_empty()


func toggle_challenge(id: StringName, enabled: bool) -> bool:
    if not can_change_challenges():
        return false
    if get_challenge_def(id) == null:
        return false
    if enabled:
        if active_challenges.has(id):
            return true
        active_challenges.append(id)
    else:
        if not active_challenges.has(id):
            return true
        active_challenges.erase(id)
    challenges_changed.emit()
    save()
    return true


func get_damage_bonus() -> float:
    return float(get_upgrade_level(UPGRADE_DAMAGE))


func get_shoot_rate_multiplier() -> float:
    return 1.0 + 0.5 * float(get_upgrade_level(UPGRADE_FIRE_RATE))


func get_bullet_speed_multiplier() -> float:
    return 1.0 + 0.5 * float(get_upgrade_level(UPGRADE_PROJECTILE_SPEED))


## Множитель максимальной скорости ракеты от мета-апгрейда (складывается: +10% за уровень).
func get_move_speed_multiplier() -> float:
    return 1.0 + 0.10 * float(get_upgrade_level(UPGRADE_MOVE_SPEED))


func get_bullet_pierce() -> int:
    return get_upgrade_level(UPGRADE_PIERCING)


func get_metal_multiplier() -> float:
    return (1.0 + 0.25 * float(get_upgrade_level(UPGRADE_MORE_METAL))) * run_metal_multiplier


## Множитель максимального здоровья от мета-апгрейда (складывается: +25% за уровень).
func get_max_hp_multiplier() -> float:
    return 1.0 + 0.25 * float(get_upgrade_level(UPGRADE_MAX_HEALTH))


## Сколько ХП восстанавливается за каждого убитого врага (не астероида).
func get_regen_per_kill() -> int:
    return get_upgrade_level(UPGRADE_REGENERATION)


## Уровень мета-апгрейда «генератор щита»: сколько процентов щита даётся
## за каждого убитого врага. Складывается со стаками карточки в забеге.
func get_shield_generator_level() -> int:
    return get_upgrade_level(UPGRADE_SHIELD_GENERATOR)


## Сила отталкивания целей пулями при активном отражающем щите.
## Каждый уровень улучшения даёт +20 (1/10 от базовых 200). Максимум 3 уровня.
func get_bullet_knockback() -> float:
    return float(get_upgrade_level(UPGRADE_BULLET_KNOCKBACK)) * 20.0


func set_music_muted(value: bool) -> void:
    if music_muted == value:
        return
    music_muted = value
    save()


func set_sfx_muted(value: bool) -> void:
    if sfx_muted == value:
        return
    sfx_muted = value
    save()


func _update_record_metal(value: int) -> void:
    if value <= record_metal:
        return
    record_metal = value
    record_metal_changed.emit(record_metal)


## Сохраняет прогресс. Локальный файл пишется сразу (дёшево), а выгрузка в
## облако (Bridge.storage) троттлится: не чаще CLOUD_MIN_INTERVAL секунд.
## immediate=true обходит троттлинг — для явных моментов (сворачивание,
## смерть, выход в магазин).
func save(immediate: bool = false) -> void:
    _save_countdown = -1.0
    if not _loaded:
        _save_pending = true
        if immediate:
            _immediate_pending = true
        return

    _save_local_save(_build_save_data())

    if not _web_storage:
        return

    _cloud_dirty = true
    if immediate:
        _cloud_cooldown = 0.0
        _immediate_pending = true
    _try_upload_cloud()


func queue_save(delay: float = 1.0) -> void:
    if delay <= 0.0:
        save()
        return
    if _save_countdown < 0.0:
        _save_countdown = delay
    else:
        _save_countdown = maxf(_save_countdown, delay)


## Пытается выгрузить сохранение в облако, если это разрешено троттлингом
## и нет активного запроса. Немедленный запрос (_immediate_pending) бьёт
## троттлинг, но не «запрос в полёте».
func _try_upload_cloud() -> void:
    if not _web_storage or _save_in_flight:
        return
    if _cloud_cooldown > 0.0 and not _immediate_pending:
        return
    if not _cloud_dirty and not _immediate_pending:
        return

    _save_in_flight = true
    _cloud_dirty = false
    _immediate_pending = false
    _cloud_cooldown = CLOUD_MIN_INTERVAL
    # В облако — только статистика, без снимка забега.
    Bridge.storage.set(STORAGE_KEY, _build_save_data(false), _on_web_storage_saved)


func load_save() -> void:
    if _loaded or _loading:
        return
    _loading = true

    if _web_storage:
        Bridge.storage.get(STORAGE_KEY, _on_web_storage_loaded, true)
    else:
        _load_local_save()


func _build_save_data(include_run: bool = true) -> Dictionary:
    var upgrades: Dictionary = {}
    for id in UPGRADE_ORDER:
        var level := get_upgrade_level(id)
        if level > 0:
            upgrades[String(id)] = level

    var unlocks: Dictionary = {}
    for id in unlocked_cards.keys():
        if bool(unlocked_cards[id]):
            unlocks[String(id)] = true

    var data := {
        "version": SAVE_VERSION,
        "record_distance": record_distance,
        "metal": metal,
        "record_metal": record_metal,
        "metal_fraction": _metal_fraction,
        "upgrade_levels": upgrades,
        "upgrade_points": upgrade_points,
        "unlocked_cards": unlocks,
        "active_challenges": _active_challenge_strings(),
        "music_muted": music_muted,
        "sfx_muted": sfx_muted,
    }
    # Снимок забега хранится только локально: в облако уходит лишь статистика.
    if include_run:
        data["run"] = run_snapshot
    return data


func _apply_save_data(data: Dictionary) -> void:
    record_distance = float(data.get("record_distance", 0.0))
    metal = int(data.get("metal", 0))
    record_metal = int(data.get("record_metal", 0))
    _metal_fraction = float(data.get("metal_fraction", 0.0))
    upgrade_points = maxi(int(data.get("upgrade_points", 0)), 0)
    music_muted = bool(data.get("music_muted", false))
    sfx_muted = bool(data.get("sfx_muted", false))

    var run: Variant = data.get("run", {})
    run_snapshot = run if typeof(run) == TYPE_DICTIONARY else {}

    upgrade_levels.clear()
    var upgrades: Variant = data.get("upgrade_levels", {})
    if typeof(upgrades) == TYPE_DICTIONARY:
        for key in upgrades:
            var id := StringName(key)
            var def := get_upgrade_def(id)
            if def == null:
                continue
            var level := maxi(int(upgrades[key]), 0)
            if def.max_level > 0:
                level = mini(level, def.max_level)
            if level > 0:
                upgrade_levels[id] = level

    unlocked_cards.clear()
    var unlocks: Variant = data.get("unlocked_cards", {})
    if typeof(unlocks) == TYPE_DICTIONARY:
        for key in unlocks:
            if bool(unlocks[key]):
                unlocked_cards[StringName(key)] = true

    active_challenges.clear()
    var challenges: Variant = data.get("active_challenges", [])
    if typeof(challenges) == TYPE_ARRAY:
        for key in challenges:
            var cid := StringName(String(key))
            if get_challenge_def(cid) != null and not active_challenges.has(cid):
                active_challenges.append(cid)
    challenges_changed.emit()

    metal_changed.emit(metal)
    record_distance_changed.emit(record_distance)
    record_metal_changed.emit(record_metal)
    free_points_changed.emit(upgrade_points)
    upgrades_changed.emit()


func _mark_loaded() -> void:
    _loading = false
    if _loaded:
        return
    _loaded = true
    loaded.emit()
    if _save_pending:
        _save_pending = false
        save(_immediate_pending)
        _immediate_pending = false


func _on_web_storage_loaded(success: bool, data: Variant) -> void:
    if not success:
        push_warning("GameState: не удалось прочитать сохранение из Bridge.storage")
        _apply_save_data({})
        _mark_loaded()
        return

    var save_data: Dictionary = {}
    if typeof(data) == TYPE_DICTIONARY:
        save_data = data
    elif typeof(data) == TYPE_STRING and not String(data).is_empty():
        var json := JSON.new()
        if json.parse(String(data)) == OK and typeof(json.data) == TYPE_DICTIONARY:
            save_data = json.data

    _apply_save_data(save_data)
    # Облако хранит только статистику; снимок забега читаем из локального файла.
    run_snapshot = _load_local_run()
    _mark_loaded()


func _load_local_save() -> void:
    var data: Dictionary = {}
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        data["record_distance"] = float(cfg.get_value(SAVE_SECTION, "record_distance", 0.0))
        data["metal"] = int(cfg.get_value(SAVE_SECTION, "metal", 0))
        data["record_metal"] = int(cfg.get_value(SAVE_SECTION, "record_metal", 0))
        data["metal_fraction"] = float(cfg.get_value(SAVE_SECTION, "metal_fraction", 0.0))
        data["music_muted"] = bool(cfg.get_value(SETTINGS_SECTION, "music_muted", false))
        data["sfx_muted"] = bool(cfg.get_value(SETTINGS_SECTION, "sfx_muted", false))

        var upgrades: Dictionary = {}
        for id in UPGRADE_ORDER:
            var level := int(cfg.get_value(UPGRADES_SECTION, String(id), 0))
            if level > 0:
                upgrades[String(id)] = level
        data["upgrade_levels"] = upgrades
        data["upgrade_points"] = maxi(int(cfg.get_value(UPGRADES_SECTION, "points", 0)), 0)

        var unlocks: Dictionary = {}
        if cfg.has_section(UNLOCKS_SECTION):
            for key in cfg.get_section_keys(UNLOCKS_SECTION):
                if bool(cfg.get_value(UNLOCKS_SECTION, key, false)):
                    unlocks[String(key)] = true
        data["unlocked_cards"] = unlocks

        var challenges: Array = []
        if cfg.has_section(CHALLENGES_SECTION):
            for key in cfg.get_section_keys(CHALLENGES_SECTION):
                if bool(cfg.get_value(CHALLENGES_SECTION, key, false)):
                    challenges.append(key)
        data["active_challenges"] = challenges

        var run := _load_local_run()
        if not run.is_empty():
            data["run"] = run

    _apply_save_data(data)
    _mark_loaded()


## Читает снимок забега из локального файла (в облаке его нет).
func _load_local_run() -> Dictionary:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return {}
    var run_json := String(cfg.get_value(SAVE_SECTION, "run_json", ""))
    if run_json.is_empty():
        return {}
    var json := JSON.new()
    if json.parse(run_json) == OK and typeof(json.data) == TYPE_DICTIONARY:
        return json.data
    return {}


func _on_web_storage_saved(success: bool) -> void:
    _save_in_flight = false
    if not success:
        push_warning("GameState: не удалось записать сохранение в Bridge.storage")
        _cloud_dirty = true
        _cloud_cooldown = minf(_cloud_cooldown, 2.0)
        return
    # Изменения, пришедшие во время запроса, выгрузим, когда позволит троттлинг
    # (или сразу, если ждут немедленного сохранения).
    if _cloud_dirty or _immediate_pending:
        _try_upload_cloud()


func _save_local_save(data: Dictionary) -> void:
    var cfg := ConfigFile.new()
    cfg.set_value(SAVE_SECTION, "record_distance", float(data.get("record_distance", 0.0)))
    cfg.set_value(SAVE_SECTION, "metal", int(data.get("metal", 0)))
    cfg.set_value(SAVE_SECTION, "record_metal", int(data.get("record_metal", 0)))
    cfg.set_value(SAVE_SECTION, "metal_fraction", float(data.get("metal_fraction", 0.0)))
    cfg.set_value(SETTINGS_SECTION, "music_muted", bool(data.get("music_muted", false)))
    cfg.set_value(SETTINGS_SECTION, "sfx_muted", bool(data.get("sfx_muted", false)))

    var upgrades: Variant = data.get("upgrade_levels", {})
    if typeof(upgrades) == TYPE_DICTIONARY:
        for key in upgrades:
            cfg.set_value(UPGRADES_SECTION, String(key), int(upgrades[key]))
    cfg.set_value(UPGRADES_SECTION, "points", int(data.get("upgrade_points", 0)))

    var unlocks: Variant = data.get("unlocked_cards", {})
    if typeof(unlocks) == TYPE_DICTIONARY:
        for key in unlocks:
            if bool(unlocks[key]):
                cfg.set_value(UNLOCKS_SECTION, String(key), true)

    var challenges: Variant = data.get("active_challenges", [])
    if typeof(challenges) == TYPE_ARRAY:
        for key in challenges:
            cfg.set_value(CHALLENGES_SECTION, String(key), true)

    var run: Variant = data.get("run", {})
    cfg.set_value(SAVE_SECTION, "run_json", JSON.stringify(run if typeof(run) == TYPE_DICTIONARY else {}))
    cfg.save(SAVE_PATH)


func _delete_local_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _on_web_storage_deleted(_success: bool) -> void:
    _save_after_reset()


func _save_after_reset() -> void:
    if _loaded:
        save()


func _active_challenge_strings() -> Array:
    var result: Array = []
    for id in active_challenges:
        result.append(String(id))
    return result
