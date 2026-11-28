extends CardBehavior

## Разовое лечение при получении карточки: fraction от максимального ХП.
## behavior_id не задан, поэтому каждый взятый стак создаёт свой экземпляр
## и лечит отдельно (10% за стак у обычной карты, 25% у карты кометы).

@export var fraction: float = 0.1


func _on_equip() -> void:
	if context == null:
		return
	var rocket := context.rocket as Rocket
	if rocket == null:
		return
	rocket.heal(rocket.max_hp * fraction)
	# Эффект разовый — держать ноду в забеге больше не нужно.
	queue_free()