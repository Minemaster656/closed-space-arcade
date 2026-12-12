class_name CollectableResource
extends Resource

## Описание одного типа подбираемого ресурса (металл, графит, золотая сфера...).
## Все коллектаблы в мире — это маленькие иконки этих ресурсов: сущность
## Collectable показывает текстуру ресурса, магнитится к ракете и при подборе
## начисляет value единиц через GameState.apply_collectable(id, ...).
## Чтобы добавить новый ресурс, достаточно создать ещё один такой .tres —
## пул, сущность и счётчики подхватывают его без нового кода.

const ID_METAL: StringName = &"metal"
const ID_GRAPHITE: StringName = &"graphite"
const ID_GOLDEN_SPHERE: StringName = &"golden_sphere"

@export_group("Identity")
## Стабильный id ресурса. По нему GameState маршрутизирует начисление.
@export var id: StringName = &""
## Локализационный ключ названия (для подсказки счётчика в HUD).
@export var name_key: String = ""

@export_group("Visuals")
## Иконка, которая летает в мире уменьшенной.
@export var texture: Texture2D
@export var tint: Color = Color.WHITE
## Масштаб иконки в мире относительно исходной текстуры.
@export var world_scale: float = 0.75

@export_group("Value")
## Сколько единиц ресурса даёт подбор одной иконки.
@export var value: int = 1

@export_group("Magnet")
@export var magnet_radius: float = 200.0
@export var magnet_speed_min: float = 220.0
@export var magnet_speed_max: float = 950.0
@export var collect_radius: float = 44.0
## Доля радиуса столкновения (форма коллектабла в пуле).
@export var collision_radius: float = 16.0
