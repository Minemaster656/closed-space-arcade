class_name UnlockDef
extends RefCounted

## Описание разблокировки: условие задаётся кодом, а в сохранении лежит только
## результат (id в unlocks) и сырые счётчики (unlocks_progress).
##
## condition — чистая функция `func(ctx: UnlockContext) -> bool`. Она не должна
## иметь побочных эффектов и обращаться к сценам/нодам.
## cost_metal = 0 — разблокировка бесплатная и выдаётся автоматически, как
## только условие выполнено. cost_metal > 0 — условие открывает покупку.

var id: StringName
var condition: Callable
var cost_metal: int = 0
## Ключ локализации с подсказкой, как получить разблокировку (для UI).
var locked_hint_key: String = ""
## Опциональная функция прогресса `func(ctx) -> Vector2(current, target)`.
var progress: Callable = Callable()


func _init(
	p_id: StringName,
	p_condition: Callable,
	p_cost_metal: int = 0,
	p_locked_hint_key: String = "",
	p_progress: Callable = Callable()
) -> void:
	id = p_id
	condition = p_condition
	cost_metal = p_cost_metal
	locked_hint_key = p_locked_hint_key
	progress = p_progress


func is_free() -> bool:
	return cost_metal <= 0
