@tool
class_name OmniOptionsMenu
extends OmniOverlay
## the options screen. one tab per settings page, one row per setting, all built from [OmniSettings].
##
## the rows come from the setting definitions, so settings your game adds with [method OmniSettings.define]
## (with a [code]page[/code]) just show up here. changes apply right away and get saved when the
## screen closes.[br][br]
## controls: the d-pad / arrows move between rows. on a slider left / right changes it, on a choice
## or an on / off row left / right steps through the values and confirm steps forward. the shoulder
## buttons switch tabs. cancel or [b]Back[/b] closes it.[br][br]
## a control ([OmniControls]) has a button for its key and one for its controller button: press one,
## then the new key or button. escape, start or a click backs out of picking.[br][br]
## a page with a lot on it can put its rows under headings ([code]group[/code], see [method
## OmniSettings.define]): press one to unfold it, press it again to fold it.[br][br]
## tabs that aren't settings (credits, dev tools) come from [method define_page].

## a setting got changed on this screen.
signal setting_changed(key: String, value: Variant)

## text at the top. empty hides it.
@export var title: String = "Options":
	set(value):
		title = value
		if is_node_ready():
			_apply_title()
## width of the control on the right side of each row (slider, choice, on / off).
@export var control_width: float = 260.0
## width of a control's two buttons together (its key and its controller button, [OmniControls]).
@export var binding_width: float = 380.0
## the text and buttons times this on a narrow screen (a phone held upright), so they're easier to
## read and tap. each row's name then goes above its control, which takes the whole width. a whole
## step smaller for each step where a choice or a tab wouldn't fit (a wide font), down to 1.
## keep it a whole number for a pixel font, or its pixels come out uneven sizes.
@export_range(1.0, 3.0, 0.25) var tall_text_scale := 1.0
## on a narrow screen the tabs turn into one "‹ page ›" button (its left side goes to the page
## before, its right side to the next, so do left and right), so the rows get the screen's height
## in place of a stack of tab rows. off puts the tabs in rows there too.
@export var narrow_page_picker := true
## the panel's width on a phone held sideways, as much of it as fits: wider means fewer rows of tabs,
## so more of the settings show. 0 keeps the width it has in the scene.
@export var phone_panel_width := 0.0
## space kept free above and below the panel. a page with more rows than fit scrolls.
@export var page_screen_margin: float = 12.0
## button scene used for tabs, choices and on / off rows (the look styles it).
@export var option_button_scene: PackedScene = preload("res://addons/omni_button/prebuilt/dialog/parts/omni_option_button.tscn")

## the [Label] showing [member title].
@onready var title_label: Label = get_node_or_null("%Title")
## the tab row ([OmniTabBar]), built from the settings pages.
@onready var tabs: OmniTabBar = %Tabs
## the container with one page per tab.
@onready var pages: Container = %Pages
## the button that closes the screen.
@onready var back_button: OmniButton = %Back
## the button that puts the current page back to its defaults.
@onready var reset_button: OmniButton = %Reset

## the page picker on a narrow screen (see [member narrow_page_picker]), null when the tabs show.
var _picker: OmniButton
## which way the picker goes when it's pressed: -1 pressed on its left half, 1 on its right.
var _picker_dir := 1

## room at the left of a page, for a font that draws a little past its label's edge.
const FONT_ROOM := 4
## about how much of a narrow panel's width its sides take (plate, margins, lean room).
const PAGE_SIDES := 64.0

## setting key -> the control showing it.
var _controls := {}
## the controls' key and controller buttons: each [button, action, slot], and which one's waiting for
## a press ([method OmniControls.listen]).
var _binding_buttons: Array = []
var _listener: Node
## the panel's width from the scene, for a wide screen.
var _panel_width := -1.0
## true on a screen narrower than the panel (portrait): see [method _fit_width].
var _narrow := false
## the text scale in use, picked each rebuild (see [method _pick_text_scale]).
var _scale := 1.0
## the title's size before scaling, and what it got scaled to.
var _title_base := 0
var _title_set := -1
## the tabs' widths and the room they had when they were last put in rows, and whether another go
## is already coming.
var _tab_widths: Array = []
var _tab_room := -1.0
var _tabs_queued := false
var _page_names: PackedStringArray = []

## pages added with [method define_page], in the order they were defined.
static var _custom_pages: Array[Dictionary] = []

## adds a tab of your own that isn't a list of settings, like credits or dev tools. [param content]
## is a [PackedScene] or a [Callable] that gives back a [Control], made fresh each time the screen
## opens. if [param page] is already a settings page, the content goes under its settings rows
## instead of getting its own tab. defining the same page again replaces it.[br][br]
## [param options]: [code]"visible"[/code], a [Callable] that gives back [code]false[/code] to leave
## the page out (checked each time the screen opens).
## [codeblock]
## OmniOptionsMenu.define_page("Credits", preload("res://ui/credits.tscn"))
## OmniOptionsMenu.define_page("Dev", preload("res://ui/dev_tab.tscn"), {"visible": func(): return OS.is_debug_build()})
## [/codeblock]
static func define_page(page: String, content: Variant, options: Dictionary = {}) -> void:
	if not (content is PackedScene or content is Callable):
		push_error("OmniOptionsMenu.define_page('%s'): content has to be a PackedScene or a Callable." % page)
		return
	remove_page(page)
	_custom_pages.append({"page": page, "content": content, "visible": options.get("visible", Callable())})

## takes out a page added with [method define_page].
static func remove_page(page: String) -> void:
	for i in range(_custom_pages.size() - 1, -1, -1):
		if _custom_pages[i]["page"] == page:
			_custom_pages.remove_at(i)

## the pages added with [method define_page] that should show right now.
static func get_custom_pages() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _custom_pages:
		var shown: Callable = p["visible"]
		if not shown.is_valid() or shown.call():
			out.append(p)
	return out

func _ready() -> void:
	super()
	_apply_title()
	if Engine.is_editor_hint():
		return
	tabs.pages = pages
	back_button.cancel_button = true
	back_button.pressed.connect(func(): if is_top(): close())
	reset_button.pressed.connect(_on_reset_pressed)
	tabs.tab_changed.connect(func(_i: int):
		_update_reset()
		_show_picker()
		_focus_first_row())
	get_viewport().size_changed.connect(_fit_width)
	_fit_width()

## on a screen narrower than the panel (portrait), the panel shrinks to fit, the tabs go in rows
## under each other (see [method _lay_out_tabs]) and the pages take all the height there is, so
## nothing runs off the side. a wide screen gets the scene's layout back.
func _fit_width() -> void:
	if panel == null or root_control == null:
		return
	if _panel_width < 0.0:
		_panel_width = panel.custom_minimum_size.x
	var room := root_control.size.x - page_screen_margin * 2.0
	var was := _narrow
	_narrow = _panel_width > room
	var phone := phone_panel_width > 0.0 and OmniLayout.screen() == "mobile"
	panel.custom_minimum_size.x = room if _narrow else (minf(phone_panel_width, room) if phone else _panel_width)
	# the text size changes with it
	if was != _narrow and (tall_text_scale != 1.0 or narrow_page_picker) and is_open():
		rebuild()
	_lay_out_tabs.call_deferred()
	_fit_pages.call_deferred()

## the text scale in use, see [method _pick_text_scale]. a custom page's own buttons and sizes go by
## this, so they come out as big as the rows and tabs on a narrow screen.
func text_scale() -> float:
	return _scale

## [member tall_text_scale] on a narrow screen, the look's [method OmniDialogTheme.wide_text_scale] on a wide one. a quarter step smaller each time a
## choice wouldn't fit across the page or two tabs across the panel (a wide font), down to 1. small
## steps, so a wide font still gets bigger text than the wide screen's.
func _pick_text_scale(t: OmniDialogTheme) -> float:
	if t != null and not _narrow:
		return t.wide_text_scale()
	var scale := tall_text_scale
	if t == null or scale <= 1.0:
		return 1.0
	var f: Font = t.option_font if t.option_font != null else ThemeDB.fallback_font
	var choices: Array = ["Off", "On"]
	for page in _page_names:
		for def in OmniSettings.get_definitions(page):
			for choice in def.get("choices", []):
				choices.append("‹  %s  ›" % choice[0])
	# the panel's own sides (plate, margins) and the page's lean room
	var room := panel.custom_minimum_size.x - PAGE_SIDES - t.option_text_padding.x * 2.0
	var fits := func(texts: Array, width: float, size: int) -> bool:
		return texts.all(func(text): return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width)
	while scale > 1.0:
		var size := roundi(t.option_max_font_size * scale)
		# a tab is its name plus 56 (see rebuild), in the room _lay_out_tabs gives the tab rows
		# a tab's text can shrink to the look's smallest option size to fit two across
		var tab_size := roundi(mini(t.option_min_font_size, t.option_max_font_size) * scale)
		if fits.call(choices, room, size) and fits.call(Array(_page_names), _two_tabs_width() - 56.0, tab_size):
			break
		scale = maxf(1.0, scale - 0.25)
	return scale

## how wide a tab can be with two across the panel on a narrow screen.
func _two_tabs_width() -> float:
	return (panel.custom_minimum_size.x - 48.0) * 0.5 - 8.0

## true when rows put their name above their control (bigger text on a narrow screen).
func _stacked() -> bool:
	return _narrow and _scale > 1.0

## the title times [method _text_scale], on top of the size it was given (by the look or a stylizer).
func _scale_title() -> void:
	if title_label == null:
		return
	var now := title_label.get_theme_font_size(&"font_size")
	# a size this set before isn't the one it was given
	if now != _title_set:
		_title_base = now
	# a wide phone has little height, the rows need it more than the title
	_title_set = roundi(_title_base * (_scale if _narrow else 1.0))
	title_label.add_theme_font_size_override(&"font_size", _title_set)

## puts the tabs in rows again (and fits the pages) at the end of the frame, once, when a tab's size
## or the room for them really changed since they last were.
func _queue_tab_layout() -> void:
	if _tabs_queued:
		return
	_tabs_queued = true
	(func():
		_tabs_queued = false
		if tabs == null or not is_inside_tree():
			return
		if _widths_now() != _tab_widths or not is_equal_approx(_tab_room_now(), _tab_room):
			_lay_out_tabs()
			_fit_pages()).call_deferred()

func _widths_now() -> Array:
	return tabs.get_tabs().map(func(b: Control): return b.get_combined_minimum_size().x)

## one row of tabs on a wide screen, as few rows as fit across the panel on a narrow one, stretched
## all the way across either way.
func _lay_out_tabs() -> void:
	if tabs == null or not is_inside_tree():
		return
	_tab_widths = _widths_now()
	_tab_room = _tab_room_now()
	tabs.lay_out_rows(_tab_room, true)

## how wide the tab rows can be: the panel's width less its own sides (too many tabs for one row
## go in two), 0 (one row) when the panel has no width of its own.
func _tab_room_now() -> float:
	var width := panel.custom_minimum_size.x
	return width - _panel_sides() if width > 0.0 else 0.0

## what the panel takes off the sides before the tabs: its plate, and the margins of the containers
## between it and the tabs. worked out from their styles, not their sizes, which lag a frame or two
## behind when the screen turns.
func _panel_sides() -> float:
	var sides := 0.0
	var node := tabs.get_parent()
	while node != null and node != panel.get_parent():
		if node is MarginContainer:
			var m := node as MarginContainer
			sides += m.get_theme_constant(&"margin_left") + m.get_theme_constant(&"margin_right")
		elif node is PanelContainer:
			var box := (node as PanelContainer).get_theme_stylebox(&"panel")
			if box != null:
				sides += box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
		node = node.get_parent()
	return sides

## the headings that are unfolded ("page/group"), so they still are the next time the screen opens.
static var _unfolded := {}

## rebuilds the tabs and rows from the current definitions and values.
func rebuild() -> void:
	OmniSettings.ensure_loaded()
	_stop_listening()
	_binding_buttons.clear()
	var keep_tab := tabs.current_tab
	for c in tabs.get_children():
		tabs.remove_child(c)
		c.queue_free()
	for c in pages.get_children():
		pages.remove_child(c)
		c.queue_free()
	_controls.clear()
	_page_names = OmniSettings.get_pages().duplicate()
	var custom := get_custom_pages()
	for p in custom:
		if not _page_names.has(p["page"]):
			_page_names.append(p["page"])
	_page_names = OmniSettings.sort_pages(_page_names)
	var t := get_dialog_theme()
	_scale = _pick_text_scale(t)
	for page in _page_names:
		var tab := _make_button(page, t)
		# as wide as its name needs, so long names like "Accessibility" don't wrap
		tab.custom_minimum_size.x = maxf(120.0, t.option_width(page, 0.0) * text_scale() + 56.0) if t != null else 120.0
		if _narrow:
			# two across at least: a long name shrinks its text to fit (fit_option_group) in place of
			# taking a row of its own
			tab.custom_minimum_size.x = minf(tab.custom_minimum_size.x, _two_tabs_width())
		tabs.add_child(tab)
		# its text settles a frame later, wider on a turned screen, so the rows go again then
		tab.minimum_size_changed.connect(_queue_tab_layout)
		# a page with more rows than fit on screen scrolls (see _fit_pages)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		pages.add_child(scroll)
		# room at the sides so the scroll doesn't cut the corners off leaning buttons
		var room := MarginContainer.new()
		if t != null:
			t.leave_lean_room(room)
		# a pixel font can draw a little left of its label, and the scroll would cut that off
		room.add_theme_constant_override("margin_left", maxi(FONT_ROOM, room.get_theme_constant(&"margin_left")))
		room.add_theme_constant_override("margin_top", 0)
		room.add_theme_constant_override("margin_bottom", 0)
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		room.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(room)
		var box := VBoxContainer.new()
		# names over their controls want more room between rows, so each reads with its own control
		box.add_theme_constant_override("separation", 20 if _stacked() else 8)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		room.add_child(box)
		var rows := {}
		var groups := {}
		for def in OmniSettings.get_definitions(page):
			# "beside": its control goes on that setting's row, after that one's control
			var host: Control = rows.get(str(def.get("beside", "")))
			if host != null:
				_add_beside(host, def, t)
				continue
			var into := box
			var group := str(def.get("group", ""))
			if group != "":
				into = _group_box(page, group, box, groups, t)
			if def["kind"] == OmniSettings.Kind.BINDING and not into.has_node(^"BindingHeads") and OmniControls.slots().size() > 1:
				into.add_child(_make_binding_heads())
			var row := _make_row(def, t)
			rows[def["key"]] = row
			into.add_child(row)
		for p in custom:
			if p["page"] == page:
				var content := _make_custom_content(p)
				if content != null:
					box.add_child(content)
	_lay_out_tabs()
	tabs.current_tab = clampi(keep_tab, 0, maxi(0, _page_names.size() - 1))
	if t != null:
		for b in [back_button, reset_button]:
			t.style_option(b)
			_scale_option(b, t)
		# one font size per group, like a popup's buttons.
		var tab_buttons: Array[Control] = []
		tab_buttons.assign(tabs.get_tabs())
		t.fit_option_group(tab_buttons, text_scale())
		t.fit_option_group([reset_button, back_button] as Array[Control], text_scale())
	if text_scale() != 1.0:
		_scale_labels(pages)
	_build_picker(t)
	# after any stylizer has set the title's size for the look
	_scale_title.call_deferred()
	_update_reset()
	_fit_pages.call_deferred()

## swaps the tabs for the page picker on a narrow screen (or back).
func _build_picker(t: OmniDialogTheme) -> void:
	if _picker != null and is_instance_valid(_picker):
		_picker.get_parent().remove_child(_picker)
		_picker.queue_free()
	_picker = null
	var use := narrow_page_picker and _narrow and _page_names.size() > 1
	tabs.visible = not use
	if not use:
		return
	_picker = _make_button("", t)
	_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.get_parent().add_child(_picker)
	tabs.get_parent().move_child(_picker, tabs.get_index() + 1)
	_picker.gui_input.connect(_on_picker_input)
	_picker.pressed.connect(func(): if is_top(): _step_page(_picker_dir))
	_show_picker()

func _on_picker_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_picker_dir = -1 if event.position.x < _picker.size.x * 0.5 else 1
	elif event.is_action_pressed(&"ui_left", true):
		_step_page(-1)
		_picker.accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		_step_page(1)
		_picker.accept_event()

func _step_page(dir: int) -> void:
	if _page_names.size() > 1:
		tabs.current_tab = wrapi(tabs.current_tab + dir, 0, _page_names.size())

func _show_picker() -> void:
	if _picker != null and is_instance_valid(_picker) and tabs.current_tab >= 0 and tabs.current_tab < _page_names.size():
		_picker.text = "‹  %s  ›" % _page_names[tabs.current_tab]

## each page is as tall as its rows, but no taller than fits on screen. past that it scrolls. on a
## narrow screen every page takes all that height, so the panel's tall like the screen.
func _fit_pages() -> void:
	if pages == null or not is_inside_tree():
		return
	# the panel around the pages (title, tabs, footer, margins) takes the rest of the screen
	var panel: Control = pages
	while panel.get_parent() is Container:
		panel = panel.get_parent()
	var chrome := panel.get_combined_minimum_size().y - pages.get_combined_minimum_size().y
	var screen := root_control.size.y if root_control != null else get_viewport().get_visible_rect().size.y
	var limit := maxf(80.0, screen - chrome - page_screen_margin * 2.0)
	for i in pages.get_child_count():
		var scroll := pages.get_child(i) as Control
		scroll.custom_minimum_size.y = limit if _narrow else minf(_page_box(i).get_combined_minimum_size().y, limit)

## the box holding the rows of page [param index].
func _page_box(index: int) -> Control:
	return pages.get_child(index).get_child(0).get_child(0) as Control

## Reset only shows on pages that have settings.
func _update_reset() -> void:
	if reset_button != null:
		reset_button.visible = not OmniSettings.get_definitions(get_current_page()).is_empty()

func _make_custom_content(p: Dictionary) -> Control:
	var made: Variant = (p["content"] as PackedScene).instantiate() if p["content"] is PackedScene else (p["content"] as Callable).call()
	if not made is Control:
		push_error("OmniOptionsMenu: page '%s' didn't give a Control." % p["page"])
		if made is Node:
			made.queue_free()
		return null
	var c: Control = made
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

## switches to the page named [param page], if it's showing.
func show_page(page: String) -> void:
	var i := _page_names.find(page)
	if i >= 0:
		tabs.current_tab = i

## the page name of the tab that's showing.
func get_current_page() -> String:
	return _page_names[tabs.current_tab] if tabs.current_tab < _page_names.size() else ""

## the control showing setting [param key] (an [HSlider] or an [OmniButton]), or [code]null[/code].
func get_control(key: String) -> Control:
	var c = _controls.get(key)
	return c if is_instance_valid(c) else null

func _on_open() -> void:
	rebuild()

func _on_close() -> void:
	_stop_listening()
	OmniSettings.save()

func _get_default_focus() -> Control:
	var first := _first_row_control()
	return first if first != null else back_button

func _unhandled_input(event: InputEvent) -> void:
	if is_top() and event is InputEventJoypadButton and event.pressed and _page_names.size() > 1:
		var step := 0
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
		if step != 0:
			tabs.current_tab = wrapi(tabs.current_tab + step, 0, _page_names.size())
			get_viewport().set_input_as_handled()
			return
	super(event)

func _on_reset_pressed() -> void:
	if not is_top():
		return
	OmniSettings.reset_to_defaults(get_current_page())
	for def in OmniSettings.get_definitions(get_current_page()):
		setting_changed.emit(def["key"], OmniSettings.get_value(def["key"]))
	rebuild()
	_focus_first_row()

#region Rows

## the box for the rows of [param group], its heading (and the ones it's under, "Combat/Hit") made the
## first time it's asked for.
func _group_box(page: String, group: String, box: VBoxContainer, groups: Dictionary, t: OmniDialogTheme) -> VBoxContainer:
	if not groups.has(group):
		var cut := group.rfind("/")
		var under := box if cut < 0 else _group_box(page, group.left(cut), box, groups, t)
		groups[group] = _make_group(page, group, under, t)
	return groups[group]

## puts a heading on [param box] that folds and unfolds the rows under it, and gives back the box for
## those rows.
func _make_group(page: String, group: String, box: VBoxContainer, t: OmniDialogTheme) -> VBoxContainer:
	var id := page + "/" + group
	var head := _make_button("", t)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", box.get_theme_constant(&"separation"))
	var show_it := func():
		inside.visible = _unfolded.has(id)
		head.text = ("-  %s  -" if inside.visible else "+  %s  +") % group.get_slice("/", group.get_slice_count("/") - 1)
	head.pressed.connect(func():
		if not is_top():
			return
		if not _unfolded.erase(id):
			_unfolded[id] = true
		show_it.call()
		_fit_pages.call_deferred())
	show_it.call()
	box.add_child(head)
	box.add_child(inside)
	return inside

func _make_row(def: Dictionary, t: OmniDialogTheme) -> Control:
	# stacked: the name above, the control across the whole page under it
	var row: BoxContainer = VBoxContainer.new() if _stacked() else HBoxContainer.new()
	row.add_theme_constant_override("separation", 4 if _stacked() else 16)
	var label := Label.new()
	label.text = def["label"]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# a long name wraps on a narrow screen, in place of pushing the row past the panel
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	var key: String = def["key"]
	var control: Control
	match def["kind"]:
		OmniSettings.Kind.SLIDER:
			control = _make_slider(def, row)
		OmniSettings.Kind.TOGGLE:
			control = _make_stepper(key, [["Off", false], ["On", true]], t)
			row.add_child(control)
		OmniSettings.Kind.BINDING:
			control = _make_binding(def, row, label, t)
		_:
			control = _make_stepper(key, def.get("choices", []), t)
			row.add_child(control)
	if _stacked():
		var holder := row.get_child(row.get_child_count() - 1) as Control
		holder.custom_minimum_size.x = 0.0
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls[key] = control
	row.set_meta(&"_omni_setting_row", true)
	# godot's slider doesn't show focus, so the focused row's label lights up instead.
	control.focus_entered.connect(func(): label.modulate = _focus_tint())
	control.focus_exited.connect(func(): label.modulate = Color.WHITE)
	return row

## puts setting [param def]'s control on [param row] (another setting's), after that one's control
## (under it on a stacked page). an on/off one is a checkbox with its name on it; anything else is
## its usual control.
func _add_beside(row: Control, def: Dictionary, t: OmniDialogTheme) -> void:
	var key: String = def["key"]
	var holder := HBoxContainer.new()
	holder.add_theme_constant_override("separation", 10)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var control: Control
	match def["kind"]:
		OmniSettings.Kind.TOGGLE:
			var box := CheckBox.new()
			box.text = def["label"]
			box.focus_mode = Control.FOCUS_ALL
			box.button_pressed = bool(OmniSettings.get_value(key, def["default"]))
			box.toggled.connect(func(on: bool):
				OmniSettings.set_value(key, on)
				setting_changed.emit(key, on))
			holder.add_child(box)
			control = box
		OmniSettings.Kind.SLIDER:
			var inner := HBoxContainer.new()
			control = _make_slider(def, inner)
			holder.add_child(inner)
		_:
			control = _make_stepper(key, def.get("choices", []), t)
			holder.add_child(control)
	# after the other setting's control; on a stacked page (a tall screen) under it, so that one
	# keeps the page's width
	row.add_child(holder)
	_controls[key] = control

func _make_slider(def: Dictionary, row: BoxContainer) -> HSlider:
	var key: String = def["key"]
	var lo: float = def.get("min", 0.0)
	var hi: float = def.get("max", 1.0)
	var holder := HBoxContainer.new()
	holder.custom_minimum_size.x = control_width
	holder.add_theme_constant_override("separation", 10)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = def.get("step", 0.05) / maxf(hi - lo, 0.0001) * 100.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# the whole height drags, not just the thin track
	slider.custom_minimum_size.y = touch_height()
	slider.focus_mode = Control.FOCUS_ALL
	slider.value = inverse_lerp(lo, hi, float(OmniSettings.get_value(key, def["default"]))) * 100.0
	var shown := Label.new()
	shown.custom_minimum_size.x = 48.0 * text_scale()
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# a "format" callable shows the value your way (like "x1.5"), otherwise it's a percent of the range.
	var format: Callable = def.get("format", Callable())
	var show := func(v: float):
		shown.text = str(format.call(lerpf(lo, hi, v / 100.0))) if format.is_valid() else "%d%%" % roundi(v)
	show.call(slider.value)
	slider.value_changed.connect(func(v: float):
		show.call(v)
		var value := lerpf(lo, hi, v / 100.0)
		OmniSettings.set_value(key, value)
		OmniSettings.play_preview(key)
		setting_changed.emit(key, value))
	holder.add_child(slider)
	holder.add_child(shown)
	row.add_child(holder)
	return slider

const BINDING_GAP := 8

## which column's which, over the first control on a page.
func _make_binding_heads() -> Control:
	var row := HBoxContainer.new()
	row.name = "BindingHeads"
	row.add_theme_constant_override("separation", 4 if _stacked() else 16)
	if not _stacked():
		var room := Control.new()
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(room)
	var heads := HBoxContainer.new()
	heads.custom_minimum_size.x = 0.0 if _stacked() else binding_width
	heads.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _stacked() else Control.SIZE_FILL
	heads.add_theme_constant_override("separation", BINDING_GAP)
	for text in ["Keyboard", "Controller"]:
		var head := Label.new()
		head.text = text
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# the columns stay the same width whatever their names are
		head.clip_text = true
		heads.add_child(head)
	row.add_child(heads)
	return row

## a control's buttons, one for its key and one for its controller button (the ones that make sense
## here, [method OmniControls.slots]). gives back the first.
func _make_binding(def: Dictionary, row: BoxContainer, label: Label, t: OmniDialogTheme) -> OmniButton:
	var holder := HBoxContainer.new()
	holder.custom_minimum_size.x = binding_width
	holder.add_theme_constant_override("separation", BINDING_GAP)
	var first: OmniButton = null
	var columns := OmniControls.slots()
	for slot in columns:
		var b := _make_button(OmniControls.shown_inputs(def["action"], slot), t)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# the same width whatever's on it
		b.custom_minimum_size.x = 0.0 if _stacked() else floorf((binding_width - BINDING_GAP * (columns.size() - 1)) / columns.size())
		b.pressed.connect(func(): if is_top(): _listen(b, def, slot))
		holder.add_child(b)
		_binding_buttons.append([b, def["action"], slot])
		_fit_binding(b, t)
		if first == null:
			first = b
		else:
			b.focus_entered.connect(func(): label.modulate = _focus_tint())
			b.focus_exited.connect(func(): label.modulate = Color.WHITE)
	row.add_child(holder)
	return first

## one line on [param b], smaller when it's too long for it ("Space / Enter").
func _fit_binding(b: OmniButton, t: OmniDialogTheme) -> void:
	b.label_autowrap = TextServer.AUTOWRAP_OFF
	if t != null:
		b.min_font_size = mini(t.option_min_font_size, t.option_max_font_size)

## waits for the new key or button for [param def]'s control.
func _listen(b: OmniButton, def: Dictionary, slot: String) -> void:
	_stop_listening()
	b.text = "Press a key" if slot == OmniControls.KEYS else "Press a button"
	_listener = OmniControls.listen(slot, func(called: String):
		_listener = null
		if not called.is_empty():
			var changed := OmniControls.rebind(def["action"], slot, called)
			for action in changed:
				var key := OmniControls.SETTING_PREFIX + action
				setting_changed.emit(key, OmniSettings.get_value(key))
			_tell_moved(changed.slice(1), slot)
		_show_bindings(), bool(def.get("mouse", false)))

func _stop_listening() -> void:
	if _listener != null and is_instance_valid(_listener):
		_listener.queue_free()
		_listener = null
		_show_bindings()

func _show_bindings() -> void:
	for entry in _binding_buttons:
		if is_instance_valid(entry[0]):
			entry[0].text = OmniControls.shown_inputs(entry[1], entry[2])

## says which other controls ended up somewhere else, since their rows can be off screen (a toast,
## when the OmniDialog autoload's there).
func _tell_moved(actions: Array, slot: String) -> void:
	var dialog := get_node_or_null(^"/root/OmniDialog")
	if dialog == null:
		return
	for action in actions:
		var called: String = OmniSettings.get_definition(OmniControls.SETTING_PREFIX + action)["label"]
		var has_one := not OmniControls.get_inputs(action, slot).is_empty()
		dialog.toast("%s is now %s" % [called, OmniControls.shown_inputs(action, slot)] if has_one
				else "%s has no %s now" % [called, "key" if slot == OmniControls.KEYS else "button"], 3.0)

## a button that steps through [param choices] ([code][label, value][/code] pairs). confirm and
## right go forward, left goes back.
func _make_stepper(key: String, choices: Array, t: OmniDialogTheme) -> OmniButton:
	var b := _make_button("", t)
	b.custom_minimum_size.x = control_width
	var show_current := func():
		var value = OmniSettings.get_value(key)
		var index := _choice_index(choices, value)
		b.text = "‹  %s  ›" % (str(choices[index][0]) if index >= 0 else str(value))
	var step := func(dir: int):
		if choices.is_empty() or not is_top():
			return
		var index := _choice_index(choices, OmniSettings.get_value(key))
		var value = choices[wrapi(index + dir, 0, choices.size())][1]
		OmniSettings.set_value(key, value)
		setting_changed.emit(key, value)
		show_current.call()
	b.pressed.connect(step.bind(1))
	b.gui_input.connect(func(event: InputEvent):
		if event.is_action_pressed(&"ui_left", true):
			step.call(-1)
			b.accept_event()
		elif event.is_action_pressed(&"ui_right", true):
			step.call(1)
			b.accept_event())
	show_current.call()
	return b

static func _choice_index(choices: Array, value: Variant) -> int:
	for i in choices.size():
		if typeof(choices[i][1]) == typeof(value) and choices[i][1] == value:
			return i
		if (value is float or value is int) and (choices[i][1] is float or choices[i][1] is int) and is_equal_approx(float(choices[i][1]), float(value)):
			return i
	return -1

func _make_button(text: String, t: OmniDialogTheme) -> OmniButton:
	var b: OmniButton = option_button_scene.instantiate()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	if t != null:
		t.style_option(b)
		_scale_option(b, t)
	return b

## the look's option text sizes and height on [param b], times [method _text_scale].
func _scale_option(b: OmniButton, t: OmniDialogTheme) -> void:
	var scale := text_scale()
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, touch_height())
	if scale == 1.0:
		return
	b.max_font_size = roundi(t.option_max_font_size * scale)
	b.min_font_size = roundi(mini(t.option_min_font_size, t.option_max_font_size) * scale)
	b.custom_minimum_size.y = maxf(roundf(t.option_height * scale), touch_height())

## every label on the pages (the rows' and any custom page's, and the checkboxes) times [method _text_scale]. the pages
## are made fresh each rebuild, so this only ever scales them once.
func _scale_labels(node: Node) -> void:
	for c in node.get_children():
		# a checkbox beside another setting (see _add_beside) reads like a label
		if c is Label or c is CheckBox:
			c.add_theme_font_size_override(&"font_size", roundi(c.get_theme_font_size(&"font_size") * text_scale()))
		_scale_labels(c)

#endregion

func _first_row_control() -> Control:
	var index := tabs.current_tab
	if index < 0 or index >= pages.get_child_count():
		return null
	for row in _page_box(index).get_children():
		if not row.has_meta(&"_omni_setting_row"):
			var inside := _first_focusable(row)
			if inside != null:
				return inside
			continue
		var c := row.get_child(row.get_child_count() - 1) as Control
		if c is HBoxContainer:
			c = c.get_child(0)
		if c != null and c.focus_mode != Control.FOCUS_NONE:
			return c
	return null

## the first visible control under [param node] (itself included) that takes focus.
static func _first_focusable(node: Node) -> Control:
	var c := node as Control
	if c != null:
		if not c.visible:
			return null
		if c.focus_mode != Control.FOCUS_NONE:
			return c
	for child in node.get_children():
		var found := _first_focusable(child)
		if found != null:
			return found
	return null

func _focus_first_row() -> void:
	if not is_open():
		return
	var c := _first_row_control()
	if c != null:
		c.grab_focus.call_deferred()

## how light [method _focus_tint] is at least (0 to 1).
const TINT_LIGHT := 0.6

## tint for a row's label while its control has focus: the look's accent color, lightened till it
## reads well on a dark page (a deep blue needs more than a gold).
func _focus_tint() -> Color:
	var t := get_dialog_theme()
	if t == null:
		return Color(1, 0.84, 0.45)
	# solid, even when the look's accent is see-through
	var tint := Color(t.accent_color.lightened(0.35), 1.0)
	while tint.get_luminance() < TINT_LIGHT:
		tint = tint.lightened(0.1)
	return tint

func _apply_title() -> void:
	if title_label != null:
		title_label.text = title
		title_label.visible = title != ""

func _on_dialog_theme(t: OmniDialogTheme) -> void:
	for b in [back_button, reset_button]:
		if b != null:
			t.style_option(b)
			_scale_option(b, t)
	for c in tabs.get_tabs() if tabs != null else []:
		t.style_option(c)
		_scale_option(c, t)
	for c: Control in _controls.values():
		if is_instance_valid(c) and c is OmniButton:
			t.style_option(c)
			_scale_option(c, t)
	for entry in _binding_buttons:
		if is_instance_valid(entry[0]) and not _controls.values().has(entry[0]):
			t.style_option(entry[0])
			_scale_option(entry[0], t)
	for entry in _binding_buttons:
		if is_instance_valid(entry[0]):
			_fit_binding(entry[0], t)
	_scale_title.call_deferred()
