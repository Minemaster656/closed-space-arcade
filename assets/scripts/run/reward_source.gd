class_name RewardSource
extends RefCounted

## Источник награды. Используется очередью RunFlow и фильтром CardPool,
## чтобы не сравнивать строковые литералы в разных системах.

enum Type {
	NORMAL,
	COMET,
	LOCATION,
}

const NORMAL: StringName = &"normal"
const COMET: StringName = &"comet"
const LOCATION: StringName = &"location"

const _NAMES: Dictionary = {
	Type.NORMAL: &"normal",
	Type.COMET: &"comet",
	Type.LOCATION: &"location",
}


static func name(type: Type) -> StringName:
	return _NAMES[type]
