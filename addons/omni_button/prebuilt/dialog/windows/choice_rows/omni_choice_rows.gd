@tool
@icon("res://addons/omni_button/prebuilt/dialog/core/icons/popup.svg")
extends OmniOverlay
class_name OmniChoiceRows
## a window of rows, each a picture and a name with its own choices, where you pick one in every
## row and then Confirm: a level up for each character, a reward for each player, a card per slot.
##
## on a wide screen a row's choices sit beside its picture and name and share the width. on a tall
## one (portrait) they stack under it. more rows than fit scroll. every choice shares one text size,
## long text wraps, and a choice that still doesn't fit gets taller. Confirm only works once every
## row has a pick. you can await it, it returns the picks once it's closed.
## [codeblock]
## var picks: Array = await $ChoiceRows.choose_each("Level Up!", [
##     {"image": dawn_face, "text": "Dawn\nLv 2", "choices": [{"title": "+HP", "text": "+8% max HP.", "icon": heart}, "Heal 35%"]},
##     {"image": finren_face, "text": "Finren\nLv 3", "choices": ["+Damage", "+Speed"]}])
## # picks: the one picked in each row, like [1, 0]. empty if it got canceled.
## [/codeblock]
## a choice with [code]"info"[/code] gets a small "i" in a circle: rest the mouse on it, tap it, or press I
## (Y on a gamepad) on the choice, and a box tells you more without picking it. any tap or key closes it.[br]
## it can't be canceled unless you turn [member OmniOverlay.close_on_cancel] on.

## Confirm got pressed: the index picked in each row, in the rows' order.
signal confirmed(picks: Array)
signal _answered(picks: Array)

## room between a choice's icon and the button's edge, and its text, at 1x.
const ICON_GAP := 8.0
## the info mark's circle, a share of [member icon_size].
const INFO_SHARE := 0.6
## the info box's width: this share of the room, up to this much at 1x.
const INFO_WIDTH_SHARE := 0.85
const INFO_WIDTH := 420.0
## what opens the info on the focused choice: this input action when the game has it, or these.
const INFO_ACTION := &"menu_info"
const INFO_KEY := KEY_I
const INFO_BUTTON := JOY_BUTTON_Y

@export_group("Content")
## title above the rows. empty hides it.
@export var title: String = "Pick one each"
## the confirm button's text.
@export var confirm_text: String = "Confirm"
@export_group("Layout")
## room left between the window and the screen's edges, in the window's own units.
@export var edge: float = 32.0
## how big a row's picture is.
@export var image_size: int = 64
## how wide the name next to the picture is. a longer name wraps.
@export var name_width: float = 150.0
## how big a choice's icon is, on its left with the text past it.
@export var icon_size: int = 32
## once a row has a pick, its other choices fade to this.
@export_range(0.0, 1.0, 0.05) var unpicked_alpha: float = 0.6
## on a tall screen (a phone held upright), the text times this, for bigger text there: the title,
## the names, the choices and Confirm, with the pictures and the name's width growing to match. keep
## it a whole number for a pixel font, or its pixels come out uneven sizes.
@export_range(1.0, 3.0, 0.25) var tall_text_scale: float = 1.0

## [{"buttons", "picked"}] for the rows showing.
var _rows: Array = []
var _confirm: OmniButton
## the rows go in here. it scrolls when they're taller than the screen.
var _scroll: ScrollContainer
var _waiting := false
var _confirming := false
## the box with a choice's info, and what catches the next tap to close it. null when it's closed.
var _info_box: PanelContainer
var _info_catcher: Control


## shows [param rows] under [param title_text] and returns the index picked in each row once it's
## confirmed (empty if it got canceled). each row is [code]{"image", "text", "choices"}[/code]:
## [code]image[/code] a texture or a path (optional), [code]text[/code] the name next to it, and
## [code]choices[/code] a list of Strings or [code]{"title", "text", "icon", "info"}[/code] (the title on top,
## the text under it, and the icon, a texture or a path, on the left, and more about it for the info mark; each one optional).
func choose_each(title_text: String, rows: Array) -> Array:
	title = title_text
	_build(rows)
	_waiting = true
	open()
	_fit_height()
	var picks: Array = await _answered
	return picks


## the index picked in each row so far (-1 where there's none yet).
func get_picks() -> Array:
	return _rows.map(func(r): return int(r["picked"]))


## picks choice [param choice] in row [param row], like clicking it.
func pick(row: int, choice: int) -> void:
	if row < 0 or row >= _rows.size() or choice < 0 or choice >= (_rows[row]["buttons"] as Array).size():
		return
	_rows[row]["picked"] = choice
	_refresh()


## presses Confirm, if every row has a pick.
func confirm() -> void:
	if _confirming or _rows.is_empty() or _rows.any(func(r): return int(r["picked"]) < 0):
		return
	var picks := get_picks()
	_confirming = true
	await close()
	_confirming = false
	_waiting = false
	confirmed.emit(picks)
	_answered.emit(picks)


func _on_close() -> void:
	hide_info()
	# closed some other way (cancel): nothing picked
	if _waiting and not _confirming:
		_waiting = false
		_answered.emit.call_deferred([])


func _build(rows: Array) -> void:
	hide_info()
	var t := get_dialog_theme()
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	_rows.clear()
	var room := get_room()
	var tall := room.y > room.x
	var scale := _text_scale()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	content.add_child(column)
	if not title.is_empty():
		var heading := Label.new()
		heading.text = title
		heading.theme_type_variation = &"OmniDialogTitle"
		# a tall slanted panel's top corner sits well in from the content's edge, so a title on the
		# left looks like it hangs off it: in the middle there
		if tall:
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(heading)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	# room at the sides for slanted choices, or the scroll cuts their corners off (see _fit_height)
	var lean_room := MarginContainer.new()
	lean_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(lean_room)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	lean_room.add_child(list)
	for row in rows:
		list.add_child(_make_row(row if row is Dictionary else {}, t, tall))
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)
	_confirm = _make_button(confirm_text, t)
	_confirm.custom_minimum_size.x = 200 * scale
	_confirm.pressed.connect(confirm)
	footer.add_child(_confirm)
	_refresh()
	apply_dialog_theme()
	_scale_labels()
	# the whole width (less the edges) so the choices have room to spread out. a slanted panel draws
	# past its box by half its lean at the most it could be tall, so that much less
	var box := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	var lean := absf(box.skew.x) * (room.y - edge * 2.0) * 0.5 if box != null else 0.0
	panel.custom_minimum_size.x = room.x - (edge + lean) * 2.0


## a row: picture and name, then its choices. [param tall]: the choices stack under the name
## instead of sitting next to it.
func _make_row(row: Dictionary, t: OmniDialogTheme, tall: bool) -> Control:
	var box := BoxContainer.new()
	box.vertical = tall
	box.add_theme_constant_override("separation", 8 if tall else 12)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(head)
	var image: Variant = row.get("image")
	if image is String and not (image as String).is_empty():
		image = load(image)
	if image is Texture2D:
		var face := TextureRect.new()
		face.texture = image
		face.custom_minimum_size = Vector2(image_size, image_size) * _text_scale()
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(face)
	var who := Label.new()
	who.text = str(row.get("text", ""))
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.custom_minimum_size.x = name_width * _text_scale()
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(who)
	var data := {"buttons": [], "picked": -1}
	var index := _rows.size()
	var choices: Array = row.get("choices", [])
	for i in choices.size():
		var c: Variant = choices[i]
		var text := str(c)
		if c is Dictionary:
			var heading := str(c.get("title", ""))
			var body := str(c.get("text", ""))
			text = heading + ("\n" if not heading.is_empty() and not body.is_empty() else "") + body
		var b := _make_button(text, t)
		if c is Dictionary:
			_add_icon(b, c.get("icon"))
			_add_info(b, str(c.get("title", "")), str(c.get("info", "")))
		# the choices share what's left of the width and wrap their text to it
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(pick.bind(index, i))
		box.add_child(b)
		data["buttons"].append(b)
	_rows.append(data)
	return box


func _make_button(text: String, t: OmniDialogTheme) -> OmniButton:
	var b: OmniButton = preload("res://addons/omni_button/prebuilt/dialog/parts/omni_option_button.tscn").instantiate()
	b.text = text
	if t != null:
		t.style_option(b)
		_scale_option(b, t)
	return b


## [param icon] (a texture or a path) on [param b]'s left, middle high, its text moved over past it.
## nothing for no icon.
func _add_icon(b: OmniButton, icon: Variant) -> void:
	if icon is String and not (icon as String).is_empty():
		icon = load(icon)
	if not icon is Texture2D:
		return
	var side := roundf(icon_size * _text_scale())
	var gap := roundf(ICON_GAP * _text_scale())
	var rect := TextureRect.new()
	rect.name = "ChoiceIcon"
	rect.texture = icon
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.anchor_top = 0.5
	rect.anchor_bottom = 0.5
	rect.offset_left = gap
	rect.offset_right = gap + side
	rect.offset_top = -side * 0.5
	rect.offset_bottom = side * 0.5
	b.add_child(rect)
	b.managed_draw_on_top = false
	b.label_additional_padding_left = side + gap
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, side + gap)


## the "i" on [param b]'s right for [param info], nothing for no info.
func _add_info(b: OmniButton, heading: String, info: String) -> void:
	if info.is_empty():
		return
	var side := roundf(icon_size * INFO_SHARE * _text_scale())
	var gap := roundf(ICON_GAP * _text_scale())
	var mark := OmniInfoMark.new()
	mark.name = "InfoMark"
	mark.mark_size = side
	# over the button's own fill, which a restyle puts on top of its children
	mark.z_index = OmniButtonVisuals.Z_LABEL
	# the whole end of the button takes the tap, the circle is just its middle
	mark.anchor_left = 1.0
	mark.anchor_right = 1.0
	mark.anchor_bottom = 1.0
	mark.offset_left = -(side + gap * 2.0)
	b.add_child(mark)
	b.label_additional_padding_right = side + gap
	b.set_meta(&"info", [heading, info])
	mark.asked.connect(show_info.bind(b, true))
	mark.hovered.connect(func(on: bool):
		if on:
			show_info(b, false)
		elif _info_catcher == null:
			hide_info())


## on a tall screen, where a choice's text has little width, the marks go up beside the titles so
## the text gets all of it, when every title leaves them the room.
func _tuck_marks() -> void:
	var room := get_room()
	if room.y <= room.x:
		return
	var gap := roundf(ICON_GAP * _text_scale() * 0.5)
	var marked := _all_buttons().filter(func(b): return b.has_node(^"InfoMark"))
	for b: OmniButton in marked:
		var side := (b.get_node(^"InfoMark") as OmniInfoMark).mark_size
		var font := b.label_font if b.label_font != null else b.get_theme_font(&"font", &"Label")
		var words := font.get_string_size(str(b.get_meta(&"info")[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, b.max_font_size).x
		if (b.size.x - b.label_additional_padding_left - words) * 0.5 < side + gap * 2.0:
			return
	for b: OmniButton in marked:
		b.label_additional_padding_right = 0.0
		(b.get_node(^"InfoMark") as OmniInfoMark).corner = gap


## shows [param b]'s info in a box over it (under it with no room). [param stays]: until the next tap or
## key, instead of until the mouse leaves its mark.
func show_info(b: OmniButton, stays: bool) -> void:
	hide_info()
	if not b.has_meta(&"info"):
		return
	var info: Array = b.get_meta(&"info")
	var scale := _text_scale()
	var room := root_control.size
	if stays:
		_info_catcher = Control.new()
		_info_catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
		_info_catcher.z_index = 19
		_info_catcher.gui_input.connect(func(event: InputEvent):
			if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
				hide_info.call_deferred())
		root_control.add_child(_info_catcher)
	var box := PanelContainer.new()
	_info_box = box
	box.name = "InfoBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# over the choices, whose parts have z indexes of their own
	box.z_index = 20
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lines)
	var width := minf(room.x * INFO_WIDTH_SHARE, INFO_WIDTH * scale)
	for i in info.size():
		if str(info[i]).is_empty():
			continue
		var label := Label.new()
		label.text = info[i]
		if i == 0:
			label.theme_type_variation = &"OmniDialogTitle"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(label)
	root_control.add_child(box)
	# a see-through look would mix its text with the choices behind it
	var fill := box.get_theme_stylebox(&"panel").duplicate() as StyleBox
	if fill is StyleBoxFlat:
		fill.bg_color.a = 1.0
		box.add_theme_stylebox_override(&"panel", fill)
	for label in lines.get_children():
		label.custom_minimum_size.x = width - box.get_theme_stylebox(&"panel").get_minimum_size().x
		if scale != 1.0:
			label.add_theme_font_size_override(&"font_size", roundi(label.get_theme_font_size(&"font_size") * scale))
	# the wrapped text knows its height a frame later
	box.modulate.a = 0.0
	await get_tree().process_frame
	if box != _info_box or not is_instance_valid(b):
		return
	box.reset_size()
	var over := root_control.get_global_transform().affine_inverse() * b.get_global_rect()
	var at := Vector2(over.get_center().x - box.size.x * 0.5, over.position.y - box.size.y - ICON_GAP)
	if at.y < 0.0:
		at.y = over.end.y + ICON_GAP
	box.position = at.clamp(Vector2.ZERO, (room - box.size).max(Vector2.ZERO)).round()
	box.modulate.a = 1.0


func hide_info() -> void:
	for node: Control in [_info_box, _info_catcher]:
		if is_instance_valid(node):
			node.queue_free()
	_info_box = null
	_info_catcher = null


## I (or Y) opens the focused choice's info, and any key closes it again.
func _input(event: InputEvent) -> void:
	if not is_top() or not (event is InputEventKey or event is InputEventJoypadButton) or not event.pressed or event.is_echo():
		return
	if _info_box != null:
		hide_info()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(INFO_ACTION) if InputMap.has_action(INFO_ACTION) else (event is InputEventKey and event.keycode == INFO_KEY) or (event is InputEventJoypadButton and event.button_index == INFO_BUTTON):
		var b := get_viewport().gui_get_focus_owner() as OmniButton
		if b != null and _all_buttons().has(b) and b.has_meta(&"info"):
			show_info(b, true)
			get_viewport().set_input_as_handled()


## [member tall_text_scale] on a tall screen, the look's [method OmniDialogTheme.wide_text_scale] on a wide one.
func _text_scale() -> float:
	var room := get_room()
	if room.y > room.x:
		return tall_text_scale
	var t := get_dialog_theme()
	return t.wide_text_scale() if t != null else 1.0


## the look's option text sizes and height on [param b], times [method _text_scale].
func _scale_option(b: OmniButton, t: OmniDialogTheme) -> void:
	var scale := _text_scale()
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, touch_height())
	if scale == 1.0:
		return
	b.max_font_size = roundi(t.option_max_font_size * scale)
	b.min_font_size = roundi(mini(t.option_min_font_size, t.option_max_font_size) * scale)
	b.custom_minimum_size.y = maxf(roundf(t.option_height * scale), touch_height())


## whether [param node] is part of an OmniButton (its own text, which the look sizes).
func _in_button(node: Node) -> bool:
	while node != null and node != content:
		if node is OmniButton:
			return true
		node = node.get_parent()
	return false


## the title and the names times [method _text_scale], over the size the look gives them.
func _scale_labels() -> void:
	var scale := _text_scale()
	for label in content.find_children("*", "Label", true, false):
		if _in_button(label):
			continue
		label.remove_theme_font_size_override(&"font_size")
		if scale != 1.0:
			label.add_theme_font_size_override(&"font_size", roundi(label.get_theme_font_size(&"font_size") * scale))


## one text size for every choice and taller ones where the text needs it, then the rows get as much
## of the screen's height as they need, and scroll past that.
func _fit_height() -> void:
	var scroll := _scroll
	var list := scroll.get_child(0) as MarginContainer
	var t := get_dialog_theme()
	if t != null:
		var choices := _all_buttons()
		await t.fit_option_group(choices, _text_scale())
		if scroll != _scroll or not is_instance_valid(scroll):
			return
		# slanted choices stick out further the taller they are, so the side room goes in once they've
		# grown, then they fit again, a little narrower
		t.leave_lean_room(list, _tallest(choices))
		_tuck_marks()
		await t.fit_option_group(choices, _text_scale())
		if scroll != _scroll or not is_instance_valid(scroll):
			return
		t.leave_lean_room(list, _tallest(choices))
	# everything in the window but the rows: title, footer, the panel's own borders
	var rest := panel.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, get_room().y - edge * 2.0 - rest)


func _all_buttons() -> Array[Control]:
	var out: Array[Control] = []
	for r in _rows:
		out.append_array(r["buttons"])
	return out


static func _tallest(buttons: Array[Control]) -> float:
	var most := 0.0
	for b in buttons:
		if is_instance_valid(b):
			most = maxf(most, b.size.y)
	return most


## the picked one in each row stays lit, the others fade, and Confirm opens once every row has one.
func _refresh() -> void:
	var t := get_dialog_theme()
	var all_picked := not _rows.is_empty()
	for r in _rows:
		all_picked = all_picked and int(r["picked"]) >= 0
		for i in (r["buttons"] as Array).size():
			var b: OmniButton = r["buttons"][i]
			var on := int(r["picked"]) == i
			if t != null:
				b.panel_style_box = t.option_pressed if on else t.option_normal
			b.modulate.a = 1.0 if on or int(r["picked"]) < 0 else unpicked_alpha
	if _confirm != null:
		_confirm.disabled = not all_picked


func _on_dialog_theme(t: OmniDialogTheme) -> void:
	for b in _all_buttons():
		t.style_option(b)
		_scale_option(b, t)
		var mark := b.get_node_or_null(^"InfoMark") as OmniInfoMark
		if mark != null:
			mark.color = t.option_text_color
	if _confirm != null:
		t.style_option(_confirm)
		_scale_option(_confirm, t)
	_scale_labels()
	_refresh()
