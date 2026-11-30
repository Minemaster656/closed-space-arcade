extends Node
class_name ChallengeHandler

## Базовый обработчик челленджа. Наследники переопределяют _on_start/_on_stop,
## подписываются на события GameState и меняют модификаторы RunContext.
## Код забега не знает о челленджах: он читает только RunContext.modifiers.

var def: ChallengeDef
var context: RunContext


func setup(challenge_def: ChallengeDef, run_context: RunContext) -> void:
    def = challenge_def
    context = run_context


func start() -> void:
    _on_start()


func stop() -> void:
    _on_stop()


func get_rocket() -> Rocket:
    return context.rocket if context != null else null


func _on_start() -> void:
    pass


func _on_stop() -> void:
    pass