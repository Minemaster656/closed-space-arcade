extends Node

## Создаёт обработчики активных челленджей на время забега и пересчитывает
## модификаторы. Не содержит логики челленджей — только их жизненный цикл.

var _handlers: Array[ChallengeHandler] = []
var _context: RunContext


func start_run(run_context: RunContext) -> void:
    end_run()
    _context = run_context
    if _context == null:
        return
    for id in GameState.active_challenges:
        var def := GameState.get_challenge_def(id)
        if def == null or def.handler_script == null:
            continue
        var handler := def.handler_script.new() as ChallengeHandler
        if handler == null:
            continue
        handler.name = "Challenge_%s" % String(def.id)
        add_child(handler)
        handler.setup(def, _context)
        _handlers.append(handler)
        handler.start()

    _context.apply_challenge_modifiers()
    GameState.run_metal_multiplier = _context.get_modifier(GameStats.modifier(GameStats.Modifier.METAL), 1.0)


func end_run() -> void:
    for handler in _handlers:
        if is_instance_valid(handler):
            handler.stop()
            handler.queue_free()
    _handlers.clear()
    _context = null
    GameState.run_metal_multiplier = 1.0


func get_enemy_spawn_multiplier() -> float:
    if _context == null:
        return 1.0
    return _context.get_modifier(GameStats.modifier(GameStats.Modifier.ENEMY_SPAWN), 1.0)


func get_active_count() -> int:
    return _handlers.size()