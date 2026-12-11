@tool
extends RefCounted
class_name OmniButtonText
## label text, bbcode handling and the font size hand-off to the label (godot 4.8's resize_font_to_fit).
## static, every function takes the button as the first argument (_o).

const BBCODE_KNOWN_TAGS := {
	"b": true,
	"i": true,
	"u": true,
	"s": true,
	"code": true,
	"url": true,
	"color": true,
	"center": true,
	"left": true,
	"right": true,
	"p": true,
	"br": true,
	"wave": true,
	"rainbow": true,
	"tornado": true,
	"pulse": true,
	"shake": true,
	"fade": true,
	"font": true,
	"img": true,
	"table": true,
	"cell": true,
	"ol": true,
	"ul": true,
	"li": true,
	"indent": true,
	"quote": true
}
const BBCODE_BREAK_TAGS := {
	"br": true,
	"p": true
}

static func set_label_text(_o: OmniButton) -> void:
	if _o._label_type == _o.LabelKind.NONE:
		for node in [_o._label, _o._rich_label]:
			if node != null and is_instance_valid(node):
				var parent: Node = node.get_parent()
				if parent != null and is_instance_valid(parent):
					parent.remove_child(node)
				node.queue_free()
		_o._label = null
		_o._rich_label = null
		return
	var display_text := _o._text
	if _o._tw_active:
		# how far the reveal got lives in visible_characters (set again below), not in the string.
		display_text = _o._typewriter.display_text
	# get rid of both if it's empty, unless a selected label or a typewriter that's coming needs one.
	# a RichTextLabel with no text yet keeps its node, so does any label during a typewriter reveal.
	# (the typewriter's text fields are only filled while _tw_active is true.)
	if display_text == "":
		var need_label := _o._tw_active or (_o._label_type == _o.LabelKind.RICH_TEXT_LABEL)
		if not need_label:
			if _o._label != null and is_instance_valid(_o._label):
				var p1 := _o._label.get_parent(); if p1 != null and is_instance_valid(p1): p1.remove_child(_o._label)
				_o._label.queue_free(); _o._label = null
			if _o._rich_label != null and is_instance_valid(_o._rich_label):
				var p2 := _o._rich_label.get_parent(); if p2 != null and is_instance_valid(p2): p2.remove_child(_o._rich_label)
				_o._rich_label.queue_free(); _o._rich_label = null
			return
	# make one based on label_type.
	if _o._label_type == _o.LabelKind.LABEL:
		if _o._rich_label != null and is_instance_valid(_o._rich_label):
			var pr := _o._rich_label.get_parent(); if pr != null and is_instance_valid(pr): pr.remove_child(_o._rich_label)
			_o._rich_label.queue_free(); _o._rich_label = null
		if _o._label == null or not is_instance_valid(_o._label):
			_o._label = Label.new(); _o._label.name = "Label"; OmniButtonVisuals.managed_add_child(_o, _o._label)
	elif _o._label_type == _o.LabelKind.RICH_TEXT_LABEL:
		if _o._label != null and is_instance_valid(_o._label):
			var pl := _o._label.get_parent(); if pl != null and is_instance_valid(pl): pl.remove_child(_o._label)
			_o._label.queue_free(); _o._label = null
		if _o._rich_label == null or not is_instance_valid(_o._rich_label):
			_o._rich_label = RichTextLabel.new(); _o._rich_label.name = "RichLabel"; OmniButtonVisuals.managed_add_child(_o, _o._rich_label)
	# set it up once here (new label or old one), layout_content() would just do it again.
	if _o._label != null and is_instance_valid(_o._label): OmniButtonVisuals.configure_label(_o, _o._label)
	if _o._rich_label != null and is_instance_valid(_o._rich_label): OmniButtonVisuals.configure_rich_label(_o, _o._rich_label)
	# text goes on after configure so a new RichTextLabel parses it once with the right bbcode setting.
	if _o._label != null and is_instance_valid(_o._label): _o._label.text = display_text
	if _o._rich_label != null and is_instance_valid(_o._rich_label): _o._rich_label.text = display_text
	var shown := _o._typewriter.visible_chars if _o._tw_active else -1
	if _o._label != null and is_instance_valid(_o._label): _o._label.visible_characters = shown
	if _o._rich_label != null and is_instance_valid(_o._rich_label): _o._rich_label.visible_characters = shown

## the label picks its own font size: resize_font_to_fit (godot 4.8) takes the biggest size between
## min_font_size and max_font_size that fits, and refits by itself when the text or its size changes.
## fixed_font_size turns that off and uses that one size. with auto size off the theme's size is used.
## the label's rect is the padded area made smaller by text_fit_padding (see label_insets), so the
## room it fits into is the same as it always was.
static func fit_label_text(_o: OmniButton) -> void:
	if _o._label != null and is_instance_valid(_o._label):
		place_label(_o, _o._label)
		apply_fit(_o, _o._label, _PLAIN_SIZE_KEYS)
	if _o._rich_label != null and is_instance_valid(_o._rich_label):
		place_label(_o, _o._rich_label)
		apply_fit(_o, _o._rich_label, _RICH_SIZE_KEYS)

## puts the label in from the button's edges by [method label_insets] (it's anchored to the full rect).
static func place_label(_o: OmniButton, node: Control) -> void:
	var ep := label_insets(_o)
	node.offset_left = ep.x
	node.offset_top = ep.y
	node.offset_right = - ep.z
	node.offset_bottom = - ep.w

const _PLAIN_SIZE_KEYS: Array[StringName] = [&"font_size"]
const _RICH_SIZE_KEYS: Array[StringName] = [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size", &"mono_font_size"]

## sets a Label or RichTextLabel up to size its text the way the button's settings say. every write
## is skipped when it's already right: a theme override write reshapes the text even when it's the same.
static func apply_fit(_o: OmniButton, node: Control, size_keys: Array[StringName]) -> void:
	var auto := _o.fixed_font_size <= 0 and _o.enable_text_auto_size
	if bool(node.get(&"resize_font_to_fit")) != auto:
		node.set(&"resize_font_to_fit", auto)
	if auto:
		if int(node.get(&"minimum_font_size")) != _o.min_font_size:
			node.set(&"minimum_font_size", _o.min_font_size)
		if int(node.get(&"maximum_font_size")) != _o.max_font_size:
			node.set(&"maximum_font_size", _o.max_font_size)
	for key in size_keys:
		if _o.fixed_font_size > 0:
			if not node.has_theme_font_size_override(key) or node.get_theme_font_size(key) != _o.fixed_font_size:
				node.add_theme_font_size_override(key, _o.fixed_font_size)
		elif node.has_theme_font_size_override(key):
			node.remove_theme_font_size_override(key)

## the font size the text is showing at: the label's own pick while it sizes itself. it's worked out
## when the label lays out, so read it a frame after the text or size changed. 0 with no label.
static func fitted_font_size(_o: OmniButton) -> int:
	if _o._rich_label != null and is_instance_valid(_o._rich_label):
		return _o._rich_label.get_rendered_font_size()
	if _o._label != null and is_instance_valid(_o._label):
		return _o._label.get_rendered_font_size()
	return 0

static func get_effective_label_padding(_o: OmniButton) -> Vector4:
	var lr := max(0.0, _o.label_padding.x)
	var tb := max(0.0, _o.label_padding.y)
	var left: float = lr + max(0.0, _o.label_additional_padding_left)
	var right: float = lr + max(0.0, _o.label_additional_padding_right)
	var top: float = tb + max(0.0, _o.label_additional_padding_top)
	var bottom: float = tb + max(0.0, _o.label_additional_padding_bottom)
	return Vector4(left, top, right, bottom)

## how far in from each edge the label sits: the padding, plus half the text_fit_padding on each side
## (left, top, right, bottom), plus the icon and its gap on its side when it's beside the text.
static func label_insets(_o: OmniButton) -> Vector4:
	var ep := get_effective_label_padding(_o)
	var hx: float = max(0.0, _o.text_fit_padding.x) * 0.5
	var hy: float = max(0.0, _o.text_fit_padding.y) * 0.5
	var insets := Vector4(ep.x + hx, ep.y + hy, ep.z + hx, ep.w + hy)
	if OmniButtonVisuals.icon_beside(_o):
		var room := OmniButtonVisuals.icon_side(_o) + _o.icon_spacing
		match _o.icon_placement:
			OmniButton.IconPlacement.LEFT: insets.x += room
			OmniButton.IconPlacement.RIGHT: insets.z += room
			OmniButton.IconPlacement.ABOVE: insets.y += room
			OmniButton.IconPlacement.BELOW: insets.w += room
	return insets


static func strip_bbcode(_o: OmniButton, src: String) -> String:
	if src == null or src == "":
		return ""
	var out := ""
	var i := 0
	while i < src.length():
		var ch := src[i]
		if ch == "[":
			var closing := src.find("]", i + 1)
			if closing != -1:
				var inner := src.substr(i + 1, closing - i - 1).strip_edges()
				if inner != "":
					var tag_name := inner
					var eq := tag_name.find("=")
					if eq != -1:
						tag_name = tag_name.substr(0, eq)
					tag_name = tag_name.strip_edges()
					if tag_name.begins_with("/"):
						tag_name = tag_name.substr(1, tag_name.length() - 1).strip_edges()
					var normalized := tag_name.to_lower()
					if BBCODE_KNOWN_TAGS.has(normalized):
						if BBCODE_BREAK_TAGS.has(normalized):
							out += " "
						i = closing + 1
						continue
			# not a tag we know or the closing bracket is missing, leave it as plain text
		out += ch
		i += 1
	return out
