extends Resource
class_name AsteroidType

@export_group("Identity")
@export var id: StringName = &"rock"
@export var display_name: String = "Rock"
## Необязательная сцена. Если не задана — пул использует сцену по умолчанию.
@export var scene: PackedScene

@export_group("Movement")
@export var min_speed: float = 50.0
@export var max_speed: float = 120.0

@export_group("Combat")
@export var max_hp: float = 3.0
@export var damage: float = 1.0
@export var damageable: bool = true
@export var harmful: bool = true
## Бафф/дебафф, который накладывается при столкновении с ракетой.
@export var collision_buff: BuffDef
## Разбить астероид при столкновении с ракетой без дропа и без XP.
@export var break_on_rocket_collision: bool = false

@export_group("Shield")
## Максимальный щит как доля от max_hp. 0 — щита нет.
@export_range(0.0, 5.0, 0.05) var shield_max_ratio: float = 0.0
## Стартовый щит как доля от max_hp.
@export_range(0.0, 5.0, 0.05) var shield_ratio: float = 0.0
## Фиолетовый щит отражает снаряды вместо простого поглощения.
@export var shield_reflective: bool = false

@export_group("Visuals")
## Набор текстур типа. Вариант выбирается случайно при спавне.
@export var textures: Array[Texture2D] = []
@export var scale_multiplier: float = 1.0
@export var collision_radius: float = 22.0
@export var tint: Color = Color.WHITE

@export_group("Split")
@export var child_type: AsteroidType
@export_range(0, 8) var child_min: int = 0
@export_range(0, 8) var child_max: int = 0

@export_group("Drops")
## Таблица дропа при разрушении: иконки ресурсов (магнитятся к ракете).
## Пустой список — астероид ничего не роняет.
@export var drops: Array[CollectableDrop] = []

@export_group("Experience")
## Сколько XP получает игрок за уничтожение этого типа.
@export var xp_value: int = 1
## Множитель к xp_value (например, 5.0 для редкого ледяного астероида).
@export var xp_multiplier: float = 1.0
