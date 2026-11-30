extends ChallengeHandler
class_name MoreEnemiesChallenge

## Врагов вдвое больше. Без бонуса.


func _on_start() -> void:
    if context == null:
        return
    context.multiply_modifier(&"enemy_spawn_multiplier", 2.0)