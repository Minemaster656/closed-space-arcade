extends Area2D
class_name Asteroid

signal despawned(who: Area2D)

const BOUNDS_CHECK_INTERVAL := 0.2

@export_group("Movement")
@export var despawn_margin: float = 0.15
@export var spin_speed: float = 0.9

@export_group("Magnet")
@export var magnet_radius: float = 210.0
@export var collect_radius: float = 40.0
@export var magnet_speed_min: float = 200.0
@export var magnet_speed_max: float = 1000.0

var type: AsteroidType
var pool: AsteroidPool
var pool_scene: PackedScene

@onready var _sprite: Sprite2D = $Sprite
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hp_bar: HPBar = $HPBar
@onready var _shield: Shield = $Shield

var _direction: Vector2 = Vector2.DOWN
var _speed: float = 100.0
var _hp: float = 1.0
var _max_hp: float = 1.0
var _hp_multiplier: float = 1.0
var _damage_multiplier: float = 1.0
var _spin: float = 0.0
var _sprite_base_scale: Vector2 = Vector2.ONE
var _player: Node2D
var _dead: bool = false
var _magnetized: bool = false
var _bounds_timer: float = 0.0
var _spawn_tween: Tween
var _flash_tween: Tween
var _enemy_bullet_pool: EnemyBulletPool
## Внешний импульс (отдача от снаряда/отражения щитом). Пиксели в секунду.
var _velocity: Vector2 = Vector2.ZERO
## Затухание импульса в секунду.
var _knockback_friction: float = 8.0


func setup(
    new_type: AsteroidType,
    new_pool: AsteroidPool,
    scene: PackedScene,
    spawn_position: Vector2,
    spawn_direction: Vector2,
    spawn_speed: float,
    hp_multiplier: float = 1.0,
    damage_multiplier: float = 1.0
) -> void:
    _kill_tweens()

    type = new_type
    pool = new_pool
    pool_scene = scene
    _direction = spawn_direction.normalized()
    if _direction == Vector2.ZERO:
        _direction = Vector2.DOWN
    _speed = spawn_speed
    _hp_multiplier = maxf(0.0, hp_multiplier)
    _damage_multiplier = maxf(0.0, damage_multiplier)
    _max_hp = type.max_hp * _hp_multiplier
    _hp = _max_hp
    _dead = false
    _magnetized = false
    _bounds_timer = randf_range(0.0, BOUNDS_CHECK_INTERVAL)

    global_position = spawn_position
    rotation = randf_range(0.0, TAU)
    _spin = randf_range(-spin_speed, spin_speed)

    _sprite.texture = _pick_texture()
    _sprite.region_enabled = false
    _sprite.flip_h = randf() < 0.5
    _sprite.flip_v = randf() < 0.5
    _sprite_base_scale = Vector2.ONE * type.scale_multiplier
    _sprite.scale = _sprite_base_scale

    modulate = type.tint
    visible = true
    set_process(true)
    scale = Vector2.ZERO
    _spawn_tween = create_tween()
    _spawn_tween.tween_property(self, "scale", Vector2.ONE, randf_range(0.22, 0.32)) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

    var circle := _collision_shape.shape as CircleShape2D
    if circle == null:
        circle = CircleShape2D.new()
        _collision_shape.shape = circle
    circle.radius = type.collision_radius

    hp_bar.reset(_max_hp, _hp)
    _shield.configure_geometry(
        Vector2(-48.0, 17.0),
        Vector2(96.0, 5.0),
        maxf(type.collision_radius + 6.0, 18.0)
    )
    _shield.setup(
        _max_hp * type.shield_max_ratio,
        _max_hp * type.shield_ratio,
        type.shield_reflective
    )

    set_deferred("monitorable", true)
    _sync_groups()


func _sync_groups() -> void:
    if type == null:
        return

    var is_shard := type.collectible
    _set_group(GameGroups.name(GameGroups.Group.SHARD), is_shard)
    _set_group(GameGroups.name(GameGroups.Group.ASTEROID), not is_shard)
    _set_group(GameGroups.name(GameGroups.Group.DAMAGEABLE), type.damageable and not is_shard)
    _set_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE), type.harmful and not is_shard)


func _set_group(group: StringName, enabled: bool) -> void:
    if enabled:
        add_to_group(group)
    else:
        remove_from_group(group)


func _process(delta: float) -> void:
    if _dead:
        return

    var speed_multiplier := 1.0
    if is_instance_valid(pool):
        speed_multiplier = pool.speed_multiplier

    # Комбинируем обычное движение с внешним импульсом (отскок/отдача).
    var move := _direction * _speed * speed_multiplier + _velocity
    global_position += move * delta

    # Затухание импульса.
    if _velocity.length() > 0.01:
        _velocity = _velocity.move_toward(Vector2.ZERO, _knockback_friction * delta)
    else:
        _velocity = Vector2.ZERO

    rotation += _spin * delta

    if type.collectible:
        _update_magnet(delta)

    _bounds_timer -= delta
    if _bounds_timer <= 0.0:
        _bounds_timer = BOUNDS_CHECK_INTERVAL
        if _is_out_of_bounds():
            _dead = true
            despawned.emit(self)


func take_damage(amount: float) -> void:
    if not is_damageable():
        return

    var remaining := amount
    if _shield != null and not _shield.is_empty():
        remaining = _shield.absorb(amount)
        if remaining <= 0.0:
            return

    _hp -= remaining
    hp_bar.set_health(_hp)
    hp_bar.show_bar()
    if _hp <= 0.0:
        _shatter()
    else:
        _flash_hit()


## Фиолетовый щит: возвращает входящую пулю вражеской пулей.
func try_reflect_projectile(bullet: Bullet) -> bool:
    if _dead or type == null or not type.shield_reflective:
        return false
    if _shield == null or _shield.is_empty():
        return false
    if _enemy_bullet_pool == null:
        var root := Utils.get_game_root()
        if root != null:
            _enemy_bullet_pool = root.get_node_or_null("Managers/EnemyBulletPool") as EnemyBulletPool
    if _enemy_bullet_pool == null:
        return false

    var direction := -bullet.direction
    if direction == Vector2.ZERO:
        direction = Vector2.DOWN
    var reflected := _enemy_bullet_pool.spawn(bullet.global_position, direction)
    if reflected != null:
        reflected.damage = maxf(bullet.damage * 2.0, 10.0)
        reflected.speed = maxf(reflected.speed, 520.0)

    # Отскок астероида при отражении щитом.
    # TODO: при балансировке — резать урон/скорость отражённых объектов (отдельная задача).
    var bounce := -bullet.direction * 300.0
    if _shield != null:
        bounce *= _shield.reflect_impulse
    apply_impulse(bounce)

    _shield.flash()
    bullet.dispose()
    return true


func is_dead() -> bool:
    return _dead


func is_damageable() -> bool:
    return not _dead and type != null and type.damageable and not type.collectible



func is_harmful() -> bool:
    return not _dead and type != null and type.harmful and not type.collectible


func get_contact_damage() -> float:
    if type == null:
        return 0.0
    return type.damage * _damage_multiplier


## Применяет внешний импульс (отскок от щита/ракеты, отдача от снаряда).
func apply_impulse(impulse: Vector2) -> void:
    if _dead:
        return
    _velocity += impulse


func is_collectible() -> bool:
    return not _dead and type != null and type.collectible


## Принудительный сбор (например, при касании корпуса ракеты).
func collect() -> void:
    if not is_collectible():
        return
    _collect()


## Вызывается ракетой при касании. Может наложить бафф и/или разбить астероид.
func on_rocket_collision(rocket: Node) -> void:
    if _dead or type == null:
        return
    if type.collision_buff != null:
        GameState.buff_requested.emit(type.collision_buff, {
            "source": self,
            "rocket": rocket,
            "position": global_position,
        })
    if type.break_on_rocket_collision:
        _break_without_reward()


func _xp_reward() -> int:
    if type == null:
        return 0
    return int(round(float(type.xp_value) * maxf(0.0, type.xp_multiplier)))


func park() -> void:
    _dead = true
    _velocity = Vector2.ZERO
    _kill_tweens()
    visible = false
    set_process(false)
    remove_from_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
    remove_from_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
    remove_from_group(GameGroups.name(GameGroups.Group.ASTEROID))
    remove_from_group(GameGroups.name(GameGroups.Group.SHARD))
    set_deferred("monitorable", false)
    hp_bar.hide_bar()
    _shield.hide_shield()
    global_position = Vector2(0.0, 100000.0)


func _pick_texture() -> Texture2D:
    if type == null or type.textures.is_empty():
        return null
    return type.textures[randi_range(0, type.textures.size() - 1)]


func _kill_tweens() -> void:
    if _spawn_tween != null and _spawn_tween.is_valid():
        _spawn_tween.kill()
    if _flash_tween != null and _flash_tween.is_valid():
        _flash_tween.kill()


func _flash_hit() -> void:
    if _flash_tween != null and _flash_tween.is_valid():
        _flash_tween.kill()

    modulate = Color(1.0, 0.18, 0.18, 1.0)
    _sprite.scale = _sprite_base_scale * 1.15
    _flash_tween = create_tween().set_parallel(true)
    _flash_tween.tween_property(self, "modulate", type.tint, 0.18)
    _flash_tween.tween_property(_sprite, "scale", _sprite_base_scale, 0.18) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shatter() -> void:
    _dead = true
    hp_bar.hide_bar()
    _shield.hide_shield()
    var event := {
        "asteroid": self,
        "type": type,
        "type_id": type.id if type != null else &"",
        "position": global_position,
        "direction": _direction,
        "speed": _speed,
        "child_type": type.child_type if type != null else null,
        "child_min": type.child_min if type != null else 0,
        "child_max": type.child_max if type != null else 0,
        "xp": _xp_reward(),
        "handled": false,
    }
    GameState.meteor_shatter_requested.emit(event)
    GameState.asteroid_destroyed.emit(event)
    GameState.xp_granted.emit(int(event.get("xp", 0)))
    if not event.get("handled", false):
        _spawn_shatter_children(event)
    despawned.emit(self)


func _spawn_shatter_children(event: Dictionary = {}) -> void:
    var ctype: AsteroidType = event.get("child_type", type.child_type if type != null else null)
    var cmin: int = int(event.get("child_min", type.child_min if type != null else 0))
    var cmax: int = int(event.get("child_max", type.child_max if type != null else 0))
    if ctype == null or not is_instance_valid(pool) or cmax <= 0:
        return
    var count := randi_range(cmin, cmax)
    for i in count:
        var angle := TAU * (float(i) / float(count)) + randf_range(-0.35, 0.35)
        var offset := Vector2.from_angle(angle) * type.collision_radius * 0.5
        var child_direction := (_direction + Vector2.from_angle(angle) * 0.8).normalized()
        var child_speed := randf_range(ctype.min_speed, ctype.max_speed)
        pool.spawn(ctype, global_position + offset, child_direction, child_speed, _hp_multiplier, _damage_multiplier)


func _update_magnet(delta: float) -> void:
    if not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group(GameGroups.name(GameGroups.Group.PLAYER)) as Node2D
    if not is_instance_valid(_player):
        return

    var distance := global_position.distance_to(_player.global_position)
    if distance > magnet_radius:
        return

    if not _magnetized:
        _magnetized = true
        if _spawn_tween != null and _spawn_tween.is_valid():
            _spawn_tween.kill()
        _spawn_tween = create_tween()
        _spawn_tween.tween_property(self, "scale", Vector2.ONE * 0.55, 0.18) \
            .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

    var pull := 1.0 - clampf(distance / magnet_radius, 0.0, 1.0)
    var pull_speed := lerpf(magnet_speed_min, magnet_speed_max, pull)
    global_position = global_position.move_toward(_player.global_position, pull_speed * delta)
    rotation += _spin * 4.0 * delta

    if distance <= collect_radius:
        _collect()


func _collect() -> void:
    if _dead:
        return
    _dead = true
    hp_bar.hide_bar()
    _shield.hide_shield()
    GameState.add_metal(type.metal_value)
    GameState.xp_granted.emit(_xp_reward())
    GameState.shard_collected.emit({
        "asteroid": self,
        "type": type,
        "position": global_position,
    })
    if _spawn_tween != null and _spawn_tween.is_valid():
        _spawn_tween.kill()
    _spawn_tween = create_tween().set_parallel(true)
    _spawn_tween.tween_property(self, "scale", Vector2.ZERO, 0.12) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
    _spawn_tween.tween_property(self, "rotation", rotation + 2.5, 0.12)
    _spawn_tween.finished.connect(_on_collect_finished)


func _on_collect_finished() -> void:
    despawned.emit(self)


## Разбитие без дропа и XP — например, ледяной астероид об ракету.
func _break_without_reward() -> void:
    if _dead:
        return
    _dead = true
    _kill_tweens()
    remove_from_group(GameGroups.name(GameGroups.Group.DAMAGEABLE))
    remove_from_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE))
    set_deferred("monitorable", false)
    hp_bar.hide_bar()
    _shield.hide_shield()
    GameState.asteroid_broken.emit({
        "asteroid": self,
        "type": type,
        "type_id": type.id if type != null else &"",
        "position": global_position,
        "direction": _direction,
    })

    var tween := create_tween().set_parallel(true)
    tween.tween_property(self, "scale", Vector2.ZERO, 0.12) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
    tween.tween_property(self, "modulate:a", 0.0, 0.12)
    tween.finished.connect(_on_break_without_reward_finished)


func _on_break_without_reward_finished() -> void:
    despawned.emit(self)


func _is_out_of_bounds() -> bool:
    var rect := Utils.get_visible_world_rect()
    var margin := rect.size * despawn_margin
    var bounds := rect.grow_individual(margin.x, margin.y, margin.x, margin.y)
    return not bounds.has_point(global_position)
