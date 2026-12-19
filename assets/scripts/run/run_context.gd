extends Node
class_name RunContext

## Состояние одного забега: характеристики, выбранные карточки и их поведения.
## Создаётся игровой сценой и живёт до смерти ракеты/выхода из забега.

var rocket: Rocket
var game: Node
var asteroid_spawner: AsteroidSpawner
var comet_spawner: Node
var card_pool: CardPool

var stats: StatSheet = StatSheet.new()
var buffs: BuffSystem
var cooldowns: CooldownSystem
var behavior_root: Node
var progression: RunProgression
var card_counts: Dictionary = {}
var _active_behavior_ids: Dictionary = {}

## Модификаторы от активных челленджей. Ключи: hp_multiplier, damage_multiplier,
## enemy_spawn_multiplier, metal_multiplier и т.д. Системы читают их через
## get_modifier() и не знают о челленджах.
var modifiers: Dictionary = {}

## Процент щита, который даёт один уровень «генератора щита» за убитого врага.
## Уровень = мета-апгрейд (макс. 3 в магазине) + стаки карточки (макс. 5 в забеге).
const SHIELD_PER_KILL_PER_LEVEL: float = 1.0
const SHIELD_GENERATOR_CARD: StringName = CardIds.SHIELD_GENERATOR

## Показывали ли уже упругую подсказку у кометы в этом забеге.
var hint_shown: bool = false


func setup(
	run_rocket: Rocket,
	run_game: Node,
	run_asteroid_spawner: AsteroidSpawner,
	run_comet_spawner: Node,
	run_card_pool: CardPool
) -> void:
	rocket = run_rocket
	game = run_game
	asteroid_spawner = run_asteroid_spawner
	comet_spawner = run_comet_spawner
	card_pool = run_card_pool

	behavior_root = Node.new()
	behavior_root.name = "CardBehaviors"
	add_child(behavior_root)

	progression = RunProgression.new()
	progression.name = "Progression"
	add_child(progression)
	progression.setup(self)

	stats.set_base(GameStats.stat(GameStats.Stat.DAMAGE), rocket.damage)
	stats.set_base(GameStats.stat(GameStats.Stat.SHOOT_COOLDOWN), rocket.shoot_cooldown)
	stats.set_base(GameStats.stat(GameStats.Stat.BULLET_SPEED), rocket.bullet_speed)
	stats.set_base(GameStats.stat(GameStats.Stat.BULLET_PIERCE), float(rocket.bullet_pierce))
	stats.set_base(GameStats.stat(GameStats.Stat.BULLET_RICOCHET), float(rocket.bullet_ricochet))
	stats.set_base(GameStats.stat(GameStats.Stat.HP), rocket.max_hp)
	stats.set_base(GameStats.stat(GameStats.Stat.MOVE_SPEED), rocket.move_speed_multiplier)
	stats.set_base(GameStats.stat(GameStats.Stat.WORLD_SPEED), 1.0)
	stats.recalculate()

	buffs = BuffSystem.new()
	buffs.name = "Buffs"
	add_child(buffs)
	buffs.setup(self)

	cooldowns = CooldownSystem.new()
	cooldowns.name = "Cooldowns"
	add_child(cooldowns)
	cooldowns.setup(self)

	# Регенерация: +1 ХП за каждого убитого врага (не астероида) за уровень.
	GameState.enemy_destroyed.connect(_on_enemy_destroyed)


func _exit_tree() -> void:
	if GameState.enemy_destroyed.is_connected(_on_enemy_destroyed):
		GameState.enemy_destroyed.disconnect(_on_enemy_destroyed)


func _on_enemy_destroyed(_event: Dictionary) -> void:
	if rocket == null:
		return
	var regen := GameState.get_regen_per_kill()
	if regen > 0:
		rocket.heal(float(regen))

	# Генератор щита: процент щита за каждого убитого врага. Складываются
	# мета-уровень и стаки карточки, как у восстановления за убийство.
	var shield_levels := GameState.get_shield_generator_level() + get_card_count(SHIELD_GENERATOR_CARD)
	if shield_levels > 0:
		rocket.add_shield_percent(shield_levels * SHIELD_PER_KILL_PER_LEVEL)


## Шанс получить на выбор 3 карточки вместо 2. Бонусы категории
## «большой выбор» (мета-апгрейд + карта кометы) суммируются.
func get_big_selection_chance() -> float:
	var levels := GameState.get_upgrade_level(MetaCatalog.UPGRADE_BIG_SELECTION)
	var stacks := get_card_count(CardIds.BIG_SELECTION_COMET)
	return float(levels + stacks) * 0.05


## Применяет карточку. Возвращает false, если достигнут лимит стаков.
func apply_card(card: CardDef) -> bool:
	if card == null:
		return false

	var count := get_card_count(card.id)
	if card.max_stacks > 0 and count >= card.max_stacks:
		return false

	card_counts[card.id] = count + 1

	for modifier in card.modifiers:
		stats.add_modifier(modifier)
	stats.recalculate()
	_apply_stats()

	for behavior_scene in card.behaviors:
		if behavior_scene == null:
			continue
		var behavior := behavior_scene.instantiate()
		if behavior is CardBehavior and behavior.behavior_id != &"":
			if _active_behavior_ids.has(behavior.behavior_id):
				behavior.free()
				continue
			_active_behavior_ids[behavior.behavior_id] = true
		behavior_root.add_child(behavior)
		if behavior is CardBehavior:
			behavior.equip(self)

	return true


func get_card_count(id: StringName) -> int:
	return int(card_counts.get(id, 0))


## Восстанавливает выбранные в забеге карточки из снимка: восстанавливает
## счётчики стаков, модификаторы характеристик и поведения.
func restore_cards(counts: Dictionary) -> void:
	card_counts.clear()
	for key in counts:
		var id := StringName(key)
		var count := maxi(int(counts[key]), 0)
		if count > 0:
			card_counts[id] = count

	for id in card_counts:
		var card := _find_card(id)
		if card == null:
			continue
		for modifier in card.modifiers:
			stats.add_modifier(modifier)
		for behavior_scene in card.behaviors:
			if behavior_scene == null:
				continue
			var behavior := behavior_scene.instantiate()
			if behavior is CardBehavior and behavior.behavior_id != &"":
				if _active_behavior_ids.has(behavior.behavior_id):
					behavior.free()
					continue
				_active_behavior_ids[behavior.behavior_id] = true
			behavior_root.add_child(behavior)
			if behavior is CardBehavior:
				behavior.equip(self)

	stats.recalculate()
	_apply_stats()


func _find_card(id: StringName) -> CardDef:
	if card_pool == null:
		return null
	for card in card_pool.cards:
		if card != null and card.id == id:
			return card
	for card in card_pool.comet_cards:
		if card != null and card.id == id:
			return card
	return null


func get_stat(stat: StringName, fallback: float = 0.0) -> float:
	return stats.get_value(stat, fallback)


## Множитель модификатора (1.0, если не задан). Удобно для систем забега.
func get_modifier(key: StringName, fallback: float = 1.0) -> float:
	return float(modifiers.get(key, fallback))


## Умножает модификатор на factor. Вызывается хендлерами челленджей.
func multiply_modifier(key: StringName, factor: float) -> void:
	modifiers[key] = get_modifier(key, 1.0) * factor


## Применяет модификаторы челленджей к ракете и стат-листу. Вызывается
## ChallengeSystem после старта всех хендлеров.
func apply_challenge_modifiers() -> void:
	if rocket == null:
		return
	var hp_mult := get_modifier(GameStats.modifier(GameStats.Modifier.HP), 1.0)
	if not is_equal_approx(hp_mult, 1.0):
		rocket.set_max_hp(rocket.max_hp * hp_mult)
	var dmg_mult := get_modifier(GameStats.modifier(GameStats.Modifier.DAMAGE), 1.0)
	if not is_equal_approx(dmg_mult, 1.0):
		rocket.damage *= dmg_mult
	stats.set_base(GameStats.stat(GameStats.Stat.DAMAGE), rocket.damage)
	stats.set_base(GameStats.stat(GameStats.Stat.HP), rocket.max_hp)
	stats.recalculate()
	_apply_stats()


## Удобный вход для карточек/поведений, которым нужно наложить бафф.
func apply_buff(def: BuffDef, event: Dictionary = {}) -> BuffInstance:
	return buffs.apply(def, event) if buffs != null else null


## Применяет текущие статы к ракете. Нужен баффам после добавления/снятия модификаторов.
func apply_stats() -> void:
	_apply_stats()


func _apply_stats() -> void:
	if rocket == null:
		return
	rocket.damage = get_stat(GameStats.stat(GameStats.Stat.DAMAGE), rocket.damage)
	rocket.shoot_cooldown = maxf(0.02, get_stat(GameStats.stat(GameStats.Stat.SHOOT_COOLDOWN), rocket.shoot_cooldown))
	rocket.bullet_speed = get_stat(GameStats.stat(GameStats.Stat.BULLET_SPEED), rocket.bullet_speed)
	rocket.bullet_pierce = int(round(get_stat(GameStats.stat(GameStats.Stat.BULLET_PIERCE), float(rocket.bullet_pierce))))
	rocket.bullet_ricochet = int(round(get_stat(GameStats.stat(GameStats.Stat.BULLET_RICOCHET), float(rocket.bullet_ricochet))))
	rocket.set_max_hp(get_stat(GameStats.stat(GameStats.Stat.HP), rocket.max_hp))
	rocket.set_move_speed(get_stat(GameStats.stat(GameStats.Stat.MOVE_SPEED), 1.0))
