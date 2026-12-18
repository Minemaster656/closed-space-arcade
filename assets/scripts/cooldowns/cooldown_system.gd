extends Node
class_name CooldownSystem

## Реестр перезарядок способностей для HUD. Сам не тикает: способность
## регистрирует здесь своё состояние и обновляет его из своего таймера,
## а колонка перезарядок подписывается на cooldown_registered и читает
## remaining/duration для отрисовки.

signal cooldown_registered(instance: CooldownInstance)

var context: RunContext

var _active: Dictionary = {}
var _order: Array[CooldownInstance] = []


func setup(run_context: RunContext) -> void:
	context = run_context


## Регистрирует перезарядку способности. Повторный вызов для того же id
## возвращает существующее состояние и перезапускает его.
func register(def: CooldownDef, duration: float) -> CooldownInstance:
	if def == null or def.id == &"":
		return null

	var instance: CooldownInstance = _active.get(def.id)
	if instance != null:
		instance.duration = maxf(duration, 0.001)
		instance.restart()
		return instance

	instance = CooldownInstance.new()
	instance.setup(def, duration)
	_active[def.id] = instance
	_order.append(instance)
	cooldown_registered.emit(instance)
	return instance


func has(id: StringName) -> bool:
	return _active.has(id)


func get_instance(id: StringName) -> CooldownInstance:
	return _active.get(id)


func get_active() -> Array[CooldownInstance]:
	return _order.duplicate()
