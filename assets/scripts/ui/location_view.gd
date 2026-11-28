extends JuicyButton
class_name LocationView

## Одна карточка выбора локации. Показывает данные LocationDef и сообщает о выборе.
## Сама локация не применяется — это делает RunFlow через AsteroidSpawner.

signal location_chosen(location: LocationDef)

var location: LocationDef

@onready var _icon: TextureRect = $Margin/VBox/Icon
@onready var _title: Label = $Margin/VBox/Title
@onready var _description: Label = $Margin/VBox/Description


func _ready() -> void:
	super._ready()
	pressed.connect(_on_pressed)


func setup(def: LocationDef) -> void:
	location = def
	if def == null:
		return

	_title.text = tr(def.title_key) if not def.title_key.is_empty() else def.display_name
	_description.text = tr(def.description_key) if not def.description_key.is_empty() else ""
	_icon.texture = def.icon
	_icon.visible = def.icon != null


func _on_pressed() -> void:
	if location != null:
		location_chosen.emit(location)