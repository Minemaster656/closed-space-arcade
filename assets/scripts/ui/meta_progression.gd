extends Control

## Экран метапрогрессии: главная страница и магазин апгрейдов.
## Страницы перелистываются твином по вертикали, поэтому экран
## остаётся адаптивным при любом разрешении/аспекте.

const GAME_SCENE: String = "res://assets/scenes/game.tscn"
const SHIPYARD_SCENE: String = "res://assets/scenes/shipyard.tscn"
const PAGE_DURATION: float = 0.45

## Стартовая локация нового забега (первая в цепочке).
const START_LOCATION: String = "res://assets/resources/locations/orbit.tres"

## Префаб одной строки магазина. Можно заменить прямо в инспекторе.
@export var upgrade_row_scene: PackedScene = preload("res://assets/prefabs/upgrade_row.tscn")
@export var challenge_row_scene: PackedScene = preload("res://assets/prefabs/challenge_row.tscn")
const ROW_STAGGER: float = 0.05
const ROW_TWEEN_DURATION: float = 0.32

const RUN_PANEL_ACTIVE_COLOR: Color = Color(0.32, 0.24, 0.05, 0.95)
const RUN_PANEL_ACTIVE_BORDER: Color = Color(0.95, 0.78, 0.25, 1.0)

const BAR_READY_COLOR: Color = Color(0.08, 0.22, 0.13, 0.95)
const BAR_READY_BORDER: Color = Color(0.3, 0.78, 0.45, 1.0)
const BAR_BROKE_COLOR: Color = Color(0.26, 0.08, 0.1, 0.95)
const BAR_BROKE_BORDER: Color = Color(0.92, 0.3, 0.34, 1.0)
const BAR_MAXED_COLOR: Color = Color(0.11, 0.12, 0.16, 0.9)
const BAR_MAXED_BORDER: Color = Color(0.3, 0.32, 0.38, 1.0)

const FLYING_POINT_SCRIPT: Script = preload("res://assets/scripts/ui/flying_point.gd")
const FLIGHT_DURATION: float = 0.52

@onready var _pages: Control = $Pages
@onready var _main_page: Control = $Pages/MainPage
@onready var _shop_page: Control = $Pages/ShopPage
@onready var _main_content: VBoxContainer = $Pages/MainPage/Center/VBox
@onready var _title: Label = $Pages/MainPage/Center/VBox/Title
@onready var _record: Label = $Pages/MainPage/Center/VBox/Record
@onready var _shop_button: Button = $Pages/MainPage/Center/VBox/ShopButton
@onready var _challenges_button: Button = $Pages/MainPage/Center/VBox/ChallengesButton
@onready var _shipyard_button: Button = $Pages/MainPage/Center/VBox/ShipyardButton
@onready var _shipyard_lock: Label = $Pages/MainPage/Center/VBox/ShipyardLock
@onready var _run_panel: PanelContainer = $Pages/MainPage/Center/VBox/RunPanel
@onready var _run_challenges: Label = $Pages/MainPage/Center/VBox/RunPanel/Margin/VBox/Header/Info/ChallengesInfo
@onready var _run_icon: TextureRect = $Pages/MainPage/Center/VBox/RunPanel/Margin/VBox/Header/Icon
@onready var _run_title: Label = $Pages/MainPage/Center/VBox/RunPanel/Margin/VBox/Header/Info/Title
@onready var _run_distance: Label = $Pages/MainPage/Center/VBox/RunPanel/Margin/VBox/Header/Info/Distance
@onready var _continue_button: Button = $Pages/MainPage/Center/VBox/RunPanel/Margin/VBox/Buttons/ContinueButton
@onready var _destroy_button: Button = $Pages/MainPage/Center/VBox/RunPanel/Margin/VBox/Buttons/DestroyButton
@onready var _reset_button: Button = $Pages/MainPage/Center/VBox/ResetButton
@onready var _reset_confirm: ConfirmationDialog = $ResetConfirm
@onready var _destroy_confirm: ConfirmationDialog = $DestroyConfirm
@onready var _back_button: Button = $Pages/ShopPage/Margin/VBox/TopBar/BackButton
@onready var _shop_title: Label = $Pages/ShopPage/Margin/VBox/TopBar/Title
@onready var _purchase_bar: PanelContainer = $Pages/ShopPage/Margin/VBox/PurchaseBar
@onready var _next_point_label: Label = $Pages/ShopPage/Margin/VBox/PurchaseBar/Margin/HBox/NextPoint
@onready var _buy_button: JuicyButton = $Pages/ShopPage/Margin/VBox/PurchaseBar/Margin/HBox/BuyPointButton
@onready var _free_points_label: Label = $Pages/ShopPage/Margin/VBox/FreePoints/Label
@onready var _free_points_dot: Control = $Pages/ShopPage/Margin/VBox/FreePoints/Dot
@onready var _rows: VBoxContainer = $Pages/ShopPage/Margin/VBox/Scroll/Rows
@onready var _challenge_rows: VBoxContainer = $Pages/ChallengesPage/Margin/VBox/Scroll/Rows
@onready var _challenges_back_button: Button = $Pages/ChallengesPage/Margin/VBox/TopBar/BackButton
@onready var _fx_layer: Control = $FxLayer

var _page_tween: Tween
var _row_tweens: Array[Tween] = []
var _bar_tween: Tween
var _bar_style: StyleBoxFlat
var _bar_state: int = -1
var _buy_icon: Texture2D
var _on_shop: bool = false
var _on_challenges: bool = false
var _page_height: float = 0.0
var _page_width: float = 0.0
var _run_panel_style: StyleBoxFlat
var _toast: Control
var _toast_tween: Tween


func _ready() -> void:
    # Меню не должно реагировать на Esc/P и не должно наследовать замедление
    # от игровой сцены: иначе Back-твины идут в 5-20 раз медленнее.
    PauseManager.reset()
    PauseManager.set_can_pause(false)
    Music.play(AudioKeys.TRACK_PROGRESSION)
    _title.text = tr("meta_title")
    _shop_title.text = tr("meta_shop_title")
    _shop_button.text = tr("meta_shop_button")
    _shipyard_button.text = tr("meta_shipyard_button")
    _shipyard_lock.text = tr("shipyard_locked_run")
    _reset_button.text = tr("meta_reset")
    _back_button.text = tr("meta_back")
    _reset_confirm.title = tr("meta_reset_title")
    _reset_confirm.dialog_text = tr("meta_reset_confirm")
    _reset_confirm.ok_button_text = tr("meta_reset_ok")
    _reset_confirm.cancel_button_text = tr("meta_reset_cancel")
    _destroy_confirm.title = tr("meta_run_destroy_title")
    _destroy_confirm.dialog_text = tr("meta_run_destroy_confirm")
    _destroy_confirm.ok_button_text = tr("meta_run_destroy_ok")
    _destroy_confirm.cancel_button_text = tr("meta_run_destroy_cancel")
    _update_record()

    # Стиль плашки копируем, чтобы плавно менять цвет именно у этого экземпляра.
    _bar_style = _purchase_bar.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
    if _bar_style != null:
        _purchase_bar.add_theme_stylebox_override("panel", _bar_style)
    _buy_icon = _buy_button.icon

    _run_panel_style = _run_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
    if _run_panel_style != null:
        _run_panel.add_theme_stylebox_override("panel", _run_panel_style)

    _continue_button.pressed.connect(_on_play_pressed)
    _destroy_button.pressed.connect(_on_destroy_pressed)
    _destroy_confirm.confirmed.connect(_on_destroy_confirmed)
    _shop_button.pressed.connect(_open_shop)
    _challenges_button.pressed.connect(_on_challenges_pressed)
    _shipyard_button.pressed.connect(_on_shipyard_pressed)
    _challenges_back_button.pressed.connect(_close_challenges)
    _reset_button.pressed.connect(_on_reset_pressed)
    _reset_confirm.confirmed.connect(_on_reset_confirmed)
    _back_button.pressed.connect(_close_shop)
    _buy_button.pressed.connect(_on_buy_point_pressed)
    GameState.meta.upgrades_changed.connect(_refresh_rows)
    GameState.meta.upgrades_changed.connect(_refresh_purchase_bar)
    GameState.meta.golden_spheres_changed.connect(_on_golden_spheres_changed)
    GameState.meta.free_points_changed.connect(_on_free_points_changed)
    GameState.meta.upgrade_point_allocated.connect(_on_point_allocated)
    GameState.meta.upgrade_point_deallocated.connect(_on_point_deallocated)
    GameState.meta.record_distance_changed.connect(_on_record_distance_changed)
    GameState.meta.challenges_changed.connect(_on_challenges_changed)
    GameState.meta.upgrades_changed.connect(_refresh_challenges_button)
    GameState.run.run_changed.connect(_refresh_run_panel)
    get_viewport().size_changed.connect(_on_viewport_resized)

    _build_rows()
    _build_challenge_rows()
    # Rows — прямой ребёнок ScrollContainer. Если он перехватывает ввод,
    # скролл на тач-устройствах (Android) не работает: drag не доходит до
    # ScrollContainer. Делаем контейнер прозрачным для ввода.
    _rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _refresh_purchase_bar(false)
    _refresh_free_points(false)
    _refresh_run_panel()
    _refresh_challenges_button()
    _layout_pages()
    _play_entrance()


func _build_rows() -> void:
    if upgrade_row_scene == null:
        return
    for id in GameState.meta.get_upgrade_order():
        var def := GameState.meta.get_upgrade_def(id)
        if def == null:
            continue
        var row := upgrade_row_scene.instantiate() as UpgradeRow
        _rows.add_child(row)
        row.allocate_requested.connect(_on_row_allocate_requested)
        row.deallocate_requested.connect(_on_row_deallocate_requested)
        row.setup(def)


func _on_row_allocate_requested(id: StringName) -> void:
    var row := _find_row(id)
    var success := GameState.meta.unlock_upgrade(id)
    if row != null:
        row.notify_allocation_result(success, true)


func _build_challenge_rows() -> void:
    if challenge_row_scene == null:
        return
    for id in GameState.meta.get_challenge_order():
        var def := GameState.meta.get_challenge_def(id)
        if def == null:
            continue
        var row := challenge_row_scene.instantiate() as ChallengeRow
        _challenge_rows.add_child(row)
        row.blocked.connect(_on_challenge_blocked)
        row.setup(def)


func _on_challenge_blocked(_id: StringName) -> void:
    _show_toast(tr("meta_challenges_locked_run"))


func _on_challenges_changed() -> void:
    for child in _challenge_rows.get_children():
        var row := child as ChallengeRow
        if row != null:
            row.refresh()
    _refresh_run_panel()


func _refresh_challenges_button() -> void:
    var unlocked := GameState.meta.get_upgrade_level(MetaCatalog.UPGRADE_CHALLENGES) > 0
    _challenges_button.disabled = false
    _challenges_button.modulate = Color.WHITE if unlocked else Color(0.7, 0.72, 0.8, 1.0)


func _on_challenges_pressed() -> void:
    if GameState.meta.get_upgrade_level(MetaCatalog.UPGRADE_CHALLENGES) <= 0:
        _challenges_button.shake()
        _open_shop()
        _highlight_upgrade(MetaCatalog.UPGRADE_CHALLENGES)
        return
    _open_challenges()


func _on_shipyard_pressed() -> void:
    if GameState.run.has_run():
        _shipyard_button.shake()
        _show_toast(tr("shipyard_locked_run"))
        return
    Transition.goto(SHIPYARD_SCENE, Transition.FADE_DURATION, Transition.FADE_DURATION)


func _open_challenges() -> void:
    if _on_challenges:
        return
    _layout_pages()
    _on_challenges = true
    _animate_challenges(-_page_width, true)


func _close_challenges() -> void:
    if not _on_challenges:
        return
    _on_challenges = false
    _reset_menu_pause()
    _animate_challenges(0.0, false)


func _reset_menu_pause() -> void:
    PauseManager.reset()
    PauseManager.set_can_pause(false)


func _animate_challenges(target_x: float, show_rows: bool) -> void:
    _kill_page_tween()
    if show_rows:
        _stagger_challenge_rows()
    _page_tween = create_tween()
    _page_tween.tween_property(_pages, "position:x", target_x, PAGE_DURATION) \
        .set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)


func _stagger_challenge_rows() -> void:
    _kill_row_tweens()
    for i in _challenge_rows.get_child_count():
        var row := _challenge_rows.get_child(i) as Control
        if row == null:
            continue
        row.pivot_offset = row.size * 0.5
        row.modulate.a = 0.0
        row.scale = Vector2(0.92, 0.92)
        var tween := create_tween().set_parallel(true)
        tween.tween_property(row, "modulate:a", 1.0, 0.24).set_delay(i * ROW_STAGGER)
        tween.tween_property(row, "scale", Vector2.ONE, ROW_TWEEN_DURATION) \
            .set_delay(i * ROW_STAGGER) \
            .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _row_tweens.append(tween)


## Подсвечивает строку улучшения в магазине (вспышка + панч).
func _highlight_upgrade(id: StringName) -> void:
    await get_tree().create_timer(PAGE_DURATION + 0.05).timeout
    if not is_inside_tree():
        return
    var row := _find_row(id)
    if row != null:
        row.highlight()


func _on_row_deallocate_requested(id: StringName) -> void:
    var row := _find_row(id)
    # Нельзя снять очко с улучшения «Челленджи» во время забега.
    if id == MetaCatalog.UPGRADE_CHALLENGES and not GameState.meta.can_change_challenges():
        if row != null:
            row.notify_allocation_result(false, false)
        _show_toast(tr("meta_challenges_locked_run"))
        return
    var success := GameState.meta.lock_upgrade(id)
    if row != null:
        row.notify_allocation_result(success, false)


func _find_row(id: StringName) -> UpgradeRow:
    for child in _rows.get_children():
        var row := child as UpgradeRow
        if row != null and row.get_upgrade_id() == id:
            return row
    return null


func _refresh_rows() -> void:
    for child in _rows.get_children():
        var row := child as UpgradeRow
        if row != null:
            row.refresh()


func _refresh_purchase_bar(animate: bool = true) -> void:
    var capacity := GameState.meta.has_upgrade_capacity()
    var price := GameState.meta.get_next_point_price()
    var state := 2

    if capacity:
        var affordable := GameState.meta.golden_spheres >= price
        state = 0 if affordable else 1
        _next_point_label.text = tr("meta_next_point")
        _buy_button.text = str(price)
        _buy_button.icon = _buy_icon
        _buy_button.disabled = false
        _set_bar_colors(
            BAR_READY_COLOR if affordable else BAR_BROKE_COLOR,
            BAR_READY_BORDER if affordable else BAR_BROKE_BORDER,
            animate
        )
    else:
        _next_point_label.text = tr("meta_all_maxed")
        _buy_button.text = tr("upgrade_max")
        _buy_button.icon = null
        _buy_button.disabled = true
        _set_bar_colors(BAR_MAXED_COLOR, BAR_MAXED_BORDER, animate)

    if animate and state != _bar_state and state == 0:
        _punch_control(_purchase_bar, 1.02)
    _bar_state = state


func _set_bar_colors(bg: Color, border: Color, animate: bool) -> void:
    if _bar_style == null:
        return
    if _bar_tween != null and _bar_tween.is_valid():
        _bar_tween.kill()
    if not animate:
        _bar_style.bg_color = bg
        _bar_style.border_color = border
        return
    _bar_tween = create_tween().set_parallel(true)
    _bar_tween.tween_property(_bar_style, "bg_color", bg, 0.28)
    _bar_tween.tween_property(_bar_style, "border_color", border, 0.28)


func _on_buy_point_pressed() -> void:
    if not GameState.meta.has_upgrade_capacity():
        _buy_button.shake()
        return

    if GameState.meta.buy_point():
        _buy_button.punch(1.14)
        _punch_control(_purchase_bar, 1.015)
        var from := _buy_button.get_global_rect().get_center()
        _spawn_flying_point(from, _free_points_anchor(), _punch_free_points)
    else:
        _buy_button.shake()
        _shake_control(_purchase_bar)


func _on_golden_spheres_changed(_total: int) -> void:
    _refresh_purchase_bar()


func _on_free_points_changed(_value: int) -> void:
    _refresh_free_points()


func _refresh_free_points(animate: bool = true) -> void:
    var value := GameState.meta.upgrade_points
    _free_points_label.text = tr("meta_free_points") % value
    _free_points_label.modulate = Color(1.0, 0.9, 0.55, 1.0) if value > 0 else Color(0.7, 0.72, 0.8, 1.0)
    _free_points_dot.modulate = Color.WHITE if value > 0 else Color(1.0, 1.0, 1.0, 0.35)
    if animate:
        _punch_free_points()


func _punch_free_points() -> void:
    _punch_control(_free_points_label, 1.22)
    _punch_control(_free_points_dot, 1.35)


func _punch_control(control: Control, target_scale: float, duration: float = 0.3) -> void:
    if control == null:
        return
    control.pivot_offset = control.size * 0.5
    control.scale = Vector2.ONE * target_scale
    var tween := create_tween()
    tween.tween_property(control, "scale", Vector2.ONE, duration) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake_control(control: Control) -> void:
    if control == null:
        return
    control.pivot_offset = control.size * 0.5
    var strength := deg_to_rad(1.1)
    control.rotation = -strength
    var tween := create_tween()
    tween.tween_property(control, "rotation", strength, 0.05)
    tween.tween_property(control, "rotation", -strength * 0.6, 0.08)
    tween.tween_property(control, "rotation", 0.0, 0.06)


func _on_point_allocated(id: StringName) -> void:
    var row := _find_row(id)
    if row == null:
        return
    var from := _free_points_anchor()
    var to := row.get_action_anchor(true)
    _spawn_flying_point(from, to, func() -> void:
        row.bump_level()
        _punch_free_points()
    )


func _on_point_deallocated(id: StringName) -> void:
    var row := _find_row(id)
    if row == null:
        return
    var from := row.get_action_anchor(false)
    _spawn_flying_point(from, _free_points_anchor(), _punch_free_points)


func _free_points_anchor() -> Vector2:
    return _free_points_dot.get_global_rect().get_center()


func _spawn_flying_point(from: Vector2, to: Vector2, on_arrived: Callable = Callable()) -> void:
    var orb := FLYING_POINT_SCRIPT.new() as FlyingPoint
    if orb == null:
        return
    _fx_layer.add_child(orb)
    if on_arrived.is_valid():
        orb.arrived.connect(on_arrived)
    orb.play(from, to, FLIGHT_DURATION)


func _kill_flying_points() -> void:
    for child in _fx_layer.get_children():
        if child is FlyingPoint:
            child.queue_free()


## Резиновое уведомление в центре нижней части экрана.
func _show_toast(text: String) -> void:
    if _toast != null and is_instance_valid(_toast):
        _toast.queue_free()
    _toast = null
    if _toast_tween != null and _toast_tween.is_valid():
        _toast_tween.kill()

    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.95, 0.78, 0.25, 0.97)
    style.corner_radius_top_left = 14
    style.corner_radius_top_right = 14
    style.corner_radius_bottom_right = 14
    style.corner_radius_bottom_left = 14
    style.shadow_color = Color(0, 0, 0, 0.35)
    style.shadow_size = 6
    panel.add_theme_stylebox_override("panel", style)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var label := Label.new()
    label.text = text
    label.add_theme_color_override("font_color", Color(0.12, 0.1, 0.02, 1.0))
    label.add_theme_font_size_override("font_size", 22)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 24)
    margin.add_theme_constant_override("margin_top", 14)
    margin.add_theme_constant_override("margin_right", 24)
    margin.add_theme_constant_override("margin_bottom", 14)
    margin.add_child(label)
    panel.add_child(margin)

    _fx_layer.add_child(panel)
    _toast = panel
    await get_tree().process_frame
    if not is_instance_valid(panel):
        return
    var viewport_size := get_viewport_rect().size
    panel.reset_size()
    panel.position = Vector2(
        (viewport_size.x - panel.size.x) * 0.5,
        viewport_size.y - panel.size.y - 120.0
    )
    panel.pivot_offset = panel.size * 0.5
    panel.scale = Vector2(0.6, 0.6)
    panel.modulate.a = 0.0
    _toast_tween = create_tween()
    _toast_tween.set_parallel(true)
    _toast_tween.tween_property(panel, "scale", Vector2.ONE, 0.45) \
        .set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
    _toast_tween.tween_property(panel, "modulate:a", 1.0, 0.18)
    _toast_tween.chain().tween_interval(1.6)
    _toast_tween.chain().tween_property(panel, "modulate:a", 0.0, 0.3)
    _toast_tween.chain().tween_callback(panel.queue_free)


func _on_record_distance_changed(_value: float) -> void:
    _update_record()


func _on_reset_pressed() -> void:
    _reset_confirm.popup_centered()


func _on_reset_confirmed() -> void:
    GameState.meta.reset_progress()
    _update_record()
    _refresh_run_panel()


func _update_record() -> void:
    _record.text = tr("meta_max_distance") % [int(GameState.meta.record_distance), tr("ui_meter")]


func _open_shop() -> void:
    if _on_shop:
        return
    _layout_pages()
    _on_shop = true
    _animate_page(-_page_height, true)


func _close_shop() -> void:
    if not _on_shop:
        return
    _on_shop = false
    _reset_menu_pause()
    _kill_flying_points()
    _animate_page(0.0, false)


func _animate_page(target_y: float, show_rows: bool) -> void:
    _kill_page_tween()
    if show_rows:
        _stagger_rows()

    _page_tween = create_tween()
    _page_tween.tween_property(_pages, "position:y", target_y, PAGE_DURATION) \
        .set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)


func _stagger_rows() -> void:
    _kill_row_tweens()
    for i in _rows.get_child_count():
        var row := _rows.get_child(i) as Control
        if row == null:
            continue
        row.pivot_offset = row.size * 0.5
        row.modulate.a = 0.0
        row.scale = Vector2(0.92, 0.92)

        var tween := create_tween().set_parallel(true)
        tween.tween_property(row, "modulate:a", 1.0, 0.24).set_delay(i * ROW_STAGGER)
        tween.tween_property(row, "scale", Vector2.ONE, ROW_TWEEN_DURATION) \
            .set_delay(i * ROW_STAGGER) \
            .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _row_tweens.append(tween)


func _play_entrance() -> void:
    await get_tree().process_frame
    if not is_inside_tree():
        return
    _main_content.pivot_offset = _main_content.size * 0.5
    _main_content.modulate.a = 0.0
    _main_content.scale = Vector2(0.94, 0.94)

    var tween := create_tween().set_parallel(true)
    tween.tween_property(_main_content, "modulate:a", 1.0, 0.3)
    tween.tween_property(_main_content, "scale", Vector2.ONE, 0.45) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _layout_pages() -> void:
    var viewport_size := get_viewport_rect().size
    _page_height = viewport_size.y
    _page_width = viewport_size.x
    _main_page.position = Vector2.ZERO
    _shop_page.position = Vector2(0.0, _page_height)
    var challenges_page := _pages.get_node_or_null("ChallengesPage") as Control
    if challenges_page != null:
        challenges_page.position = Vector2(_page_width, 0.0)
    _pages.position = Vector2(
        -_page_width if _on_challenges else 0.0,
        -_page_height if _on_shop else 0.0
    )


func _on_viewport_resized() -> void:
    _kill_page_tween()
    _kill_row_tweens()
    _kill_flying_points()
    _layout_pages()


func _kill_page_tween() -> void:
    if _page_tween != null and _page_tween.is_valid():
        _page_tween.kill()
    _page_tween = null


func _kill_row_tweens() -> void:
    for tween in _row_tweens:
        if tween != null and tween.is_valid():
            tween.kill()
    _row_tweens.clear()

    for child in _rows.get_children():
        var row := child as Control
        if row != null:
            row.scale = Vector2.ONE
            row.modulate.a = 1.0
    for child in _challenge_rows.get_children():
        var row := child as Control
        if row != null:
            row.scale = Vector2.ONE
            row.modulate.a = 1.0


func _on_play_pressed() -> void:
    Transition.goto(GAME_SCENE, Transition.FADE_DURATION, Transition.FADE_DURATION, "fly")


## Плашка текущего забега вместо кнопки запуска. Если забег есть — показывает
## локацию, дистанцию и кнопки «продолжить»/«уничтожить корабль». Если забега
## нет — предлагает начать новый с первой локации (орбита).
func _refresh_run_panel() -> void:
    var snapshot := GameState.run.get_snapshot()
    var has_run := not snapshot.is_empty()

    _shipyard_button.disabled = has_run
    _shipyard_lock.visible = has_run
    _shipyard_button.tooltip_text = tr("shipyard_locked_run") if has_run else ""

    if has_run:
        _run_title.text = tr("meta_run_current")
        _continue_button.text = tr("meta_run_continue")
        _destroy_button.visible = true
        _run_distance.text = tr("meta_run_info") % [
            _location_name_for(snapshot),
            tr("meta_run_distance") % [
                int(float(snapshot.get("distance", 0.0))),
                tr("ui_meter"),
            ],
        ]
        _run_icon.texture = _location_icon_for(snapshot)
    else:
        _run_title.text = tr("meta_run_start")
        _continue_button.text = tr("meta_run_start")
        _destroy_button.visible = false
        _run_distance.text = tr("meta_run_info") % [
            _location_name_for({}),
            tr("meta_run_distance") % [0, tr("ui_meter")],
        ]
        _run_icon.texture = _location_icon_for({})

    _run_icon.visible = _run_icon.texture != null

    var challenge_count := GameState.meta.get_active_challenge_count()
    _run_challenges.visible = challenge_count > 0
    if challenge_count > 0:
        _run_challenges.text = tr("meta_challenges_active") % challenge_count
    if _run_panel_style != null:
        if challenge_count > 0:
            _run_panel_style.bg_color = RUN_PANEL_ACTIVE_COLOR
            _run_panel_style.border_color = RUN_PANEL_ACTIVE_BORDER
        else:
            _run_panel_style.bg_color = Color(0.06, 0.16, 0.11, 0.95)
            _run_panel_style.border_color = Color(0.3, 0.78, 0.45, 1.0)


## Иконка локации из снимка забега (по resource_path), иначе стартовая орбита.
func _location_icon_for(snapshot: Dictionary) -> Texture2D:
    var loc := _location_for(snapshot)
    return loc.icon if loc != null else null


## Название локации из снимка забега, иначе стартовой орбиты.
func _location_name_for(snapshot: Dictionary) -> String:
    var loc := _location_for(snapshot)
    if loc == null:
        return ""
    return tr(loc.title_key) if not loc.title_key.is_empty() else loc.display_name


## LocationDef из снимка забега (по resource_path), иначе стартовая орбита.
func _location_for(snapshot: Dictionary) -> LocationDef:
    var loc_path := String(snapshot.get("location", ""))
    if not loc_path.is_empty():
        var loc := load(loc_path) as LocationDef
        if loc != null:
            return loc
    return load(START_LOCATION) as LocationDef


func _on_destroy_pressed() -> void:
    _destroy_confirm.popup_centered()


func _on_destroy_confirmed() -> void:
    GameState.run.destroy_run()
    _refresh_run_panel()


func _exit_tree() -> void:
    # Игровая сцена снова должна уметь ставиться на паузу по Esc/фокусу.
    PauseManager.set_can_pause(true)
