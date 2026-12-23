@tool
class_name OmniInfoMark
extends Control
## a small "i" in a circle, for a button that has more to say about itself. it takes its own taps, so
## asking doesn't press the button it sits on. what it opens is up to the window it's in
## ([OmniChoiceRows] shows a box with the choice's [code]"info"[/code]).

## tapped or clicked.
signal asked
## the mouse came over it, or left. a finger never sends this.
signal hovered(on: bool)

## the circle's size. the control itself can be bigger, so it's easy to hit.
var mark_size := 20.0:
	set(v): mark_size = v; queue_redraw()
## this far in from the top right corner. below 0 it's in the middle.
var corner := -1.0:
	set(v): corner = v; queue_redraw()
var color := Color.WHITE:
	set(v): color = v; queue_redraw()

## where the finger or mouse went down on it, for telling a tap from a scroll.
var _down := Vector2.INF
var _touched := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(func():
		if not _touched:
			hovered.emit(true))
	mouse_exited.connect(func():
		_touched = false
		hovered.emit(false))


func _gui_input(event: InputEvent) -> void:
	var touch := event is InputEventScreenTouch
	if not touch and not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if touch:
		_touched = true
	if event.pressed:
		_down = event.position
	elif _down != Vector2.INF:
		var tapped: bool = _down.distance_to(event.position) <= OmniTouchGestures.SLOP / maxf(get_global_transform_with_canvas().get_scale().x, 0.01)
		_down = Vector2.INF
		if tapped:
			asked.emit()
	accept_event()


func _draw() -> void:
	var at := size * 0.5
	var r := mark_size * 0.5
	if corner >= 0.0:
		at = Vector2(size.x - corner - r, corner + r)
	var line := maxf(1.5, mark_size * 0.09)
	draw_arc(at, r - line * 0.5, 0.0, TAU, 32, color, line, true)
	draw_circle(at - Vector2(0.0, r * 0.42), line * 0.8, color, true, -1.0, true)
	draw_rect(Rect2(at.x - line * 0.6, at.y - r * 0.12, line * 1.2, r * 0.62), color)
