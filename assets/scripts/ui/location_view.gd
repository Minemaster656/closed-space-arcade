extends JuicyButton
class_name LocationView

## Одна карточка выбора локации. Показывает данные LocationDef и сообщает о выборе.
## Сама локация не применяется — это делает RunFlow через AsteroidSpawner.

signal location_chosen(location: LocationDef)

const BASE_WIDTH: float = 272.0
const TITLE_BASE_SIZE: int = 26
const DESC_BASE_SIZE: int = 18
const MIN_SCALE: float = 0.62

var location: LocationDef
var _applied_scale: float = -1.0

@onready var _icon: TextureRect = $Margin/VBox/Icon
@onready var _title: Label = $Margin/VBox/Title
@onready var _description: Label = $Margin/VBox/Description


func _ready() -> void:
	super._ready()
	pressed.connect(_on_pressed)
	resized.connect(_update_responsive_scale)
	_update_responsive_scale()


func setup(def: LocationDef) -> void:
	location = def
	if def == null:
		return

	_title.text = tr(def.title_key) if not def.title_key.is_empty() else def.display_name
	_description.text = tr(def.description_key) if not def.description_key.is_empty() else ""
	_icon.texture = def.icon
	_icon.visible = def.icon != null
	_update_responsive_scale()


func _update_responsive_scale() -> void:
	var width := size.x
	if width <= 0.0:
		return
	var target := clampf(width / BASE_WIDTH, MIN_SCALE, 1.0)
	if is_equal_approx(target, _applied_scale):
		return
	_applied_scale = target
	_title.add_theme_font_size_override("font_size", int(round(TITLE_BASE_SIZE * target)))
	_description.add_theme_font_size_override("font_size", int(round(DESC_BASE_SIZE * target)))


func _on_pressed() -> void:
	if location != null:
		location_chosen.emit(location)