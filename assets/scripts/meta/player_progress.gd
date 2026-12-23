class_name PlayerProgress
extends Node

## Мета-прогресс игрока: металл, рекорды, купленные улучшения и разблокировки.
## Не знает о забеге, сценах и UI — только состояние + сигналы для презентации.

signal metal_changed(total: int)
signal golden_spheres_changed(total: int)
signal record_distance_changed(value: float)
signal record_metal_changed(value: int)
signal upgrades_changed
signal free_points_changed(value: int)
signal upgrade_point_allocated(id: StringName)
signal upgrade_point_deallocated(id: StringName)
signal selected_ship_changed(id: StringName)
## Запрос на сохранение: false — обычное, true — немедленное (обходит троттлинг).
signal save_requested(immediate: bool)
## Дешёвые изменения (металл) пишутся пачкой.
signal save_queued

const POINT_PRICE_BASE: int = 5
const POINT_PRICE_GROWTH: float = 2.0
const POINT_PRICE_EXPONENT: float = 1.35

var metal: int = 0
var golden_spheres: int = 0
var record_distance: float = 0.0
var record_metal: int = 0
var upgrade_levels: Dictionary = {}
## Купленные, но ещё не распределённые очки улучшений.
var upgrade_points: int = 0
var unlocked_cards: Dictionary = {}
var music_muted: bool = false
var sfx_muted: bool = false

## Выбранный в верфи корабль. Пустая строка — ещё не выбирали, тогда берётся
## корабль по умолчанию из ShipCatalog.
var selected_ship: StringName = &""

## Множитель металла от активных челленджей. Выставляется ChallengeSystem
## на время забега и сбрасывается в 1.0 при выходе.
var run_metal_multiplier: float = 1.0

var _metal_fraction: float = 0.0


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
    save_queued.emit()


## Списать металл (покупка в мета-прогрессе). Возвращает false, если не хватает.
func spend_metal(amount: int, request_save: bool = true) -> bool:
    if amount <= 0 or metal < amount:
        return false
    metal -= amount
    metal_changed.emit(metal)
    if request_save:
        save_requested.emit(false)
    return true


func add_golden_spheres(amount: int = 1) -> void:
    if amount <= 0:
        return
    golden_spheres += amount
    golden_spheres_changed.emit(golden_spheres)
    save_queued.emit()


## Списать золотые сферы (реролл карточек, покупки). Возвращает false, если не хватает.
func spend_golden_spheres(amount: int, request_save: bool = true) -> bool:
    if amount <= 0 or golden_spheres < amount:
        return false
    golden_spheres -= amount
    golden_spheres_changed.emit(golden_spheres)
    if request_save:
        save_requested.emit(false)
    return true


func reset_metal() -> void:
    metal = 0
    _metal_fraction = 0.0
    metal_changed.emit(metal)


## Сбрасывает прогресс в памяти, сохраняя настройки звука.
func reset_state() -> void:
    metal = 0
    golden_spheres = 0
    record_distance = 0.0
    record_metal = 0
    _metal_fraction = 0.0
    upgrade_levels.clear()
    upgrade_points = 0
    unlocked_cards.clear()
    run_metal_multiplier = 1.0
    selected_ship = &""

    metal_changed.emit(metal)
    golden_spheres_changed.emit(golden_spheres)
    record_distance_changed.emit(record_distance)
    record_metal_changed.emit(record_metal)
    free_points_changed.emit(upgrade_points)
    upgrades_changed.emit()
    selected_ship_changed.emit(selected_ship)


func submit_distance(distance: float) -> void:
    if distance <= record_distance:
        return
    record_distance = distance
    record_distance_changed.emit(record_distance)
    save_requested.emit(false)


func get_upgrade_def(id: StringName) -> UpgradeDef:
    return MetaCatalog.get_upgrade_def(id)


func get_upgrade_level(id: StringName) -> int:
    return int(upgrade_levels.get(id, 0))


## Сколько очков улучшений уже куплено всего. Распределение очков
## по строкам не меняет это число, поэтому цена не «сбрасывается»
## при перекидывании очков между улучшениями.
func get_points_purchased() -> int:
    var total := upgrade_points
    for id in MetaCatalog.UPGRADE_ORDER:
        total += get_upgrade_level(id)
    return total


## Цена следующего очка в золотых сферах. n — уже купленные очки,
## поэтому первое очко стоит 5 сфер, дальше цена растёт по степенной кривой.
func get_next_point_price() -> int:
    var n := float(get_points_purchased())
    var price := float(POINT_PRICE_BASE) + POINT_PRICE_GROWTH * pow(n, POINT_PRICE_EXPONENT)
    return maxi(1, int(ceil(price)))


func has_upgrade_capacity() -> bool:
    for id in MetaCatalog.UPGRADE_ORDER:
        if not is_upgrade_maxed(id):
            return true
    return false


func can_buy_upgrade_point() -> bool:
    return has_upgrade_capacity() and golden_spheres >= get_next_point_price()


func is_upgrade_maxed(id: StringName) -> bool:
    var def := get_upgrade_def(id)
    if def == null:
        return true
    return def.is_maxed(get_upgrade_level(id))


func buy_upgrade_point() -> bool:
    if not can_buy_upgrade_point():
        return false
    golden_spheres -= get_next_point_price()
    upgrade_points += 1
    golden_spheres_changed.emit(golden_spheres)
    free_points_changed.emit(upgrade_points)
    upgrades_changed.emit()
    save_requested.emit(false)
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
    save_requested.emit(false)
    return true


func deallocate_upgrade_point(id: StringName) -> bool:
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
    save_requested.emit(false)
    return true


func is_card_unlocked(id: StringName) -> bool:
    return bool(unlocked_cards.get(id, false))


func unlock_card(id: StringName) -> void:
    if id == &"" or is_card_unlocked(id):
        return
    unlocked_cards[id] = true
    upgrades_changed.emit()
    save_requested.emit(false)


func get_damage_bonus() -> float:
    return float(get_upgrade_level(MetaCatalog.UPGRADE_DAMAGE))


func get_shoot_rate_multiplier() -> float:
    return 1.0 + 0.5 * float(get_upgrade_level(MetaCatalog.UPGRADE_FIRE_RATE))


func get_bullet_speed_multiplier() -> float:
    return 1.0 + 0.5 * float(get_upgrade_level(MetaCatalog.UPGRADE_PROJECTILE_SPEED))


## Множитель максимальной скорости ракеты от мета-апгрейда (+10% за уровень).
func get_move_speed_multiplier() -> float:
    return 1.0 + 0.10 * float(get_upgrade_level(MetaCatalog.UPGRADE_MOVE_SPEED))


func get_bullet_pierce() -> int:
    return get_upgrade_level(MetaCatalog.UPGRADE_PIERCING)


func get_metal_multiplier() -> float:
    return (1.0 + 0.25 * float(get_upgrade_level(MetaCatalog.UPGRADE_MORE_METAL))) * run_metal_multiplier


## Множитель максимального здоровья от мета-апгрейда (+25% за уровень).
func get_max_hp_multiplier() -> float:
    return 1.0 + 0.25 * float(get_upgrade_level(MetaCatalog.UPGRADE_MAX_HEALTH))


## Сколько ХП восстанавливается за каждого убитого врага (не астероида).
func get_regen_per_kill() -> int:
    return get_upgrade_level(MetaCatalog.UPGRADE_REGENERATION)


## Уровень мета-апгрейда «генератор щита»: процент щита за убитого врага.
func get_shield_generator_level() -> int:
    return get_upgrade_level(MetaCatalog.UPGRADE_SHIELD_GENERATOR)


func has_challenges_unlocked() -> bool:
    return get_upgrade_level(MetaCatalog.UPGRADE_CHALLENGES) > 0


func set_music_muted(value: bool) -> void:
    if music_muted == value:
        return
    music_muted = value
    save_requested.emit(false)


func set_sfx_muted(value: bool) -> void:
    if sfx_muted == value:
        return
    sfx_muted = value
    save_requested.emit(false)


func set_run_metal_multiplier(value: float) -> void:
    run_metal_multiplier = value


## Выбор корабля — обычное мета-состояние, но менять его во время забега
## запрещает MetaProgressionService.
func set_selected_ship(id: StringName) -> bool:
    if id == &"" or id == selected_ship:
        return false
    selected_ship = id
    selected_ship_changed.emit(selected_ship)
    save_requested.emit(false)
    return true


func to_save_data() -> Dictionary:
    var upgrades: Dictionary = {}
    for id in MetaCatalog.UPGRADE_ORDER:
        var level := get_upgrade_level(id)
        if level > 0:
            upgrades[String(id)] = level

    var unlocks: Dictionary = {}
    for id in unlocked_cards.keys():
        if bool(unlocked_cards[id]):
            unlocks[String(id)] = true

    return {
        "record_distance": record_distance,
        "metal": metal,
        "golden_spheres": golden_spheres,
        "record_metal": record_metal,
        "metal_fraction": _metal_fraction,
        "upgrade_levels": upgrades,
        "upgrade_points": upgrade_points,
        "unlocked_cards": unlocks,
        "music_muted": music_muted,
        "sfx_muted": sfx_muted,
        "selected_ship": String(selected_ship),
    }


func apply_save_data(data: Dictionary) -> void:
    record_distance = float(data.get("record_distance", 0.0))
    metal = int(data.get("metal", 0))
    golden_spheres = int(data.get("golden_spheres", 0))
    record_metal = int(data.get("record_metal", 0))
    _metal_fraction = float(data.get("metal_fraction", 0.0))
    upgrade_points = maxi(int(data.get("upgrade_points", 0)), 0)
    music_muted = bool(data.get("music_muted", false))
    sfx_muted = bool(data.get("sfx_muted", false))
    selected_ship = StringName(String(data.get("selected_ship", "")))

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

    metal_changed.emit(metal)
    golden_spheres_changed.emit(golden_spheres)
    record_distance_changed.emit(record_distance)
    record_metal_changed.emit(record_metal)
    free_points_changed.emit(upgrade_points)
    upgrades_changed.emit()
    selected_ship_changed.emit(selected_ship)


func _update_record_metal(value: int) -> void:
    if value <= record_metal:
        return
    record_metal = value
    record_metal_changed.emit(record_metal)
