extends Area2D
class_name ShooterEnemy

## Вражеский стрелок. Живёт в пуле, поэтому при смерти не удаляется,
## а проигрывает анимацию и возвращается в пул через сигнал despawned.
##
## Все характеристики берутся из EnemyType (tres), поэтому конкретный враг
## не хардкодится в скрипте — достаточно создать новый EnemyType.

signal despawned(who: Area2D)

const POOL_PATH: String = "Managers/AsteroidPool"
const COLLECTABLE_POOL_PATH: String = "Managers/CollectablePool"
const BULLET_POOL_PATH: String = "Managers/EnemyBulletPool"
const DESPAWN_MARGIN: float = 0.15

const DEATH_DURATION: float = 0.35
const DEATH_SCALE: float = 1.6
const HIT_FLASH_DURATION: float = 0.18
const HIT_FLASH_COLOR: Color = Color(1.0, 0.18, 0.18, 1.0)

var type: EnemyType
var pool_scene: PackedScene

@onready var _sprite: Sprite2D = $Sprite2D
@onready var hp_bar: HPBar = $HPBar
@onready var _shield: Shield = $Shield

var _hp: float = 1.0
var _max_hp: float = 1.0
var _hp_multiplier: float = 1.0
var _damage_multiplier: float = 1.0
var _shoot_timer: float = 0.0
var _dead: bool = false
var _pool: AsteroidPool
var _bullet_pool: EnemyBulletPool
var _collectable_pool: CollectablePool
var _bounds_timer: float = 0.0
var _sprite_base_scale: Vector2 = Vector2.ONE
var _default_texture: Texture2D
var _flash_tween: Tween
var _death_tween: Tween
## Внешний множитель скорости (например, замедление туманностью). 1.0 — обычная.
var _nebula_speed_mult: float = 1.0
## Внешний импульс (отдача от снаряда/отражения щитом). Пиксели в секунду.
var _velocity: Vector2 = Vector2.ZERO
## Затухание импульса в секунду.
var _knockback_friction: float = 8.0


func _ready() -> void:
	_sprite_base_scale = _sprite.scale
	_default_texture = _sprite.texture
	_resolve_pools()


## Готовит врага к выдаче из пула: применяет характеристики типа и ставит
## в указанную точку.
func setup(
	new_type: EnemyType,
	scene: PackedScene,
	spawn_position: Vector2,
	hp_multiplier: float = 1.0,
	damage_multiplier: float = 1.0
) -> void:
	_resolve_pools()
	_kill_tweens()

	type = new_type
	pool_scene = scene
	_hp_multiplier = maxf(0.0, hp_multiplier)
	_damage_multiplier = maxf(0.0, damage_multiplier)
	_max_hp = type.max_hp * _hp_multiplier
	_hp = _max_hp
	_shoot_timer = type.shoot_interval
	_dead = false
	_nebula_speed_mult = 1.0
	_bounds_timer = randf_range(0.0, 0.2)
	global_position = spawn_position
	rotation = 0.0
	scale = Vector2.ONE
	modulate = Color.WHITE
	_sprite.texture = type.texture if type.texture != null else _default_texture
	_sprite.scale = _sprite_base_scale
	visible = true
	set_process(true)
	add_to_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
	add_to_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
	set_deferred("monitorable", true)
	hp_bar.reset(_max_hp, _hp)
	_shield.setup(
		_max_hp * type.shield_max_ratio,
		_max_hp * type.shield_ratio,
		type.shield_reflective
	)


## Возвращает врага в неактивное состояние (вызывается пулом).
func park() -> void:
	_dead = true
	_nebula_speed_mult = 1.0
	_velocity = Vector2.ZERO
	_kill_tweens()
	visible = false
	set_process(false)
	remove_from_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
	remove_from_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
	set_deferred("monitorable", false)
	scale = Vector2.ONE
	modulate = Color.WHITE
	_sprite.scale = _sprite_base_scale
	hp_bar.hide_bar()
	_shield.hide_shield()


func _process(delta: float) -> void:
	if _dead or type == null:
		return

	var mult := 1.0
	if is_instance_valid(_pool):
		mult = _pool.speed_multiplier

	# Комбинируем обычное дрейфование с внешним импульсом.
	var move := Vector2(0.0, type.base_drift * mult * _nebula_speed_mult) + _velocity
	global_position += move * delta

	# Затухание импульса.
	if _velocity.length() > 0.01:
		_velocity = _velocity.move_toward(Vector2.ZERO, _knockback_friction * delta)
	else:
		_velocity = Vector2.ZERO

	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_shoot_timer = type.shoot_interval
		_shoot()

	_bounds_timer -= delta
	if _bounds_timer <= 0.0:
		_bounds_timer = 0.2
		if _is_out_of_bounds():
			_despawn_out_of_bounds()


func is_dead() -> bool:
	return _dead


func get_max_hp() -> float:
	return _max_hp


## Внешнее замедление/ускорение (например, туманность). 1.0 — обычная скорость.
func set_nebula_speed_mult(multiplier: float) -> void:
	_nebula_speed_mult = clampf(multiplier, 0.0, 1.0)


func get_contact_damage() -> float:
	if type == null:
		return 0.0
	return type.contact_damage * _damage_multiplier


## Применяет внешний импульс (отскок от щита/ракеты, отдача от снаряда).
func apply_impulse(impulse: Vector2) -> void:
	if _dead:
		return
	_velocity += impulse


func take_damage(amount: float) -> void:
	if _dead:
		return
	var remaining := amount
	if _shield != null and not _shield.is_empty():
		remaining = _shield.absorb(amount)
		if remaining <= 0.0:
			return
	_hp -= remaining
	hp_bar.set_health(_hp)
	hp_bar.show_bar()
	_flash_hit()
	if _hp <= 0.0:
		_die()


## Фиолетовый щит: возвращает входящую пулю вражеской пулей обратно.
func try_reflect_projectile(bullet: Bullet) -> bool:
	if _dead or type == null or not type.shield_reflective:
		return false
	if _shield == null or _shield.is_empty() or _bullet_pool == null:
		return false

	var direction := -bullet.direction
	if direction == Vector2.ZERO:
		direction = Vector2.DOWN
	var reflected := _bullet_pool.spawn(bullet.global_position, direction)
	if reflected != null:
		reflected.damage = maxf(bullet.damage * 2.0, 10.0)
		reflected.speed = maxf(reflected.speed, 520.0)

	# Отскок врага при отражении щитом.
	# TODO: при балансировке — резать урон/скорость отражённых объектов (отдельная задача).
	var bounce := -bullet.direction * 300.0
	if _shield != null:
		bounce *= _shield.reflect_impulse
	apply_impulse(bounce)

	_shield.flash()
	bullet.dispose()
	return true


func _resolve_pools() -> void:
	var scene := Utils.get_game_root()
	if scene == null:
		return
	if not is_instance_valid(_pool):
		_pool = scene.get_node_or_null(POOL_PATH) as AsteroidPool
	if not is_instance_valid(_bullet_pool):
		_bullet_pool = scene.get_node_or_null(BULLET_POOL_PATH) as EnemyBulletPool
	if not is_instance_valid(_collectable_pool):
		_collectable_pool = scene.get_node_or_null(COLLECTABLE_POOL_PATH) as CollectablePool


func _shoot() -> void:
	if _bullet_pool == null or _dead or type == null:
		return
	var bullet := _bullet_pool.spawn(global_position + Vector2(0.0, type.bullet_offset))
	if bullet != null:
		bullet.damage *= _damage_multiplier


func _die() -> void:
	if _dead:
		return
	_dead = true
	_velocity = Vector2.ZERO
	remove_from_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
	remove_from_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
	set_deferred("monitorable", false)
	hp_bar.hide_bar()
	_shield.hide_shield()
	GameState.enemy_destroyed.emit({
		"enemy": self,
		"type": type,
		"type_id": type.id if type != null else &"",
		"position": global_position,
	})
	_drop_loot()
	_play_death_animation()


func _drop_loot() -> void:
	if type == null or type.drops.is_empty():
		return
	if not is_instance_valid(_collectable_pool):
		_resolve_pools()
	if not is_instance_valid(_collectable_pool):
		return
	_collectable_pool.drop_at(type.drops, global_position, Vector2.DOWN * type.base_drift * 0.4)


func _play_death_animation() -> void:
	set_process(false)
	_kill_tweens()
	modulate = Color.WHITE
	_death_tween = create_tween().set_parallel(true)
	_death_tween.tween_property(self, "modulate:a", 0.0, DEATH_DURATION) \
		.set_ease(Tween.EASE_OUT)
	_death_tween.tween_property(self, "scale", Vector2.ONE * DEATH_SCALE, DEATH_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_death_tween.finished.connect(_on_death_finished)


func _on_death_finished() -> void:
	if not _dead:
		return
	despawned.emit(self)


func _despawn_out_of_bounds() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
	remove_from_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
	set_deferred("monitorable", false)
	hp_bar.hide_bar()
	_shield.hide_shield()
	despawned.emit(self)


func _flash_hit() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()

	modulate = HIT_FLASH_COLOR
	_sprite.scale = _sprite_base_scale * 1.15
	_flash_tween = create_tween().set_parallel(true)
	_flash_tween.tween_property(self, "modulate", Color.WHITE, HIT_FLASH_DURATION)
	_flash_tween.tween_property(_sprite, "scale", _sprite_base_scale, HIT_FLASH_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _kill_tweens() -> void:
	for tween in [_flash_tween, _death_tween]:
		if tween != null and tween.is_valid():
			tween.kill()


func _is_out_of_bounds() -> bool:
	var rect := Utils.get_visible_world_rect()
	var margin := rect.size * DESPAWN_MARGIN
	var bounds := rect.grow_individual(margin.x, margin.y, margin.x, margin.y)
	return not bounds.has_point(global_position)