extends ChallengeHandler
class_name MoreEnemiesChallenge

## Врагов вдвое больше. Без бонуса.


func _on_start() -> void:
    if context == null:
        return
    context.multiply_modifier(GameStats.modifier(GameStats.Modifier.ENEMY_SPAWN), 2.0)