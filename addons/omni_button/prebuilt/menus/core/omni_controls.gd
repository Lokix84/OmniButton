class_name OmniControls
extends RefCounted
## the game's controls: which key and controller button does what, and letting the player change it.
## like [OmniSettings] it's static, no node needed. you give each input action its default keys and
## buttons once, at startup:
## [codeblock]
## OmniControls.define("jump", ["Space"], ["a"], {"label": "Jump"})
## OmniControls.define_from_file("res://data/controls.json") # or all of them from a file
## [/codeblock]
## that puts them in the InputMap, so [code]Input.is_action_pressed("jump")[/code] and
## [code]event.is_action_pressed("jump")[/code] work like always. each one is also a setting
## ([code]"controls/jump"[/code]), so it gets a row on the options screen's Controls page where the
## player picks another key or button, it's saved with the rest, and Reset to defaults puts it back.[br][br]
## [b]names:[/b] a key is godot's name for it ([code]"Q"[/code], [code]"Space"[/code],
## [code]"Up"[/code]), by where it sits on the keyboard, so it stays in place on other layouts. a
## mouse button goes with the keys ([constant MOUSE_BUTTONS]). a controller's are in
## [constant PAD_BUTTONS] and [constant PAD_AXES] ([code]"a"[/code], [code]"lt"[/code],
## [code]"right_stick_up"[/code]).[br][br]
## [b]sharing:[/b] two actions that share a key in their defaults may share any (the game knows which
## one's meant). otherwise a key only does one thing: giving it to an action takes it from the one
## that had it, which gets the old one in return ([method rebind]). one that's only used where the others
## aren't (going back in a menu, not in play) says so with [code]"where"[/code] in its options: two that are
## never used in the same place can be on the same key.

## what a binding is made of: a list of names for each of these.
const KEYS := "keys"
const PAD := "pad"

const PAD_BUTTONS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"back": JOY_BUTTON_BACK, "start": JOY_BUTTON_START, "lb": JOY_BUTTON_LEFT_SHOULDER, "rb": JOY_BUTTON_RIGHT_SHOULDER,
	"l3": JOY_BUTTON_LEFT_STICK, "r3": JOY_BUTTON_RIGHT_STICK,
	"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
}
## the triggers and the sticks' ways: which axis, and which end of it.
const PAD_AXES := {
	"lt": [JOY_AXIS_TRIGGER_LEFT, 1.0], "rt": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"left_stick_left": [JOY_AXIS_LEFT_X, -1.0], "left_stick_right": [JOY_AXIS_LEFT_X, 1.0],
	"left_stick_up": [JOY_AXIS_LEFT_Y, -1.0], "left_stick_down": [JOY_AXIS_LEFT_Y, 1.0],
	"right_stick_left": [JOY_AXIS_RIGHT_X, -1.0], "right_stick_right": [JOY_AXIS_RIGHT_X, 1.0],
	"right_stick_up": [JOY_AXIS_RIGHT_Y, -1.0], "right_stick_down": [JOY_AXIS_RIGHT_Y, 1.0],
}
const MOUSE_BUTTONS := {
	"mouse_left": MOUSE_BUTTON_LEFT, "mouse_right": MOUSE_BUTTON_RIGHT, "mouse_middle": MOUSE_BUTTON_MIDDLE,
	"mouse_4": MOUSE_BUTTON_XBUTTON1, "mouse_5": MOUSE_BUTTON_XBUTTON2,
}
## how the ones that need it read on screen. the rest are their name in capitals ("LB").
const SHOWN := {
	"back": "Back", "start": "Start", "l3": "L stick press", "r3": "R stick press",
	"up": "D-pad up", "down": "D-pad down", "left": "D-pad left", "right": "D-pad right",
	"left_stick_left": "L stick left", "left_stick_right": "L stick right", "left_stick_up": "L stick up", "left_stick_down": "L stick down",
	"right_stick_left": "R stick left", "right_stick_right": "R stick right", "right_stick_up": "R stick up", "right_stick_down": "R stick down",
	"mouse_left": "Left click", "mouse_right": "Right click", "mouse_middle": "Middle click", "mouse_4": "Mouse 4", "mouse_5": "Mouse 5",
}

## what an action's setting is called: this and its name.
const SETTING_PREFIX := "controls/"
## the options screen page they're on unless they say another.
const DEFAULT_PAGE := "Controls"
## how far a stick or trigger has to go to count while picking a new one.
const AXIS_PUSHED := 0.6

## the keys and buttons a player can't pick. escape and start back out of picking instead.
static var reserved := PackedStringArray(["Escape", "start"])
## place -> the names that can't be picked for an action used there (Enter and the arrows in the menus,
## which get you around them).
static var kept_in := {}
## what the plugin's own menus listen for: [code]tab[/code] is the options' pages and the first row of
## tabs, [code]page[/code] the second. define one like any other action and the player can change it.
const MENU_ACTIONS := {
	&"menu_last_tab": {"keys": ["Q"], "pad": ["lb"]}, &"menu_next_tab": {"keys": ["E"], "pad": ["rb"]},
	&"menu_last_page": {"keys": ["Z"], "pad": ["lt"]}, &"menu_next_page": {"keys": ["C"], "pad": ["rt"]},
}
## true while a controller's what was touched last, so the game can name its buttons and not the keys.
static var using_pad := false
## true on a phone or tablet while it's played with fingers. a keyboard or a controller hooked up to one
## turns it off as soon as it's used, and the next touch turns it back on. always false on a computer.
static var using_touch := OS.has_feature("mobile")
## what a phone's own buttons (Back, the volume) come in as: that's no keyboard.
const PHONE_KEYS := [KEY_NONE, KEY_BACK, KEY_MENU, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE]

## action -> its default [code]{"keys": [...], "pad": [...]}[/code].
static var _defaults := {}
## action -> the places it's used in, see [method define].
static var _where := {}
## the actions held down right now, and the event that pressed them, see [method pressed].
static var _held := {}

#region Defining

## gives input action [param action] its default [param keys] and [param pad] buttons (names, see the
## top), and makes it a setting. an action that's not in the InputMap gets added. [param options] are
## [method OmniSettings.define]'s ([code]page[/code], [code]label[/code], [code]hidden[/code]...), plus
## [code]mouse[/code]: [code]true[/code] lets the player pick a mouse button for it, and [code]where[/code]:
## a list of places it's used in ([code]["menus"][/code], your own names), everywhere when it's left out.
static func define(action: String, keys: Array, pad: Array, options: Dictionary = {}) -> void:
	_follow_input()
	var binding := {KEYS: _known(action, KEYS, keys), PAD: _known(action, PAD, pad)}
	_defaults[action] = binding
	_where[action] = options.get("where", [])
	# there from the start, the player's own come in when the settings load
	_bind(binding, action)
	var def := options.duplicate()
	def["kind"] = OmniSettings.Kind.BINDING
	def["action"] = action
	if not def.has("page"):
		def["page"] = DEFAULT_PAGE
	if not def.has("label"):
		def["label"] = action.capitalize()
	var hidden: Variant = options.get("hidden", false)
	# nothing to pick with (a phone without a controller): no page
	def["hidden"] = func(): return slots().is_empty() or (bool(hidden.call()) if hidden is Callable else bool(hidden))
	def["apply"] = _bind.bind(action)
	OmniSettings.define(SETTING_PREFIX + action, binding.duplicate(true), def)

## defines the controls in a JSON file, gives back how many:
## [codeblock]
## {
##     "actions": {
##         "jump": {"label": "Jump", "keys": ["Space"], "pad": ["a"]},
##         "shoot": {"label": "Shoot", "keys": ["mouse_left"], "pad": ["rt"], "mouse": true}
##     },
##     "reserved": ["Escape", "start"]
## }
## [/codeblock]
## each action takes [method define]'s options next to its keys and pad. the rows come in the file's
## order. [code]"reserved"[/code] replaces [member reserved], leave it out to keep that.
static func define_from_file(path: String) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary or not data.get("actions") is Dictionary:
		push_error("OmniControls: '%s' isn't a JSON object with \"actions\"." % path)
		return 0
	if data.get("reserved") is Array:
		reserved = PackedStringArray(data["reserved"])
	if data.get("kept_in") is Dictionary:
		kept_in = data["kept_in"]
	for action: String in data["actions"]:
		var options: Dictionary = data["actions"][action].duplicate()
		var keys: Array = options.get(KEYS, [])
		var pad: Array = options.get(PAD, [])
		options.erase(KEYS)
		options.erase(PAD)
		define(action, keys, pad, options)
	return data["actions"].size()

## the actions defined here.
static func get_actions() -> Array:
	return _defaults.keys()

## [param names] without the ones that aren't a [param slot] input, which get reported.
static func _known(action: String, slot: String, names: Array) -> Array:
	return names.map(func(n): return str(n)).filter(func(n):
		if is_input(slot, n):
			return true
		push_error("OmniControls: '%s' has '%s' in its %s, which isn't one." % [action, n, slot])
		return false)

## true when [param called] names a key or mouse button ([param slot] "keys"), or something on a
## controller ("pad").
static func is_input(slot: String, called: String) -> bool:
	if slot == PAD:
		return PAD_BUTTONS.has(called) or PAD_AXES.has(called)
	return MOUSE_BUTTONS.has(called) or OS.find_keycode_from_string(called) != KEY_NONE

#endregion

#region Bindings

## the names [param action] has now, in [param slot] ("keys" or "pad").
static func get_inputs(action: String, slot: String) -> Array:
	var binding: Variant = OmniSettings.get_value(SETTING_PREFIX + action, _defaults.get(action, {}))
	return binding.get(slot, []) if binding is Dictionary else []

## makes [param called] the one [param slot] input of [param action]. another action that had it gives
## it up for this one's old input (or is left without, when that's taken by a third), unless the two
## may share ([method can_share]). gives back the actions that changed, this one first.
static func rebind(action: String, slot: String, called: String) -> Array[String]:
	var changed: Array[String] = [action]
	var old := get_inputs(action, slot)
	_set_inputs(action, slot, [called])
	for other: String in _defaults:
		if other == action or can_share(action, other) or not get_inputs(other, slot).has(called):
			continue
		var left := get_inputs(other, slot).filter(func(n): return n != called)
		if left.is_empty():
			for n in old:
				if n != called and _is_free(n, slot, other):
					left.append(n)
					break
		_set_inputs(other, slot, left)
		changed.append(other)
	return changed

## true when two actions may be on the same key: they are in their defaults, or they're
## never used in the same place.
static func can_share(a: String, b: String) -> bool:
	var here: Array = _where.get(a, [])
	var there: Array = _where.get(b, [])
	if not here.is_empty() and not there.is_empty() and not here.any(func(w): return there.has(w)):
		return true
	for slot in [KEYS, PAD]:
		for n in _defaults[a][slot]:
			if _defaults[b][slot].has(n):
				return true
	return false

## true when the player may put [param action] on [param called]: not one of the [member reserved] ones
## or those [member kept_in] where it's used. its own defaults always are.
static func can_pick(action: String, called: String) -> bool:
	if _defaults[action][KEYS].has(called) or _defaults[action][PAD].has(called):
		return true
	return not reserved.has(called) and not (_where.get(action, []) as Array).any(func(w): return kept_in.get(w, []).has(called))

## true when nothing [param action] can't share with has [param called].
static func _is_free(called: String, slot: String, action: String) -> bool:
	for other: String in _defaults:
		if other != action and get_inputs(other, slot).has(called) and not can_share(action, other):
			return false
	return true

static func _set_inputs(action: String, slot: String, names: Array) -> void:
	var binding := {KEYS: get_inputs(action, KEYS).duplicate(), PAD: get_inputs(action, PAD).duplicate()}
	binding[slot] = names
	OmniSettings.set_value(SETTING_PREFIX + action, binding)

## puts [param binding] in the InputMap for [param action] (its setting's apply).
static func _bind(binding: Variant, action: String) -> void:
	if not binding is Dictionary:
		return
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, 0.5)
	for slot in [KEYS, PAD]:
		for n in binding.get(slot, []):
			var e := make_event(str(n))
			if e != null:
				InputMap.action_add_event(action, e)

## the input event for [param called], any controller's.
static func make_event(called: String) -> InputEvent:
	if PAD_BUTTONS.has(called):
		var b := InputEventJoypadButton.new()
		b.button_index = PAD_BUTTONS[called]
		b.device = -1
		return b
	if PAD_AXES.has(called):
		var a := InputEventJoypadMotion.new()
		a.axis = PAD_AXES[called][0]
		a.axis_value = PAD_AXES[called][1]
		a.device = -1
		return a
	if MOUSE_BUTTONS.has(called):
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTONS[called]
		m.device = -1
		return m
	var code := OS.find_keycode_from_string(called)
	if code == KEY_NONE:
		return null
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.device = -1
	return k

## the name of the key, button or stick way [param event] is, "" for anything else.
static func name_of(event: InputEvent) -> String:
	if event is InputEventKey:
		return OS.get_keycode_string(event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)
	if event is InputEventJoypadButton:
		return str(PAD_BUTTONS.find_key(event.button_index)) if PAD_BUTTONS.values().has(event.button_index) else ""
	if event is InputEventMouseButton:
		return str(MOUSE_BUTTONS.find_key(event.button_index)) if MOUSE_BUTTONS.values().has(event.button_index) else ""
	if event is InputEventJoypadMotion:
		for called in PAD_AXES:
			if PAD_AXES[called][0] == event.axis and signf(event.axis_value) == PAD_AXES[called][1]:
				return called
	return ""

#endregion

#region Showing

## which columns the options screen shows here: keys and pad on a computer, pad alone on a phone
## with a controller, none on one without.
static func slots() -> PackedStringArray:
	if not OS.has_feature("mobile"):
		return [KEYS, PAD]
	return [PAD] if not Input.get_connected_joypads().is_empty() else []

## how [param called] reads on screen: a key as it's printed on this keyboard, "LB", "D-pad up".
static func shown(called: String) -> String:
	if SHOWN.has(called):
		return SHOWN[called]
	if PAD_BUTTONS.has(called) or PAD_AXES.has(called):
		return called.to_upper()
	var code := OS.find_keycode_from_string(called)
	var here := DisplayServer.keyboard_get_keycode_from_physical(code) if DisplayServer.get_name() != "headless" else code
	return OS.get_keycode_string(here if here != KEY_NONE else code)

## all of [param action]'s inputs in [param slot], like "Space / Enter", or a dash for none.
static func shown_inputs(action: String, slot: String) -> String:
	var names := get_inputs(action, slot)
	return "-" if names.is_empty() else " / ".join(names.map(func(n): return shown(str(n))))

## the key [param action] is on, or its button while a controller's being played with, for a prompt
## or a tooltip. "" for none, and while it's played with touch.
static func hint(action: String) -> String:
	if using_touch:
		return ""
	var names := get_inputs(action, PAD if using_pad else KEYS)
	return "" if names.is_empty() else shown(str(names[0]))

## [method hint] in brackets for the end of a tooltip: " (Q)", or "".
static func hint_suffix(action: String) -> String:
	var h := hint(action)
	return "" if h.is_empty() else " (%s)" % h

#endregion

#region Input

## the actions [param event] just pressed. a trigger sends an event for every bit it moves, this only
## has its actions the first time, until it's let go. [param place] leaves out the ones that aren't used
## there.
static func pressed(event: InputEvent, place := "") -> Array[String]:
	var out: Array[String] = []
	for action: String in _defaults:
		var its: Array = _where.get(action, [])
		if (place.is_empty() or its.is_empty() or its.has(place)) and just_pressed(event, action):
			out.append(action)
	return out

## true when [param event] just pressed [param action], one of yours or of [constant MENU_ACTIONS]. asking
## again with the same event says the same.
static func just_pressed(event: InputEvent, action: StringName) -> bool:
	if not InputMap.has_action(action):
		if not MENU_ACTIONS.has(action):
			return false
		_follow_input()
		_bind(MENU_ACTIONS[action], action)
	if not event.is_action_pressed(action):
		return false
	# a key says it once by itself
	if event is InputEventJoypadMotion:
		if _held.has(action) and not is_same(_held[action], event):
			return false
		_held[action] = event
	return true

## -1 when [param event] just pressed [param last], 1 for [param next], 0 for neither.
static func step(event: InputEvent, last: StringName, next: StringName) -> int:
	return int(just_pressed(event, next)) - int(just_pressed(event, last))

## the window hears every event before any node can take it, so nothing's missed there.
static func _follow_input() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and not tree.root.window_input.is_connected(_on_input):
		tree.root.window_input.connect(_on_input)

static func _on_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		using_pad = true
		using_touch = false
	# the controller cursor's clicks are mouse buttons too, but it's still the controller
	elif event.device != OmniVirtualCursor.DEVICE_ID and (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch):
		using_pad = false
		if event is InputEventScreenTouch or event.device == InputEvent.DEVICE_ID_EMULATION:
			using_touch = OS.has_feature("mobile")
		elif not (event is InputEventKey and event.keycode in PHONE_KEYS):
			using_touch = false
	for action in _held.keys():
		if event.is_action_released(action):
			_held.erase(action)

## waits for the player to press something for [param slot], then calls [param done] with its name.
## with "" when they backed out: escape, start, a click or a tap, or something from the other slot.
## nothing else hears those presses. [param mouse] lets them pick a mouse button, and [param action] is
## who it's for ([method can_pick]). free what it gives
## back to stop waiting (then [param done] isn't called).
static func listen(slot: String, done: Callable, mouse := false, action := "") -> Node:
	var listener := Listener.new()
	listener.slot = slot
	listener.done = done
	listener.mouse = mouse
	listener.action = action
	# last under the root, so it hears input before any other node
	(Engine.get_main_loop() as SceneTree).root.add_child(listener)
	return listener


class Listener extends Node:
	var slot := KEYS
	var done: Callable
	var mouse := false
	var action := ""
	## the input that ended it: nobody hears that let go either.
	var _taken := ""
	## the stick ways already pushed when it started, till they're let go.
	var _pushed := {}
	var _give_up := 2.0
	var _ticked := 0

	func _init() -> void:
		name = "OmniControlListener"
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		for pad in Input.get_connected_joypads():
			for called in PAD_AXES:
				if Input.get_joy_axis(pad, PAD_AXES[called][0]) * PAD_AXES[called][1] > AXIS_PUSHED:
					_pushed[called] = true

	func _process(_delta: float) -> void:
		if not _taken.is_empty():
			_give_up -= OmniButtonTiming.real_step(_ticked)
		_ticked = Time.get_ticks_usec()
		if _give_up <= 0.0:
			queue_free()

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch and _taken.is_empty() and event.pressed:
			_finish("touch", "")
		var called := OmniControls.name_of(event)
		if not _taken.is_empty():
			_let_go(event, called)
			return
		if event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
			if absf(event.axis_value) < AXIS_PUSHED:
				for way in _pushed.keys():
					if PAD_AXES[way][0] == event.axis:
						_pushed.erase(way)
			elif not called.is_empty() and not _pushed.has(called):
				_finish(called, called if slot == PAD and _may(called) else "")
			return
		if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
			return
		if event.is_echo():
			get_viewport().set_input_as_handled()
		if event.is_echo() or not event.is_pressed():
			return
		# the wheel, or a button there's no name for
		if called.is_empty():
			get_viewport().set_input_as_handled()
			return
		var fits: bool = (event is InputEventJoypadButton) == (slot == PAD)
		if event is InputEventMouseButton and not mouse:
			fits = false
		_finish(called, called if fits and _may(called) else "")

	func _may(called: String) -> bool:
		return not OmniControls.reserved.has(called) if action.is_empty() else OmniControls.can_pick(action, called)

	func _finish(called: String, picked: String) -> void:
		_taken = called
		get_viewport().set_input_as_handled()
		if done.is_valid():
			done.call(picked)

	func _let_go(event: InputEvent, called: String) -> void:
		if event is InputEventScreenTouch and _taken == "touch":
			get_viewport().set_input_as_handled()
			if not event.pressed:
				queue_free()
			return
		if event is InputEventJoypadMotion and PAD_AXES.has(_taken) and PAD_AXES[_taken][0] == event.axis:
			get_viewport().set_input_as_handled()
			if absf(event.axis_value) < 0.3:
				queue_free()
			return
		if called == _taken and not event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
			if not event.is_pressed():
				queue_free()

#endregion
