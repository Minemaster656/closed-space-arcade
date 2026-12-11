class_name AudioKeys
extends RefCounted

## Ключи музыки и SFX. Значения совпадают с ключами AudioLibrary
## и записями TRACKS в Music, поэтому опечатки ловятся компилятором.

const TRACK_FLY: String = "fly"
const TRACK_PROGRESSION: String = "progression"

const BREAK_ICE: StringName = &"break_ice"
const BREAK_ROCK: StringName = &"break_rock"
const EXPLOSION_ENEMY: StringName = &"explosion_enemy"
const EXPLOSION_PLAYER: StringName = &"explosion_player"
const HIT_ICE: StringName = &"hit_ice"
const HIT_METAL: StringName = &"hit_metal"
const HIT_ROCK: StringName = &"hit_rock"
const LEGO_BREAK: StringName = &"lego_break"
const PICKUP_COMET: StringName = &"pickup_comet"
const PICKUP_SHARD: StringName = &"pickup_shard"
const SHOOT: StringName = &"shoot"

const SFX: Array[StringName] = [
	BREAK_ICE,
	BREAK_ROCK,
	EXPLOSION_ENEMY,
	EXPLOSION_PLAYER,
	HIT_ICE,
	HIT_METAL,
	HIT_ROCK,
	LEGO_BREAK,
	PICKUP_COMET,
	PICKUP_SHARD,
	SHOOT,
]
