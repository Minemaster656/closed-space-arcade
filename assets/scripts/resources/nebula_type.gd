extends Resource
class_name NebulaType

## Тип туманности. Туманность просто существует и плывёт со скоростью движения
## мира (той, с которой прибавляются метры), не получает и не наносит урон,
## не уничтожается обычными способами. Пока игрок/враг внутри неё (и ещё
## debuff_linger_seconds после вылета) — накладывает debuff.

@export_group("Identity")
@export var id: StringName = &"nebula"
@export var display_name: String = "Nebula"
## Необязательная сцена. Если не задана — пул использует сцену по умолчанию.
@export var scene: PackedScene

@export_group("Visuals")
## Базовый цвет пыли (если colors пуст).
@export var base_color: Color = Color(0.25, 0.65, 1.0, 1.0)
## Набор цветов. Если не пуст — каждая пылинка берёт случайный цвет отсюда.
@export var colors: Array[Color] = []
## Отклонение цвета: множитель яркости пылинки в диапазоне [1-dev, 1+dev].
@export_range(0.0, 1.0, 0.01) var color_deviation: float = 0.2
@export_range(1, 8) var dust_count_min: int = 3
@export_range(1, 8) var dust_count_max: int = 5
@export_range(0.1, 2.0, 0.01) var dust_scale_min: float = 0.85
@export_range(0.1, 2.0, 0.01) var dust_scale_max: float = 1.1
## Радиус разброса пылинок вокруг центра туманности.
@export var dust_spread_radius: float = 90.0
## Текстура пылинки. Если не задана — берётся dust.png.
@export var dust_texture: Texture2D

@export_group("Movement")
## Базовая скорость (умножается на speed_multiplier пула = скорость прироста метров).
@export var speed: float = 100.0
## Радиус области обнаружения (накладывает дебафф на попавших внутрь).
@export var detection_radius: float = 130.0

@export_group("Debuff")
## Дебафф, накладываемый на попавших в туманность.
@export var debuff: BuffDef
## Сколько секунд дебафф действует после вылета из туманности.
@export var debuff_linger_seconds: float = 5.0
@export var affects_player: bool = true
@export var affects_enemies: bool = true