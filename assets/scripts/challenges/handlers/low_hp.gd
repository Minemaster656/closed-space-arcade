extends ChallengeHandler
class_name LowHpChallenge

## Уменьшение ХП вдвое, но дроп металла x1.15.


func _on_start() -> void:
    if context == null:
        return
    context.multiply_modifier(&"hp_multiplier", 0.5)
    context.multiply_modifier(&"metal_multiplier", 1.15)
