class_name CardIds
extends RefCounted

## Идентификаторы карт, на которые ссылается код. Сами ресурсы по-прежнему
## хранят id строкой, но поведение и UI не должны сравнивать литералы.

const BIG_SELECTION_COMET: StringName = &"big_selection_comet"
const DAMAGE_UP: StringName = &"damage_up"
const DAMAGING_FIRE: StringName = &"damaging_fire"
const FIRE_RATE_UP: StringName = &"fire_rate_up"
const HEAL_COMET: StringName = &"heal_comet"
const HEAL_UP: StringName = &"heal_up"
const LASER: StringName = &"laser"
const MAX_HEALTH_UP: StringName = &"max_health_up"
const MOVE_SPEED_UP: StringName = &"move_speed_up"
const MULTISHOT: StringName = &"multishot"
const OVERCHARGE: StringName = &"overcharge"
const PIERCE_UP: StringName = &"pierce_up"
const PROJECTILE_SPEED_UP: StringName = &"projectile_speed_up"
const REFLECTIVE_SHIELD: StringName = &"reflective_shield"
const RICOCHET: StringName = &"ricochet"
const ROCKETS: StringName = &"rockets"
const SHIELD_GENERATOR: StringName = &"shield_generator"

const ALL: Array[StringName] = [
	BIG_SELECTION_COMET,
	DAMAGE_UP,
	DAMAGING_FIRE,
	FIRE_RATE_UP,
	HEAL_COMET,
	HEAL_UP,
	LASER,
	MAX_HEALTH_UP,
	MOVE_SPEED_UP,
	MULTISHOT,
	OVERCHARGE,
	PIERCE_UP,
	PROJECTILE_SPEED_UP,
	REFLECTIVE_SHIELD,
	RICOCHET,
	ROCKETS,
	SHIELD_GENERATOR,
]
