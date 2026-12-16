extends Resource
class_name LocationDef

## Локация — набор волн. Игра не знает о конкретных астероидах/врагах:
## она лишь прокатывает пулы активной волны и спавнит выбранные definition
## через SpawnUtil (или CometSpawner для комет).
##
## Волны идут по дистанции: каждые length_meters волна инкрементится, пока
## не дойдёт до последней. У каждой волны есть стартовый и финальный пул,
## а также постоянные веса спавна на всё время волны.

@export_group("Identity")
@export var id: StringName = &"location"
@export var display_name: String = "Location"
## Ключи локализации для карточки выбора локации.
@export var title_key: String = ""
@export_multiline var description_key: String = ""
@export var icon: Texture2D

@export_group("Waves")
@export var waves: Array[WaveDef] = []

@export_group("Multipliers")
## Множитель здоровья врагов и астероидов локации. Перемножается с множителем
## активной волны.
@export var hp_multiplier: float = 1.0
## Множитель урона врагов и астероидов локации. Перемножается с множителем
## активной волны.
@export var damage_multiplier: float = 1.0

@export_group("Unlocks")
## Ключ счётчика посещения в unlocks_progress. Пусто — выводится из id:
## `location.<id>.visited`.
@export var visit_stat_key: StringName = &""

@export_group("Progression")
## Варианты локаций, которые могут последовать за этой. Когда последняя волна
## локации пройдена, игра показывает выбор одной из них (как карточки перков).
## Пустой список — локация финальная, забег продолжается в ней бесконечно.
@export var next_locations: Array[LocationDef] = []


func get_visit_stat_key() -> StringName:
	if visit_stat_key != &"":
		return visit_stat_key
	return StringName("location.%s.visited" % String(id))