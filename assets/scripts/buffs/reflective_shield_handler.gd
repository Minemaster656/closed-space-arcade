extends BuffHandler

## Отражающий щит: на время действия баффа щит игрока становится фиолетовым
## и отражает снаряды. Запас щита держим полным, чтобы отражение работало
## всё окно и свечение не тускнело.


func _on_start() -> void:
	var rocket := get_rocket()
	if rocket == null:
		return
	if rocket.get_shield() <= 1.0:
		rocket.add_shield(rocket.get_max_shield())
	rocket.set_shield_reflective(true)


func _on_tick(_delta: float) -> void:
	var rocket := get_rocket()
	if rocket == null:
		return
	if rocket.get_shield() < rocket.get_max_shield():
		rocket.add_shield(rocket.get_max_shield())


func _on_end() -> void:
	var rocket := get_rocket()
	if rocket != null:
		rocket.set_shield_reflective(false)