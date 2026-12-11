class_name UnlockUpgradeCommand
extends RefCounted

## Application-команда: потратить свободное очко на мета-улучшение.
## UI не трогает словари прогрессии — только просит выполнить команду.

var id: StringName


func _init(upgrade_id: StringName) -> void:
	id = upgrade_id


func execute(progress: PlayerProgress) -> bool:
	if progress == null:
		return false
	return progress.allocate_upgrade_point(id)
