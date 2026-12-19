extends JuicyButton
class_name CardView

## Одна карточка в предложении. Отображает данные CardDef и сообщает о выборе.
## Сама карточка не применяет эффект — это делает RunContext через RunFlow.

signal card_chosen(card: CardDef)

const BASE_WIDTH: float = 272.0
const TITLE_BASE_SIZE: int = 30
const CATEGORY_BASE_SIZE: int = 16
const DESC_BASE_SIZE: int = 20
const MIN_SCALE: float = 0.78

var card: CardDef
var _applied_scale: float = -1.0
var _base_min_height: float = 0.0
var _fit_queued: bool = false
var _fit_attempts: int = 0

@onready var _margin_container: MarginContainer = $Margin
@onready var _vbox: VBoxContainer = $Margin/VBox
@onready var _icon: TextureRect = $Margin/VBox/Icon
@onready var _title: Label = $Margin/VBox/Title
@onready var _category: Label = $Margin/VBox/Category
@onready var _description: Label = $Margin/VBox/Description


func _ready() -> void:
	super._ready()
	_base_min_height = custom_minimum_size.y
	pressed.connect(_on_pressed)
	resized.connect(_update_responsive_scale)
	_update_responsive_scale()


func setup(def: CardDef, context: Node = null) -> void:
	card = def
	if def == null:
		return

	_title.text = tr(def.title_key) if not def.title_key.is_empty() else ""
	var description := tr(def.description_key) if not def.description_key.is_empty() else ""
	# Карточки с числовым порогом (например, рикошет) показывают значение,
	# которое даст следующий стак.
	if context != null and description.contains("%d") and context.has_method("get_card_count"):
		description = description % [int(context.get_card_count(def.id)) + 1]
	_description.text = description
	_icon.texture = def.icon
	_icon.visible = def.icon != null
	_apply_category(def.category)
	_update_responsive_scale()


## Категория задаёт цвет рамки и подписи карточки. Стиль-боксы сцены
## общие для всех экземпляров, поэтому перед изменением их дублируем.
func _apply_category(category: StringName) -> void:
	var color := CardCategory.color(category)
	_category.text = tr(CardCategory.title_key(category)).to_upper()
	_category.add_theme_color_override("font_color", color)
	_tint_stylebox(&"normal", color, 0.55)
	_tint_stylebox(&"hover", color, 0.9)
	_tint_stylebox(&"pressed", color, 1.0)


func _tint_stylebox(theme_item: StringName, color: Color, alpha: float) -> void:
	var style := get_theme_stylebox(theme_item)
	if style == null:
		return
	var flat := style.duplicate() as StyleBoxFlat
	if flat == null:
		return
	flat.border_color = Color(color.r, color.g, color.b, alpha)
	add_theme_stylebox_override(theme_item, flat)


func _update_responsive_scale() -> void:
	var width := size.x
	if width <= 0.0:
		return
	var target := clampf(width / BASE_WIDTH, MIN_SCALE, 1.0)
	if not is_equal_approx(target, _applied_scale):
		_applied_scale = target
		_fit_attempts = 0
		_title.add_theme_font_size_override("font_size", int(round(TITLE_BASE_SIZE * target)))
		_category.add_theme_font_size_override("font_size", int(round(CATEGORY_BASE_SIZE * target)))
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
	_fit_label_font(_category)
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
	var base_size := TITLE_BASE_SIZE
	if label == _description:
		base_size = DESC_BASE_SIZE
	elif label == _category:
		base_size = CATEGORY_BASE_SIZE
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
	if card != null:
		card_chosen.emit(card)
