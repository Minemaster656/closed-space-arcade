extends PanelContainer
class_name ChallengeRow

## Одна карточка челленджа: иконка, переключатель, заголовок, описание, бонус.
## Активный челлендж подсвечивается жёлтым, неактивный — белый.

signal toggled(id: StringName, enabled: bool)
signal blocked(id: StringName)

const ACTIVE_COLOR := Color(1.0, 0.9, 0.42, 1.0)
const INACTIVE_COLOR := Color(0.92, 0.94, 0.98, 1.0)

@onready var _icon: TextureRect = $Margin/HBox/Icon
@onready var _title_label: Label = $Margin/HBox/Info/Title
@onready var _desc_label: Label = $Margin/HBox/Info/Desc
@onready var _bonus_label: Label = $Margin/HBox/Info/Bonus
@onready var _toggle: JuicySwitch = $Margin/HBox/Toggle

var _def: ChallengeDef
var _suppress: bool = false


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_PASS
    _toggle.toggled.connect(_on_toggled)


func setup(def: ChallengeDef) -> void:
    _def = def
    if _def == null:
        return
    _icon.texture = _def.icon
    _title_label.text = tr(_def.title_key)
    _desc_label.text = tr(_def.description_key)
    _bonus_label.text = tr(_def.bonus_key)
    refresh()


func get_challenge_id() -> StringName:
    return _def.id if _def != null else &""


func refresh() -> void:
    if _def == null:
        return
    var active := GameState.meta.is_challenge_active(_def.id)
    _suppress = true
    _toggle.button_pressed = active
    # Тоггл остаётся кликабельным: при активном забеге покажем подсказку,
    # а не молча заблокируем нажатие.
    _toggle.disabled = false
    _suppress = false
    var color := ACTIVE_COLOR if active else INACTIVE_COLOR
    _title_label.modulate = color
    _bonus_label.modulate = ACTIVE_COLOR if active else Color(0.75, 0.78, 0.86, 1.0)


func _on_toggled(enabled: bool) -> void:
    if _suppress or _def == null:
        return
    if not GameState.meta.can_change_challenges():
        refresh()
        blocked.emit(_def.id)
        return
    if not GameState.meta.toggle_challenge(_def.id, enabled):
        refresh()
        return
    toggled.emit(_def.id, enabled)