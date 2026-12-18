extends Resource
class_name CooldownDef

## Описание перезарядки способности для колонки перезарядок.
## Сама способность (поведение карточки) запускает перезарядку через
## CooldownSystem, а HUD рисует иконку и заполняющееся кольцо.

@export_group("Identity")
@export var id: StringName = &"cooldown"
@export var display_name: String = "Cooldown"
@export var icon: Texture2D
@export var accent_color: Color = Color(0.55, 0.85, 1.0)
