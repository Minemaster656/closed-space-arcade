extends Resource
class_name SpawnGroup

## Взвешенный список того, что обычно спавнится на локации: обычные астероиды
## и враги, без структур, комет и туманностей.
##
## Экземпляр SpawnGroup кладётся в SpawnNode.definition (или в
## SpawnVariant.definition) внутри структуры. При спавне структура один раз
## выбирает по весам конкретный definition и передаёт его в SpawnUtil.

@export var variants: Array[SpawnVariant] = []


## Выбирает один definition по весам. null, если вариантов нет.
func pick() -> Resource:
	return pick_from(variants)


## Общий взвешенный выбор для SpawnGroup и SpawnNode.variants.
static func pick_from(group: Array[SpawnVariant]) -> Resource:
	var total := 0.0
	for variant in group:
		if variant != null and variant.definition != null:
			total += maxf(0.0, variant.weight)
	if total <= 0.0:
		return null

	var roll := randf() * total
	for variant in group:
		if variant == null or variant.definition == null:
			continue
		roll -= maxf(0.0, variant.weight)
		if roll <= 0.0:
			return variant.definition
	return null
