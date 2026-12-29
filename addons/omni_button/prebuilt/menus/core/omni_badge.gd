@tool
class_name OmniBadge
extends Control
## the small dot that says there's something new on a button. it sits just before the text (in the
## corner when there's no room or an icon's there), sized to the font, in the look's [member OmniDialogTheme.marker_color].
## [code]OmniBadge.mark(button)[/code] puts one on any [OmniButton], [code]OmniBadge.mark(button, false)[/code]
## takes it off. [method OmniMenu.mark_item] and the catalog's [code]"new"[/code] do it by id.

const NODE_NAME := "NewBadge"

## the dot. [method mark] takes it from the look.
var color := Color(1.0, 0.8, 0.25):
	set(v): color = v; queue_redraw()


static func mark(button: OmniButton, on := true, look: OmniDialogTheme = null) -> void:
	if button == null:
		return
	var badge := button.get_node_or_null(NODE_NAME) as OmniBadge
	if not on:
		if badge != null:
			button.remove_child(badge)
			badge.queue_free()
		return
	if badge == null:
		badge = OmniBadge.new()
		badge.name = NODE_NAME
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.set_anchors_preset(Control.PRESET_FULL_RECT)
		# over the button's own fill, which a restyle puts on top of its children
		badge.z_index = OmniButtonVisuals.Z_LABEL
		button.add_child(badge)
	if look != null:
		badge.color = look.marker_color


static func is_marked(button: OmniButton) -> bool:
	return button != null and button.has_node(NODE_NAME)


## where the dot was last drawn, x y and its radius.
var _drawn := Vector3.ZERO

## the text gets fitted after the button's laid out, so the dot follows it.
func _process(_delta: float) -> void:
	if _spot() != _drawn:
		queue_redraw()


func _draw() -> void:
	_drawn = _spot()
	var at := Vector2(_drawn.x, _drawn.y)
	# a dark rim, so it shows on a light highlight too
	draw_circle(at, _drawn.z + 1.5, Color(0, 0, 0, 0.75), true, -1.0, true)
	draw_circle(at, _drawn.z, color, true, -1.0, true)


func _spot() -> Vector3:
	var b := get_parent() as OmniButton
	if b == null:
		return Vector3.ZERO
	var font_size := OmniButtonText.fitted_font_size(b)
	var r := clampf(font_size * 0.17, 2.5, 7.0)
	if b.text.is_empty():
		# only a picture: its top right corner
		r = clampf(size.y * 0.1, 3.5, 7.0)
		return Vector3(size.x - r - 8.0, r + 4.0, r)
	if b.icon_texture != null and b.icon_placement == OmniButton.IconPlacement.LEFT:
		return Vector3(r + 3.0, r + 3.0, r)
	var pad := OmniButtonText.label_insets(b)
	var left := pad.x
	var room := maxf(0.0, size.x - pad.x - pad.z)
	var words := 0.0
	if b._label != null and font_size > 0:
		for line in b._label.text.split("\n"):
			words = maxf(words, b._label.get_theme_font(&"font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	words = minf(words, room)
	match b.label_horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER: left += (room - words) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT: left += room - words
	left -= r * 2.4
	return Vector3(left, size.y / 2.0, r) if left >= r + 2.0 else Vector3(r + 3.0, r + 3.0, r)
