extends ChallengeHandler
class_name LowDamageChallenge

## Уменьшение урона в полтора раза, но металл x1.2.


func _on_start() -> void:
    if context == null:
        return
    context.multiply_modifier(&"damage_multiplier", 1.0 / 1.5)
    context.multiply_modifier(&"metal_multiplier", 1.2)