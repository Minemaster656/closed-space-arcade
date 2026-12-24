extends CanvasLayer
class_name RewardOverlay

## Модальный выбор карточек после кометы. Живёт всегда, потому что
## открывается уже после get_tree().paused = true.

signal card_selected(card: CardDef)
signal skip_requested
signal reroll_requested
signal closed

const FX_IN: float = 0.3
const FX_OUT: float = 0.18
const CONTENT_IN: float = 0.32
const CARD_STAGGER: float = 0.06
## Отступ панели от краёв экрана, когда карточки не влезают в один ряд.
const SCREEN_MARGIN: float = 16.0
const SKIP_FONT_COLOR: Color = Color(0.82, 0.78, 1, 1)
const REROLL_FONT_COLOR: Color = Color(1, 0.88, 0.55, 1)
const DISABLED_FONT_COLOR: Color = Color(0.5, 0.5, 0.56, 1)
const DISABLED_ICON_TINT: Color = Color(1, 1, 1, 0.45)

@onready var _root: Control = $Root
@onready var _fx: ColorRect = $Root/Fx
@onready var _center: CenterContainer = $Root/Center
@onready var _panel: PanelContainer = $Root/Center/Panel
@onready var _margin: MarginContainer = $Root/Center/Panel/Margin
@onready var _title: Label = $Root/Center/Panel/Margin/VBox/Title
@onready var _cards: HFlowContainer = $Root/Center/Panel/Margin/VBox/Cards
@onready var _skip_button: Button = $Root/Center/Panel/Margin/VBox/Actions/SkipButton
@onready var _skip_prefix: Label = $Root/Center/Panel/Margin/VBox/Actions/SkipButton/Content/Prefix
@onready var _skip_suffix: Label = $Root/Center/Panel/Margin/VBox/Actions/SkipButton/Content/Suffix
@onready var _skip_icon: TextureRect = $Root/Center/Panel/Margin/VBox/Actions/SkipButton/Content/Icon
@onready var _reroll_button: Button = $Root/Center/Panel/Margin/VBox/Actions/RerollButton
@onready var _reroll_label: Label = $Root/Center/Panel/Margin/VBox/Actions/RerollButton/Content/Cost
@onready var _reroll_icon: TextureRect = $Root/Center/Panel/Margin/VBox/Actions/RerollButton/Content/Icon

var _tween: Tween
var _closing: bool = false
var _skip_allowed: bool = true
var _intensity: float = 0.0


func _ready() -> void:
    layer = 45
    process_mode = Node.PROCESS_MODE_ALWAYS
    _root.visible = false
    _set_intensity(0.0)
    _title.text = tr("ui_reward_title")
    _skip_button.pressed.connect(_on_skip_pressed)
    _reroll_button.pressed.connect(_on_reroll_pressed)
    _panel.resized.connect(_update_pivot)
    _root.resized.connect(_update_cards_row_width)
    _update_pivot()


func show_offers(offers: Array[CardDef], context: Node = null) -> void:
    _kill_tween()
    _closing = false
    _clear_cards()
    _root.visible = true
    _title.text = tr("ui_reward_title")
    _set_intensity(0.0)
    _populate_offers(offers, context)

    _update_cards_row_width()
    _update_pivot()
    _panel.modulate.a = 1.0
    _panel.scale = Vector2(0.92, 0.92)

    _tween = PauseManager.modal_tween()
    _tween.set_parallel(true)
    _tween.tween_method(_set_intensity, 0.0, 1.0, FX_IN)
    _tween.tween_property(_panel, "scale", Vector2.ONE, CONTENT_IN) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Обновляет карточки после реролла, не закрывая и не пересоздавая панель.
func refresh_offers(offers: Array[CardDef], context: Node = null) -> void:
    _kill_tween()
    _closing = false
    _panel.modulate.a = 1.0
    _panel.scale = Vector2.ONE
    _set_intensity(1.0)
    _clear_cards()
    _populate_offers(offers, context)
    _update_cards_row_width()
    _update_pivot()


## Настраивает нижние кнопки: цену реролла, доступность и награду за пропуск.
func configure_actions(reroll_cost: int, can_reroll: bool, skip_graphite: int, allow_skip: bool = true) -> void:
    _reroll_label.text = tr("ui_reward_reroll") % maxi(reroll_cost, 0)
    _skip_prefix.text = tr("ui_reward_skip") % maxi(skip_graphite, 0)
    _reroll_button.disabled = not can_reroll
    _reroll_label.add_theme_color_override(
        "font_color", REROLL_FONT_COLOR if can_reroll else DISABLED_FONT_COLOR
    )
    _reroll_icon.modulate = Color.WHITE if can_reroll else DISABLED_ICON_TINT
    _reroll_button.tooltip_text = (
        tr("ui_reward_reroll_tip") if can_reroll else tr("ui_reward_reroll_no_spheres")
    )
    _skip_allowed = allow_skip
    _skip_button.visible = allow_skip
    _skip_button.disabled = not allow_skip
    var skip_color := SKIP_FONT_COLOR if allow_skip else DISABLED_FONT_COLOR
    _skip_prefix.add_theme_color_override("font_color", skip_color)
    _skip_suffix.add_theme_color_override("font_color", skip_color)
    _skip_icon.modulate = Color.WHITE if allow_skip else DISABLED_ICON_TINT


func close() -> void:
    if not _root.visible or _closing:
        return
    _closing = true
    _animate_close()


func abort() -> void:
    _kill_tween()
    _closing = false
    _root.visible = false
    _set_intensity(0.0)


func _populate_offers(offers: Array[CardDef], context: Node) -> void:
    var index := 0
    for card in offers:
        if card == null:
            continue
        var view := preload("res://assets/prefabs/card_view.tscn").instantiate() as CardView
        _cards.add_child(view)
        view.setup(card, context)
        view.card_chosen.connect(_on_card_chosen)
        _prepare_card_animation(view, index)
        index += 1


func _prepare_card_animation(view: CardView, index: int) -> void:
    view.modulate.a = 0.0
    view.scale = Vector2(0.86, 0.86)
    var tween := PauseManager.modal_tween()
    tween.set_parallel(true)
    tween.tween_property(view, "modulate:a", 1.0, 0.24).set_delay(index * CARD_STAGGER)
    tween.tween_property(view, "scale", Vector2.ONE, 0.38) \
        .set_delay(index * CARD_STAGGER) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_card_chosen(card: CardDef) -> void:
    if _closing:
        return
    _closing = true
    _disable_controls()
    card_selected.emit(card)
    _animate_close()


func _on_skip_pressed() -> void:
    if _closing or not _skip_allowed:
        return
    _closing = true
    _disable_controls()
    skip_requested.emit()
    _animate_close()


func _on_reroll_pressed() -> void:
    if _closing:
        return
    reroll_requested.emit()


func _animate_close() -> void:
    _kill_tween()
    _tween = PauseManager.modal_tween()
    _tween.set_parallel(true)
    _tween.tween_method(_set_intensity, _intensity, 0.0, FX_OUT)
    _tween.tween_property(_panel, "modulate:a", 0.0, FX_OUT)
    _tween.tween_property(_panel, "scale", Vector2(0.94, 0.94), FX_OUT)
    _tween.tween_callback(_finish_close).set_delay(FX_OUT)


func _finish_close() -> void:
    _root.visible = false
    _set_intensity(0.0)
    _closing = false
    closed.emit()


func _clear_cards() -> void:
    for child in _cards.get_children():
        _cards.remove_child(child)
        child.queue_free()


func _disable_controls() -> void:
    for child in _cards.get_children():
        var view := child as CardView
        if view != null:
            view.disabled = true
    _skip_button.disabled = true
    _reroll_button.disabled = true


func _set_intensity(value: float) -> void:
    _intensity = value
    var mat := _fx.material as ShaderMaterial
    if mat != null:
        mat.set_shader_parameter("intensity", value)


func _update_pivot() -> void:
    _panel.pivot_offset = _panel.size * 0.5


## HFlowContainer внутри сжимающейся панели иначе получает ширину одной
## карточки и всегда складывает остальные вниз. Задаём ему минимальную
## ширину по числу карточек: в один ряд, если влезает на экран, либо
## по ширине экрана — тогда перенос произойдёт только при нехватке места.
func _update_cards_row_width() -> void:
    var count := _cards.get_child_count()
    if count <= 0:
        _cards.custom_minimum_size = Vector2.ZERO
        return
    var card_width := 0.0
    for child in _cards.get_children():
        card_width = maxf(card_width, (child as Control).get_combined_minimum_size().x)
    if card_width <= 0.0:
        return
    var separation := float(_cards.get_theme_constant("h_separation"))
    var desired := card_width * float(count) + separation * float(count - 1)
    var viewport_width := get_viewport().get_visible_rect().size.x
    var available := viewport_width - _panel_chrome_width() - SCREEN_MARGIN * 2.0
    _cards.custom_minimum_size.x = clampf(desired, card_width, maxf(card_width, available))


func _panel_chrome_width() -> float:
    var width := 0.0
    var stylebox := _panel.get_theme_stylebox("panel")
    if stylebox != null:
        width += stylebox.content_margin_left
        width += stylebox.content_margin_right
    width += float(_margin.get_theme_constant("margin_left"))
    width += float(_margin.get_theme_constant("margin_right"))
    return width


func _kill_tween() -> void:
    if _tween != null and _tween.is_valid():
        _tween.kill()
    _tween = null


func _exit_tree() -> void:
    _kill_tween()
