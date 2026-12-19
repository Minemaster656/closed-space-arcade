class_name GameStats
extends RefCounted

## Ключи характеристик забега и модификаторов челленджей.
## StatModifier хранит строку в ресурсе, поэтому наружу отдаём StringName
## через этот каталог, а не пишем литералы в игровой логике.

enum Stat {
	DAMAGE,
	SHOOT_COOLDOWN,
	BULLET_SPEED,
	BULLET_PIERCE,
	BULLET_RICOCHET,
	HP,
	MOVE_SPEED,
	WORLD_SPEED,
}

enum Modifier {
	HP,
	DAMAGE,
	ENEMY_SPAWN,
	METAL,
}

enum Operation {
	ADD,
	MUL,
	SET,
}

const OP_ADD: String = "add"
const OP_MUL: String = "mul"
const OP_SET: String = "set"

const _STAT_NAMES: Dictionary = {
	Stat.DAMAGE: &"damage",
	Stat.SHOOT_COOLDOWN: &"shoot_cooldown",
	Stat.BULLET_SPEED: &"bullet_speed",
	Stat.BULLET_PIERCE: &"bullet_pierce",
	Stat.BULLET_RICOCHET: &"bullet_ricochet",
	Stat.HP: &"hp",
	Stat.MOVE_SPEED: &"move_speed",
	Stat.WORLD_SPEED: &"world_speed",
}

const _MODIFIER_NAMES: Dictionary = {
	Modifier.HP: &"hp_multiplier",
	Modifier.DAMAGE: &"damage_multiplier",
	Modifier.ENEMY_SPAWN: &"enemy_spawn_multiplier",
	Modifier.METAL: &"metal_multiplier",
}

const _OPERATION_NAMES: Dictionary = {
	Operation.ADD: OP_ADD,
	Operation.MUL: OP_MUL,
	Operation.SET: OP_SET,
}


static func stat(value: Stat) -> StringName:
	return _STAT_NAMES[value]


static func modifier(value: Modifier) -> StringName:
	return _MODIFIER_NAMES[value]


static func operation(value: Operation) -> String:
	return _OPERATION_NAMES[value]
