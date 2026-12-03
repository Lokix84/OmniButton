@tool
class_name OmniCatalogMenu
extends OmniOverlay
## a full screen "browse and do something" screen: a title, a row of tabs, a list of items on the
## left and the picked item's details with action buttons on the right. for shops, crafting,
## bestiaries, quest boards, inventories.
##
## it doesn't know what the items are. you feed it: [method set_tabs], [method set_items],
## [method show_details], [method set_info] (or all at once with [method configure], which takes
## the same thing as a JSON file), and react to its signals:
## [codeblock]
## var shop: OmniCatalogMenu = $Shop
## shop.set_tabs(["Buy", "Sell"])
## shop.set_items([{"id": "potion", "text": "Potion  -  20"}, {"id": "ether", "text": "Ether  -  50"}])
## shop.item_selected.connect(func(item):
##     shop.show_details({"title": "Potion", "text": "Heals 50 HP.", "stats": [["Price", 20], ["Owned", 3]],
##         "actions": [{"id": "buy", "text": "Buy"}]}))
## shop.action_pressed.connect(func(action, item): print(action, " ", item))
## shop.open()
## [/codeblock]
## controls: up / down move through the list, right goes over to the actions, the shoulder buttons
## (or Q / E) switch tabs, confirm on an item jumps to its first action, cancel or [b]Back[/b] closes.
## for screens with levels (pick an act, then its episodes), turn [member OmniOverlay.close_on_cancel]
## off and handle [signal OmniOverlay.canceled]: Back and cancel then send it without closing.

## the tab changed (a click, the shoulder buttons, or [method set_current_tab]). gives its id.
signal tab_changed(tab: StringName)
## an item got picked (moved onto or clicked). show its details here with [method show_details].
signal item_selected(item: StringName)
## an item got confirmed (clicked or the accept button on it).
signal item_pressed(item: StringName)
## an action button in the details got pressed, for [param item].
signal action_pressed(action: StringName, item: StringName)
## a list button got made (the stylized version styles it from this).
signal item_added(button: OmniButton)
## a footer button from [method set_footer_buttons] got pressed.
signal footer_pressed(button: StringName)

## big text at the top. empty hides it.
@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_apply_title()
## shown in place of the list when there are no items.
@export_multiline var empty_text: String = "Nothing here yet.":
	set(value):
		empty_text = value
		if is_node_ready() and empty_label != null:
			empty_label.text = value
## a picture behind the screen, like the location you're in. the look's background goes over it at
## [member background_dim].
@export var background: Texture2D:
	set(value):
		background = value
		if is_node_ready():
			_apply_background()
## how much of the look's background covers [member background] (0 shows the picture as it is).
@export_range(0.0, 1.0, 0.01) var background_dim: float = 0.55:
	set(value):
		background_dim = value
		if is_node_ready():
			_apply_background()
## button scene for the tabs, list items and actions (the look styles it).
@export var option_button_scene: PackedScene = preload("res://addons/omni_button/prebuilt/dialog/parts/omni_option_button.tscn")

@onready var title_label: Label = get_node_or_null("%Title")
## small text at the top right, like the player's money.
@onready var info_label: Label = get_node_or_null("%Info")
@onready var tabs: OmniTabBar = %Tabs
## the list buttons go in here.
@onready var items_box: Container = %Items
@onready var empty_label: Label = get_node_or_null("%Empty")
@onready var art: TextureRect = get_node_or_null("%Art")
@onready var bands: OmniMenuBands = get_node_or_null("%Bands")
@onready var details_box: Control = get_node_or_null("%Details")
@onready var details_title: Label = get_node_or_null("%DetailTitle")
@onready var details_image: TextureRect = get_node_or_null("%DetailImage")
@onready var details_text: RichTextLabel = get_node_or_null("%DetailText")
@onready var details_stats: GridContainer = get_node_or_null("%DetailStats")
@onready var actions_box: Container = %Actions
@onready var back_button: OmniButton = %Back

var _tab_ids: Array[StringName] = []
var _selected := &""
var _quiet := false

func _ready() -> void:
	super()
	_apply_title()
	_apply_background()
	if empty_label != null:
		empty_label.text = empty_text
	if Engine.is_editor_hint():
		return
	back_button.cancel_button = true
	back_button.pressed.connect(func(): if is_top(): cancel())
	# the stylizer restyles the list when opening, put the picked item's mark back after
	opened.connect(_mark_current)
	tabs.tab_changed.connect(_on_tab_index)
	if not _has_items():
		_show_empty(true)
	clear_details()

#region feeding it

## takes everything at once: [code]{"title", "tabs", "items", "info", "empty_text", "background"}[/code],
## each one optional. [code]background[/code] can be a texture or a path. a JSON file with the same
## keys works through [method configure_from_file].
func configure(data: Dictionary) -> void:
	if data.has("title"):
		title = str(data["title"])
	if data.has("empty_text"):
		empty_text = str(data["empty_text"])
	if data.has("background"):
		var bg = data["background"]
		background = bg if bg is Texture2D else (load(str(bg)) as Texture2D if str(bg) != "" else null)
	if data.has("info"):
		set_info(str(data["info"]))
	if data.get("tabs") is Array:
		set_tabs(data["tabs"])
	if data.get("items") is Array:
		set_items(data["items"])

## [method configure] from a JSON file. gives back false if it couldn't be read.
func configure_from_file(path: String) -> bool:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not parsed is Dictionary:
		push_error("OmniCatalogMenu: couldn't read '%s' as a JSON object." % path)
		return false
	configure(parsed)
	return true

## the tab row. each tab is a String (its id is the text in snake case) or
## [code]{"id", "text"}[/code]. no tabs hides the row. keeps the current tab if it's still there.
func set_tabs(list: Array) -> void:
	var keep := get_current_tab()
	for c in tabs.get_children():
		tabs.remove_child(c)
		c.queue_free()
	_tab_ids.clear()
	var t := get_dialog_theme()
	for entry in list:
		var text := str(entry.get("text", entry.get("id", ""))) if entry is Dictionary else str(entry)
		var id := StringName(str(entry.get("id", text.to_snake_case())) if entry is Dictionary else text.to_snake_case())
		var b := _make_button(text, t)
		b.custom_minimum_size.x = _tab_width(text, t)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tabs.add_child(b)
		_tab_ids.append(id)
	_tab_row().visible = not _tab_ids.is_empty()
	_quiet = true
	tabs.refresh()
	tabs.current_tab = maxi(0, _tab_ids.find(keep))
	_quiet = false
	_fit_group(tabs.get_children())
	_show_current_tab()

## id of the tab that's on, [code]&""[/code] with no tabs.
func get_current_tab() -> StringName:
	return _tab_ids[tabs.current_tab] if tabs != null and tabs.current_tab < _tab_ids.size() else &""

## switches to tab [param tab] (sends [signal tab_changed] if it changed).
func set_current_tab(tab: StringName) -> void:
	var index := _tab_ids.find(tab)
	if index >= 0 and index != tabs.current_tab:
		tabs.current_tab = index

## the list. each item is [code]{"id", "text", "disabled", "icon"}[/code] ([code]icon[/code] is a
## small marker at the right end, a texture or a path) (a String works too, its id is
## the text in snake case). disabled items are greyed out but can still be picked, so you can show
## why (too expensive, not unlocked yet). keeps the picked item if it's still there, otherwise picks the first
## one (sending [signal item_selected]). no items shows [member empty_text] and clears the details.
func set_items(list: Array) -> void:
	for c in items_box.get_children():
		items_box.remove_child(c)
		c.queue_free()
	var t := get_dialog_theme()
	var ids: Array[StringName] = []
	for entry in list:
		var d: Dictionary = entry if entry is Dictionary else {"text": str(entry)}
		var text := str(d.get("text", d.get("id", "")))
		var id := StringName(str(d.get("id", text.to_snake_case())))
		var b := _make_button(text, t if not _stylized() else null)
		b.size_flags_horizontal = Control.SIZE_FILL
		b.disabled = bool(d.get("disabled", false))
		var icon = d.get("icon")
		if icon is String and icon != "":
			icon = load(icon)
		if icon is Texture2D:
			_add_marker(b, icon)
		b.set_meta(&"_catalog_item", id)
		b.focus_entered.connect(_pick.bind(id))
		b.pressed.connect(_on_item_pressed.bind(id))
		items_box.add_child(b)
		item_added.emit(b)
		ids.append(id)
	_show_empty(ids.is_empty())
	if ids.is_empty():
		_selected = &""
		clear_details()
		return
	if not _stylized():
		_fit_group(items_box.get_children())
	var keep := _selected if ids.has(_selected) else ids[0]
	_selected = &""
	select_item(keep)
	_mark_current()

## the picked item's id, [code]&""[/code] if there isn't one.
func get_selected_item() -> StringName:
	return _selected

## picks item [param item] (sends [signal item_selected]). [param focus] also moves focus to it.
func select_item(item: StringName, focus: bool = false) -> void:
	var b := get_item_button(item)
	if b == null:
		return
	if focus and is_open():
		b.grab_focus()
	_pick(item)

## the list button for [param item], or [code]null[/code].
func get_item_button(item: StringName) -> OmniButton:
	for c in items_box.get_children():
		if c is OmniButton and c.get_meta(&"_catalog_item", &"") == item:
			return c
	return null

## changes one item's text or disabled state without rebuilding the list.
func update_item(item: StringName, text: String, disabled: bool = false) -> void:
	var b := get_item_button(item)
	if b != null:
		b.text = text
		b.disabled = disabled

## the details on the right: [code]{"title", "text", "image", "stats", "content", "actions"}[/code],
## each optional. [code]content[/code] is a [Control] of your own that goes under the stats (pickers,
## a preview), freed when the details change. [code]text[/code] takes BBCode, [code]image[/code] is a texture or a path,
## [code]stats[/code] is a list of [code][label, value][/code] pairs, [code]actions[/code] a list
## of [code]{"id", "text", "disabled"}[/code] (pressing one sends [signal action_pressed]).
func show_details(details: Dictionary) -> void:
	if details_title != null:
		details_title.text = str(details.get("title", ""))
		details_title.visible = details_title.text != ""
	if details_image != null:
		var img = details.get("image")
		if img is String and img != "":
			img = load(img)
		details_image.texture = img as Texture2D
		details_image.visible = details_image.texture != null
	if details_text != null:
		details_text.text = str(details.get("text", ""))
		details_text.visible = details_text.text != ""
	if details_stats != null:
		for c in details_stats.get_children():
			details_stats.remove_child(c)
			c.queue_free()
		for pair in details.get("stats", []):
			if pair is Array and pair.size() >= 2:
				var name_label := Label.new()
				name_label.text = str(pair[0])
				name_label.modulate.a = 0.7
				var value_label := Label.new()
				value_label.text = str(pair[1])
				value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				details_stats.add_child(name_label)
				details_stats.add_child(value_label)
		details_stats.visible = details_stats.get_child_count() > 0
	if details_box != null:
		for c in details_box.get_children():
			if c.has_meta(&"_catalog_content"):
				details_box.remove_child(c)
				c.queue_free()
		var content = details.get("content")
		if content is Control:
			content.set_meta(&"_catalog_content", true)
			details_box.add_child(content)
	_set_actions(details.get("actions", []))

## empties the details and actions.
func clear_details() -> void:
	show_details({})

## the small text at the top right (money, materials). empty hides it.
func set_info(text: String) -> void:
	if info_label != null:
		info_label.text = text
		info_label.visible = text != ""

## a small icon at the right end of a list button (done, new, locked...).
func _add_marker(b: OmniButton, icon: Texture2D) -> void:
	var marker := TextureRect.new()
	marker.name = "Marker"
	marker.texture = icon
	marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	marker.offset_left = -40
	marker.offset_right = -12
	marker.offset_top = -14
	marker.offset_bottom = 14
	b.add_child(marker)

## the marker icon on [param item]'s list button, or [code]null[/code].
func get_item_icon(item: StringName) -> Texture2D:
	var b := get_item_button(item)
	var marker := b.get_node_or_null("Marker") as TextureRect if b != null else null
	return marker.texture if marker != null else null

## extra buttons in the footer, before [b]Back[/b] (like "Training Ground"): a list of
## [code]{"id", "text"}[/code] or plain text. pressing one sends [signal footer_pressed].
func set_footer_buttons(list: Array) -> void:
	var footer := back_button.get_parent()
	for c in footer.get_children():
		if c.has_meta(&"_catalog_footer"):
			footer.remove_child(c)
			c.queue_free()
	var t := get_dialog_theme()
	for entry in list:
		var d: Dictionary = entry if entry is Dictionary else {"text": str(entry)}
		var text := str(d.get("text", d.get("id", "")))
		var id := StringName(str(d.get("id", text.to_snake_case())))
		var b := _make_button(text, t)
		b.custom_minimum_size = Vector2(maxf(160.0, _tab_width(text, t)), back_button.custom_minimum_size.y)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.set_meta(&"_catalog_footer", true)
		b.pressed.connect(func(): if is_top(): footer_pressed.emit(id))
		footer.add_child(b)
		footer.move_child(b, back_button.get_index())

## the list buttons, for [OmniMenuStylizer].
func get_stylized_items() -> Array[OmniButton]:
	var out: Array[OmniButton] = []
	if items_box != null:
		for c in items_box.get_children():
			if c is OmniButton and not c.is_queued_for_deletion():
				out.append(c)
	return out

#endregion

func _set_actions(list: Array) -> void:
	# an action pressed with the keyboard / controller keeps focus when the actions get rebuilt
	var focused := -1
	var owner_now := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for c in actions_box.get_children():
		if c == owner_now:
			focused = c.get_index()
		actions_box.remove_child(c)
		c.queue_free()
	var t := get_dialog_theme()
	for entry in list:
		var d: Dictionary = entry if entry is Dictionary else {"text": str(entry)}
		var text := str(d.get("text", d.get("id", "")))
		var id := StringName(str(d.get("id", text.to_snake_case())))
		var b := _make_button(text, t)
		b.custom_minimum_size.x = 160.0
		b.disabled = bool(d.get("disabled", false))
		b.pressed.connect(func(): if is_top(): action_pressed.emit(id, _selected))
		actions_box.add_child(b)
	actions_box.visible = actions_box.get_child_count() > 0
	_fit_group(actions_box.get_children())
	if focused >= 0 and actions_box.get_child_count() > 0:
		(actions_box.get_child(mini(focused, actions_box.get_child_count() - 1)) as Control).grab_focus()
	elif focused >= 0:
		var b := get_item_button(_selected)
		if b != null:
			b.grab_focus()

func _pick(item: StringName) -> void:
	if item == _selected:
		return
	_selected = item
	_mark_current()
	item_selected.emit(item)

## keeps a dim highlight on the picked item while focus is somewhere else (tabs, actions), so you
## can see what the details are about. with a look that draws the items as buttons, the picked one
## gets the pressed box (like the picked tab) and the rest keep the normal one.
func _mark_current() -> void:
	if not _stylized():
		return
	var t := get_dialog_theme()
	if t != null and t.menu_items_like_buttons:
		for b in get_stylized_items():
			var box := t.option_pressed if b.get_meta(&"_catalog_item", &"") == _selected else t.option_normal
			if b.panel_style_box != box:
				b.panel_style_box = box
		return
	for b in get_stylized_items():
		if b.get_meta(&"_catalog_item", &"") == _selected and b.panel_focus_style_box is StyleBoxFlat:
			var dim := b.panel_focus_style_box.duplicate() as StyleBoxFlat
			dim.bg_color.a *= 0.35
			dim.shadow_color.a = 0.0
			b.panel_style_box = dim
		elif not b.panel_style_box is StyleBoxEmpty:
			b.panel_style_box = StyleBoxEmpty.new()

## wide enough for [param text] at the look's button text size, 150 at least.
func _tab_width(text: String, t: OmniDialogTheme) -> float:
	if t == null:
		return maxf(150.0, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 56.0)
	return maxf(150.0, t.option_width(text))

func _on_item_pressed(item: StringName) -> void:
	if not is_top():
		return
	_pick(item)
	item_pressed.emit(item)
	# confirm on an item goes over to what you can do with it.
	for c in actions_box.get_children():
		if c is OmniButton and c.visible and not c.disabled:
			c.grab_focus.call_deferred()
			return

func _on_tab_index(index: int) -> void:
	_show_current_tab()
	if _quiet or index >= _tab_ids.size():
		return
	tab_changed.emit(_tab_ids[index])

## the tab row, or the scroll area around it when there are more tabs than fit (the stylized scene).
func _tab_row() -> Control:
	return tabs.get_parent() as ScrollContainer if tabs.get_parent() is ScrollContainer else tabs

## scrolls a long tab row so the tab that's on is in view.
func _show_current_tab() -> void:
	# after the row has laid out its new tabs
	if is_inside_tree():
		await get_tree().process_frame
	var row := tabs.get_parent() as ScrollContainer
	var list := tabs.get_tabs()
	if row != null and tabs.current_tab < list.size():
		row.ensure_control_visible(list[tabs.current_tab])

func _unhandled_input(event: InputEvent) -> void:
	if is_top() and _tab_ids.size() > 1 and event.is_pressed() and not event.is_echo():
		var step := 0
		if event is InputEventJoypadButton:
			step = -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else 0)
		elif event is InputEventKey:
			step = -1 if event.keycode == KEY_Q else (1 if event.keycode == KEY_E else 0)
		if step != 0:
			tabs.current_tab = wrapi(tabs.current_tab + step, 0, _tab_ids.size())
			get_viewport().set_input_as_handled()
			return
	super(event)

func _get_default_focus() -> Control:
	var b := get_item_button(_selected)
	if b != null and not b.disabled:
		return b
	for c in get_stylized_items():
		if not c.disabled:
			return c
	return back_button

func _has_items() -> bool:
	return items_box != null and items_box.get_child_count() > 0

func _show_empty(empty: bool) -> void:
	if empty_label != null:
		empty_label.visible = empty
	# the list's scroll area steps aside so the message sits in the middle.
	if items_box != null and items_box.get_parent() is ScrollContainer:
		items_box.get_parent().visible = not empty

## true when an [OmniMenuStylizer] styles the list (the stylized scene).
func _stylized() -> bool:
	for c in get_children():
		if c is OmniMenuStylizer:
			return true
	return false

func _make_button(text: String, t: OmniDialogTheme) -> OmniButton:
	var b: OmniButton = option_button_scene.instantiate()
	b.text = text
	if t != null:
		t.style_option(b)
	return b

## one font size per group of buttons, like a popup's.
func _fit_group(nodes: Array) -> void:
	var t := get_dialog_theme()
	if t == null or not is_inside_tree():
		return
	var group: Array[Control] = []
	for n in nodes:
		if n is Control and not n.is_queued_for_deletion():
			group.append(n)
	if not group.is_empty():
		t.fit_option_group(group)

func _apply_title() -> void:
	if title_label != null:
		title_label.text = title
		title_label.visible = title != ""

func _apply_background() -> void:
	if art != null:
		art.texture = background
		art.visible = background != null
	if bands != null:
		bands.background_opacity = background_dim if background != null else 1.0

func _on_dialog_theme(t: OmniDialogTheme) -> void:
	var buttons: Array = back_button.get_parent().get_children() if back_button != null else []
	if tabs != null:
		buttons.append_array(tabs.get_children())
	if actions_box != null:
		buttons.append_array(actions_box.get_children())
	if not _stylized() and items_box != null:
		buttons.append_array(items_box.get_children())
	for b in buttons:
		if b is OmniButton:
			t.style_option(b)
