class_name SaveRepository
extends Node

## Персистентность прогресса: локальный ConfigFile и облако Bridge.storage.
## Не знает, что именно сохраняет: получает готовый словарь через data_provider.

signal loaded(data: Dictionary)

const SAVE_PATH := "user://save.cfg"
const SAVE_SECTION := "records"
const UPGRADES_SECTION := "upgrades"
const UNLOCKS_SECTION := "unlocks"
const UNLOCK_IDS_SECTION := "unlock_ids"
const UNLOCK_PROGRESS_SECTION := "unlock_progress"
const CHALLENGES_SECTION := "challenges"
const SETTINGS_SECTION := "settings"

## Один ключ на весь прогресс. На вебе читается/пишется через Bridge.storage.
const STORAGE_KEY := "closed_space_arcade_save"

## Минимальный интервал между выгрузками сохранения в облако.
const CLOUD_MIN_INTERVAL: float = 30.0

## Возвращает словарь сохранения. Аргумент include_run=false — данные для облака.
var data_provider: Callable = Callable()

var _web_storage: bool = false
var _loaded: bool = false
var _loading: bool = false
var _save_in_flight: bool = false
var _save_pending: bool = false
var _save_countdown: float = -1.0
var _cloud_cooldown: float = 0.0
var _cloud_dirty: bool = false
var _immediate_pending: bool = false


func _init() -> void:
	_web_storage = OS.has_feature(&"web")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_web_storage = OS.has_feature(&"web")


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


func is_loaded() -> bool:
	return _loaded


func load_save() -> void:
	if _loaded or _loading:
		return
	_loading = true

	if _web_storage:
		Bridge.storage.get(STORAGE_KEY, _on_web_storage_loaded, true)
	else:
		_finish_load(_load_local_save())


func save(immediate: bool = false) -> void:
	_save_countdown = -1.0
	if not _loaded:
		_save_pending = true
		if immediate:
			_immediate_pending = true
		return

	_save_local_save(_build_data(true))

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


## Удаляет сохранение. После удаления состояние можно писать заново.
func delete_save() -> void:
	if _web_storage:
		Bridge.storage.delete(STORAGE_KEY, _on_web_storage_deleted)
	else:
		_delete_local_save()
		if _loaded:
			save()


func _build_data(include_run: bool) -> Dictionary:
	if not data_provider.is_valid():
		return {}
	var value: Variant = data_provider.call(include_run)
	return value if typeof(value) == TYPE_DICTIONARY else {}


func _finish_load(data: Dictionary) -> void:
	_loading = false
	_loaded = true
	loaded.emit(data)
	if _save_pending:
		_save_pending = false
		save(_immediate_pending)
		_immediate_pending = false


func _on_web_storage_loaded(success: bool, data: Variant) -> void:
	if not success:
		push_warning("SaveRepository: не удалось прочитать сохранение из Bridge.storage")
		_finish_load({})
		return

	var save_data: Dictionary = {}
	if typeof(data) == TYPE_DICTIONARY:
		save_data = data
	elif typeof(data) == TYPE_STRING and not String(data).is_empty():
		var json := JSON.new()
		if json.parse(String(data)) == OK and typeof(json.data) == TYPE_DICTIONARY:
			save_data = json.data

	# Облако хранит только статистику; снимок забега читаем локально.
	save_data["run"] = _load_local_run()
	_finish_load(save_data)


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
	Bridge.storage.set(STORAGE_KEY, _build_data(false), _on_web_storage_saved)


func _on_web_storage_saved(success: bool) -> void:
	_save_in_flight = false
	if not success:
		push_warning("SaveRepository: не удалось записать сохранение в Bridge.storage")
		_cloud_dirty = true
		_cloud_cooldown = minf(_cloud_cooldown, 2.0)
		return
	if _cloud_dirty or _immediate_pending:
		_try_upload_cloud()


func _load_local_save() -> Dictionary:
	var data: Dictionary = {}
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		data["record_distance"] = float(cfg.get_value(SAVE_SECTION, "record_distance", 0.0))
		data["metal"] = int(cfg.get_value(SAVE_SECTION, "metal", 0))
		data["golden_spheres"] = int(cfg.get_value(SAVE_SECTION, "golden_spheres", 0))
		data["record_metal"] = int(cfg.get_value(SAVE_SECTION, "record_metal", 0))
		data["metal_fraction"] = float(cfg.get_value(SAVE_SECTION, "metal_fraction", 0.0))
		data["music_muted"] = bool(cfg.get_value(SETTINGS_SECTION, "music_muted", false))
		data["sfx_muted"] = bool(cfg.get_value(SETTINGS_SECTION, "sfx_muted", false))
		data["selected_ship"] = String(cfg.get_value(SAVE_SECTION, "selected_ship", ""))

		var upgrades: Dictionary = {}
		for id in MetaCatalog.UPGRADE_ORDER:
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

		var unlock_ids: Array[String] = []
		if cfg.has_section(UNLOCK_IDS_SECTION):
			for key in cfg.get_section_keys(UNLOCK_IDS_SECTION):
				if bool(cfg.get_value(UNLOCK_IDS_SECTION, key, false)):
					unlock_ids.append(String(key))
		data["unlocks"] = unlock_ids

		var unlock_progress: Dictionary = {}
		if cfg.has_section(UNLOCK_PROGRESS_SECTION):
			for key in cfg.get_section_keys(UNLOCK_PROGRESS_SECTION):
				var value: Variant = cfg.get_value(UNLOCK_PROGRESS_SECTION, key, 0.0)
				if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
					unlock_progress[String(key)] = value
		data["unlocks_progress"] = unlock_progress

		var challenges: Array = []
		if cfg.has_section(CHALLENGES_SECTION):
			for key in cfg.get_section_keys(CHALLENGES_SECTION):
				if bool(cfg.get_value(CHALLENGES_SECTION, key, false)):
					challenges.append(key)
		data["active_challenges"] = challenges

		var run := _load_local_run()
		if not run.is_empty():
			data["run"] = run

	return data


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


func _save_local_save(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SAVE_SECTION, "record_distance", float(data.get("record_distance", 0.0)))
	cfg.set_value(SAVE_SECTION, "metal", int(data.get("metal", 0)))
	cfg.set_value(SAVE_SECTION, "golden_spheres", int(data.get("golden_spheres", 0)))
	cfg.set_value(SAVE_SECTION, "record_metal", int(data.get("record_metal", 0)))
	cfg.set_value(SAVE_SECTION, "metal_fraction", float(data.get("metal_fraction", 0.0)))
	cfg.set_value(SETTINGS_SECTION, "music_muted", bool(data.get("music_muted", false)))
	cfg.set_value(SETTINGS_SECTION, "sfx_muted", bool(data.get("sfx_muted", false)))
	cfg.set_value(SAVE_SECTION, "selected_ship", String(data.get("selected_ship", "")))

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

	var unlock_ids: Variant = data.get("unlocks", [])
	if typeof(unlock_ids) == TYPE_ARRAY or typeof(unlock_ids) == TYPE_PACKED_STRING_ARRAY:
		for id in unlock_ids:
			if String(id) != "":
				cfg.set_value(UNLOCK_IDS_SECTION, String(id), true)

	var unlock_progress: Variant = data.get("unlocks_progress", {})
	if typeof(unlock_progress) == TYPE_DICTIONARY:
		for key in unlock_progress:
			cfg.set_value(UNLOCK_PROGRESS_SECTION, String(key), unlock_progress[key])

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
	if _loaded:
		save()
