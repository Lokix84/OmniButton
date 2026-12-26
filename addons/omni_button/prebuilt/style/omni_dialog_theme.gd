@tool
extends Resource
class_name OmniDialogTheme
## one whole look for the dialog windows and the menus, made from a palette and a shape.
##
## you set a handful of colors ([b]Palette[/b]), a few numbers for corners, borders, slant and shadow
## ([b]Shape[/b]) and a font ([b]Fonts[/b]). the look builds everything else from those: the option
## buttons in all their states, the window panels, toasts, sliders, the text and the stylized menus'
## colors. if one piece should look different, drop your own [StyleBox] (or a whole [Theme]) into its
## slot under [b]Pieces[/b] and only that piece changes.[br][br]
## which look a window uses: its own [member OmniOverlay.dialog_theme] if it has one, otherwise
## [b]Project Settings > omni_button/dialog/theme[/b] ([code]looks/omni_dialog_modern.tres[/code] by default).
## to make a look, copy one with [b]Project > Tools > OmniButton - Make Local Look[/b] and try it with the
## [b]Your Look[/b] slot on the dialog demo or the menus demo, see [code]prebuilt/style/README.md[/code].

## project setting that holds the look for the whole project.
const SETTING := "omni_button/dialog/theme"
## the look to use when the project setting is empty.
const DEFAULT_PATH := "res://addons/omni_button/prebuilt/style/looks/omni_dialog_modern.tres"
## room left above and below option text when an option grows to fit it.
const OPTION_TEXT_MARGIN := 6.0

## how the stylized pause menu sits on the screen.
enum PauseLayout {
	SCENE, ## the pause scene's own layout (the stylized one is a slanted plate over the left side).
	FULL_SCREEN, ## covers the whole screen.
	POPUP, ## a popup in the middle (the look's window panel, title and items centered, the game dimmed behind).
}

#region Palette
@export_group("Palette")
## behind the windows' panels and toasts (the stylized menus' background is a darker shade of it).
## its alpha is how solid the panels are: lower it for see-through windows (the Minimal look).
@export var background_color := Color(0.105, 0.115, 0.145):
	set(v): background_color = v; _rebuild()
## the inside of buttons.
@export var surface_color := Color(0.17, 0.19, 0.24):
	set(v): surface_color = v; _rebuild()
## the lines: panel and toast borders, and button borders (a little faded on idle buttons).
@export var border_color := Color(0.42, 0.47, 0.58):
	set(v): border_color = v; _rebuild()
## the color that stands out: pressed buttons, focus outlines, slider fill, speaker names, the
## continue marker, and on the stylized menus the selected item's shape and the thin stripes.
@export var accent_color := Color(0.36, 0.55, 0.9):
	set(v): accent_color = v; _rebuild()
## text on top of [member accent_color] (the selected stylized menu item).
@export var accent_text_color := Color(1, 1, 1):
	set(v): accent_text_color = v; _rebuild()
## all the text: dialog lines, labels, buttons, titles.
@export var text_color := Color(0.94, 0.95, 0.97):
	set(v): text_color = v; _rebuild()
## the quiet parts: disabled buttons and the empty part of sliders.
@export var muted_color := Color(0.2, 0.23, 0.3):
	set(v): muted_color = v; _rebuild()
## the big angled bands on the stylized menus.
@export var band_color := Color(0.11, 0.15, 0.25):
	set(v): band_color = v; _rebuild()
## the shadow under panels and toasts (its alpha is how strong it is).
@export var shadow_color := Color(0, 0, 0, 0.35):
	set(v): shadow_color = v; _rebuild()
## the dot on a button with something new ([OmniBadge]).
@export var marker_color := Color(1.0, 0.8, 0.25):
	set(v): marker_color = v; _rebuild()
#endregion

#region Stylized menus
@export_group("Stylized Menus")
## draws the angled bands (and their accent stripe) on the stylized menus. off leaves the menus on
## their plain background.
@export var show_menu_bands := true:
	set(v): show_menu_bands = v; _rebuild()
## stands the stylized menus up straight: no lean on the items, their highlight, the list, the
## pause menu's plate or the options plate, and the bands go upright.
@export var straight_menus := false:
	set(v): straight_menus = v; _rebuild()
## how the stylized pause menu sits on the screen, see [enum PauseLayout].
@export var pause_layout := PauseLayout.SCENE:
	set(v): pause_layout = v; _rebuild()
## centers the stylized pause and title menus' title and items across the screen (a popup pause
## menu is always centered).
@export var centered_menus := false:
	set(v): centered_menus = v; _rebuild()
## draws the stylized menus' items (title, pause, the catalog's list) as option buttons, text
## centered, instead of plain text with a highlight shape behind the selected one.
@export var menu_items_like_buttons := false:
	set(v): menu_items_like_buttons = v; _rebuild()
## draws the stylized menus' panels (the options screen's, the catalog's list and details) as the
## option button's box (filled with [member background_color], so the buttons on it stand out)
## instead of the dark plate with the accent edge.
@export var menu_plates_like_buttons := false:
	set(v): menu_plates_like_buttons = v; _rebuild()
## draws the stylized menus' panels as the look's window panel, like a popup, instead of the dark
## plate with the accent edge. [member menu_plates_like_buttons] wins when both are on.
@export var menu_plates_like_windows := false:
	set(v): menu_plates_like_windows = v; _rebuild()
#endregion

#region Shape
@export_group("Shape")
## how round button corners are, in pixels (panels get a little more, toasts more again). 0 is square.
@export_range(0, 40, 1, "suffix:px") var corner_radius := 8:
	set(v): corner_radius = v; _rebuild()
## border thickness of buttons (panels and the focus outline get one more pixel). 0 is borderless:
## no lines on buttons or panels, and focus still gets a 2 pixel outline so you can see it.
@export_range(0, 10, 1, "suffix:px") var border_width := 2:
	set(v): border_width = v; _rebuild()
## how far buttons lean, like italics. 0 is upright, 0.2 is the Bold look's lean.
@export_range(-0.5, 0.5, 0.01) var slant := 0.0:
	set(v): slant = v; _rebuild()
## where the shadow falls under panels and toasts. (0, 0) with no blur is no shadow.
@export var shadow_offset := Vector2(0, 3):
	set(v): shadow_offset = v; _rebuild()
## how soft the shadow is. 1 is a hard drop shadow, bigger blurs it.
@export_range(0, 40, 1, "suffix:px") var shadow_blur := 8:
	set(v): shadow_blur = v; _rebuild()
## space inside window panels (left/right, top/bottom). toasts use a bit less.
@export var panel_padding := Vector2(20, 16):
	set(v): panel_padding = v; _rebuild()
## a hard shadow under text, (0, 0) for none (the Retro look uses (2, 2)).
@export var text_shadow_offset := Vector2.ZERO:
	set(v): text_shadow_offset = v; _rebuild()
#endregion

#region Fonts
@export_group("Fonts")
## the font for everything. empty uses godot's default font.
@export var font: Font:
	set(v): font = v; _rebuild()
## body text size. names use it too, titles are a bit bigger, the continue marker a bit smaller
## and the menu titles twice as big.
@export_range(8, 64, 1) var font_size := 20:
	set(v): font_size = v; _rebuild()
## size of the titles (popups, the catalog details). 0 is font_size + 4. pixel fonts only look
## right at whole multiples of their size, so set it to one (or to font_size) for those.
@export_range(0, 128, 1) var title_font_size := 0:
	set(v): title_font_size = v; _rebuild()
## font for the stylized menus' title and items. empty uses [member font], made bold and slanted.
@export var menu_font: Font
## the stylized menus' title times this when a tall screen (a phone held upright) gives them bigger
## text (OmniMenuStylizer.tall_text_scale), for a font that comes out bigger than they're made for.
@export_range(0.3, 1.5, 0.05) var tall_title_scale := 1.0
## the menus' text times this on a phone held sideways ([OmniLayout]'s "mobile" screen), for a font
## that's easy to read on a monitor but tiny on a phone. a computer keeps the look's own sizes.
@export_range(1.0, 2.0, 0.25) var phone_text_scale := 1.0
## size of the dialog text: the dialogue box, narration and popup messages. 0 keeps the size set
## on each window.
@export_range(0, 100, 1) var body_font_size := 0
#endregion

#region Option buttons
@export_group("Option Buttons")
## normal height of an option button. options with more text get taller.
@export_range(16, 200, 1, "suffix:px") var option_height: float = 44.0
## biggest font size option text goes up to.
@export_range(6, 100, 1) var option_max_font_size: int = 22
## smallest font size option text goes down to. if it still doesn't fit, that option gets taller.
@export_range(6, 100, 1) var option_min_font_size: int = 14
## long option text wraps onto more lines before it shrinks.
@export var option_wrap: bool = true
## space between the option text and the button's edges (left/right, top/bottom).
@export var option_text_padding: Vector2 = Vector2(12, 2)
#endregion

#region Pieces
@export_group("Pieces")
## a piece's colors get replaced with the palette's for that state, so one piece (like the outline
## in [code]prebuilt/style/pieces/[/code]) only brings its shape: borders, corners, padding, lean,
## shadow. its fill and border alpha still count, so a see-through fill stays see-through. turn
## this off to use a piece's own colors.
@export var recolor_pieces := true:
	set(v): recolor_pieces = v; _rebuild()
## leave these empty and the look makes them from the palette and shape. drop a [StyleBox] in to
## change just that piece (ready made ones are in [code]prebuilt/style/pieces/[/code]).
@export var button_normal: StyleBox:
	set(v): button_normal = v; _rebuild()
## option button under the mouse.
@export var button_hover: StyleBox:
	set(v): button_hover = v; _rebuild()
## option button while pressed (and the selected tab).
@export var button_pressed: StyleBox:
	set(v): button_pressed = v; _rebuild()
## option button with keyboard / gamepad focus.
@export var button_focus: StyleBox:
	set(v): button_focus = v; _rebuild()
## option button when disabled.
@export var button_disabled: StyleBox:
	set(v): button_disabled = v; _rebuild()
## window panels (popup, dialogue box, options screen...).
@export var panel_box: StyleBox:
	set(v): panel_box = v; _rebuild()
## each toast.
@export var toast_box: StyleBox:
	set(v): toast_box = v; _rebuild()
## a whole godot [Theme] to use instead of the generated one (panels, labels, sliders, fonts and the
## [code]OmniDialog*[/code] type variations). the button pieces above still apply.
@export var theme_override: Theme:
	set(v): theme_override = v; _rebuild()
#endregion

#region What the windows read
## the godot [Theme] on each window's [code]%Root[/code]: [member theme_override], or the one built from the palette.
var theme: Theme:
	get: return theme_override if theme_override != null else _built().theme
	set(v): theme_override = v # older looks saved a whole Theme here
var option_normal: StyleBox:
	get: return _built().normal
	set(v): button_normal = v; recolor_pieces = false # older looks: keep their own colors
var option_hover: StyleBox:
	get: return _built().hover
	set(v): button_hover = v; recolor_pieces = false # older looks: keep their own colors
var option_pressed: StyleBox:
	get: return _built().pressed
	set(v): button_pressed = v; recolor_pieces = false # older looks: keep their own colors
var option_focus: StyleBox:
	get: return _built().focus
	set(v): button_focus = v; recolor_pieces = false # older looks: keep their own colors
var option_disabled: StyleBox:
	get: return _built().disabled
	set(v): button_disabled = v; recolor_pieces = false # older looks: keep their own colors
var option_text_color: Color:
	get: return text_color
	set(v): text_color = v
var option_font: Font:
	get: return font
	set(v): font = v
var text_font: Font:
	get: return font
	set(v): font = v
## the stylized menus' background.
var menu_background_color: Color:
	get: return _menu_background if _menu_background.a > 0.0 else background_color.darkened(0.45)
	set(v): _menu_background = v # older looks set this one directly
var menu_band_color: Color:
	get: return band_color
	set(v): band_color = v
var menu_text_color: Color:
	get: return text_color
	set(v): text_color = v
#endregion

var _menu_background := Color(0, 0, 0, 0)
var _cache := {}

static var _default: OmniDialogTheme
static var _default_path := ""

## returns the look for the whole project ([b]Project Settings > omni_button/dialog/theme[/b]), loaded once.
static func get_default() -> OmniDialogTheme:
	var path := str(ProjectSettings.get_setting(SETTING, ""))
	if path == "":
		path = DEFAULT_PATH
	if _default == null or _default_path != path:
		_default = load(path) as OmniDialogTheme
		if _default == null and path != DEFAULT_PATH:
			push_error("OmniDialogTheme: '%s' is not an OmniDialogTheme; using the modern look." % path)
			_default = load(DEFAULT_PATH) as OmniDialogTheme
		_default_path = path
	return _default

#region Building the pieces
func _rebuild() -> void:
	_cache.clear()
	emit_changed()

## everything made from the palette and shape, built once and kept until one of them changes.
func _built() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var c := {}
	var bw := border_width
	c.normal = _piece(button_normal, _box(surface_color, border_color.lerp(surface_color, 0.35), bw, corner_radius))
	c.hover = _piece(button_hover, _box(surface_color.lerp(accent_color, 0.22), border_color, bw, corner_radius))
	# focus always gets a line you can see, even on a borderless look
	c.focus = _piece(button_focus, _box(surface_color.lerp(accent_color, 0.12), accent_color.lightened(0.3), maxi(bw + 1, 2), corner_radius))
	c.pressed = _piece(button_pressed, _box(accent_color.darkened(0.2), accent_color.lightened(0.3), bw, corner_radius))
	c.disabled = _piece(button_disabled, _box(surface_color.darkened(0.25), muted_color, bw, corner_radius))
	var panel_radius := corner_radius + 2 if corner_radius > 0 else 0
	# panels go borderless with the buttons, and follow the background's alpha (a touch under it)
	var panel := _box(Color(background_color, background_color.a * 0.96), border_color, bw + 1 if bw > 0 else 0, panel_radius, 0.0)
	_add_shadow(panel)
	panel.set_content_margin(SIDE_LEFT, panel_padding.x)
	panel.set_content_margin(SIDE_RIGHT, panel_padding.x)
	panel.set_content_margin(SIDE_TOP, panel_padding.y)
	panel.set_content_margin(SIDE_BOTTOM, panel_padding.y)
	var toast := _box(Color(background_color, background_color.a * 0.94), border_color, bw, corner_radius * 2 + 2 if corner_radius > 0 else 0, slant * 0.75)
	_add_shadow(toast)
	toast.set_content_margin(SIDE_LEFT, roundf(panel_padding.x * 0.9))
	toast.set_content_margin(SIDE_RIGHT, roundf(panel_padding.x * 0.9))
	toast.set_content_margin(SIDE_TOP, roundf(panel_padding.y * 0.6))
	toast.set_content_margin(SIDE_BOTTOM, roundf(panel_padding.y * 0.6))
	c.theme = _make_theme(_piece(panel_box, panel), _piece(toast_box, toast))
	_cache = c
	return c

## [param piece] if there is one, recolored like [param made] (the generated box for that spot)
## when [member recolor_pieces] is on, otherwise [param made].
func _piece(piece: StyleBox, made: StyleBoxFlat) -> StyleBox:
	if piece == null:
		return made
	if not recolor_pieces or not piece is StyleBoxFlat:
		return piece
	var p := piece.duplicate() as StyleBoxFlat
	var src := piece as StyleBoxFlat
	p.bg_color = Color(made.bg_color, made.bg_color.a * src.bg_color.a)
	p.border_color = Color(made.border_color, made.border_color.a * src.border_color.a)
	if src.shadow_size > 0:
		p.shadow_color = Color(shadow_color, shadow_color.a * src.shadow_color.a)
	return p

## a flat box with a border, the look's lean (unless [param lean] says otherwise) and rounded corners.
func _box(fill: Color, line: Color, width: int, radius: int, lean := INF) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = line
	b.set_border_width_all(width)
	b.set_corner_radius_all(radius)
	b.skew = Vector2(slant if lean == INF else lean, 0)
	b.anti_aliasing = radius > 0 or b.skew.x != 0.0
	return b

func _add_shadow(b: StyleBoxFlat) -> void:
	if shadow_offset == Vector2.ZERO and shadow_blur <= 1:
		return
	b.shadow_color = shadow_color
	b.shadow_size = shadow_blur
	b.shadow_offset = shadow_offset

func _slider_box(fill: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(mini(corner_radius, 3))
	b.content_margin_top = 3.0
	b.content_margin_bottom = 3.0
	return b

func _make_theme(panel: StyleBox, toast: StyleBox) -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = font_size
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("slider", "HSlider", _slider_box(muted_color))
	t.set_stylebox("grabber_area", "HSlider", _slider_box(accent_color))
	t.set_stylebox("grabber_area_highlight", "HSlider", _slider_box(accent_color.lightened(0.3)))
	t.set_color("font_color", "Label", text_color)
	t.set_color("default_color", "RichTextLabel", text_color)
	if text_shadow_offset != Vector2.ZERO:
		for type in ["Label", "RichTextLabel"]:
			t.set_color("font_shadow_color", type, Color(0, 0, 0, 0.8))
			t.set_constant("shadow_offset_x", type, int(text_shadow_offset.x))
			t.set_constant("shadow_offset_y", type, int(text_shadow_offset.y))
	_variation(t, "OmniDialogTitle", "Label", text_color, title_font_size if title_font_size > 0 else font_size + 4)
	# opaque even when the accent is see through (a highlight color), so the text stays readable
	_variation(t, "OmniDialogName", "Label", Color(accent_color.lightened(0.25), 1.0), font_size)
	_variation(t, "OmniDialogIndicator", "Label", accent_color, maxi(8, font_size - 2))
	_variation(t, "OmniMenuTitle", "Label", text_color, font_size * 2)
	t.set_type_variation("OmniDialogToast", "PanelContainer")
	t.set_stylebox("panel", "OmniDialogToast", toast)
	return t

static func _variation(t: Theme, name: String, base: String, color: Color, size: int) -> void:
	t.set_type_variation(name, base)
	t.set_color("font_color", name, color)
	t.set_font_size("font_size", name, size)
#endregion

## [member phone_text_scale] on a phone held sideways, 1 on any other wide screen. the menus ask
## when the screen isn't a tall one (those have a tall_text_scale of their own).
func wide_text_scale() -> float:
	return phone_text_scale if not Engine.is_editor_hint() and OmniLayout.screen() == "mobile" else 1.0

## how wide an option button has to be for [param text] on one line at the biggest option font
## size, plus [param padding] for its sides. tabs use it so long names don't wrap.
func option_width(text: String, padding: float = 56.0) -> float:
	var f: Font = option_font if option_font != null else ThemeDB.fallback_font
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, option_max_font_size).x + padding

## how far a leaning option button draws past its left and right edges (a slanted box sticks out by
## half its height times the lean). a scroll area holding option buttons leaves this much room at its
## sides, or it cuts their corners off. [param height]: the tallest of them, when they grew past
## [member option_height] to fit their text (taller ones stick out further).
func option_lean_room(height := -1.0) -> float:
	var lean := 0.0
	for box in [option_normal, option_hover, option_pressed, option_focus, option_disabled]:
		if box is StyleBoxFlat:
			lean = maxf(lean, absf((box as StyleBoxFlat).skew.x))
	var h := maxf(height, float(option_height))
	return ceilf(lean * h * 0.5) + 1.0 if lean > 0.0 else 0.0

## gives [param room] (the MarginContainer around option buttons in a scroll area) [method option_lean_room]
## at its left and right. [param height]: the tallest button, if they grew.
func leave_lean_room(room: MarginContainer, height := -1.0) -> void:
	var lean := int(option_lean_room(height))
	room.add_theme_constant_override("margin_left", lean)
	room.add_theme_constant_override("margin_right", lean)

## puts the option button settings on [param button] (an [code]OmniButton[/code]).
func style_option(button: Control) -> void:
	if button == null:
		return
	button.set("panel_style_box", option_normal)
	button.set("panel_hover_style_box", option_hover)
	button.set("panel_pressed_style_box", option_pressed)
	button.set("panel_focus_style_box", option_focus)
	button.set("panel_disabled_style_box", option_disabled)
	button.set("label_text_color", option_text_color)
	button.set("label_font", option_font)
	button.set("max_font_size", option_max_font_size)
	button.set("min_font_size", mini(option_min_font_size, option_max_font_size))
	button.set("label_autowrap", TextServer.AUTOWRAP_WORD_SMART if option_wrap else TextServer.AUTOWRAP_OFF)
	button.set("fixed_font_size", 0)
	button.set("label_padding", option_text_padding)
	button.custom_minimum_size.y = maxf(option_height, _touch_height(button))
	_refresh(button)

## [method style_option] for a button you hold until it fills up (Hold to skip). it keeps its normal
## look while it's held and fills with the pressed look's color (see through: it goes over the words), so the fill is the only thing that
## moves. a pressed look under it reads as already full.
func style_hold(button: Control) -> void:
	if button == null:
		return
	style_option(button)
	button.set("panel_pressed_style_box", option_normal)
	if option_pressed is StyleBoxFlat:
		button.set("hold_fill_color", Color((option_pressed as StyleBoxFlat).bg_color, 0.6))
	_refresh(button)

## the least height for [param button] in the window it's in ([method OmniOverlay.touch_height]).
static func _touch_height(button: Node) -> float:
	while button != null and not button.has_method(&"touch_height"):
		button = button.get_parent()
	return button.call(&"touch_height") if button != null else 0.0

## gives a group of options (one question's answers, or one popup's buttons) one font size: the biggest one where every option fits, but never below [member option_min_font_size]. an option that still doesn't fit gets taller. it waits a few frames for layout, so call it after the buttons are in the tree. [param scale] multiplies the sizes and [member option_height], for bigger buttons (like on a phone held upright).
func fit_option_group(buttons: Array[Control], scale := 1.0) -> void:
	var live := buttons.filter(func(b): return is_instance_valid(b) and b.is_inside_tree())
	if live.is_empty():
		return
	var tree: SceneTree = live[0].get_tree()
	# let the containers size the buttons and each button fit its own text.
	await tree.process_frame
	await tree.process_frame
	live = live.filter(func(b): return is_instance_valid(b) and b.is_inside_tree())
	if live.is_empty():
		return
	var shared := roundi(option_max_font_size * scale)
	for b in live:
		var fitted := int(b.call("get_fitted_font_size")) if b.has_method("get_fitted_font_size") else 0
		if fitted > 0:
			shared = mini(shared, fitted)
	shared = maxi(shared, roundi(mini(option_min_font_size, option_max_font_size) * scale))
	for b in live:
		b.set("fixed_font_size", shared)
		b.custom_minimum_size.y = maxf(roundf(option_height * scale), _touch_height(b))
		_refresh(b)
	# let the labels lay out at the shared size, then grow any option whose text needs more room.
	# growing can make every option narrower (a scrollbar shows up in a scrolling column), which
	# rewraps the text, so keep going until nothing changes. the text rewraps a frame or so after the
	# button resizes, so one quiet pass isn't enough: it takes two in a row.
	var quiet := 0
	for _pass in 10:
		await tree.process_frame
		await tree.process_frame
		var grew := false
		for b in live:
			if not is_instance_valid(b):
				continue
			var needed := _needed_height(b)
			if needed > b.size.y + 0.5:
				b.custom_minimum_size.y = needed
				grew = true
		quiet = 0 if grew else quiet + 1
		if quiet >= 2:
			break

## how tall an option needs to be for all its text, with a little room above and below.
static func _needed_height(b: Control) -> float:
	var label := b.get("_label") as Label
	if label == null or not is_instance_valid(label):
		var rich := b.get("_rich_label") as RichTextLabel
		if rich != null and is_instance_valid(rich):
			return ceilf(rich.get_content_height() + b.size.y - rich.size.y + OPTION_TEXT_MARGIN * 2.0)
		return 0.0
	var lines := label.get_line_count()
	var spacing := label.get_theme_constant("line_spacing")
	var text_h := lines * label.get_line_height() + maxi(0, lines - 1) * spacing
	# the button's padding around its label. a label already taller than its button (wrapped to
	# more lines than fit) would make that negative, so then it's the room above the label, twice
	var padding := maxf(b.size.y - label.size.y, label.position.y * 2.0)
	return ceilf(text_h + padding + OPTION_TEXT_MARGIN * 2.0)

## puts the look on a godot [OptionButton] (a drop-down) and the list it opens: the option buttons'
## boxes, [member font] at [member font_size], the text colors, and the window panel behind the list
## with the hover box on the picked row.
func style_dropdown(drop: OptionButton) -> void:
	if drop == null:
		return
	var boxes := {"normal": option_normal, "hover": option_hover, "pressed": option_pressed,
		"hover_pressed": option_pressed, "focus": option_focus, "disabled": option_disabled}
	for name in boxes:
		drop.add_theme_stylebox_override(name, boxes[name])
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		drop.add_theme_color_override(name, option_text_color)
	drop.add_theme_color_override("font_disabled_color", Color(option_text_color, 0.5))
	if option_font != null:
		drop.add_theme_font_override("font", option_font)
	drop.add_theme_font_size_override("font_size", font_size)
	drop.custom_minimum_size.y = maxf(drop.custom_minimum_size.y, maxf(option_height, _touch_height(drop)))
	var list := drop.get_popup()
	var panel := (theme.get_stylebox("panel", "PanelContainer") as StyleBox).duplicate()
	if panel is StyleBoxFlat:
		# the list is a slim window: half the padding, and straight so the rows line up
		(panel as StyleBoxFlat).skew = Vector2.ZERO
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			panel.set_content_margin(side, roundf(panel.get_content_margin(side) * 0.5))
	list.add_theme_stylebox_override("panel", panel)
	var hover := (option_hover as StyleBox).duplicate()
	if hover is StyleBoxFlat:
		(hover as StyleBoxFlat).skew = Vector2.ZERO
	list.add_theme_stylebox_override("hover", hover)
	if option_font != null:
		list.add_theme_font_override("font", option_font)
	list.add_theme_font_size_override("font_size", font_size)
	list.add_theme_color_override("font_color", option_text_color)
	# the same as the closed drop-down: the hover box is the option buttons' hover
	list.add_theme_color_override("font_hover_color", option_text_color)
	list.add_theme_constant_override("v_separation", int(font_size * 0.6))
	list.add_theme_constant_override("item_start_padding", 10)
	# godot's list only reads the mouse: a finger works it too
	OmniTouchGestures.touch_as_mouse(list)
	if not list.has_meta(&"_omni_sharpens"):
		list.set_meta(&"_omni_sharpens", true)
		list.about_to_popup.connect(func(): _sharpen_list.call_deferred(drop))

## godot opens a drop-down's list at the drop-down's scale (a menu drawn at 1280x720 and shown at
## half size opens its list at 0.5), and a window drawn small like that smudges a pixel font. this
## draws the list at full size instead, with the font, gaps and boxes made that much smaller, so the
## text lands on whole pixels and stays crisp. (godot sets the scale after about_to_popup, so this
## runs a beat later.)
func _sharpen_list(drop: OptionButton) -> void:
	var list := drop.get_popup()
	var k := list.content_scale_factor
	if is_equal_approx(k, 1.0) or k <= 0.0:
		return
	list.content_scale_factor = 1.0
	# the drop-down's own size, which a screen with bigger text may have scaled past the look's
	var size := drop.get_theme_font_size(&"font_size")
	list.add_theme_font_size_override("font_size", maxi(1, roundi(size * k)))
	list.add_theme_constant_override("v_separation", roundi(size * 0.6 * k))
	list.add_theme_constant_override("item_start_padding", roundi(10 * k))
	list.add_theme_constant_override("h_separation", roundi(list.get_theme_constant("h_separation") * k))
	for name in ["panel", "hover"]:
		var box := list.get_theme_stylebox(name)
		if box != null and not box.has_meta(&"_omni_sharpened"):
			box = _scaled_box(box, k)
			box.set_meta(&"_omni_sharpened", true)
			list.add_theme_stylebox_override(name, box)
	# the radio dots too, or they come out twice the text's size
	if not list.has_meta(&"_omni_sharp_icons"):
		list.set_meta(&"_omni_sharp_icons", true)
		for name in ["radio_checked", "radio_unchecked", "radio_checked_disabled", "radio_unchecked_disabled"]:
			var icon := _scaled_icon(list.get_theme_icon(name), k)
			if icon != null:
				list.add_theme_icon_override(name, icon)
	list.reset_size()
	list.size.x = maxi(list.size.x, roundi(drop.size.x * k))

## [param icon] times [param k] (null when there's nothing to scale).
static func _scaled_icon(icon: Texture2D, k: float) -> Texture2D:
	if icon == null:
		return null
	var img := icon.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)

## gives every tooltip in the game this look: the window panel behind them, and the font, size and
## text color. it's laid out at the windows' reference size ([method OmniOverlay.get_reference_size])
## and tooltips aren't scaled like windows, so it's shrunk to the game's width
## (Project Settings > Display > Window > Size), unless you give [param scale] yourself. call it
## again after switching looks.
func style_tooltips(scale := -1.0) -> void:
	if scale <= 0.0:
		var game_width := float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280))
		scale = game_width / maxf(1.0, OmniOverlay.get_reference_size().x)
	var t := ThemeDB.get_default_theme()
	t.set_stylebox("panel", "TooltipPanel", _scaled_box(theme.get_stylebox("panel", "PanelContainer"), scale))
	t.set_font("font", "TooltipLabel", font)
	t.set_font_size("font_size", "TooltipLabel", maxi(8, roundi(font_size * scale)))
	t.set_color("font_color", "TooltipLabel", text_color)

## a copy of [param box] with its margins, borders, corners and shadow times [param k].
static func _scaled_box(box: StyleBox, k: float) -> StyleBox:
	var b := box.duplicate() as StyleBox
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		b.set_content_margin(side, roundf(box.get_content_margin(side) * k))
	if b is StyleBoxFlat:
		var f := b as StyleBoxFlat
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			f.set_border_width(side, maxi(1, roundi(f.get_border_width(side) * k)) if f.get_border_width(side) > 0 else 0)
		for corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
			f.set_corner_radius(corner, roundi(f.get_corner_radius(corner) * k))
		f.shadow_size = roundi(f.shadow_size * k)
		f.shadow_offset *= k
	return b

## puts the text body settings ([member text_color], [member font]) on [param body] (an [code]OmniButton[/code]).
func style_text(body: Control) -> void:
	if body == null:
		return
	body.set("label_text_color", text_color)
	body.set("label_font", text_font)
	_refresh(body)

static func _refresh(button: Control) -> void:
	if button.has_method("queue_refresh"):
		button.call("queue_refresh", true, true, true)
