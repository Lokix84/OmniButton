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
## (or Q / E) switch tabs, the triggers (or Z / C) switch the second row's tabs
## ([method set_sub_tabs]), confirm on an item jumps to its first action, cancel or [b]Back[/b] closes.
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
## a tab in the second row changed (a click, the triggers, or [method set_current_sub_tab]). gives its id.
signal sub_tab_changed(tab: StringName)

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
## on a tall screen (portrait) the list goes over the details in place of beside them.
@export var stack_when_tall := true
## stacked, the list's share of the height (the details get the rest).
@export_range(0.1, 0.9, 0.05) var stacked_list_share := 0.35:
	set(value):
		stacked_list_share = value
		if is_node_ready():
			_fit_shape()
## side by side, the list's share of the width. 0 keeps the width it has in the scene.
@export_range(0.0, 0.9, 0.05) var wide_list_share := 0.0:
	set(value):
		wide_list_share = value
		if is_node_ready():
			_fit_shape()
## on a phone held sideways, Back and the other footer buttons go up beside the title, so the list
## and the details get that row's height.
@export var phone_footer_on_top := false
## on a tall screen (a phone held upright), the tabs, the details, the actions and the footer
## buttons times this, for bigger text there. the list's items and the title go with the
## [OmniMenuStylizer]'s own tall_text_scale. keep it a whole number for a pixel font, or its pixels
## come out uneven sizes.
@export_range(1.0, 3.0, 0.25) var tall_text_scale := 1.0
## puts the tab rows on top of the details, in place of across the whole screen: for tabs that are
## pages of the picked item (a character's weapon and armor, say).
@export var tabs_over_details := false
## a tab row that would wrap onto more rows than this first takes its text down a quarter at a time
## on a tall screen (not under the wide screen's size), then stays one row you scroll sideways in
## place of (only where the tabs sit in a scroll area, like the stylized scene). 0 for no limit.
@export_range(0, 10) var max_tab_rows := 3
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

## the second tab row, under the first. made by the first [method set_sub_tabs], null till then.
var sub_tabs: OmniTabBar

var _tab_ids: Array[StringName] = []
var _sub_tab_ids: Array[StringName] = []
## a trigger that's held down, so holding it steps once.
var _trigger_held := false
## focus is on Back because there was nothing else to put it on ([method _get_default_focus]).
var _on_back_by_default := false
var _selected := &""
## what [method set_list_content] put in the list's place.
var _list_content: Control
var _quiet := false
## the list plate's size from the scene, for going back to side by side.
var _list_min := Vector2.ZERO
## the text scale the buttons and labels were last given (see [method text_scale]).
var _scaled_by := 1.0

const _RICH_SIZES: Array[StringName] = [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size", &"mono_font_size"]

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
	var list := _plate_of(items_box)
	if list != null:
		_list_min = list.custom_minimum_size
	if tabs_over_details:
		_move_tabs_to_details()
	get_viewport().size_changed.connect(_fit_shape)
	get_viewport().size_changed.connect(_lay_out_tabs, CONNECT_DEFERRED)
	_fit_shape()
	# the stylizer restyles the list when opening, put the picked item's mark back after
	opened.connect(_mark_current)
	tabs.tab_changed.connect(_on_tab_index)
	if not _has_items():
		_show_empty(true)
	clear_details()

## side by side on a wide screen, the list over the details on a tall one ([member stack_when_tall]).
## the title and info line stack too, and a long title wraps, so a big title font can't push the
## screen wider than a phone.
func _fit_shape() -> void:
	var tall_screen := root_control.size.y > root_control.size.x
	var header := title_label.get_parent() as BoxContainer if title_label != null else null
	if header != null:
		header.vertical = tall_screen
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if tall_screen else TextServer.AUTOWRAP_OFF
		_place_footer(header)
	var list := _plate_of(items_box)
	var details := _plate_of(details_box)
	var body := list.get_parent() as BoxContainer if list != null else null
	if body == null or details == null or details.get_parent() != body:
		return
	var tall := stack_when_tall and root_control.size.y > root_control.size.x
	body.vertical = tall
	list.custom_minimum_size = Vector2.ZERO if tall else _list_min
	for plate in [list, details]:
		plate.size_flags_vertical = Control.SIZE_EXPAND_FILL if tall else Control.SIZE_FILL
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL if tall or plate == details or wide_list_share > 0.0 else Control.SIZE_FILL
	var share := stacked_list_share if tall else wide_list_share
	list.size_flags_stretch_ratio = share if share > 0.0 else 1.0
	details.size_flags_stretch_ratio = 1.0 - share if share > 0.0 else 1.0
	if text_scale() != _scaled_by:
		_rescale()

## the footer at the end of the header row on a phone held sideways ([member phone_footer_on_top]),
## or back at the bottom.
func _place_footer(header: BoxContainer) -> void:
	var footer := back_button.get_parent() as Control
	if _footer_home == null:
		_footer_home = footer.get_parent()
		_footer_flags = footer.size_flags_horizontal
	var up := phone_footer_on_top and OmniLayout.screen() == "mobile"
	var home: Node = header if up else _footer_home
	if footer.get_parent() != home:
		# with its owner, or %Back couldn't be found any more
		var keep := back_button.owner
		footer.get_parent().remove_child(footer)
		home.add_child(footer)
		footer.owner = keep
		back_button.owner = keep
	# at the right end even with no info text to push it there
	var alone := info_label == null or not info_label.visible
	footer.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END if up and alone else _footer_flags

## where the footer is in the scene, and how it fills there.
var _footer_home: Node
var _footer_flags := Control.SIZE_FILL

## [member tall_text_scale] on a tall screen, the look's [method OmniDialogTheme.wide_text_scale] on a wide one. the catalog scales the labels and
## drop-downs in your details content itself, any sizes of your own (a row's widths, a picture) go by this.
func text_scale() -> float:
	if root_control == null or Engine.is_editor_hint():
		return 1.0
	if root_control.size.y > root_control.size.x:
		return tall_text_scale
	var t := get_dialog_theme()
	return t.wide_text_scale() if t != null else 1.0

## styles the buttons and labels again at the text scale the screen calls for now.
func _rescale() -> void:
	_scaled_by = text_scale()
	var t := get_dialog_theme()
	if t == null:
		return
	_on_dialog_theme(t)
	if actions_box != null:
		for b in actions_box.get_children():
			if b is OmniButton:
				b.custom_minimum_size.x = maxf(160.0, _longest_word_width(b.text, t))
		_fit_group(actions_box.get_children())

## moves the tab row to the top of the details' column ([member tabs_over_details]).
func _move_tabs_to_details() -> void:
	var plate := _plate_of(details_box)
	if plate == null:
		return
	var column: Node = details_box
	while column != null and column.get_parent() != plate:
		column = column.get_parent()
	if not column is VBoxContainer:
		return
	var row := _row_of(tabs)
	row.reparent(column, false)
	column.move_child(row, 0)

## the PanelContainer (plate) [param node] sits in, or null.
static func _plate_of(node: Node) -> PanelContainer:
	while node != null and not node is PanelContainer:
		node = node.get_parent()
	return node as PanelContainer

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
	_fill_tab_bar(tabs, _tab_ids, list, keep)

## id of the tab that's on, [code]&""[/code] with no tabs.
func get_current_tab() -> StringName:
	return _tab_ids[tabs.current_tab] if tabs != null and tabs.current_tab < _tab_ids.size() else &""

## switches to tab [param tab] (sends [signal tab_changed] if it changed).
func set_current_tab(tab: StringName) -> void:
	var index := _tab_ids.find(tab)
	if index >= 0 and index != tabs.current_tab:
		tabs.current_tab = index

## puts tab buttons for [param list] (like [method set_tabs] takes) in [param bar], their ids in
## [param ids], and turns on [param current] (the first one if it isn't there) without a signal.
func _fill_tab_bar(bar: OmniTabBar, ids: Array[StringName], list: Array, current: StringName) -> void:
	for c in bar.get_children():
		bar.remove_child(c)
		c.queue_free()
	ids.clear()
	var t := get_dialog_theme()
	for entry in list:
		var text := str(entry.get("text", entry.get("id", ""))) if entry is Dictionary else str(entry)
		var id := StringName(str(entry.get("id", text.to_snake_case())) if entry is Dictionary else text.to_snake_case())
		var b := _make_button(text, t)
		b.custom_minimum_size.x = _tab_width(text, t)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bar.add_child(b)
		if entry is Dictionary and entry.get("new", false):
			OmniBadge.mark(b, true, t)
		ids.append(id)
	_row_of(bar).visible = not ids.is_empty()
	_quiet = true
	bar.refresh()
	bar.current_tab = maxi(0, ids.find(current))
	_quiet = false
	bar.set_meta(&"_tab_scale", text_scale())
	_fit_group(bar.get_tabs())
	_lay_out_tabs.call_deferred()
	_show_current_tab(bar)

#region second tab row

## a second row of tabs under the first, for a second level (the tab picks a book, this row one of
## its chapters). each tab is like [method set_tabs] takes, and no tabs hides the row. turns on
## [param current] (the first tab if it isn't there) without sending [signal sub_tab_changed].
func set_sub_tabs(list: Array, current: StringName = &"") -> void:
	if sub_tabs == null:
		_add_sub_tab_row()
	_fill_tab_bar(sub_tabs, _sub_tab_ids, list, current)

## id of the second row's tab that's on, [code]&""[/code] with none.
func get_current_sub_tab() -> StringName:
	return _sub_tab_ids[sub_tabs.current_tab] if sub_tabs != null and sub_tabs.current_tab < _sub_tab_ids.size() else &""

## switches the second row to tab [param tab] (sends [signal sub_tab_changed] if it changed).
func set_current_sub_tab(tab: StringName) -> void:
	var index := _sub_tab_ids.find(tab)
	if index >= 0 and index != sub_tabs.current_tab:
		sub_tabs.current_tab = index

## a copy of the tab row (its scroll area too), right under it.
func _add_sub_tab_row() -> void:
	var above := _row_of(tabs)
	# without its signals: the catalog listens to the first row
	var row := above.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Control
	row.name = "SubTabScroll" if row is ScrollContainer else "SubTabs"
	above.add_sibling(row)
	sub_tabs = (row.get_child(0) if row is ScrollContainer else row) as OmniTabBar
	sub_tabs.name = "SubTabs"
	sub_tabs.unique_name_in_owner = false
	sub_tabs.tab_changed.connect(_on_sub_tab_index)

func _on_sub_tab_index(index: int) -> void:
	_show_current_tab(sub_tabs)
	if _quiet or index >= _sub_tab_ids.size():
		return
	_leave_actions()
	sub_tab_changed.emit(_sub_tab_ids[index])
#endregion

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
		if d.get("new", false):
			OmniBadge.mark(b, true, t)
		b.set_meta(&"_catalog_item", id)
		b.focus_entered.connect(_pick.bind(id))
		b.pressed.connect(press_item.bind(id))
		items_box.add_child(b)
		item_added.emit(b)
		ids.append(id)
	_show_empty(ids.is_empty())
	_keep_focus.call_deferred()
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

## a [Control] of your own in the list's place (a skill tree, a map, a grid of pictures), filling
## the list's plate; [code]null[/code] puts the list back. it stays till you change it, over any
## tab. pick things in it with [method pick_item], so the details' actions carry that id. a
## [code]get_default_focus()[/code] on it says what keyboard / controller focus starts on.
func set_list_content(content: Control) -> void:
	if _list_content == content:
		return
	if is_instance_valid(_list_content):
		_list_content.get_parent().remove_child(_list_content)
		_list_content.queue_free()
	_list_content = content
	var scroll := items_box.get_parent() as Control if items_box != null and items_box.get_parent() is ScrollContainer else items_box
	if content == null:
		_show_empty(not _has_items())
		return
	if empty_label != null:
		empty_label.visible = false
	scroll.visible = false
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.get_parent().add_child(content)
	scroll.get_parent().move_child(content, scroll.get_index())
	_keep_focus.call_deferred()

## the control [method set_list_content] put in the list's place, or [code]null[/code].
func get_list_content() -> Control:
	return _list_content if is_instance_valid(_list_content) else null

## picks [param item] without a list button for it, for what's picked in [method set_list_content]'s
## control (sends [signal item_selected] when it's a new pick).
func pick_item(item: StringName) -> void:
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

## puts a dot on a list item with something new, or takes it off ([OmniBadge]).
func mark_item(item: StringName, on: bool = true) -> void:
	OmniBadge.mark(get_item_button(item), on, get_dialog_theme())

## the same for a tab.
func mark_tab(tab: StringName, on: bool = true) -> void:
	_mark_tab_in(tabs, _tab_ids, tab, on)

## the same for a tab in the second row.
func mark_sub_tab(tab: StringName, on: bool = true) -> void:
	_mark_tab_in(sub_tabs, _sub_tab_ids, tab, on)

func _mark_tab_in(bar: OmniTabBar, ids: Array[StringName], tab: StringName, on: bool) -> void:
	var at := ids.find(tab)
	if bar != null and at >= 0:
		OmniBadge.mark(bar.get_tabs()[at], on, get_dialog_theme())

## the tabs' ids, in order.
func get_tab_ids() -> Array[StringName]:
	return _tab_ids.duplicate()

## the second row's.
func get_sub_tab_ids() -> Array[StringName]:
	return _sub_tab_ids.duplicate()

## the details on the right: [code]{"title", "text", "image", "stats", "content", "actions"}[/code],
## each optional. [code]content[/code] is a [Control] of your own that goes under the stats (pickers,
## a preview), freed when the details change. [code]text[/code] takes BBCode, [code]image[/code] is a texture or a path,
## [code]stats[/code] is a list of [code][label, value][/code] pairs (a [Color] third colors the value, like green for
## better), [code]actions[/code] a list
## of [code]{"id", "text", "disabled", "new"}[/code] (pressing one sends [signal action_pressed]).
func show_details(details: Dictionary) -> void:
	if details_title != null:
		details_title.text = str(details.get("title", ""))
		details_title.visible = details_title.text != ""
	if details_image != null:
		var img = details.get("image")
		if img is String:
			img = load(img) if img != "" else null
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
				name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var value_label := Label.new()
				value_label.text = str(pair[1])
				value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				if pair.size() > 2 and pair[2] is Color:
					value_label.add_theme_color_override(&"font_color", pair[2])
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
	# after the content's in, so its labels and drop-downs scale too
	_scale_texts()
	_set_actions(details.get("actions", []))

## empties the details and actions.
func clear_details() -> void:
	show_details({})

## the small text at the top right (money, materials). empty hides it.
func set_info(text: String) -> void:
	if info_label != null:
		info_label.text = text
		info_label.visible = text != ""
		if _footer_home != null:
			_place_footer(title_label.get_parent() as BoxContainer)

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
	# over the button's own fill, which a restyle puts on top of its children
	marker.z_index = 1
	b.add_child(marker)

## the marker icon on [param item]'s list button, or [code]null[/code].
func get_item_icon(item: StringName) -> Texture2D:
	var b := get_item_button(item)
	var marker := b.get_node_or_null("Marker") as TextureRect if b != null else null
	return marker.texture if marker != null else null

## extra buttons in the footer, before [b]Back[/b] (like "Training Ground"): a list of
## [code]{"id", "text", "disabled"}[/code] or plain text. pressing one sends [signal footer_pressed].
## call it again to change them (to turn one on once it can be used, say).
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
		b.custom_minimum_size.y = back_button.custom_minimum_size.y
		b.disabled = bool(d.get("disabled", false))
		b.set_meta(&"_catalog_footer", true)
		b.pressed.connect(func(): if is_top(): footer_pressed.emit(id))
		footer.add_child(b)
		footer.move_child(b, back_button.get_index())
	_fit_footer()
	_keep_focus.call_deferred()

## the footer buttons' widths. on a tall screen they share the row and a long one wraps onto two
## lines, or at [member tall_text_scale] they'd push the screen wider than a phone.
func _fit_footer() -> void:
	if back_button == null or Engine.is_editor_hint():
		return
	var t := get_dialog_theme()
	var tall := root_control != null and root_control.size.y > root_control.size.x and text_scale() != 1.0
	# back keeps the scene's width, but never narrower than its word (a wide font would wrap it)
	var back_min: float = back_button.get_meta(&"_scene_min_x", back_button.custom_minimum_size.x)
	back_button.set_meta(&"_scene_min_x", back_min)
	back_button.custom_minimum_size.x = maxf(back_min, _longest_word_width(back_button.text, t))
	var extras := back_button.get_parent().get_children().filter(func(c): return c is OmniButton and c.has_meta(&"_catalog_footer") and not c.is_queued_for_deletion())
	for b: OmniButton in extras:
		b.custom_minimum_size.x = _longest_word_width(b.text, t) if tall else maxf(160.0, _tab_width(b.text, t))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if tall else Control.SIZE_SHRINK_BEGIN
		if tall:
			b.label_autowrap = TextServer.AUTOWRAP_WORD_SMART
	# all of them wider than the screen leaves (a wide font on a phone) would push the whole screen
	# wider than the phone: they all give up the same share, and their text goes down with them
	var row := back_button.get_parent() as BoxContainer
	var buttons: Array = row.get_children().filter(func(c): return c is OmniButton and c.visible and not c.is_queued_for_deletion())
	var gaps := row.get_theme_constant(&"separation") * maxi(0, buttons.size() - 1)
	var want := 0.0
	for b: OmniButton in buttons:
		want += b.custom_minimum_size.x
	var squeeze := clampf((_footer_room() - gaps) / want, 0.0, 1.0) if want > 0.0 and _footer_room() > 0.0 else 1.0
	if squeeze < 1.0:
		for b: OmniButton in buttons:
			b.custom_minimum_size.x = floorf(b.custom_minimum_size.x * squeeze)
	if t != null and is_inside_tree() and ((tall and not extras.is_empty()) or squeeze < 1.0):
		var group: Array[Control] = []
		group.assign(buttons)
		t.fit_option_group(group, text_scale() * squeeze)

## how wide the footer row can be: the screen less the panel's and the content's sides.
func _footer_room() -> float:
	if root_control == null or panel == null or content == null:
		return 0.0
	var room := root_control.size.x - panel.offset_left + panel.offset_right
	var box := panel.get_theme_stylebox(&"panel")
	if box != null:
		room -= box.get_minimum_size().x
	return room - content.get_theme_constant(&"margin_left") - content.get_theme_constant(&"margin_right")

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
		# wide enough for its longest word, so wrapping never splits a word
		b.custom_minimum_size.x = maxf(160.0, _longest_word_width(text, t))
		b.disabled = bool(d.get("disabled", false))
		b.pressed.connect(func(): if is_top(): action_pressed.emit(id, _selected))
		actions_box.add_child(b)
		if d.get("new", false):
			OmniBadge.mark(b, true, t)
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

## how wide an option button has to be for the longest word in [param text] (0 with no look).
func _longest_word_width(text: String, t: OmniDialogTheme) -> float:
	if t == null:
		return 0.0
	var widest := 0.0
	for word in text.split(" ", false):
		widest = maxf(widest, t.option_width(word, 0.0) * text_scale() + 56.0)
	return widest

## wide enough for [param text] at the look's button text size (times [param scale], the screen's
## text scale when left out), 150 at least.
func _tab_width(text: String, t: OmniDialogTheme, scale := -1.0) -> float:
	if scale < 0.0:
		scale = text_scale()
	if t == null:
		return maxf(150.0, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x * scale + 56.0)
	return maxf(150.0, t.option_width(text, 0.0) * scale + 56.0)

## how wide the tabs' room was when they were last laid out.
var _tab_room := 0.0

## the tabs in [param bar] sized for their text at [param scale], and their text fitted to that.
func _size_tabs(bar: OmniTabBar, t: OmniDialogTheme, scale: float) -> void:
	_set_tab_widths(bar, t, scale)
	bar.set_meta(&"_tab_scale", scale)
	_fit_group(bar.get_tabs(), scale)

## just the widths, for trying a scale out.
func _set_tab_widths(bar: OmniTabBar, t: OmniDialogTheme, scale: float) -> void:
	for b in bar.get_tabs():
		# lay_out_rows keeps the width from before it wrapped a tab, which would undo this one
		b.remove_meta(&"_full_width")
		b.custom_minimum_size.x = _tab_width(b.text, t, scale)

## confirm on [param item], like pressing its list button (sends [signal item_pressed]): it's picked, and
## focus goes over to its first action. for what's in [method set_list_content]'s control.
func press_item(item: StringName) -> void:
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
	_show_current_tab(tabs)
	if _quiet or index >= _tab_ids.size():
		return
	_leave_actions()
	tab_changed.emit(_tab_ids[index])

## more tabs than fit across go in rows (see [method OmniTabBar.lay_out_rows]) in place of running
## past the edge. they stretch all the way across, even in one row.
func _lay_out_tabs() -> void:
	if not is_inside_tree():
		return
	var around: Control = _row_of(tabs).get_parent() as Control if tabs != null else null
	if around != null and not around.resized.is_connected(_on_tab_room_resized):
		around.resized.connect(_on_tab_room_resized)
	_tab_room = around.size.x if around != null else 0.0
	for bar: OmniTabBar in [tabs, sub_tabs]:
		var row := _row_of(bar) if bar != null else null
		if row != null and row.visible:
			# the rows always fit, so nothing scrolls: no clipping, or a leaning tab's corner gets cut off
			row.clip_contents = false
			var room := (row.get_parent() as Control).size.x
			var rows := bar.lay_out_rows(room, true)
			# too many rows on a tall screen: the text steps down a quarter at a time (not under the
			# wide screen's) till they fit, before giving up and scrolling
			var t := get_dialog_theme()
			var scale := text_scale()
			if t != null and max_tab_rows > 0:
				_set_tab_widths(bar, t, scale)
				rows = bar.lay_out_rows(room, true)
				while rows > max_tab_rows and scale > 1.0:
					scale = maxf(1.0, scale - 0.25)
					_set_tab_widths(bar, t, scale)
					rows = bar.lay_out_rows(room, true)
				if scale != float(bar.get_meta(&"_tab_scale", text_scale())):
					bar.set_meta(&"_tab_scale", scale)
					_fit_group(bar.get_tabs(), scale)
			if max_tab_rows > 0 and rows > max_tab_rows and row is ScrollContainer:
				# too many rows push the screen taller than it is, so one row that scrolls
				bar.lay_out_rows(0.0)
				row.clip_contents = true
				_show_current_tab(bar)

## the tabs get laid out before the menu has its real width when it's just opening, so again after.
func _on_tab_room_resized() -> void:
	if not is_equal_approx((_row_of(tabs).get_parent() as Control).size.x, _tab_room):
		_lay_out_tabs.call_deferred()

## the tab row [param bar], or the scroll area around it when there are more tabs than fit (the
## stylized scene).
static func _row_of(bar: OmniTabBar) -> Control:
	return bar.get_parent() as ScrollContainer if bar.get_parent() is ScrollContainer else bar

## scrolls a long tab row so the tab that's on is in view.
func _show_current_tab(bar: OmniTabBar) -> void:
	# after the row has laid out its new tabs
	if is_inside_tree():
		await get_tree().process_frame
	if not is_instance_valid(bar):
		return
	var row := bar.get_parent() as ScrollContainer
	var list := bar.get_tabs()
	if row != null and bar.current_tab < list.size():
		row.ensure_control_visible(list[bar.current_tab])

func _unhandled_input(event: InputEvent) -> void:
	if is_top() and _sub_tab_ids.size() > 1:
		var sub_step := 0
		if event is InputEventKey and event.pressed and not event.echo:
			sub_step = -1 if event.keycode == KEY_Z else (1 if event.keycode == KEY_C else 0)
		elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			if event.axis_value < 0.3:
				_trigger_held = false
			elif event.axis_value > 0.6 and not _trigger_held:
				_trigger_held = true
				sub_step = -1 if event.axis == JOY_AXIS_TRIGGER_LEFT else 1
		if sub_step != 0:
			# through the setter, so it's like a click
			sub_tabs.current_tab = wrapi(sub_tabs.current_tab + sub_step, 0, _sub_tab_ids.size())
			get_viewport().set_input_as_handled()
			return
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

## the focused button went away in a rebuild (a tab change from the shoulder buttons): focus goes
## to the default one, or keyboard and controller would be left with nothing. same when it was only
## on Back because the last tab was empty.
func _keep_focus() -> void:
	if not is_inside_tree() or not is_top():
		return
	var on := get_viewport().gui_get_focus_owner()
	if on == null or (on == back_button and _on_back_by_default):
		refresh_focus()

## a tab change takes focus off the details' actions, so it doesn't land on the new tab's
## ([method _keep_focus] puts it on the list).
func _leave_actions() -> void:
	var on := get_viewport().gui_get_focus_owner()
	if on != null and actions_box.is_ancestor_of(on):
		on.release_focus()
		_keep_focus.call_deferred()

func _get_default_focus() -> Control:
	_on_back_by_default = false
	var content := get_list_content()
	if content != null and content.has_method(&"get_default_focus"):
		var c: Control = content.call(&"get_default_focus")
		if c != null:
			return c
	var b := get_item_button(_selected)
	if b != null and not b.disabled:
		return b
	for c in get_stylized_items():
		if not c.disabled:
			return c
	_on_back_by_default = true
	return back_button

func _has_items() -> bool:
	return items_box != null and items_box.get_child_count() > 0

func _show_empty(empty: bool) -> void:
	if get_list_content() != null:
		return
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
		_scale_option(b, t)
	return b

## the look's option text sizes and height on [param b], times [method text_scale].
func _scale_option(b: OmniButton, t: OmniDialogTheme) -> void:
	var scale := text_scale()
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, touch_height())
	if scale == 1.0:
		return
	b.max_font_size = roundi(t.option_max_font_size * scale)
	b.min_font_size = roundi(mini(t.option_min_font_size, t.option_max_font_size) * scale)
	b.custom_minimum_size.y = maxf(roundf(t.option_height * scale), touch_height())

## every label, rich text and plain button (a drop-down and its list, say) on the screen times
## [method text_scale] (not the option buttons, the look styles those, or the title, the stylizer sizes it). [param recapture]: the look changed, so the
## sizes they're scaled from get read again.
func _scale_texts(recapture := false) -> void:
	if root_control != null and not Engine.is_editor_hint():
		_scale_texts_in(root_control, text_scale(), recapture)
		_fit_stat_words()

## the stats wrap between words, never in one: a name gets its whole width up to a bit under half
## the stats' width (past that it wraps), and a value at least its longest word, so a long name
## can't squeeze its value until the value breaks mid-word (a wide font on a phone).
func _fit_stat_words() -> void:
	if details_stats == null:
		return
	if not details_stats.resized.is_connected(_fit_stat_words):
		details_stats.resized.connect(_fit_stat_words)
	var cap := details_stats.size.x * 0.45 if details_stats.size.x > 0.0 else INF
	var kids := details_stats.get_children()
	for i in kids.size():
		var label := kids[i] as Label
		if label == null:
			continue
		var font: Font = label.get_theme_font(&"font")
		var size: int = label.get_theme_font_size(&"font_size")
		var widest := 0.0
		for word in label.text.split(" ", false):
			widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		var want := ceilf(widest)
		if i % 2 == 0:
			# a name: all of it when that fits under the cap
			want = maxf(want, minf(ceilf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x), cap))
		if absf(label.custom_minimum_size.x - want) > 0.5:
			label.custom_minimum_size.x = want

func _scale_texts_in(node: Node, scale: float, recapture: bool) -> void:
	for c in node.get_children():
		if c is OmniButton or c == title_label:
			continue
		if c is Label or c is Button:
			_scale_size(c, &"font_size", scale, recapture)
			if c is OptionButton:
				# the drop-down's list is a window of its own, not one of its children
				_scale_size((c as OptionButton).get_popup(), &"font_size", scale, recapture)
		elif c is RichTextLabel:
			for size_name in _RICH_SIZES:
				_scale_size(c, size_name, scale, recapture)
		_scale_texts_in(c, scale, recapture)

## [param c]'s [param size_name] font size times [param scale], over the size it had before any
## scaling (kept in a meta, with whether it was an override, to put it back at 1).
static func _scale_size(c: Object, size_name: StringName, scale: float, recapture: bool) -> void:
	var key := StringName("_omni_base_" + size_name)
	if recapture and c.has_meta(key):
		_put_back(c, size_name, c.get_meta(key))
		c.remove_meta(key)
	if not c.has_meta(key):
		c.set_meta(key, [c.get_theme_font_size(size_name), c.has_theme_font_size_override(size_name)])
	var base: Array = c.get_meta(key)
	if scale == 1.0:
		_put_back(c, size_name, base)
	else:
		c.add_theme_font_size_override(size_name, roundi(base[0] * scale))

static func _put_back(c: Object, size_name: StringName, base: Array) -> void:
	if base[1]:
		c.add_theme_font_size_override(size_name, base[0])
	else:
		c.remove_theme_font_size_override(size_name)

## one font size per group of buttons, like a popup's.
func _fit_group(nodes: Array, scale := -1.0) -> void:
	var t := get_dialog_theme()
	if t == null or not is_inside_tree():
		return
	var group: Array[Control] = []
	for n in nodes:
		if n is Control and not n.is_queued_for_deletion():
			group.append(n)
	if not group.is_empty():
		t.fit_option_group(group, text_scale() if scale < 0.0 else scale)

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
	for bar: OmniTabBar in [tabs, sub_tabs]:
		if bar != null:
			buttons.append_array(bar.get_tabs())
	if actions_box != null:
		buttons.append_array(actions_box.get_children())
	if not _stylized() and items_box != null:
		buttons.append_array(items_box.get_children())
	for b in buttons:
		if b is OmniButton:
			t.style_option(b)
			_scale_option(b, t)
	# another look's text is another size
	for bar: OmniTabBar in [tabs, sub_tabs]:
		if bar != null:
			_size_tabs(bar, t, text_scale())
	_lay_out_tabs.call_deferred()
	_scale_texts(true)
	_fit_footer()
