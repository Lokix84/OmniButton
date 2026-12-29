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
## take the item text size from the look's font_size (the size its font is made for, so it stays
## crisp) in place of [member item_size].
@export var item_size_from_look := false
## when an item's text doesn't fit [member item_size_px], widen every item to the widest text in
## place of dropping the text to half (the plate grows with them).
@export var widen_to_fit := false
## when an item's text doesn't fit [member item_size_px], wrap it onto more lines and make that
## item taller in place of dropping the whole list to half, so every list keeps one text size.
@export var wrap_to_fit := false
## puts this menu's items in the middle of their plate, straight down (no stair step) with their
## text centered, whatever the look says. the title stays as the look has it.
@export var center_items := false
## centers each item's text on its button, and that's all: the list keeps the look's stair step and
## place. ([member center_items] centers the text too.)
@export var center_text := false
## a menu that isn't the pause menu becomes a popup in the middle too, when the look's pause menu is
## one ([member OmniDialogTheme.pause_layout] POPUP), like a hub's menu bar. other layouts keep the scene's.
@export var popup_like_pause := false
## a menu that isn't the pause menu lays out like the look's pause menu, whatever that is: a popup,
## the whole screen or the scene's plate ([member OmniDialogTheme.pause_layout]). for a screen that
## stands in for the pause menu, like a game over screen.
@export var layout_like_pause := false

@export_group("Tall Screen")
## what happens on a tall screen (a phone held upright), see [enum TallLayout]. a popup stays a popup.
@export var when_tall := TallLayout.SAME
## BOTTOM only: how much of the screen's height the menu takes, from the bottom up.
@export_range(0.2, 1.0, 0.01) var tall_share := 0.5
## the item text and the items' height times this on a tall screen (a popup only with
## [member tall_popup_too]), so a phone held upright gets bigger text to tap. the title too, when it
## still fits across the screen. works with any [member when_tall], SAME keeps the layout. keep it a
## whole number for a pixel font, or its pixels come out uneven sizes.
@export_range(1.0, 3.0, 0.25) var tall_text_scale := 1.0
## the items' height times this on a tall screen, when it should differ from the text's
## ([member tall_text_scale]), like shorter rows so a long list still fits. 0 follows the text.
@export_range(0.0, 3.0, 0.05) var tall_item_scale := 0.0
## a popup layout gets the bigger text too (it keeps its place in the middle). an item too long for
## the screen then wraps with [member widen_to_fit].
@export var tall_popup_too := false

## where the menu goes on a tall screen ([member when_tall]).
enum TallLayout {
	## the same layout as on a wide screen.
	SAME,
	## covers the screen: title on top, the items centered under it, as wide as the screen leaves.
	FULL_WIDTH,
	## across the bottom of the screen ([member tall_share] of it, half by default), the items as wide
	## as it, so the top shows what's behind (like a hub's map).
	BOTTOM,
}

@export_group("Phone")
## on a phone held sideways the items go in this many columns, the first one across all of them, so
## a long list of thumb-sized buttons still fits its height. needs an [OmniStaircaseContainer].
@export_range(1, 4) var phone_columns := 1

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
## the item text size in use: [member item_size], or the look's with [member item_size_from_look].
var _size := 38
var _tween: Tween
## the [enum TallLayout] in use right now: [member when_tall] on a tall screen, otherwise SAME.
var _tall := TallLayout.SAME
## bigger text right now ([member tall_text_scale]): a tall screen, and not a popup unless
## [member tall_popup_too].
var _scaled := false
## the menu's a popup in the middle right now.
var _in_popup := false
## the screen was tall the last time the look went on.
var _was_tall := false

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
	get_viewport().size_changed.connect(_on_screen_resized)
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
	_size = t.font_size if item_size_from_look else item_size
	if bands != null:
		bands.background_color = t.menu_background_color
		bands.band_color = t.menu_band_color
		bands.accent_color = t.accent_color
		bands.show_bands = t.show_menu_bands
		bands.straight = t.straight_menus
	var layout := t.pause_layout if _overlay is OmniPauseMenu else OmniDialogTheme.PauseLayout.SCENE
	if layout_like_pause or (popup_like_pause and t.pause_layout == OmniDialogTheme.PauseLayout.POPUP):
		layout = t.pause_layout
	var popup := layout == OmniDialogTheme.PauseLayout.POPUP
	_in_popup = popup
	_was_tall = _is_tall()
	var tall := not Engine.is_editor_hint() and _is_tall()
	_tall = when_tall if tall and not popup else TallLayout.SAME
	_scaled = tall and tall_text_scale != 1.0 and (tall_popup_too or not popup)
	if _scaled:
		_size = roundi(_size * tall_text_scale)
	elif not tall and item_size_from_look and not (_overlay is OmniPauseMenu):
		_size = roundi(_size * t.wide_text_scale())
	var stacked := _tall != TallLayout.SAME
	_use(bands, &"shape", layout == OmniDialogTheme.PauseLayout.FULL_SCREEN or _tall == TallLayout.FULL_WIDTH, OmniMenuBands.Shape.FULL)
	var list := _overlay.get("items_box") as Control
	if list is OmniStaircaseContainer:
		_use(list, &"step", t.straight_menus or center_items or stacked or _columns() > 1, 0.0)
		(list as OmniStaircaseContainer).columns = _columns()
	var centered := popup or (t.centered_menus and _overlay is OmniMenu) or stacked
	_use(title_label, &"horizontal_alignment", centered, HORIZONTAL_ALIGNMENT_CENTER)
	_use(list, &"size_flags_horizontal", centered or center_items, Control.SIZE_SHRINK_CENTER)
	_popup(popup)
	# after _popup, which puts the panel's anchors back to the scene's when it isn't one
	if not popup:
		_at_bottom(_tall == TallLayout.BOTTOM)
	# a full screen pause menu with its items in the middle keeps them out of the pause menu's side_room
	if not popup and not stacked:
		var room := float(_overlay.get("side_room")) if _overlay is OmniPauseMenu else 0.0
		var margin := int(room * OmniOverlay.get_reference_size_for(_overlay.get_viewport().get_visible_rect().size).x) + POPUP_MARGIN
		_use(_overlay.get("content"), &"theme_override_constants/margin_right", room > 0.0 and centered, margin)
	if title_label != null:
		title_label.add_theme_font_override("font", _font)
		title_label.add_theme_font_size_override("font_size", _title_px())
		title_label.add_theme_color_override("font_color", t.menu_text_color)
		title_label.add_theme_color_override("font_shadow_color", Color(t.accent_color, 0.9))
		title_label.add_theme_constant_override("shadow_offset_x", 5)
		title_label.add_theme_constant_override("shadow_offset_y", 5)
	for p in [plate_panel] + more_plates:
		if p == null:
			continue
		var plate: StyleBox
		if popup:
			# the popup's window panel is the plate already, a second one inside it only adds an edge
			plate = StyleBoxEmpty.new()
		elif t.menu_plates_like_buttons:
			plate = t.option_normal.duplicate()
			# filled with the look's background, a bit darker than the buttons so they stand out on it
			if plate is StyleBoxFlat:
				(plate as StyleBoxFlat).bg_color = t.background_color
		elif t.menu_plates_like_windows and t.theme != null:
			plate = t.theme.get_stylebox(&"panel", &"PanelContainer").duplicate()
		else:
			var flat := StyleBoxFlat.new()
			flat.bg_color = Color(t.menu_background_color, 0.94)
			flat.border_width_left = 8
			flat.border_color = t.accent_color
			flat.skew = Vector2(_lean * 0.25, 0)
			plate = flat
		# the popup's margin is enough on its own (and the same on every side)
		plate.set_content_margin_all(0 if popup else 26)
		# a window panel has even sides, no accent edge to leave room for
		if not popup and not (t.menu_plates_like_windows and not t.menu_plates_like_buttons):
			plate.content_margin_left = 40
		p.add_theme_stylebox_override("panel", plate)
	for b in _items():
		_style_item(b, t)
	_fit_items()
	if not Engine.is_editor_hint():
		_keep_on_plate()

## on a pause menu's slanted plate (the SPLIT bands), the items get narrower where they'd reach past
## its edge, highlight and all: on a tall screen the plate's narrow. their text then fits like
## [method _fit_items] does (wrapping, or a smaller size).
func _keep_on_plate() -> void:
	# after the menu has laid its items out
	await get_tree().process_frame
	if bands == null or not bands.visible or bands.shape != OmniMenuBands.Shape.SPLIT:
		return
	var items := _items()
	if items.is_empty() or not is_instance_valid(items[0]):
		return
	var to_bands := bands.get_global_transform().affine_inverse()
	var width := INF
	for b in items:
		var at := to_bands * (b.get_parent() as Control).get_global_transform() * b.position
		# the highlight leans out past the top right corner, and its shadow sits further right
		var overhang := _lean * 1.5 * b.size.y * 0.5 + 10.0
		width = minf(width, bands.plate_right_at(at.y) - at.x - overhang)
	width = clampf(width, 120.0, item_size_px.x)
	var changed := false
	for b in items:
		if b.custom_minimum_size.x > width:
			b.custom_minimum_size.x = width
			changed = true
	if changed:
		_fit_items()

func _on_screen_resized() -> void:
	if _overlay != null and (when_tall != TallLayout.SAME or tall_text_scale != 1.0) and _is_tall() != _was_tall:
		apply_look()
	_keep_on_plate()

func _is_tall() -> bool:
	var screen := _overlay.get_viewport().get_visible_rect().size
	return screen.y > screen.x

## the menu's panel across the bottom of the screen ([member tall_share] of it), or back to the scene's.
func _at_bottom(on: bool) -> void:
	var p := _overlay.get("panel") as Control
	if p == null:
		return
	var at := {"anchor_left": 0.0, "anchor_top": 1.0 - tall_share, "anchor_right": 1.0, "anchor_bottom": 1.0}
	for property in at:
		_use(p, property, on, at[property])
	for side in SIDES:
		_use(p, "offset_" + side, on, 0.0)

## how many columns the items go in right now ([member phone_columns]).
func _columns() -> int:
	return phone_columns if not Engine.is_editor_hint() and not _in_popup and OmniLayout.screen() == "mobile" else 1

## how big each item is: [member item_size_px], taller with bigger text on a tall screen, and as wide
## as the screen leaves there unless it's a popup.
func _item_px() -> Vector2:
	var scale := 1.0
	if _scaled:
		scale = tall_item_scale if tall_item_scale > 0.0 else tall_text_scale
	var height := maxf(roundf(item_size_px.y * scale), _overlay.touch_height())
	# tiles in a grid share its width
	if _overlay.get("items_box") is GridContainer:
		return Vector2(0.0, height)
	if _tall == TallLayout.SAME:
		return Vector2(item_size_px.x, height)
	return Vector2(maxf(_room_across(), item_size_px.x), height)

## [member title_size], times [member tall_text_scale] (and the look's
## [member OmniDialogTheme.tall_title_scale]) with bigger text on a tall screen, or as big
## as still fits across the screen.
func _title_px() -> int:
	if _font == null:
		return title_size
	var big := title_size
	if _scaled:
		var look := _overlay.get_dialog_theme()
		big = roundi(title_size * tall_text_scale * (look.tall_title_scale if look != null else 1.0))
	var wide := _font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	if wide <= _room_across():
		return big
	return clampi(floori(big * _room_across() / wide), 12, big)

## how wide an item can be and still fit across the screen.
func _room_across() -> float:
	var reference := OmniOverlay.get_reference_size_for(_overlay.get_viewport().get_visible_rect().size)
	var room := reference.x
	var content := _overlay.get("content") as Control
	if content != null:
		room -= content.get_theme_constant(&"margin_left") + content.get_theme_constant(&"margin_right")
	if plate_panel != null and plate_panel.get_theme_stylebox(&"panel") != null:
		room -= plate_panel.get_theme_stylebox(&"panel").get_minimum_size().x
	# the highlight leans out past the right edge and its shadow sits further right
	room -= _lean * 1.5 * item_size_px.y + 12.0
	# a popup's window panel has its own edges, and it keeps a gap to the screen's
	var p := _overlay.get("panel") as Control
	if p != null and p != plate_panel and _in_popup and p.get_theme_stylebox(&"panel") != null:
		room -= p.get_theme_stylebox(&"panel").get_minimum_size().x + POPUP_MARGIN * 2.0
	return room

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
	# only the pause menu has this layout (and menus with popup_like_pause or layout_like_pause), so other menus' panels are left alone
	var p := _overlay.get("panel") as Control
	if p == null or not (_overlay is OmniPauseMenu or popup_like_pause or layout_like_pause):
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
		# centered in what the pause menu's side_room leaves (keep_offset, so the panel moves with its anchors)
		var room := float(_overlay.get("side_room")) if _overlay is OmniPauseMenu else 0.0
		var middle := (1.0 - room) * 0.5
		p.set_anchor(SIDE_LEFT, middle, true)
		p.set_anchor(SIDE_RIGHT, middle, true)
		var below := float(_overlay.get("bottom_room")) if _overlay is OmniPauseMenu else 0.0
		p.set_anchor(SIDE_TOP, (1.0 - below) * 0.5, true)
		p.set_anchor(SIDE_BOTTOM, (1.0 - below) * 0.5, true)

## what an icon beside [param b]'s text takes of its width.
static func _icon_room(b: OmniButton) -> float:
	return b.icon_size + b.icon_spacing if b.icon_texture != null and b.icon_placement in [OmniButton.IconPlacement.LEFT, OmniButton.IconPlacement.RIGHT] else 0.0

## one text size for the whole list: [member item_size], or half when any item is too wide for it.
func _fit_items() -> void:
	var items := _items()
	if items.is_empty() or _font == null:
		return
	var size := _size
	if widen_to_fit:
		# as wide as the widest text, padding on both sides, but no wider than the screen: past
		# that a long one wraps onto more lines and gets taller
		var needs := func(b: OmniButton) -> float:
			return ceilf(_font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) + b.label_padding.x * 2.0 + _icon_room(b)
		var widest := _item_px().x
		# the first one has the whole row when there are columns
		var shown := items.filter(func(b): return b.visible)
		for b in shown.slice(1) if _columns() > 1 else items:
			widest = maxf(widest, needs.call(b))
		widest = minf(widest, maxf(_room_across(), _item_px().x))
		for b in items:
			b.custom_minimum_size.x = widest
			var long: bool = needs.call(b) > (widest * _columns() if not shown.is_empty() and b == shown[0] else widest)
			b.label_autowrap = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
			var tall := _font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, widest - b.label_padding.x * 2.0 - _icon_room(b), size).y if long else 0.0
			b.custom_minimum_size.y = maxf(_item_px().y, ceilf(tall) + 12.0)
	elif wrap_to_fit:
		# a long one goes onto more lines and gets taller, the rest stay as they are
		for b in items:
			# a new one isn't as wide as the list yet
			var list := b.get_parent_control()
			var wide := maxf(b.size.x, list.size.x if list is VBoxContainer else 0.0)
			if list is GridContainer:
				wide = list.size.x / list.columns - list.get_theme_constant(&"h_separation")
				# not laid out yet
				if wide <= 0.0:
					continue
			var room := maxf(wide, _item_px().x) - b.label_padding.x * 2.0 - _icon_room(b)
			var long := _font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room
			b.label_autowrap = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
			var tall := _font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, room, size).y if long else 0.0
			b.custom_minimum_size.y = maxf(_item_px().y, ceilf(tall) + 12.0)
	else:
		for b in items:
			var room := maxf(b.size.x, _item_px().x) - b.label_padding.x - _icon_room(b)
			if _font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
				size = maxi(1, size / 2)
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
	b.custom_minimum_size = _item_px()
	b.label_font = _font
	b.fixed_font_size = _size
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
	b.label_horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center_items or center_text or _tall != TallLayout.SAME or _overlay.get("items_box") is GridContainer else HORIZONTAL_ALIGNMENT_LEFT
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
