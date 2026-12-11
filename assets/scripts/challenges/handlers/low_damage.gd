extends ChallengeHandler
class_name LowDamageChallenge

## Уменьшение урона в полтора раза, но металл x1.2.


func _on_start() -> void:
    if context == null:
        return
    context.multiply_modifier(GameStats.modifier(GameStats.Modifier.DAMAGE), 1.0 / 1.5)
    context.multiply_modifier(GameStats.modifier(GameStats.Modifier.METAL), 1.2)