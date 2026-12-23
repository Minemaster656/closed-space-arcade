class_name MetaProgressionService
extends Node

## Application-интерфейс метапрогрессии для UI.
## Магазин и экраны челленджей видят только этот API, а не внутренние словари
## PlayerProgress/ChallengeSelection/RunSnapshotStore.

signal metal_changed(total: int)
signal golden_spheres_changed(total: int)
signal record_distance_changed(value: float)
signal upgrades_changed
signal free_points_changed(value: int)
signal upgrade_point_allocated(id: StringName)
signal upgrade_point_deallocated(id: StringName)
signal challenges_changed
signal run_changed
signal selected_ship_changed(id: StringName)
signal unlock_granted(id: StringName)
signal unlock_available(id: StringName)

var _progress: PlayerProgress
var _challenges: ChallengeSelection
var _runs: RunSnapshotStore
var _unlocks: UnlockService
var _reset_save: Callable = Callable()

var metal: int:
	get:
		return _progress.metal if _progress != null else 0

var golden_spheres: int:
	get:
		return _progress.golden_spheres if _progress != null else 0

var upgrade_points: int:
	get:
		return _progress.upgrade_points if _progress != null else 0

var record_distance: float:
	get:
		return _progress.record_distance if _progress != null else 0.0


func setup(
	progress: PlayerProgress,
	challenges: ChallengeSelection,
	runs: RunSnapshotStore,
	reset_save: Callable = Callable(),
	unlocks: UnlockService = null
) -> void:
	_progress = progress
	_challenges = challenges
	_runs = runs
	_reset_save = reset_save
	_unlocks = unlocks

	if _unlocks != null:
		_unlocks.unlock_granted.connect(func(id: StringName) -> void: unlock_granted.emit(id))
		_unlocks.unlock_available.connect(func(id: StringName) -> void: unlock_available.emit(id))

	_progress.metal_changed.connect(func(value: int) -> void: metal_changed.emit(value))
	_progress.golden_spheres_changed.connect(func(value: int) -> void: golden_spheres_changed.emit(value))
	_progress.record_distance_changed.connect(func(value: float) -> void: record_distance_changed.emit(value))
	_progress.upgrades_changed.connect(func() -> void: upgrades_changed.emit())
	_progress.free_points_changed.connect(func(value: int) -> void: free_points_changed.emit(value))
	_progress.upgrade_point_allocated.connect(func(id: StringName) -> void: upgrade_point_allocated.emit(id))
	_progress.upgrade_point_deallocated.connect(func(id: StringName) -> void: upgrade_point_deallocated.emit(id))
	_progress.selected_ship_changed.connect(func(id: StringName) -> void: selected_ship_changed.emit(id))
	_challenges.challenges_changed.connect(func() -> void: challenges_changed.emit())
	_runs.run_changed.connect(func() -> void: run_changed.emit())


# --- Запросы ---------------------------------------------------------------

func get_upgrade_order() -> Array[StringName]:
	return MetaCatalog.UPGRADE_ORDER


func get_challenge_order() -> Array[StringName]:
	return MetaCatalog.CHALLENGE_ORDER


func get_upgrade_def(id: StringName) -> UpgradeDef:
	return _progress.get_upgrade_def(id) if _progress != null else null


func get_upgrade_level(id: StringName) -> int:
	return _progress.get_upgrade_level(id) if _progress != null else 0


func get_challenge_def(id: StringName) -> ChallengeDef:
	return _challenges.get_challenge_def(id) if _challenges != null else null


func is_challenge_active(id: StringName) -> bool:
	return _challenges != null and _challenges.is_challenge_active(id)


func get_active_challenge_count() -> int:
	return _challenges.get_active_count() if _challenges != null else 0


func has_challenges_unlocked() -> bool:
	return _progress != null and _progress.has_challenges_unlocked()


func has_upgrade_capacity() -> bool:
	return _progress != null and _progress.has_upgrade_capacity()


func get_next_point_price() -> int:
	return _progress.get_next_point_price() if _progress != null else 0


func can_afford_point() -> bool:
	return _progress != null and _progress.can_buy_upgrade_point()


func spend_golden_spheres(amount: int) -> bool:
	return _progress != null and _progress.spend_golden_spheres(amount)


## Смена челленджей запрещена, пока существует незавершённый забег.
func can_change_challenges() -> bool:
	return _runs == null or not _runs.has_run()


func has_run() -> bool:
	return _runs != null and _runs.has_run()


## --- Разблокировки ---------------------------------------------------------

func get_unlock_def(id: StringName) -> UnlockDef:
	return UnlockCatalog.get_def(id)


func is_unlocked(id: StringName) -> bool:
	return _unlocks != null and _unlocks.is_unlocked(id)


func is_unlock_available(id: StringName) -> bool:
	return _unlocks != null and _unlocks.is_available(id)


func get_ship_unlock_id(ship_id: StringName) -> StringName:
	return UnlockCatalog.get_ship_unlock_id(ship_id)


func get_ship_unlock_def(ship_id: StringName) -> UnlockDef:
	return UnlockCatalog.get_def(UnlockCatalog.get_ship_unlock_id(ship_id))


func get_ship_unlock_cost(ship_id: StringName) -> int:
	var def := get_ship_unlock_def(ship_id)
	return def.cost_metal if def != null else 0


func is_ship_unlocked(ship_id: StringName) -> bool:
	var ship := ShipCatalog.get_by_id(ship_id)
	if ship == null:
		return false
	if ship.unlocked_by_default:
		return true
	return _unlocks != null and _unlocks.is_unlocked(UnlockCatalog.get_ship_unlock_id(ship_id))


## Условие разблокировки корабля выполнено, но он ещё не куплен.
func is_ship_unlockable(ship_id: StringName) -> bool:
	if is_ship_unlocked(ship_id):
		return false
	if _unlocks == null:
		return false
	return _unlocks.is_available(UnlockCatalog.get_ship_unlock_id(ship_id))


func can_buy_ship(ship_id: StringName) -> bool:
	if not can_change_ship() or is_ship_unlocked(ship_id):
		return false
	if ShipCatalog.get_by_id(ship_id) == null or _unlocks == null:
		return false
	return _unlocks.can_purchase(UnlockCatalog.get_ship_unlock_id(ship_id))


func buy_ship(ship_id: StringName) -> bool:
	if not can_change_ship() or is_ship_unlocked(ship_id):
		return false
	if ShipCatalog.get_by_id(ship_id) == null or _unlocks == null:
		return false
	return _unlocks.purchase(UnlockCatalog.get_ship_unlock_id(ship_id))


## --- Корабли ---------------------------------------------------------------

## Id выбранного корабля. Если игрок ещё не выбирал (или выбранный корабль
## ещё не открыт), отдаёт корабль по умолчанию.
func get_selected_ship_id() -> StringName:
	if _progress != null and _progress.selected_ship != &"":
		if is_ship_unlocked(_progress.selected_ship):
			return _progress.selected_ship
	var fallback := ShipCatalog.get_default()
	return fallback.id if fallback != null else &""


func get_selected_ship() -> ShipDef:
	var def := ShipCatalog.get_by_id(get_selected_ship_id())
	return def if def != null else ShipCatalog.get_default()


## Во время забега корабль менять нельзя: с ним вышли, с ним и продолжаем.
func can_change_ship() -> bool:
	return not has_run()


# --- Мета-множители для забега ---------------------------------------------

func get_damage_bonus() -> float:
	return _progress.get_damage_bonus() if _progress != null else 0.0


func get_shoot_rate_multiplier() -> float:
	return _progress.get_shoot_rate_multiplier() if _progress != null else 1.0


func get_bullet_speed_multiplier() -> float:
	return _progress.get_bullet_speed_multiplier() if _progress != null else 1.0


func get_move_speed_multiplier() -> float:
	return _progress.get_move_speed_multiplier() if _progress != null else 1.0


func get_bullet_pierce() -> int:
	return _progress.get_bullet_pierce() if _progress != null else 0


func get_max_hp_multiplier() -> float:
	return _progress.get_max_hp_multiplier() if _progress != null else 1.0


# --- Команды ---------------------------------------------------------------

func buy_point() -> bool:
	return _progress != null and _progress.buy_upgrade_point()


## Потратить свободное очко на улучшение (команда UnlockUpgrade).
func unlock_upgrade(id: StringName) -> bool:
	if _progress == null:
		return false
	return UnlockUpgradeCommand.new(id).execute(_progress)


## Снять очко с улучшения. «Челленджи» нельзя трогать во время забега.
func lock_upgrade(id: StringName) -> bool:
	if _progress == null:
		return false
	if id == MetaCatalog.UPGRADE_CHALLENGES and not can_change_challenges():
		return false
	return _progress.deallocate_upgrade_point(id)


func toggle_challenge(id: StringName, enabled: bool) -> bool:
	if _challenges == null or not can_change_challenges():
		return false
	return _challenges.toggle(id, enabled)


func select_ship(id: StringName) -> bool:
	if _progress == null or not can_change_ship():
		return false
	if ShipCatalog.get_by_id(id) == null or not is_ship_unlocked(id):
		return false
	return _progress.set_selected_ship(id)


func reset_progress() -> void:
	if _reset_save.is_valid():
		_reset_save.call()
		return
	if _progress != null:
		_progress.reset_state()
	if _unlocks != null:
		_unlocks.reset_state()
	if _challenges != null:
		_challenges.reset_state()
	if _runs != null:
		_runs.clear_snapshot(false)


func destroy_run() -> void:
	if _runs != null:
		_runs.clear_snapshot(true)
