@tool
class_name OmniMenuBands
extends Control
## the angled background behind the stylized menus. bold slanted bands with a thin accent stripe,
## drawn in code so they stay sharp at any size. [member progress] sweeps them in (0 is off screen
## to the left, 1 is in place), and [OmniMenuStylizer] animates it when the menu opens and closes.

enum Shape {
	FULL, ## covers the whole screen: a solid background with slanted bands across it (title, options).
	SPLIT, ## a slanted plate over the left side of the screen, the rest stays see through (pause).
}

@export var shape: Shape = Shape.FULL:
	set(value):
		shape = value
		queue_redraw()
@export var background_color := Color(0.05, 0.06, 0.09):
	set(value):
		background_color = value
		queue_redraw()
@export var band_color := Color(0.11, 0.15, 0.25):
	set(value):
		band_color = value
		queue_redraw()
@export var accent_color := Color(0.36, 0.55, 0.9):
	set(value):
		accent_color = value
		queue_redraw()
## draws the bands and their accent stripe. off leaves just the background (FULL) or the plate
## (SPLIT). [OmniMenuStylizer] sets it from the look's [member OmniDialogTheme.show_menu_bands].
@export var show_bands := true:
	set(value):
		show_bands = value
		queue_redraw()
## stands the bands and the SPLIT plate upright instead of slanted. [OmniMenuStylizer] sets it
## from the look's [member OmniDialogTheme.straight_menus].
@export var straight := false:
	set(value):
		straight = value
		queue_redraw()
## how much of the solid background (FULL shape) gets drawn. turn it down to let a picture behind
## the bands show through, like the catalog screen's location art.
@export_range(0.0, 1.0, 0.01) var background_opacity := 1.0:
	set(value):
		background_opacity = value
		queue_redraw()
## how far the bands have swept in. 0 is gone, 1 is in place.
@export_range(0.0, 1.0, 0.01) var progress := 1.0:
	set(value):
		progress = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var t := ease(clampf(progress, 0.0, 1.0), 0.35)
	match shape:
		Shape.FULL:
			var bg := background_color
			bg.a *= t * background_opacity
			draw_rect(Rect2(Vector2.ZERO, size), bg)
			if not show_bands:
				return
			var off := -(1.0 - t) * w * 1.3
			# a darker band behind, a wide main band, and a thin accent stripe along its edge.
			_quad(off * 1.15, [0.30, 0.66, 0.74, 0.38], band_color.darkened(0.45), w, h)
			_quad(off, [-0.04, 0.34, 0.60, 0.22], band_color, w, h)
			_quad(off, [0.22, 0.60, 0.615, 0.235], accent_color, w, h)
			_quad(off * 0.85, [0.80, 1.06, 1.10, 0.84], band_color.darkened(0.2), w, h)
		Shape.SPLIT:
			var off := -(1.0 - t) * w * 0.75
			var plate := background_color
			plate.a = 0.94
			_quad(off, [0.0, 0.0, 0.56, 0.44], plate, w, h)
			if not show_bands:
				return
			_quad(off, [0.44, 0.56, 0.60, 0.48], band_color, w, h)
			_quad(off, [0.48, 0.60, 0.61, 0.49], accent_color, w, h)

## where the SPLIT plate's right edge is at height [param y] (both in this node's own units), with
## the bands in place. [OmniMenuStylizer] keeps a pause menu's items left of it.
func plate_right_at(y: float) -> float:
	var top := 0.56
	var bottom := 0.44
	if straight:
		top = (top + bottom) * 0.5
		bottom = top
	return lerpf(top, bottom, clampf(y / maxf(1.0, size.y), 0.0, 1.0)) * size.x

## one slanted band. [param x] has the bottom left, top left, top right and bottom right x positions
## as fractions of the width.
## [member straight] stands it upright, halfway between its slanted edges.
func _quad(off: float, x: Array, color: Color, w: float, h: float) -> void:
	if straight:
		var left := (float(x[0]) + float(x[1])) * 0.5
		var right := (float(x[2]) + float(x[3])) * 0.5
		x = [left, left, right, right]
	draw_colored_polygon(PackedVector2Array([
		Vector2(x[0] * w + off, h), Vector2(x[1] * w + off, 0),
		Vector2(x[2] * w + off, 0), Vector2(x[3] * w + off, h)]), color)
