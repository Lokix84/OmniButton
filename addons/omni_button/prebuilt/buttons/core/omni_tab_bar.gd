@tool
class_name OmniTabBar
extends HBoxContainer
## a row of [OmniButton] tabs where only one is on at a time. for tabs, category filters and
## "pick one" choices.
##
## every [OmniButton] child is a tab, in order (duplicate a tab to add one). ones inside a container
## child count too, so the tabs can sit in rows (a VBoxContainer of HBoxContainers) on a narrow screen:
## [method lay_out_rows] does that for you. the tab that's on uses
## the button's pressed style. point [member pages] at a container and only the child matching the
## current tab's index shows, so a tab bar and its pages don't need any code.

## the current tab changed (a click, a key press, or setting [member current_tab]).
signal tab_changed(index: int)

## index of the tab that's on.
@export var current_tab := 0:
	set(value):
		current_tab = value
		if is_node_ready():
			_apply(true)
## optional. a container whose children are the pages, only the one at [member current_tab] shows.
@export var pages: Control

func _ready() -> void:
	refresh()
	if not child_order_changed.is_connected(_on_children_changed):
		child_order_changed.connect(_on_children_changed)

## the tabs, in order.
func get_tabs() -> Array[OmniButton]:
	var tabs: Array[OmniButton] = []
	_collect_tabs(self, tabs)
	return tabs

## puts the tabs in as few rows as fit [param room] wide, about as many in each, stretched so every
## row goes all the way across (the bar fills its parent's width while it's in rows). all in one
## row when they fit (or [param room] is 0), stretched across too with [param fill]. call it again
## when the room changes. gives back how many rows there are. a tab wider than [param room] by itself
## gets that wide and wraps its words, so it stays inside.
func lay_out_rows(room: float, fill := false) -> int:
	var buttons := get_tabs()
	var rows_box := get_node_or_null(^"Rows")
	if rows_box != null:
		for b in buttons:
			b.reparent(self, false)
		remove_child(rows_box)
		rows_box.queue_free()
	# back to how they were, before stretching them again
	for b in buttons:
		b.size_flags_horizontal = b.get_meta(&"_row_flags", b.size_flags_horizontal)
		b.remove_meta(&"_row_flags")
	size_flags_horizontal = get_meta(&"_bar_flags", size_flags_horizontal)
	remove_meta(&"_bar_flags")
	# a tab too wide for the room by itself (a long name on a narrow screen) wraps in place of
	# running past the edge
	for b in buttons:
		var full: float = b.get_meta(&"_full_width", b.custom_minimum_size.x)
		var wrap: TextServer.AutowrapMode = b.get_meta(&"_wrap", b.label_autowrap)
		b.remove_meta(&"_full_width")
		b.remove_meta(&"_wrap")
		b.custom_minimum_size.x = full
		b.label_autowrap = wrap
		if room > 0.0 and full > room:
			b.set_meta(&"_full_width", full)
			b.set_meta(&"_wrap", wrap)
			b.custom_minimum_size.x = room
			b.label_autowrap = TextServer.AUTOWRAP_WORD_SMART
	var gap := float(get_theme_constant(&"separation"))
	var per := buttons.size()
	while room > 0.0 and per > 1 and _widest_row(buttons, per, gap) > room:
		per -= 1
	var rows := ceili(float(buttons.size()) / maxi(1, per))
	if rows > 1:
		# the same count in each row, as near as it goes
		per = ceili(float(buttons.size()) / rows)
		rows_box = VBoxContainer.new()
		rows_box.name = "Rows"
		rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows_box.add_theme_constant_override("separation", int(gap))
		add_child(rows_box)
		var row: HBoxContainer
		for i in buttons.size():
			if i % per == 0:
				row = HBoxContainer.new()
				row.add_theme_constant_override("separation", int(gap))
				rows_box.add_child(row)
			buttons[i].reparent(row, false)
	if rows > 1 or fill:
		# stretched across, so the rows line up
		set_meta(&"_bar_flags", size_flags_horizontal)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for b in buttons:
			b.set_meta(&"_row_flags", b.size_flags_horizontal)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh()
	return maxi(1, rows)

## the widest row [param buttons] make, [param per] in a row.
static func _widest_row(buttons: Array[OmniButton], per: int, gap: float) -> float:
	var widest := 0.0
	var width := 0.0
	for i in buttons.size():
		if i % per == 0:
			width = 0.0
		width += buttons[i].get_combined_minimum_size().x + (gap if i % per > 0 else 0.0)
		widest = maxf(widest, width)
	return widest

func _collect_tabs(node: Node, into: Array[OmniButton]) -> void:
	for child in node.get_children():
		if child is OmniButton:
			into.append(child)
		elif child is Container:
			_collect_tabs(child, into)

## rereads the tabs if you added or removed some from code. it already does this when the children change.
func refresh() -> void:
	var tabs := get_tabs()
	for i in tabs.size():
		var tab := tabs[i]
		tab.interaction_mode = OmniButton.InteractionMode.TOGGLE_ON_PRESS
		tab.enable_toggle_actions = true
		for c in tab.toggled.get_connections():
			if c["callable"].get_object() == self:
				tab.toggled.disconnect(c["callable"])
		tab.toggled.connect(_on_tab_toggled.bind(i))
	_apply(false)

func _on_children_changed() -> void:
	if is_inside_tree():
		refresh.call_deferred()

func _on_tab_toggled(on: bool, index: int) -> void:
	if on and index != current_tab:
		current_tab = index
	else:
		# pressing the tab that's already on keeps it on.
		_apply(false)

func _apply(notify: bool) -> void:
	var tabs := get_tabs()
	if tabs.is_empty():
		return
	var index := clampi(current_tab, 0, tabs.size() - 1)
	for i in tabs.size():
		if tabs[i].is_toggled != (i == index):
			tabs[i].is_toggled = i == index
	if pages != null:
		var page_index := 0
		for child in pages.get_children():
			if child is CanvasItem:
				child.visible = page_index == index
				page_index += 1
	if notify and not Engine.is_editor_hint():
		tab_changed.emit(index)
