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

## room at the left of a page, for a font that draws a little past its label's edge.
const FONT_ROOM := 4

## setting key -> the control showing it.
var _controls := {}
## the panel's width from the scene, for a wide screen.
var _panel_width := -1.0
## true on a screen narrower than the panel (portrait): see [method _fit_width].
var _narrow := false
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
	_narrow = _panel_width > room
	panel.custom_minimum_size.x = room if _narrow else _panel_width
	_lay_out_tabs.call_deferred()
	_fit_pages.call_deferred()

## one row of tabs on a wide screen, as few rows as fit across the panel on a narrow one, stretched
## all the way across either way.
func _lay_out_tabs() -> void:
	if tabs == null or not is_inside_tree():
		return
	var room := 0.0
	if _narrow:
		# the panel's own sides (plate, margins) don't hold tabs
		var layout := tabs.get_parent() as Control
		room = panel.custom_minimum_size.x - (panel.size.x - layout.size.x if layout.size.x > 0.0 else 48.0)
	tabs.lay_out_rows(room, true)

## rebuilds the tabs and rows from the current definitions and values.
func rebuild() -> void:
	OmniSettings.ensure_loaded()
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
	for page in _page_names:
		var tab := _make_button(page, t)
		# as wide as its name needs, so long names like "Accessibility" don't wrap
		tab.custom_minimum_size.x = maxf(120.0, t.option_width(page)) if t != null else 120.0
		tabs.add_child(tab)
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
		box.add_theme_constant_override("separation", 8)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		room.add_child(box)
		for def in OmniSettings.get_definitions(page):
			box.add_child(_make_row(def, t))
		for p in custom:
			if p["page"] == page:
				var content := _make_custom_content(p)
				if content != null:
					box.add_child(content)
	_lay_out_tabs()
	tabs.current_tab = clampi(keep_tab, 0, maxi(0, _page_names.size() - 1))
	if t != null:
		t.style_option(back_button)
		t.style_option(reset_button)
		# one font size per group, like a popup's buttons.
		var tab_buttons: Array[Control] = []
		tab_buttons.assign(tabs.get_tabs())
		t.fit_option_group(tab_buttons)
		t.fit_option_group([reset_button, back_button] as Array[Control])
	_update_reset()
	_fit_pages.call_deferred()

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

func _make_row(def: Dictionary, t: OmniDialogTheme) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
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
		_:
			control = _make_stepper(key, def.get("choices", []), t)
			row.add_child(control)
	_controls[key] = control
	row.set_meta(&"_omni_setting_row", true)
	# godot's slider doesn't show focus, so the focused row's label lights up instead.
	control.focus_entered.connect(func(): label.modulate = _focus_tint())
	control.focus_exited.connect(func(): label.modulate = Color.WHITE)
	return row

func _make_slider(def: Dictionary, row: HBoxContainer) -> HSlider:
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
	slider.focus_mode = Control.FOCUS_ALL
	slider.value = inverse_lerp(lo, hi, float(OmniSettings.get_value(key, def["default"]))) * 100.0
	var shown := Label.new()
	shown.custom_minimum_size.x = 48.0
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
	return b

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

## tint for a row's label while its control has focus: the look's accent color, lightened.
func _focus_tint() -> Color:
	var t := get_dialog_theme()
	return t.accent_color.lightened(0.35) if t != null else Color(1, 0.84, 0.45)

func _apply_title() -> void:
	if title_label != null:
		title_label.text = title
		title_label.visible = title != ""

func _on_dialog_theme(t: OmniDialogTheme) -> void:
	for b in [back_button, reset_button]:
		if b != null:
			t.style_option(b)
	for c in tabs.get_tabs() if tabs != null else []:
		t.style_option(c)
	for c: Control in _controls.values():
		if is_instance_valid(c) and c is OmniButton:
			t.style_option(c)
