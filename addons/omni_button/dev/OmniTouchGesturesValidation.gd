extends SceneTree
## checks OmniTouchGestures with fake touches: a tap in a scroll list picks the button when the
## finger lifts, a drag scrolls the list without picking anything, a fling keeps it going, a drag
## outside a list leaves buttons alone, a long press shows the tooltip, and sliders follow a finger.

var _failures: Array[String] = []
var _checks := 0
var _pressed: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 20)
	scroll.size = Vector2(200, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var buttons: Array[OmniButton] = []
	for i in 20:
		var b := OmniButton.new()
		b.custom_minimum_size = Vector2(180, 40)
		b.text = "Item %d" % i
		b.tooltip_text = "tip %d" % i
		b.pressed.connect(func(): _pressed.append("item %d" % i))
		list.add_child(b)
		buttons.append(b)
	var outside := OmniButton.new()
	outside.position = Vector2(300, 20)
	outside.size = Vector2(120, 40)
	outside.tooltip_text = "outside tip"
	outside.pressed.connect(func(): _pressed.append("outside"))
	root.add_child(outside)
	await _frames(4)

	_check(root.get_node_or_null("OmniTouchGestures") != null, "the first button puts the helper under the root")

	# the game turns pointing/emulate_mouse_from_touch off; godot's default has it on
	for emulate in [false, true]:
		Input.emulate_mouse_from_touch = emulate
		await _scroll_checks(scroll, buttons, " (mouse from touch %s)" % ("on" if emulate else "off"))
	Input.emulate_mouse_from_touch = false

	# a quick flick keeps going a little after the lift
	scroll.scroll_vertical = 0
	await _frames(1)
	var p: Vector2
	var from := scroll.get_global_rect().get_center()
	_touch(from, true)
	await _frames(2)
	for step in 4:
		_drag(from - Vector2(0, 15 * (step + 1)), Vector2(0, -15))
		await _frames(1)
	var at_lift := scroll.scroll_vertical
	_touch(from - Vector2(0, 60), false)
	await create_timer(0.4).timeout
	_check(scroll.scroll_vertical > at_lift, "a flick keeps scrolling after the lift (%d -> %d)" % [at_lift, scroll.scroll_vertical])

	# outside a scroll list a touch still counts right away
	_pressed.clear()
	p = outside.get_global_rect().get_center()
	_touch(p, true)
	await _frames(2)
	_check(_pressed == ["outside"], "outside a scroll list a touch counts when it lands")
	_touch(p, false)
	await _frames(2)

	# a long press shows the tooltip, lifting hides it
	_touch(p, true)
	await create_timer(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5) + 0.4).timeout
	_check(_tooltip_text() == "outside tip", "a long press shows the tooltip (%s)" % _tooltip_text())
	_touch(p, false)
	await _frames(3)
	_check(_tooltip_text() == "", "lifting the finger hides it")

	# a drag cancels the long press
	_touch(p, true)
	await _frames(2)
	_drag(p + Vector2(40, 0), Vector2(40, 0))
	await create_timer(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5) + 0.4).timeout
	_check(_tooltip_text() == "", "dragging away doesn't show it")
	_touch(p + Vector2(40, 0), false)
	await _frames(2)

	await _slider_checks()

	if _failures.is_empty():
		print("OmniTouchGestures validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniTouchGestures validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)


## a tap in the list picks on the lift, a drag scrolls and picks nothing.
func _scroll_checks(scroll: ScrollContainer, buttons: Array[OmniButton], tag: String) -> void:
	scroll.scroll_vertical = 0
	_pressed.clear()
	await _frames(2)
	# a tap on a button in the list: nothing on the way down, picked on the way up
	var p := buttons[1].get_global_rect().get_center()
	_touch(p, true)
	await _frames(2)
	_check(_pressed.is_empty(), "a touch in a scroll list doesn't count while the finger's down" + tag)
	_touch(p, false)
	await _frames(2)
	_check(_pressed == ["item 1"], "lifting the finger on it picks it (%s)" % [_pressed] + tag)

	# a drag that starts on a button scrolls the list and picks nothing
	_pressed.clear()
	var from := buttons[2].get_global_rect().get_center()
	_touch(from, true)
	await _frames(2)
	for step in 10:
		_drag(from - Vector2(0, 12 * (step + 1)), Vector2(0, -12))
		await _frames(1)
	await create_timer(0.15).timeout
	_touch(from - Vector2(0, 120), false)
	await _frames(2)
	_check(absi(scroll.scroll_vertical - 120) <= 4, "dragging up 120 scrolls 120 down (%d)" % scroll.scroll_vertical + tag)
	_check(_pressed.is_empty(), "a drag picks nothing (%s)" % [_pressed] + tag)
	_check(not buttons[2].is_pressed, "the button it started on isn't left pressed" + tag)


## a slider in a scroll list: a tap jumps it, a sideways drag slides it, an up and down drag
## scrolls the list instead.
func _slider_checks() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(480, 20)
	scroll.size = Vector2(220, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(200, 30)
	list.add_child(slider)
	var filler := Control.new()
	filler.custom_minimum_size = Vector2(10, 400)
	list.add_child(filler)
	await _frames(3)
	var rect := slider.get_global_rect()
	var grab := slider.get_theme_icon(&"grabber").get_size().x
	var at := func(ratio: float) -> Vector2:
		return Vector2(rect.position.x + grab / 2.0 + ratio * (rect.size.x - grab), rect.get_center().y)

	_touch(at.call(0.75), true)
	await _frames(2)
	_touch(at.call(0.75), false)
	await _frames(2)
	_check(absf(slider.value - 75.0) <= 2.0, "a tap on a slider jumps it there (%.1f)" % slider.value)

	_touch(at.call(0.25), true)
	await _frames(2)
	for step in 5:
		_drag(at.call(0.25 + 0.05 * (step + 1)), Vector2(10, 0))
		await _frames(1)
	_check(absf(slider.value - 50.0) <= 2.0, "a sideways drag slides it (%.1f)" % slider.value)
	_touch(at.call(0.5), false)
	await _frames(2)
	_check(scroll.scroll_vertical == 0, "sliding doesn't scroll the list")

	var before := slider.value
	var from: Vector2 = at.call(0.9)
	_touch(from, true)
	await _frames(2)
	for step in 5:
		_drag(from - Vector2(0, 10 * (step + 1)), Vector2(0, -10))
		await _frames(1)
	await create_timer(0.15).timeout
	_touch(from - Vector2(0, 50), false)
	await _frames(2)
	_check(scroll.scroll_vertical > 0 and is_equal_approx(slider.value, before), "an up and down drag on it scrolls the list instead (%d, %.1f)" % [scroll.scroll_vertical, slider.value])


## a touch goes straight to the root viewport: headless, Input.parse_input_event never reaches it
## (there's no window to hand it on). with pointing/emulate_mouse_from_touch on, the mouse event
## godot would make from it goes in first, the way Input does.
func _send(e: InputEvent, mouse: InputEvent) -> void:
	if Input.emulate_mouse_from_touch:
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.position = e.position
		mouse.global_position = e.position
		root.push_input(mouse, true)
	root.push_input(e, true)


func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = down
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_send(e, mb)


func _drag(at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = at
	e.relative = by
	var mm := InputEventMouseMotion.new()
	mm.relative = by
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	_send(e, mm)


## the text of the tooltip that's up, or "" if none.
func _tooltip_text() -> String:
	for w in root.find_children("*", "PopupPanel", true, false):
		if (w as Window).visible:
			for label in w.find_children("*", "Label", true, false):
				return (label as Label).text
	return ""


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
