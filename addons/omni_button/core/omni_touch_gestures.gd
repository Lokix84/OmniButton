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
## - godot's own buttons (a drop-down, a check box...): a tap clicks them like a mouse would (unless
##   godot already pressed it from the touch itself, like 4.8 does), and a drop-down's list takes
##   taps and drags too (see touch_as_mouse). also only while emulation is off.
## - tooltips above: godot opens a tooltip below and right of the pointer, under a finger on a
##   phone. this moves it to just above the control it's for, centered on it (below it when
##   there's no room above). turn it off with [member tooltips_above].
## - big tooltips for a finger: one a held finger brings up goes in the middle of the screen
##   instead, wide and with bigger text, like a popup window, so it's easy to read on a phone.
##   lifting the finger still closes it. a mouse's tooltips stay small. turn it off with
##   [member touch_tooltips_centered].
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

## the room between a tooltip and the control it's for, in viewport pixels.
const TOOLTIP_GAP := 4.0

## moves tooltips to just above the control they're for (see the list up top).
static var tooltips_above := true
## a tooltip a held finger brings up goes big in the middle of the screen (see the list up top).
static var touch_tooltips_centered := true

## a big tooltip's width: this share of the screen's width, up to [constant CENTER_MAX_WIDTH]
## viewport pixels.
const CENTER_WIDTH_SHARE := 0.85
const CENTER_MAX_WIDTH := 420.0
## how much bigger a big tooltip's text is than a small one's.
const CENTER_TEXT_SCALE := 1.5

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
## when the fling last moved (Time.get_ticks_usec), it runs on real time like the finger did.
var _fling_ticked := 0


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
	get_tree().node_added.connect(_on_node_added)


## godot's tooltip is a PopupPanel with the TooltipPanel look. it's sized a frame after it's
## added, so it's moved then.
func _on_node_added(node: Node) -> void:
	if (tooltips_above or touch_tooltips_centered) and node is PopupPanel and (node as PopupPanel).theme_type_variation == &"TooltipPanel":
		# a finger's still down: it's a long press's tooltip
		_place_tooltip.call_deferred(node, _index >= 0)


func _place_tooltip(popup: PopupPanel, by_touch: bool) -> void:
	await get_tree().process_frame
	if not is_instance_valid(popup) or not popup.visible:
		return
	if by_touch and touch_tooltips_centered:
		_center_tooltip(popup)
		return
	if not tooltips_above:
		return
	# godot hangs the tooltip on the control it's for (on the viewport in older versions)
	var view := popup.get_parent().get_viewport()
	var over := popup.get_parent() as Control
	if over == null and view != null:
		over = view.gui_get_hovered_control()
	if over == null or view == null:
		return
	# the control's rect where the tooltip lives: its canvas layer's move and scale on
	var to_view := over.get_global_transform_with_canvas()
	var rect := Rect2(to_view.origin, over.size * to_view.get_scale())
	var size := Vector2(popup.size)
	var room := view.get_visible_rect()
	var spot := Vector2(rect.get_center().x - size.x * 0.5, rect.position.y - size.y - TOOLTIP_GAP)
	if spot.y < room.position.y:
		spot.y = rect.end.y + TOOLTIP_GAP
	spot.x = clampf(spot.x, room.position.x, maxf(room.position.x, room.end.x - size.x))
	spot.y = clampf(spot.y, room.position.y, maxf(room.position.y, room.end.y - size.y))
	popup.position = Vector2i(spot.round())


## [param popup] big in the middle of the screen: its text larger, centered and wrapped to the
## big width, like a popup window.
func _center_tooltip(popup: PopupPanel) -> void:
	var view := popup.get_parent().get_viewport()
	if view == null:
		return
	var room := view.get_visible_rect()
	var width := minf(room.size.x * CENTER_WIDTH_SHARE, CENTER_MAX_WIDTH)
	var panel := popup.get_theme_stylebox(&"panel")
	var inside := width - (panel.get_minimum_size().x if panel != null else 0.0)
	for label: Label in popup.find_children("*", "Label", true, false):
		label.add_theme_font_size_override(&"font_size", roundi(label.get_theme_font_size(&"font_size") * CENTER_TEXT_SCALE))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = inside
	# the labels settle their new size a frame later
	popup.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(popup) or not popup.visible:
		return
	popup.reset_size()
	popup.position = Vector2i((room.get_center() - Vector2(popup.size) * 0.5).round())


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
			# a tap on one of godot's buttons: a mouse click there, before the hover goes away (not
			# when the button took the finger itself, or it'd get pressed twice)
			if not _moved and _slider == null and _scroll == null:
				var button := _button_under(touch.position)
				if button != null and not _held_by_touch(button):
					_click_button.call_deferred(touch.position, button)
			_hover.call_deferred(AWAY)
			if _scroll != null:
				get_viewport().set_input_as_handled()
				if Time.get_ticks_msec() - _last_time < 100 and _velocity.length() > MIN_FLING:
					_fling = Vector2(_scroll.scroll_horizontal, _scroll.scroll_vertical)
					_flinging = true
					_fling_ticked = Time.get_ticks_usec()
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


func _process(_delta: float) -> void:
	if not _flinging or not is_instance_valid(_scroll):
		_stop_fling()
		return
	var delta := OmniButtonTiming.real_step(_fling_ticked)
	_fling_ticked = Time.get_ticks_usec()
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


## the godot button (not an OmniButton, which takes touch itself) under the finger, or null.
func _button_under(point: Vector2) -> BaseButton:
	if Input.emulate_mouse_from_touch:
		return null
	var b := get_viewport().gui_get_hovered_control() as BaseButton
	if b == null or b.disabled or not b.is_visible_in_tree():
		return null
	# in the button's own pixels, so a scaled menu (a CanvasLayer at half size) still lines up
	var local := b.get_global_transform_with_canvas().affine_inverse() * point
	return b if Rect2(Vector2.ZERO, b.size).has_point(local) else null


## true when [param button]'s already being held down by the finger. newer godots (4.8 at least)
## press their own buttons from a touch with emulation off, so a click of ours on top would press
## it twice: a check box would flip back, a toggle would open and shut. a held button looks pressed
## when its toggle state says it shouldn't, or the other way round.
static func _held_by_touch(button: BaseButton) -> bool:
	var mode := button.get_draw_mode()
	var looks_down := mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
	return looks_down != (button.toggle_mode and button.button_pressed)


## a left click (down and up) at [param point], for [param button] (nothing when it's null).
func _click_button(point: Vector2, button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	for down in [true, false]:
		get_viewport().push_input(_mouse_button(point, down), true)


static func _mouse_button(point: Vector2, down: bool) -> InputEventMouseButton:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	mb.position = point
	mb.global_position = point
	return mb


## makes [param window] (a drop-down's list, a popup menu) take a finger like a mouse: a touch is a
## left button there and a drag moves it, so rows light up, scroll and get picked. godot's popups only
## read the mouse, and with pointing/emulate_mouse_from_touch off a finger never makes one. safe to
## call more than once. OmniDialogTheme.style_dropdown does it for every drop-down it styles.
static func touch_as_mouse(window: Window) -> void:
	if window == null or window.has_meta(&"_omni_touch_as_mouse"):
		return
	window.set_meta(&"_omni_touch_as_mouse", true)
	window.window_input.connect(func(event: InputEvent): _touch_into(window, event))


static func _touch_into(window: Window, event: InputEvent) -> void:
	if Input.emulate_mouse_from_touch or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	# an embedded popup (always, on phones) only takes the mouse through the viewport it sits in,
	# which hands it on: so the mouse goes in there, where the finger is in that viewport
	var into: Viewport = window
	var at: Vector2 = event.position
	if window.is_embedded() and window.get_parent() != null:
		into = window.get_parent().get_viewport()
		at += Vector2(window.position)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	if event is InputEventScreenDrag:
		motion.relative = (event as InputEventScreenDrag).relative
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		into.push_input.call_deferred(motion, true)
		return
	# over it first, so the row under the finger is the one that's hovered
	into.push_input.call_deferred(motion, true)
	into.push_input.call_deferred(_mouse_button(at, (event as InputEventScreenTouch).pressed), true)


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
