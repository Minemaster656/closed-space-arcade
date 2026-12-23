extends Node
class_name RunFlow

## Состояния одного забега вокруг наград.
## Обычные награды приходят с уровней XP, редкие — с комет.
## Сцена сама не знает, какие карточки существуют: она только просит пул
## выдать предложения, а RunContext применяет выбранную карточку.

enum State { PLAYING, SLOWING, REWARD, DEAD }

const SLOW_DURATION: float = 0.45
## Пропуск карточки даёт процент от опыта, нужного для следующего уровня:
## с ростом уровня награда растёт вместе с кривой XP. За первую локацию
## (выборы со 2 по 8 уровень) суммарно выходит около 49 графита против
## примерно 50, нафармленных в бою.
const SKIP_GRAPHITE_XP_PERCENT: float = 0.1
## Первый реролл в рамках одного предложения стоит 2 сферы, каждый следующий +1.
const REROLL_BASE_COST: int = 2
const REROLL_COST_STEP: int = 1

var state: int = State.PLAYING

var _context: RunContext
var _overlay: RewardOverlay
var _location_overlay: LocationOverlay
var _card_pool: CardPool
var _reward_queue: Array[StringName] = []
var _reward_active: bool = false
var _current_source: StringName = &""
var _current_offer_count: int = 0
var _reroll_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(context: RunContext, overlay: RewardOverlay, location_overlay: LocationOverlay, card_pool: CardPool) -> void:
	_context = context
	_overlay = overlay
	_location_overlay = location_overlay
	_card_pool = card_pool

	if _overlay != null:
		_overlay.card_selected.connect(_on_card_selected)
		_overlay.skip_requested.connect(_on_skip_requested)
		_overlay.reroll_requested.connect(_on_reroll_requested)
		_overlay.closed.connect(_on_overlay_closed)
	if _location_overlay != null:
		_location_overlay.location_selected.connect(_on_location_selected)
		_location_overlay.closed.connect(_on_location_overlay_closed)
	if _context != null and _context.progression != null:
		_context.progression.level_up.connect(on_level_up)
	if _context != null and _context.asteroid_spawner != null:
		_context.asteroid_spawner.location_completed.connect(on_location_completed)
		if _context.asteroid_spawner.location != null:
			GameState.visit_location(_context.asteroid_spawner.location)


func on_comet_collected(_comet: Comet) -> void:
	_enqueue_reward(RewardSource.name(RewardSource.Type.COMET), true)


func on_level_up(_level: int) -> void:
	_enqueue_reward(RewardSource.name(RewardSource.Type.NORMAL))


## Последняя волна локации пройдена — предлагаем выбрать следующую локацию.
func on_location_completed() -> void:
	_enqueue_reward(RewardSource.name(RewardSource.Type.LOCATION), true)


func on_run_dead() -> void:
	state = State.DEAD
	_reward_queue.clear()
	_reward_active = false
	_current_source = &""
	_current_offer_count = 0
	_reroll_count = 0
	if _overlay != null:
		_overlay.abort()
	if _location_overlay != null:
		_location_overlay.abort()


func _enqueue_reward(source: StringName, priority: bool = false) -> void:
	if state == State.DEAD:
		return
	if priority:
		_reward_queue.push_front(source)
	else:
		_reward_queue.append(source)
	if not _reward_active:
		_begin_reward()


func _begin_reward() -> void:
	if _reward_active or _reward_queue.is_empty() or state == State.DEAD:
		return

	_reward_active = true
	if state == State.PLAYING:
		state = State.SLOWING
		_stop_play()
		var frozen := await PauseManager.slow_to_modal(SLOW_DURATION)
		if state == State.DEAD:
			return
		if not frozen:
			_finish_reward()
			return

	state = State.REWARD
	_show_next_offer()


func _show_next_offer() -> void:
	while not _reward_queue.is_empty():
		var source: StringName = _reward_queue.pop_front()
		if source == RewardSource.name(RewardSource.Type.LOCATION):
			var locations := _pick_location_offers()
			if locations.is_empty():
				continue
			if _location_overlay == null:
				break
			_current_source = &""
			_current_offer_count = 0
			_reroll_count = 0
			_location_overlay.show_offers(locations)
			return
		var offers := _pick_offers(source, _roll_offer_count())
		if offers.is_empty():
			continue
		if _overlay == null:
			break
		_current_source = source
		_current_offer_count = offers.size()
		_reroll_count = 0
		_overlay.show_offers(offers, _context)
		_refresh_reward_actions()
		return

	_finish_reward()


func can_select_card() -> bool:
	return state == State.REWARD and _context != null


func get_context() -> RunContext:
	return _context


func get_reroll_cost() -> int:
	return REROLL_BASE_COST + _reroll_count * REROLL_COST_STEP


func get_skip_graphite() -> int:
	var xp_needed := 0
	if _context != null and _context.progression != null:
		xp_needed = _context.progression.xp_to_next
	return maxi(1, int(round(float(xp_needed) * SKIP_GRAPHITE_XP_PERCENT)))


func can_reroll() -> bool:
	if state != State.REWARD or _overlay == null or _current_source == &"":
		return false
	return GameState.golden_spheres >= get_reroll_cost()


func can_skip() -> bool:
	return state == State.REWARD and _current_source != RewardSource.COMET


func _on_card_selected(card: CardDef) -> void:
	SelectCardCommand.new(self, card).execute()


func _on_reroll_requested() -> void:
	if not can_reroll():
		return
	var offers := _pick_offers(_current_source, _current_offer_count)
	if offers.is_empty():
		return
	if not GameState.spend_golden_spheres(get_reroll_cost()):
		return
	_reroll_count += 1
	_current_offer_count = offers.size()
	_overlay.refresh_offers(offers, _context)
	_refresh_reward_actions()


func _on_skip_requested() -> void:
	if not can_skip():
		return
	GameState.add_graphite(get_skip_graphite())


func _refresh_reward_actions() -> void:
	if _overlay == null:
		return
	_overlay.configure_actions(get_reroll_cost(), can_reroll(), get_skip_graphite(), can_skip())


func _on_overlay_closed() -> void:
	if state != State.REWARD:
		return
	if not _reward_queue.is_empty():
		_show_next_offer()
		return
	_finish_reward()


func _on_location_selected(location: LocationDef) -> void:
	if state != State.REWARD:
		return
	if _context != null and _context.asteroid_spawner != null:
		_context.asteroid_spawner.set_location(location)
		if location != null:
			GameState.visit_location(location)


func _on_location_overlay_closed() -> void:
	if state != State.REWARD:
		return
	if not _reward_queue.is_empty():
		_show_next_offer()
		return
	_finish_reward()


func _finish_reward() -> void:
	_reward_active = false
	_current_source = &""
	_current_offer_count = 0
	_reroll_count = 0
	if state == State.DEAD:
		return
	state = State.PLAYING
	_restore_play()
	PauseManager.release_modal(PauseManager.RESUME_DURATION)


func _stop_play() -> void:
	if _context == null:
		return
	if _context.asteroid_spawner != null:
		_context.asteroid_spawner.stop()
	if _context.rocket != null:
		_context.rocket.auto_shoot = false


func _restore_play() -> void:
	if _context == null:
		return
	if _context.rocket != null:
		_context.rocket.auto_shoot = true
	if _context.asteroid_spawner != null:
		_context.asteroid_spawner.enabled = true


func _roll_offer_count() -> int:
	# Всегда 2 карточки. Бонус «большого выбора» может добавить третью:
	# целые сотни шанса — гарантия, остаток — вероятность.
	var count := 2
	var chance := 0.0
	if _context != null:
		chance = _context.get_big_selection_chance()
	var guaranteed := int(floor(chance))
	var remainder := chance - float(guaranteed)
	if guaranteed > 0 or randf() < remainder:
		count += 1
	return count


func _pick_offers(source: StringName, count: int) -> Array[CardDef]:
	if _card_pool == null:
		return []
	return _card_pool.pick_offers(count, _context, source)


func _current_location() -> LocationDef:
	if _context == null or _context.asteroid_spawner == null:
		return null
	return _context.asteroid_spawner.location


## Выдаёт до трёх случайных вариантов следующей локации.
func _pick_location_offers() -> Array[LocationDef]:
	var current := _current_location()
	if current == null:
		return []
	var pool: Array[LocationDef] = []
	for loc in current.next_locations:
		if loc != null:
			pool.append(loc)
	pool.shuffle()
	var count := mini(3, pool.size())
	var result: Array[LocationDef] = []
	for i in count:
		result.append(pool[i])
	return result
