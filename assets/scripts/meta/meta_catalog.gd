class_name MetaCatalog
extends RefCounted

## Каталог мета-контента: идентификаторы, порядок отображения и ресурсы.
## Раньше жил константами внутри GameState и делал autoload ещё более крупным.

const UPGRADE_DAMAGE: StringName = &"damage"
const UPGRADE_FIRE_RATE: StringName = &"fire_rate"
const UPGRADE_PROJECTILE_SPEED: StringName = &"projectile_speed"
const UPGRADE_MOVE_SPEED: StringName = &"move_speed"
const UPGRADE_PIERCING: StringName = &"piercing"
const UPGRADE_MORE_METAL: StringName = &"more_metal"
const UPGRADE_MAX_HEALTH: StringName = &"max_health"
const UPGRADE_REGENERATION: StringName = &"regeneration"
const UPGRADE_SHIELD_GENERATOR: StringName = &"shield_generator"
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
	UPGRADE_BIG_SELECTION: preload("res://assets/resources/upgrades/big_selection.tres"),
	UPGRADE_CHALLENGES: preload("res://assets/resources/upgrades/challenges.tres"),
}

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


static func get_upgrade_def(id: StringName) -> UpgradeDef:
	return UPGRADE_DEFS.get(id) as UpgradeDef


static func get_challenge_def(id: StringName) -> ChallengeDef:
	return CHALLENGE_DEFS.get(id) as ChallengeDef
