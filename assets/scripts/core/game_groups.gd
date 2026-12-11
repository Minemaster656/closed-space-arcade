class_name GameGroups
extends RefCounted

## Единый источник имён групп сцены. Строковые литералы в коде запрещены:
## опечатка в имени группы теперь ловится компилятором.

enum Group {
	APP_FRAME,
	GAME_ROOT,
	GAME_VIEWPORT,
	PLAYER,
	PLAYER_BULLET,
	ENEMY,
	ENEMY_BULLET,
	COLLECTABLE,
	DAMAGEABLE,
	COLLISION_DAMAGE,
	ASTEROID,
	SHARD,
	NEBULA,
	LEGO_BREAK,
}

const _NAMES: Dictionary = {
	Group.APP_FRAME: &"app_frame",
	Group.GAME_ROOT: &"game_root",
	Group.GAME_VIEWPORT: &"game_viewport",
	Group.PLAYER: &"player",
	Group.PLAYER_BULLET: &"player_bullet",
	Group.ENEMY: &"enemy",
	Group.ENEMY_BULLET: &"enemy_bullet",
	Group.COLLECTABLE: &"collectable",
	Group.DAMAGEABLE: &"damageable",
	Group.COLLISION_DAMAGE: &"collision_damage",
	Group.ASTEROID: &"asteroid",
	Group.SHARD: &"shard",
	Group.NEBULA: &"nebula",
	Group.LEGO_BREAK: &"lego-break",
}


static func name(group: Group) -> StringName:
	return _NAMES[group]


static func add(node: Node, group: Group) -> void:
	if node == null:
		return
	node.add_to_group(name(group))


static func remove(node: Node, group: Group) -> void:
	if node == null:
		return
	node.remove_from_group(name(group))


static func has(node: Node, group: Group) -> bool:
	return node != null and node.is_in_group(name(group))
