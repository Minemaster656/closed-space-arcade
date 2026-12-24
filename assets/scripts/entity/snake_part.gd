extends Area2D
class_name SnakePart

## Сегмент или хвост змейки. Живёт прямым ребёнком головы (SnakeEnemy),
## чтобы пули и ракета могли попадать в часть независимо от остальных.
## Самостоятельно считает свой HP и урон, а решение о судьбе змейки
## принимает SnakeEnemy.

enum Kind { SEGMENT, TAIL }

const HIT_FLASH_DURATION: float = 0.18
const HIT_FLASH_COLOR: Color = Color(1.0, 0.18, 0.18, 1.0)

## Тип части: обычный сегмент или хвост (хвост получает x2 урона).
@export var kind: Kind = Kind.SEGMENT

## Смещение по пути позади виртуальной точки-якоря, пиксели.
var lag: float = 0.0
var damage_taken_multiplier: float = 1.0

var _snake: SnakeEnemy
var _hp: float = 1.0
var _max_hp: float = 1.0
var _active: bool = false
var _dead: bool = true
var _sprite_base_scale: Vector2 = Vector2.ONE
var _flash_tween: Tween

@onready var _sprite: Sprite2D = $Sprite2D
@onready var hp_bar: HPBar = $HPBar


func _ready() -> void:
	_sprite_base_scale = _sprite.scale


## Привязывает часть к змейке, которая ей управляет.
func bind(snake: SnakeEnemy) -> void:
	_snake = snake


## Включает часть при спавне/сбросе из пула.
func activate(max_hp: float, lag_value: float) -> void:
	_kill_tweens()
	_max_hp = maxf(max_hp, 0.001)
	_hp = _max_hp
	lag = lag_value
	damage_taken_multiplier = 2.0 if kind == Kind.TAIL else 1.0
	_active = true
	_dead = false
	visible = true
	modulate = Color.WHITE
	_sprite.scale = _sprite_base_scale
	add_to_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
	add_to_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
	add_to_group(GameGroups.name(GameGroups.Group.ENEMY))
	set_deferred("monitorable", true)
	hp_bar.reset(_max_hp, _hp)
	hp_bar.hide_bar()


## Выключает часть (смерть сегмента или возврат змейки в пул).
func deactivate() -> void:
	_active = false
	_dead = true
	_kill_tweens()
	visible = false
	modulate = Color.WHITE
	_sprite.scale = _sprite_base_scale
	remove_from_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
	remove_from_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
	remove_from_group(GameGroups.name(GameGroups.Group.ENEMY))
	set_deferred("monitorable", false)
	hp_bar.hide_bar()


func is_active() -> bool:
	return _active and not _dead


func is_damageable() -> bool:
	return is_active()


func is_dead() -> bool:
	return _dead


func get_max_hp() -> float:
	return _max_hp


func take_damage(amount: float) -> void:
	if not is_active() or amount <= 0.0:
		return

	var dealt := amount * damage_taken_multiplier
	_hp -= dealt
	hp_bar.set_health(_hp)
	hp_bar.show_bar()
	_flash_hit()
	if _hp <= 0.0:
		# Сначала помечаем часть мёртвой, чтобы повторные попадания
		# в том же кадре не запускали обработку destruction дважды.
		_dead = true
		_active = false
		if is_instance_valid(_snake):
			_snake.on_part_destroyed(self)


func get_contact_damage() -> float:
	if not is_active() or not is_instance_valid(_snake):
		return 0.0
	return _snake.get_contact_damage()


func apply_impulse(impulse: Vector2) -> void:
	if not is_active() or not is_instance_valid(_snake):
		return
	_snake.apply_impulse(impulse)


func _flash_hit() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	modulate = HIT_FLASH_COLOR
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, HIT_FLASH_DURATION)


func _kill_tweens() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
