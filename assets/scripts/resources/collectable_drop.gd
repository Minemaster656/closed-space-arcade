class_name CollectableDrop
extends Resource

## Одна строка таблицы дропа источника (астероида или врага): какой ресурс
## выпадает и в каком количестве иконок. Количество бросается в randi_range
## между min_amount и max_amount — так задаётся и гарантированный дроп,
## и шанс (0..1), и разброс (1..2).

@export var resource: CollectableResource
@export_range(0, 8) var min_amount: int = 0
@export_range(0, 8) var max_amount: int = 0
## Шанс, что дроп вообще выпадет (1.0 — всегда; 0.1 — в 10% случаев).
@export_range(0.0, 1.0, 0.05) var chance: float = 1.0


func roll_amount() -> int:
	if resource == null or max_amount <= 0:
		return 0
	if randf() > chance:
		return 0
	return randi_range(mini(min_amount, max_amount), max_amount)
