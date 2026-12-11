class_name ChallengeSelection
extends Node

## Выбранные игроком челленджи. Хранит только выбор и каталог,
## а правила челленджей живут в ChallengeHandler.

signal challenges_changed
signal save_requested(immediate: bool)

var active_challenges: Array[StringName] = []


func get_challenge_def(id: StringName) -> ChallengeDef:
	return MetaCatalog.get_challenge_def(id)


func is_challenge_active(id: StringName) -> bool:
	return active_challenges.has(id)


func get_active_count() -> int:
	return active_challenges.size()


func toggle(id: StringName, enabled: bool) -> bool:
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
	save_requested.emit(false)
	return true


func reset_state() -> void:
	active_challenges.clear()
	challenges_changed.emit()


func to_save_data() -> Dictionary:
	var result: Array = []
	for id in active_challenges:
		result.append(String(id))
	return {"active_challenges": result}


func apply_save_data(data: Dictionary) -> void:
	active_challenges.clear()
	var challenges: Variant = data.get("active_challenges", [])
	if typeof(challenges) == TYPE_ARRAY:
		for key in challenges:
			var id := StringName(String(key))
			if get_challenge_def(id) != null and not active_challenges.has(id):
				active_challenges.append(id)
	challenges_changed.emit()
