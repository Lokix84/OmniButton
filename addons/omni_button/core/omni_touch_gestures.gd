class_name OmniTouchGestures
extends Node
## touch helpers every OmniButton gets for free. one of these sits under the root, made by the
## first button that's ready (see ensure).
## - drag to scroll: a finger dragged inside a ScrollContainer scrolls it, even when it starts on a
##   button, and flings a little when it lets go. the button's press gets called off
##   (OmniButton.cancel_press). taps still pick things, since a button in a scroll list counts a
##   touch when the finger lifts instead of when it lands.
## - long press for tooltips: a finger held still over something with a tooltip shows it, like a
##   mouse resting there would. the touch moves godot's hover there and the usual tooltip timer
##   (gui/timers/tooltip_delay_sec) does the rest; lifting or dragging the finger hides it.
## - sliders: a tap on a slider jumps it there, and a sideways drag (up and down for a VSlider)
##   slides it. a drag the other way still scrolls the list it's in. only while
##   pointing/emulate_mouse_from_touch is off, since with it on godot's sliders already get a mouse.
## godot's own controls only scroll, slide and show tooltips from the mouse, and with
## pointing/emulate_mouse_from_touch off they never get one from a finger.

## how far (in viewport pixels) a finger moves before it's a drag instead of a tap or long press.
const SLOP := 8.0
## how fast a fling slows down (higher stops sooner).
const FRICTION := 5.0
## flings slower than this (pixels a second) just stop.
const MIN_FLING := 40.0
## where the hover goes when a finger lifts: far off the screen, so nothing's under it.
const AWAY := Vector2(-100000, -100000)

static var _instance: OmniTouchGestures

var _index := -1
var _start := Vector2.ZERO
var _moved := false
var _scroll: ScrollContainer
## the slider the finger's sliding, or null.
var _slider: Slider
var _from_scroll := Vector2.ZERO
var _from_local := Vector2.ZERO
var _last_local := Vector2.ZERO
var _last_time := 0
## the drag's speed in the scroll's own pixels a second, kept for the fling.
var _velocity := Vector2.ZERO
var _fling := Vector2.ZERO
var _flinging := false


## puts the one helper under the root of [param from]'s tree if it isn't there yet.
static func ensure(from: Node) -> void:
	if is_instance_valid(_instance) or not from.is_inside_tree():
		return
	_instance = OmniTouchGestures.new()
	_instance.name = "OmniTouchGestures"
	_instance.process_mode = Node.PROCESS_MODE_ALWAYS
	# the root is usually busy adding children when a button gets ready
	from.get_tree().root.add_child.call_deferred(_instance)


## true when [param control] is inside a ScrollContainer, where a touch could turn into a scroll.
static func in_scroll(control: Node) -> bool:
	var parent := control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _index < 0:
			_index = touch.index
			_start = touch.position
			_moved = false
			_scroll = null
			_slider = null
			_stop_fling()
			_hover.call_deferred(touch.position)
		elif not touch.pressed and touch.index == _index:
			_index = -1
			# a tap on a slider jumps it there
			if not _moved:
				_slider = _slider_under()
			if _slider != null:
				_slide(touch.position if _moved else _start)
				_slider = null
				get_viewport().set_input_as_handled()
			_hover.call_deferred(AWAY)
			if _scroll != null:
				get_viewport().set_input_as_handled()
				if Time.get_ticks_msec() - _last_time < 100 and _velocity.length() > MIN_FLING:
					_fling = Vector2(_scroll.scroll_horizontal, _scroll.scroll_vertical)
					_flinging = true
					set_process(true)
				else:
					_scroll = null
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _index:
		var drag := event as InputEventScreenDrag
		if not _moved and drag.position.distance_to(_start) > SLOP:
			_moved = true
			_slider = _slider_under()
			if _slider != null and not _along_slider(_slider, drag.position):
				_slider = null
			_hover.call_deferred(AWAY)
			if _slider == null:
				_scroll = _scroll_for(drag.position)
				if _scroll != null:
					_begin_drag()
		if _slider != null:
			_slide(drag.position)
			get_viewport().set_input_as_handled()
		elif _scroll != null:
			_drag_to(drag.position)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _flinging or not is_instance_valid(_scroll):
		_stop_fling()
		return
	_velocity *= exp(-FRICTION * delta)
	_fling -= _velocity * delta
	_set_scroll(_fling)
	if _velocity.length() < MIN_FLING:
		_stop_fling()


func _stop_fling() -> void:
	_flinging = false
	_velocity = Vector2.ZERO
	set_process(false)


## the mouse hover goes to [param point], so the tooltip timer starts there (or stops, off screen).
func _hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_viewport().push_input(motion, true)


## the slider under the finger (where the hover went when it landed) that it should move, or null.
func _slider_under() -> Slider:
	if Input.emulate_mouse_from_touch:
		return null
	var s := get_viewport().gui_get_hovered_control() as Slider
	return s if s != null and s.editable and s.is_visible_in_tree() else null


## true when the finger's moved more along [param s] (sideways for an HSlider) than across it.
func _along_slider(s: Slider, point: Vector2) -> bool:
	var along := s.get_global_transform_with_canvas().affine_inverse().basis_xform(point - _start)
	return absf(along.y) > absf(along.x) if s is VSlider else absf(along.x) >= absf(along.y)


## moves the slider to the finger at [param point], the way godot does for a mouse click: the
## grabber's middle goes under it.
func _slide(point: Vector2) -> void:
	var local := _slider.get_global_transform_with_canvas().affine_inverse() * point
	var grab := _slider.get_theme_icon(&"grabber").get_size()
	if _slider.focus_mode != Control.FOCUS_NONE and not _slider.has_focus():
		_slider.grab_focus()
	if _slider is VSlider:
		_slider.ratio = 1.0 - (local.y - grab.y / 2.0) / maxf(_slider.size.y - grab.y, 1.0)
	else:
		_slider.ratio = (local.x - grab.x / 2.0) / maxf(_slider.size.x - grab.x, 1.0)


## the scroll list under the finger that can scroll the way it's going, or null.
func _scroll_for(point: Vector2) -> ScrollContainer:
	# what godot sees under the finger (the hover was moved there when it landed)
	var node: Node = get_viewport().gui_get_hovered_control()
	while node != null:
		if node is ScrollContainer and (node as Control).is_visible_in_tree():
			var s := node as ScrollContainer
			var along := s.get_global_transform_with_canvas().affine_inverse().basis_xform(point - _start)
			var vertical := absf(along.y) >= absf(along.x)
			if _can_scroll(s, vertical):
				return s
		node = node.get_parent()
	return null


static func _can_scroll(s: ScrollContainer, vertical: bool) -> bool:
	if vertical:
		var bar := s.get_v_scroll_bar()
		return s.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and bar.max_value > bar.page
	var hbar := s.get_h_scroll_bar()
	return s.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and hbar.max_value > hbar.page


## from where the finger landed, so the list stays under it.
func _begin_drag() -> void:
	_from_scroll = Vector2(_scroll.scroll_horizontal, _scroll.scroll_vertical)
	_from_local = _local(_start)
	_last_local = _from_local
	_last_time = Time.get_ticks_msec()
	_velocity = Vector2.ZERO
	# the finger's scrolling now, so whatever button it landed on doesn't count
	for b in _scroll.find_children("*", "OmniButton", true, false):
		(b as OmniButton).cancel_press()


func _drag_to(point: Vector2) -> void:
	var local := _local(point)
	_set_scroll(_from_scroll - (local - _from_local))
	var now := Time.get_ticks_msec()
	var seconds := maxf((now - _last_time) / 1000.0, 0.001)
	_velocity = _velocity.lerp((local - _last_local) / seconds, 0.5)
	_last_local = local
	_last_time = now


func _set_scroll(to: Vector2) -> void:
	if _scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_scroll.scroll_horizontal = roundi(to.x)
	if _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_scroll.scroll_vertical = roundi(to.y)


## [param point] (viewport pixels) in the scroll list's own pixels, so scaled menus scroll with the finger.
func _local(point: Vector2) -> Vector2:
	return _scroll.get_global_transform_with_canvas().affine_inverse() * point
