class_name ShipDef
extends Resource

## Описание корабля игрока. Все корабли лежат в assets/resources/ships/*.tres
## и подхватываются ShipCatalog автоматически — чтобы добавить новый корабль,
## достаточно создать такой ресурс и сцену-визуал.
##
## Визуал — отдельная сцена, корень которой реализует ShipVisual: Node2D.
## Верфь показывает её на витрине, а Rocket подставляет её в игру. Поэтому
## корабль может состоять из нескольких частей (как ракета) или быть одной
## спрайтовой картинкой (как консервная банка). В этой же сцене лежат
## ShootPoint и Hurtbox — точка выстрела и коллизия конкретного корабля.

@export_group("Identity")
## Стабильный id корабля. По нему выбор сохраняется между запусками.
@export var id: StringName = &"ship"
@export var title_key: String = ""
@export_multiline var description_key: String = ""
## Порядок в верфи. Меньше — раньше.
@export var order: int = 0

@export_group("Unlock")
## true — корабль доступен сразу. false — открывается через UnlockCatalog
## (например, покупка ship.rocket после выполнения условия).
@export var unlocked_by_default: bool = true

@export_group("Visual")
## Сцена-визуал. Корень сцены должен реализовывать ShipVisual.
@export var visual_scene: PackedScene
## Масштаб витрины в верфи (игровой масштаб задаёт сама сцена-визуал).
@export var preview_scale: float = 3.0
