@tool
class_name OmniMenuStylizer
extends Node
## makes a menu into the full screen stylized version. put it as a child of an [OmniMenu],
## [OmniOptionsMenu] or [OmniCatalogMenu] scene. it colors [member bands] with the look's [b]Stylized Menus[/b] colors, sets
## the title and items in a bold slanted font, puts a slanted [member OmniDialogTheme.accent_color]
## shape behind the selected item, and plays the entrance where the bands sweep in and the items pop
## in one after another. the menu itself (items, signals, input, pausing) works exactly the same.

## the angled background.
@export var bands: OmniMenuBands
## the menu title to put in the big slanted font. optional.
@export var title_label: Label
## the panel to draw as a dark slanted plate (the options screen). optional.
@export var plate_panel: PanelContainer
## more panels drawn as plates, like the catalog screen's list and details. optional.
@export var more_plates: Array[PanelContainer] = []

@export_group("Type")
## size of the title text.
@export_range(12, 200, 1) var title_size := 84
## size of the item text. if any item's text doesn't fit [member item_size_px] at this size, the
## whole list drops to half (a pixel font stays on its grid that way, so it stays crisp).
@export_range(8, 120, 1) var item_size := 38
## how far the text and the highlight lean (0 is straight up).
@export_range(0.0, 0.6, 0.01) var slant := 0.2
## how bold the default font gets (does nothing if the look has its own menu_font).
@export_range(0.0, 2.0, 0.05) var embolden := 0.9
## width and height of each item.
@export var item_size_px := Vector2(380, 58)

@export_group("Motion")
## seconds for the bands to sweep in. the menu's animation_duration at 0 skips all the motion.
@export_range(0.0, 2.0, 0.01) var sweep_time := 0.4
## delay between each item showing up.
@export_range(0.0, 0.5, 0.01) var stagger := 0.05
## how much the selected item grows when it gets selected.
@export_range(1.0, 1.5, 0.01) var select_pop := 1.08

## the panel's sides, as anchor_*/offset_* and theme_override_constants/margin_* go.
const SIDES: Array[String] = ["left", "top", "right", "bottom"]
## space between a popup pause menu's edge and its title and items.
const POPUP_MARGIN := 24

var _overlay: OmniOverlay
## what the scene had on the things a look can change (the list's step, the bands' shape, the
## panel's layout...), kept the first time so another look can put it back. see [method _use].
var _scene := {}
## the lean in use: [member slant], or 0 for a look with straight_menus on.
var _lean := 0.2
var _font: Font
var _tween: Tween

func _ready() -> void:
	_overlay = get_parent() as OmniOverlay
	if _overlay == null:
		push_warning("OmniMenuStylizer must be a child of a menu (an OmniOverlay).")
		return
	# this styles the items, so the menu mustn't style them too (a stray style_items = true from an
	# instance override would give them plain look buttons). set before the menu's own _ready.
	if _overlay is OmniMenu:
		(_overlay as OmniMenu).style_items = false
	# children are ready before their parent, so wait for the menu to know its items.
	if not _overlay.is_node_ready():
		await _overlay.ready
	apply_look()
	if Engine.is_editor_hint():
		return
	_overlay.opening.connect(_on_opening)
	_overlay.closing.connect(_on_closing)
	for b in _items():
		_hook_item(b)
	if _overlay.has_signal(&"item_added"):
		_overlay.item_added.connect(func(b: OmniButton):
			var t := _overlay.get_dialog_theme()
			if t != null:
				_style_item(b, t)
				_fit_items()
			_hook_item(b))

func _hook_item(b: OmniButton) -> void:
	b.focus_entered.connect(_on_item_selected.bind(b))
	b.mouse_entered.connect(_on_item_selected.bind(b))
	b.focus_exited.connect(func(): _set_item_text(b, b.is_hovering))
	b.mouse_exited.connect(func(): _set_item_text(b, b.has_focus()))

## puts the look's colors and fonts on again (runs when the menu opens).
func apply_look() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	# through the menu, so in the editor a save doesn't keep what this sets (see OmniOverlay)
	_overlay.track_styling_of(_apply_look_now)

func _apply_look_now() -> void:
	var t := _overlay.get_dialog_theme()
	if t == null:
		return
	_lean = 0.0 if t.straight_menus else slant
	_font = t.menu_font if t.menu_font != null else _slanted_font(t)
	if bands != null:
		bands.background_color = t.menu_background_color
		bands.band_color = t.menu_band_color
		bands.accent_color = t.accent_color
		bands.show_bands = t.show_menu_bands
		bands.straight = t.straight_menus
	var layout := t.pause_layout if _overlay is OmniPauseMenu else OmniDialogTheme.PauseLayout.SCENE
	var popup := layout == OmniDialogTheme.PauseLayout.POPUP
	_use(bands, &"shape", layout == OmniDialogTheme.PauseLayout.FULL_SCREEN, OmniMenuBands.Shape.FULL)
	var list := _overlay.get("items_box") as Control
	if list is OmniStaircaseContainer:
		_use(list, &"step", t.straight_menus, 0.0)
	var centered := popup or (t.centered_menus and _overlay is OmniMenu)
	_use(title_label, &"horizontal_alignment", centered, HORIZONTAL_ALIGNMENT_CENTER)
	_use(list, &"size_flags_horizontal", centered, Control.SIZE_SHRINK_CENTER)
	_popup(popup)
	if title_label != null:
		title_label.add_theme_font_override("font", _font)
		title_label.add_theme_font_size_override("font_size", title_size)
		title_label.add_theme_color_override("font_color", t.menu_text_color)
		title_label.add_theme_color_override("font_shadow_color", Color(t.accent_color, 0.9))
		title_label.add_theme_constant_override("shadow_offset_x", 5)
		title_label.add_theme_constant_override("shadow_offset_y", 5)
	for p in [plate_panel] + more_plates:
		if p == null:
			continue
		var plate: StyleBox
		if t.menu_plates_like_buttons:
			plate = t.option_normal.duplicate()
			# filled with the look's background, a bit darker than the buttons so they stand out on it
			if plate is StyleBoxFlat:
				(plate as StyleBoxFlat).bg_color = t.background_color
		else:
			var flat := StyleBoxFlat.new()
			flat.bg_color = Color(t.menu_background_color, 0.94)
			flat.border_width_left = 8
			flat.border_color = t.accent_color
			flat.skew = Vector2(_lean * 0.25, 0)
			plate = flat
		plate.set_content_margin_all(26)
		plate.content_margin_left = 40
		p.add_theme_stylebox_override("panel", plate)
	for b in _items():
		_style_item(b, t)
	_fit_items()

## [param value] on [param node]'s [param property] when [param on], otherwise what the scene had
## there (kept the first time it's asked for). a theme override the scene didn't have goes back to
## none. does nothing without a node.
func _use(node: Object, property: StringName, on: bool, value: Variant) -> void:
	if node == null:
		return
	var key := "%d/%s" % [node.get_instance_id(), property]
	if not _scene.has(key):
		_scene[key] = node.get(property)
	node.set(property, value if on else _scene[key])

## the pause menu as a popup in the middle (the look's window panel, no bands, tighter margins), or
## back to the scene's layout.
func _popup(on: bool) -> void:
	# only the pause menu has this layout, so other menus' panels are left alone
	var p := _overlay.get("panel") as Control
	if p == null or not _overlay is OmniPauseMenu:
		return
	_use(bands, &"visible", on, false)
	# the scene's empty box off, so the look's window panel shows
	_use(p, &"theme_override_styles/panel", on, null)
	# the full screen layout's wide margins would make the popup nearly as tall as the screen
	for side in SIDES:
		_use(_overlay.get("content"), "theme_override_constants/margin_" + side, on, POPUP_MARGIN)
	# anchors before offsets: setting an anchor moves its offset to keep the panel where it was
	for side in SIDES:
		_use(p, "anchor_" + side, false, null)
	for side in SIDES:
		_use(p, "offset_" + side, false, null)
	_use(p, &"grow_horizontal", on, Control.GROW_DIRECTION_BOTH)
	_use(p, &"grow_vertical", on, Control.GROW_DIRECTION_BOTH)
	if on:
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

## one text size for the whole list: [member item_size], or half when any item is too wide for it.
func _fit_items() -> void:
	var items := _items()
	if items.is_empty() or _font == null:
		return
	var size := item_size
	for b in items:
		var room := maxf(b.size.x, item_size_px.x) - b.label_padding.x
		if _font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, item_size).x > room:
			size = maxi(1, item_size / 2)
			break
	for b in items:
		if b.fixed_font_size != size:
			b.fixed_font_size = size

## a bold slanted copy of the look's default font.
func _slanted_font(t: OmniDialogTheme) -> Font:
	var base: Font = null
	if t.theme != null and t.theme.default_font != null:
		base = t.theme.default_font
	if base == null:
		base = ThemeDB.fallback_font
	var f := FontVariation.new()
	f.base_font = base
	f.variation_embolden = embolden
	f.variation_transform = Transform2D(Vector2(1, 0), Vector2(-_lean, 1), Vector2.ZERO)
	return f

func _style_item(b: OmniButton, t: OmniDialogTheme) -> void:
	b.custom_minimum_size = item_size_px
	b.label_font = _font
	b.fixed_font_size = item_size
	b.label_padding = Vector2(28, 0)
	if t.menu_items_like_buttons:
		b.label_horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.panel_style_box = t.option_normal
		b.panel_hover_style_box = t.option_hover
		b.panel_focus_style_box = t.option_focus
		b.panel_pressed_style_box = t.option_pressed
		b.set_meta(&"_omni_text", t.menu_text_color)
		b.set_meta(&"_omni_text_selected", t.menu_text_color)
		_set_item_text(b, b.has_focus())
		return
	b.label_horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.panel_style_box = StyleBoxEmpty.new()
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = t.accent_color
	highlight.skew = Vector2(_lean * 1.5, 0)
	highlight.shadow_color = Color(0, 0, 0, 0.5)
	highlight.shadow_size = 1
	highlight.shadow_offset = Vector2(6, 6)
	var pressed := highlight.duplicate() as StyleBoxFlat
	pressed.bg_color = t.accent_color.lightened(0.25)
	b.panel_hover_style_box = highlight
	b.panel_focus_style_box = highlight
	b.panel_pressed_style_box = pressed
	b.set_meta(&"_omni_text", t.menu_text_color)
	b.set_meta(&"_omni_text_selected", t.accent_text_color)
	_set_item_text(b, b.has_focus())

func _on_item_selected(b: OmniButton) -> void:
	_set_item_text(b, true)
	if select_pop > 1.0 and _motion() > 0.0:
		b.pivot_offset = Vector2(0, b.size.y * 0.5)
		b.scale = Vector2.ONE * select_pop
		create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## text color for a selected (focused or hovered) item, or a normal one.
func _set_item_text(b: OmniButton, selected: bool) -> void:
	var color: Color = b.get_meta(&"_omni_text_selected" if selected else &"_omni_text", Color.WHITE)
	if b.label_text_color != color:
		b.label_text_color = color

func _on_opening() -> void:
	apply_look()
	var m := _motion()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if m <= 0.0:
		if bands != null:
			bands.progress = 1.0
		return
	_tween = create_tween().set_parallel(true)
	if bands != null:
		bands.progress = 0.0
		_tween.tween_property(bands, "progress", 1.0, sweep_time * m)
	if title_label != null:
		title_label.modulate.a = 0.0
		_tween.tween_property(title_label, "modulate:a", 1.0, 0.2 * m).set_delay(0.12 * m)
	var i := 0
	for b in _items():
		if not b.visible:
			continue
		b.modulate.a = 0.0
		_tween.tween_property(b, "modulate:a", 1.0, 0.18 * m).set_delay((0.15 + i * stagger) * m)
		i += 1

func _on_closing() -> void:
	var m := _motion()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if m <= 0.0 or bands == null:
		return
	_tween = create_tween()
	_tween.tween_property(bands, "progress", 0.0, _overlay.animation_duration)

## motion scale. 0 when the menu's animation_duration is 0 (no motion), otherwise 1.
func _motion() -> float:
	return 0.0 if _overlay == null or _overlay.animation_duration <= 0.0 else 1.0

func _items() -> Array[OmniButton]:
	if _overlay is OmniMenu and not (_overlay as OmniMenu).style_items:
		return (_overlay as OmniMenu).get_items()
	# other screens (the catalog) hand over the buttons to style themselves.
	if _overlay != null and _overlay.has_method(&"get_stylized_items"):
		return _overlay.get_stylized_items()
	return []
