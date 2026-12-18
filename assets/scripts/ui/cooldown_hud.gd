extends Control
class_name CooldownHud

## Колонка перезарядок способностей в левом верхнем углу (под кнопкой паузы).

@export var icon_scene: PackedScene
@onready var _list: VBoxContainer = $List

var _icons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(cooldowns: CooldownSystem) -> void:
	if cooldowns == null or icon_scene == null:
		return
	if not cooldowns.cooldown_registered.is_connected(_on_cooldown_registered):
		cooldowns.cooldown_registered.connect(_on_cooldown_registered)
	for instance in cooldowns.get_active():
		_add_icon(instance)


func _on_cooldown_registered(instance: CooldownInstance) -> void:
	_add_icon(instance)


func _add_icon(instance: CooldownInstance) -> void:
	if _icons.has(instance):
		return
	var icon := icon_scene.instantiate() as CooldownIconView
	if icon == null:
		return
	_icons[instance] = icon
	_list.add_child(icon)
	icon.setup(instance)
