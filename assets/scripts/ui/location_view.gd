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
var _base_min_height: float = 0.0
var _fit_queued: bool = false
var _fit_attempts: int = 0

@onready var _margin_container: MarginContainer = $Margin
@onready var _vbox: VBoxContainer = $Margin/VBox
@onready var _icon: TextureRect = $Margin/VBox/Icon
@onready var _title: Label = $Margin/VBox/Title
@onready var _description: Label = $Margin/VBox/Description


func _ready() -> void:
	super._ready()
	_base_min_height = custom_minimum_size.y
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
	if not is_equal_approx(target, _applied_scale):
		_applied_scale = target
		_fit_attempts = 0
		_title.add_theme_font_size_override("font_size", int(round(TITLE_BASE_SIZE * target)))
		_description.add_theme_font_size_override("font_size", int(round(DESC_BASE_SIZE * target)))
	_queue_fit_height()


## Замер высоты label-ов в момент resized ещё не достоверен: контейнер
## не успел разложить детей по новой ширине и минимальная высота
## считается для ширины 0. Поэтому высоту подбираем отложенно,
## после layout, и проверяем, что VBox уже имеет актуальную ширину.
func _queue_fit_height() -> void:
	if _fit_queued:
		return
	_fit_queued = true
	call_deferred("_apply_fit_height")


func _apply_fit_height() -> void:
	_fit_queued = false
	if not is_inside_tree():
		return
	_update_fit_height()


## Button не тянется под содержимое, поэтому длинный текст может
## вылезать за нижний край карточки. Подбираем минимальную высоту
## по фактическому содержимому: отступы + видимые элементы VBox
## с учётом переноса текста по текущей ширине.
func _update_fit_height() -> void:
	if size.x <= 0.0 or _base_min_height <= 0.0:
		return
	var expected_width := size.x - float(
		_margin_container.get_theme_constant("margin_left")
		+ _margin_container.get_theme_constant("margin_right"))
	if expected_width <= 0.0 or absf(_vbox.size.x - expected_width) > 1.0:
		_fit_attempts += 1
		if _fit_attempts <= 30:
			_queue_fit_height()
		return
	_fit_attempts = 0
	_fit_label_font(_title)
	_fit_label_font(_description)
	var needed := float(
		_margin_container.get_theme_constant("margin_top")
		+ _margin_container.get_theme_constant("margin_bottom"))
	var visible_count := 0
	for child in _vbox.get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		visible_count += 1
		needed += control.get_combined_minimum_size().y
	if visible_count > 1:
		needed += float(_vbox.get_theme_constant("separation")) * float(visible_count - 1)
	var new_min_height := maxf(_base_min_height, needed)
	if not is_equal_approx(custom_minimum_size.y, new_min_height):
		custom_minimum_size.y = new_min_height


## Одно длинное слово (например, заголовок «Скорострельность») не
## переносится и вылезает за края карточки. Уменьшаем шрифт надписи
## ровно настолько, чтобы самое длинное слово помещалось по ширине.
func _fit_label_font(label: Label) -> void:
	if _applied_scale < 0.0 or label.size.x <= 0.0 or label.text.is_empty():
		return
	var base_size := DESC_BASE_SIZE if label == _description else TITLE_BASE_SIZE
	var font_size := int(round(float(base_size) * _applied_scale))
	var font := label.get_theme_font("font")
	if font == null:
		label.add_theme_font_size_override("font_size", font_size)
		return
	var longest_word_width := 0.0
	for word in label.text.replace("\n", " ").split(" "):
		if word.is_empty():
			continue
		longest_word_width = maxf(longest_word_width,
			font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	if longest_word_width > label.size.x:
		font_size = maxi(int(floor(float(font_size) * label.size.x / longest_word_width)), 8)
	label.add_theme_font_size_override("font_size", font_size)


func _on_pressed() -> void:
	if location != null:
		location_chosen.emit(location)