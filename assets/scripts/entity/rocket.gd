extends Node2D
class_name Rocket

signal died
signal health_changed(current: float, maximum: float)
signal shield_changed(current: float, maximum: float)
signal shield_reflective_changed(reflective: bool)

@export var pool: BulletPool

@export_group("Health")
@export var max_hp: float = 100.0
## Время неуязвимости после попадания, чтобы несколько целей не снимали ХП за один кадр.
@export var invulnerability_time: float = 0.4
## Урон по умолчанию для источника из collision_damage без своего значения.
@export var default_contact_damage: float = 10.0
@export var damage_flash_color: Color = Color(1.0, 0.25, 0.25, 1.0)
## Максимальный щит как доля от max_hp. 0 — щита нет.
@export_range(0.0, 5.0, 0.05) var shield_max_ratio: float = 1.0

@export_group("Combat")
@export var damage: float = 1
@export var shoot_cooldown: float = 0.5
@export var bullet_speed: float = 900.0
@export var bullet_pierce: int = 0
@export var bullet_ricochet: int = 0
@export var auto_shoot: bool = true

@export_group("Movement")
## Множитель скорости следования за пальцем (1 — обычная, 0.85 — замедление).
@export var move_speed_multiplier: float = 1.0

@export_group("Danger")
@export var shake_strength_min: float = 0.35
@export var shake_strength_max: float = 3.0

@export_group("Death")
@export var break_sound_volume_db: float = -4.0
@export var break_cleanup_delay: float = 1.15

@onready var _shake: SmoothShake2D = $ShakeRoot
@onready var _finger_follower: FollowFinger2D = $FingerFollower
@onready var _shield: Shield = $Shield

var _shoot_point: Node2D
var _hurtbox: Area2D
var _ship_visual: ShipVisual

var hp: float = 100.0
var _shoot_timer: float = 0.0
var _dead: bool = false
var _death_pending: bool = false
var _invulnerability_left: float = 0.0
var _damage_flash_tween: Tween


func _ready() -> void:
    _apply_selected_ship()
    hp = max_hp
    if _hurtbox != null:
        _hurtbox.area_entered.connect(_on_hurtbox_area_entered)
    _shake.strength = shake_strength_min
    _finger_follower.speed_multiplier = move_speed_multiplier
    _shield.changed.connect(_on_shield_changed)
    _shield.reflective_changed.connect(_on_shield_reflective_changed)
    _shield.setup(max_hp * shield_max_ratio, 0.0, false)
    health_changed.emit(hp, max_hp)


## Подставляет визуал выбранного в верфи корабля. Скрипт ракеты отвечает
## только за бой и общие узлы, а внешний вид, ShootPoint и Hurtbox живут
## в отдельной ShipVisual-сцене.
func _apply_selected_ship() -> void:
    var def := ShipCatalog.get_default()
    if GameState.meta != null:
        def = GameState.meta.get_selected_ship()
    if def == null or def.visual_scene == null:
        _bind_existing_visual()
        return
    var visual := def.visual_scene.instantiate() as ShipVisual
    if visual == null:
        push_warning("Rocket: корень визуала корабля %s должен реализовывать ShipVisual" % def.id)
        _bind_existing_visual()
        return
    for child in _shake.get_children():
        _shake.remove_child(child)
        child.queue_free()
    _shake.add_child(visual)
    _bind_ship_nodes(visual)


func _bind_existing_visual() -> void:
    for child in _shake.get_children():
        if child is ShipVisual:
            _bind_ship_nodes(child as ShipVisual)
            return


func _bind_ship_nodes(visual: ShipVisual) -> void:
    _ship_visual = visual
    _shoot_point = visual.get_shoot_point()
    _hurtbox = visual.get_hurtbox()
    if _shoot_point == null:
        push_warning("Rocket: у корабля %s нет ShootPoint" % visual.name)
    if _hurtbox == null:
        push_warning("Rocket: у корабля %s нет Hurtbox" % visual.name)


## Текущий визуал корабля (вместе с его скиновыми зонами вроде FireCone).
func get_ship_visual() -> ShipVisual:
    return _ship_visual


func _process(delta: float) -> void:
    if _invulnerability_left > 0.0:
        _invulnerability_left = maxf(0.0, _invulnerability_left - delta)

    if _dead or not auto_shoot or pool == null:
        return

    _shoot_timer -= delta
    if _shoot_timer > 0.0:
        return

    _shoot()
    _shoot_timer = shoot_cooldown


func is_dead() -> bool:
    return _dead


func set_max_hp(value: float) -> void:
    var new_max := maxf(value, 1.0)
    if is_equal_approx(new_max, max_hp):
        return
    # Сохраняем процент здоровья: и при увеличении, и при уменьшении
    # максимального ХП текущее здоровье масштабируется той же долей.
    var ratio := hp / max_hp
    max_hp = new_max
    hp = clampf(ratio * new_max, 0.0, max_hp)
    _shield.set_maximum(max_hp * shield_max_ratio, true)
    health_changed.emit(hp, max_hp)


## Восстанавливает состояние ракеты из снимка забега (магазин/сворачивание).
func restore_state(new_hp: float, new_shield: float, new_shield_max: float, pos: Vector2) -> void:
    global_position = pos
    hp = clampf(new_hp, 0.0, max_hp)
    var reflective := _shield.is_reflective()
    if new_shield_max > 0.0:
        _shield.setup(new_shield_max, new_shield, reflective)
    else:
        _shield.setup(0.0, 0.0, reflective)
    health_changed.emit(hp, max_hp)


## Восстанавливает здоровье, не превышая максимум. Мёртвая ракета не лечится.
func heal(amount: float) -> void:
    if amount <= 0.0 or _dead or _death_pending:
        return
    hp = minf(hp + amount, max_hp)
    health_changed.emit(hp, max_hp)


func get_shield() -> float:
    return _shield.current if _shield != null else 0.0


func get_max_shield() -> float:
    return _shield.maximum if _shield != null else 0.0


func add_shield(amount: float) -> void:
    if amount <= 0.0 or _dead or _death_pending:
        return
    if _shield.maximum <= 0.0:
        _shield.set_maximum(max_hp, false)
    _shield.add(amount)


## Добавляет щит в процентах от его максимума (генератор щита).
func add_shield_percent(percent: float) -> void:
    if percent <= 0.0:
        return
    if _shield.maximum <= 0.0:
        _shield.set_maximum(max_hp, false)
    _shield.add(_shield.maximum * percent / 100.0)


func set_shield_reflective(value: bool) -> void:
    if _shield != null:
        _shield.set_reflective(value)


func is_shield_reflective() -> bool:
    return _shield != null and _shield.is_reflective()


func _on_shield_changed(current: float, maximum: float) -> void:
    shield_changed.emit(current, maximum)


func _on_shield_reflective_changed(reflective: bool) -> void:
    shield_reflective_changed.emit(reflective)


## Принудительное разрушение (например, выход в магазин из паузы).
## Визуально и по последствиям совпадает с обычной смертью от столкновения.
func force_death() -> void:
    if _dead or _death_pending:
        return
    _death_pending = true
    _break_apart.call_deferred()


func set_danger(multiplier: float) -> void:
    if _dead:
        return
    var base := lerpf(shake_strength_min, shake_strength_max, 0.5)
    _shake.strength = base * multiplier * 0.5


func set_move_speed(multiplier: float) -> void:
    move_speed_multiplier = clampf(multiplier, 0.05, 5.0)
    if is_instance_valid(_finger_follower):
        _finger_follower.speed_multiplier = move_speed_multiplier


func _shoot() -> void:
    if _shoot_point == null:
        return
    var origin := _shoot_point.global_position
    var direction := -_shoot_point.global_transform.y.normalized()
    var shot := ShotContext.create(origin, direction)
    GameState.shot_requested.emit({
        "context": shot,
        "rocket": self,
    })

    for spec in shot.specs:
        if spec == null:
            continue
        var bullet := pool.spawn(origin + spec.position_offset, spec.direction)
        if bullet == null:
            continue

        bullet.speed = bullet_speed * spec.speed_multiplier
        bullet.damage = damage * spec.damage_multiplier
        bullet.pierce = bullet_pierce + spec.pierce_bonus
        bullet.ricochet = bullet_ricochet
        GameState.shot_fired.emit({
            "rocket": self,
            "bullet": bullet,
            "position": origin + spec.position_offset,
            "direction": spec.direction,
            "damage": bullet.damage,
            "pierce": bullet.pierce,
        })


func _on_hurtbox_area_entered(area: Area2D) -> void:
    if _dead or _death_pending:
        return

    # Свои снаряды не должны задевать корпус: у консервной банки ShootPoint
    # стоит вплотную к Hurtbox, и пуля при спавне пересекает её.
    if area is Bullet and (area as Bullet).team == "player":
        return
    if area is EnemyBullet and (area as EnemyBullet).team == "player":
        return

    var asteroid := area as Asteroid

    if area.is_in_group(GameGroups.name(GameGroups.Group.COLLECTABLE)) and area.has_method("collect"):
        area.collect()
        return

    var hit_damage := _contact_damage_of(area)

    var is_reflective := is_shield_reflective() and _shield != null and not _shield.is_empty()

    # Любой опасный астероид разбивается о корпус без обломков и дропа.
    if asteroid != null:
        var knockback_dir := (asteroid.global_position - global_position).normalized()
        if knockback_dir == Vector2.ZERO:
            knockback_dir = Vector2.DOWN
        if is_reflective:
            # Отражающий щит: астероид отскакивает, не ломается и не наносит урона игроку.
            asteroid.apply_impulse(knockback_dir * 400.0 * _shield.reflect_impulse)
        else:
            # Обычный щит/без щита: астероид отбивается軽く и ломается о корпус.
            asteroid.apply_impulse(knockback_dir * 150.0)
            asteroid.on_rocket_collision(self)

    # Легкое отталкивание при столкновении с щитом игрока.
    if area.has_method("apply_impulse") and area != asteroid:
        var knockback_dir := (area.global_position - global_position).normalized()
        if knockback_dir == Vector2.ZERO:
            knockback_dir = Vector2.DOWN
        var strength := 60.0
        if is_reflective:
            strength *= _shield.reflect_impulse
        area.apply_impulse(knockback_dir * strength)

    if area is EnemyBullet and _try_reflect_enemy_bullet(area as EnemyBullet):
        return

    if area.is_in_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE)) or hit_damage > 0.0:
        _take_damage(hit_damage, area)

    if area is EnemyBullet:
        (area as EnemyBullet).hit()


## Фиолетовый щит игрока: вражеская пуля становится игровой и летит обратно.
## TODO: при балансировке — резать урон/скорость отражённых снарядов (отдельная задача).
func _try_reflect_enemy_bullet(enemy_bullet: EnemyBullet) -> bool:
    if not is_shield_reflective() or _shield == null or _shield.is_empty():
        return false

    var bullet_pool := pool
    if not is_instance_valid(bullet_pool):
        var root := Utils.get_game_root()
        if root != null:
            bullet_pool = root.get_node_or_null("Managers/BulletPool") as BulletPool
    if not is_instance_valid(bullet_pool):
        return false

    var direction := -enemy_bullet.direction
    if direction == Vector2.ZERO:
        direction = Vector2.UP
    var reflected := bullet_pool.spawn(enemy_bullet.global_position, direction)
    if reflected != null:
        reflected.speed = maxf(bullet_speed, 700.0)
        reflected.damage = maxf(enemy_bullet.damage, 10.0)
        reflected.pierce = bullet_pierce
        reflected.ricochet = bullet_ricochet
        GameState.shot_fired.emit({
            "rocket": self,
            "bullet": reflected,
            "position": enemy_bullet.global_position,
            "direction": direction,
            "damage": reflected.damage,
            "pierce": reflected.pierce,
        })
    _shield.flash()
    enemy_bullet.hit()
    return true


func _contact_damage_of(area: Area2D) -> float:
    if area.has_method("get_contact_damage"):
        return maxf(0.0, float(area.get_contact_damage()))
    var asteroid := area as Asteroid
    if asteroid != null and asteroid.type != null:
        return maxf(0.0, asteroid.type.damage)
    # default_contact_damage — только для источников из collision_damage.
    # Незнакомые Area2D (например, свои пули) не должны наносить урон.
    if area.is_in_group(GameGroups.name(GameGroups.Group.COLLISION_DAMAGE)):
        return default_contact_damage
    return 0.0


func _take_damage(amount: float, source: Area2D) -> void:
    if amount <= 0.0 or _dead or _death_pending or _invulnerability_left > 0.0:
        return

    var damage_event := {
        "target": self,
        "source": source,
        "damage": amount,
        "position": global_position,
        "prevented": false,
    }
    GameState.damage_taken.emit(damage_event)
    if damage_event.get("prevented", false):
        return
    if OS.has_environment("ROCKET_TEST_NODEATH"):
        return

    var remaining := amount
    if _shield != null and not _shield.is_empty():
        remaining = _shield.absorb(amount)
        if remaining <= 0.0:
            _invulnerability_left = invulnerability_time
            _flash_damage()
            return

    hp = maxf(hp - remaining, 0.0)
    health_changed.emit(hp, max_hp)
    _invulnerability_left = invulnerability_time
    _flash_damage()

    if hp <= 0.0:
        _death_pending = true
        _break_apart.call_deferred()


func _flash_damage() -> void:
    if _damage_flash_tween != null and _damage_flash_tween.is_valid():
        _damage_flash_tween.kill()
    modulate = damage_flash_color
    _damage_flash_tween = create_tween()
    _damage_flash_tween.tween_property(self, "modulate", Color.WHITE, 0.2)


func _break_apart() -> void:
    if _dead:
        return
    _death_pending = false
    _dead = true
    hp = 0.0
    health_changed.emit(hp, max_hp)
    _shield.hide_shield()
    died.emit()
    set_process(false)
    if _hurtbox != null:
        _hurtbox.set_deferred("monitoring", false)
    _finger_follower.set_process(false)
    _finger_follower.set_process_unhandled_input(false)
    _shake.set_process(false)
    AudioManager.play_2d(AudioKeys.EXPLOSION_PLAYER, global_position, break_sound_volume_db)
    AudioManager.play_2d(AudioKeys.LEGO_BREAK, global_position, break_sound_volume_db)

    var host := Utils.get_game_root()
    if host == null:
        host = get_parent()

    var parts: Array[Node] = []
    _collect_lego_parts(self, parts)

    for part in parts:
        if part is not Node2D:
            continue

        var node := part as Node2D
        var start_position := node.global_position
        var fly_direction := Vector2(
            randf_range(-1.0, 1.0),
            randf_range(-1.0, 1.0)
        ).normalized()
        if fly_direction == Vector2.ZERO:
            fly_direction = Vector2.UP

        var target_position := start_position + fly_direction * randf_range(90.0, 220.0)
        var duration := randf_range(0.55, 1.0)
        var target_rotation := node.rotation + randf_range(-TAU, TAU)
        var target_scale := node.scale * randf_range(0.4, 0.8)

        node.reparent(host, true)
        node.global_position = start_position

        var tween := node.create_tween().set_parallel(true)
        tween.tween_property(node, "global_position", target_position, duration) \
            .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tween.tween_property(node, "rotation", target_rotation, duration) \
            .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tween.tween_property(node, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
        tween.tween_property(node, "scale", target_scale, duration)
        tween.finished.connect(node.queue_free)

    _shake.visible = false

    await get_tree().create_timer(break_cleanup_delay).timeout
    queue_free()


func _collect_lego_parts(node: Node, out: Array[Node]) -> void:
    for child in node.get_children():
        if child.is_in_group(GameGroups.name(GameGroups.Group.LEGO_BREAK)):
            out.append(child)
        _collect_lego_parts(child, out)
