class_name OmniButtonSound
extends RefCounted
## press, hover, focus, disabled-press and cancel sounds for OmniButton and the windows. a button
## picks each sound like this:
## 1. its own ([member OmniButton.press_sound], [member OmniButton.hover_sound], ...).
## 2. the theme's: godot 4.8 themes hold sounds, so set [code]pressed_sound[/code],
##    [code]hover_sound[/code], [code]focus_sound[/code], [code]pressed_disabled_sound[/code] or
##    [code]cancel_sound[/code] on the button's theme type variation (the theme has to declare it
##    as one), the [code]OmniButton[/code] type, or [code]Button[/code] (so one theme clicks for
##    stock buttons and OmniButtons alike).
## 3. the project's ([b]Project Settings > omni_button/sound[/b]).
## 2 and 3 only kick in for buttons you can press with [member OmniButton.use_default_sounds] on, so
## plain text OmniButtons stay quiet.
## a [member OmniOverlay] backing out on Esc or a backdrop click plays the cancel sound, and so does
## a button with [member OmniButton.cancel_button] on (Back, Close).
## all buttons share a few players, so a button doesn't carry its own.

enum Kind { PRESS, HOVER, CANCEL, FOCUS, DISABLED }

const PRESS_SETTING := "omni_button/sound/press_sound"
const HOVER_SETTING := "omni_button/sound/hover_sound"
const CANCEL_SETTING := "omni_button/sound/cancel_sound"
const FOCUS_SETTING := "omni_button/sound/focus_sound"
const DISABLED_SETTING := "omni_button/sound/disabled_sound"
const BUS_SETTING := "omni_button/sound/bus"
const PRESS_VOLUME_SETTING := "omni_button/sound/press_volume_db"
const HOVER_VOLUME_SETTING := "omni_button/sound/hover_volume_db"
const CANCEL_VOLUME_SETTING := "omni_button/sound/cancel_volume_db"
const FOCUS_VOLUME_SETTING := "omni_button/sound/focus_volume_db"
const DISABLED_VOLUME_SETTING := "omni_button/sound/disabled_volume_db"
## the engine's bus for theme sounds, used when neither the button nor [constant BUS_SETTING] names one.
const ENGINE_BUS_SETTING := "audio/buses/gui_theme_bus"

## kind -> [sound setting, volume setting, theme item name]. the theme names match godot's own buttons.
const KINDS := {
	Kind.PRESS: [PRESS_SETTING, PRESS_VOLUME_SETTING, &"pressed_sound"],
	Kind.HOVER: [HOVER_SETTING, HOVER_VOLUME_SETTING, &"hover_sound"],
	Kind.CANCEL: [CANCEL_SETTING, CANCEL_VOLUME_SETTING, &"cancel_sound"],
	Kind.FOCUS: [FOCUS_SETTING, FOCUS_VOLUME_SETTING, &"focus_sound"],
	Kind.DISABLED: [DISABLED_SETTING, DISABLED_VOLUME_SETTING, &"pressed_disabled_sound"],
}
## theme types an OmniButton looks in, after its own theme type variation.
const THEME_TYPES: Array[StringName] = [&"OmniButton", &"Button"]
## the inputs that move focus with keys or a gamepad. a focus sound only plays for these, so clicking
## a button or a menu grabbing focus when it opens doesn't make it.
const NAV_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

## the project defaults, loaded once. kind -> [stream, volume dB], plus "bus" -> the bus.
static var _defaults := {}
## stream -> its AudioStreamPlayer, so the same click can overlap itself.
static var _players := {}
## button instance id -> when it last played its disabled sound, in msec. a tap sends a touch and
## then a pretend mouse click, so without this a locked button would bump twice.
static var _last_disabled := {}
const DISABLED_GAP_MSEC := 150

## plays the press sound for [param o] (the cancel sound for a cancel button), if it has one.
static func press(o: OmniButton) -> void:
	_play(o, o.press_sound, Kind.CANCEL if o.cancel_button else Kind.PRESS)

## plays the hover sound for [param o], if it has one.
static func hover(o: OmniButton) -> void:
	_play(o, o.hover_sound, Kind.HOVER)

## plays the focus sound for [param o] when keys or a gamepad moved focus onto it.
static func focus(o: OmniButton) -> void:
	if not _navigating():
		return
	_play(o, o.focus_sound, Kind.FOCUS)

## plays the "can't press that" sound for [param o], pressed while disabled.
static func disabled(o: OmniButton) -> void:
	var now := Time.get_ticks_msec()
	var id := o.get_instance_id()
	if now - int(_last_disabled.get(id, -DISABLED_GAP_MSEC)) < DISABLED_GAP_MSEC:
		return
	_last_disabled[id] = now
	_play(o, o.disabled_sound, Kind.DISABLED)

## plays the cancel sound, for a window backing out: the project theme's, else the project setting's.
## [param from] just needs to be in the tree.
static func cancel(from: Node) -> void:
	if Engine.is_editor_hint() or from == null or not from.is_inside_tree():
		return
	var stream := _theme_sound(from, Kind.CANCEL)
	if stream == null:
		stream = _get_defaults()[Kind.CANCEL][0]
	if stream != null:
		_play_stream(from, stream, _get_defaults()["bus"], _get_defaults()[Kind.CANCEL][1])

## plays [param stream] on [param bus] at [param volume_db], on the same shared players (a settings
## slider's preview uses this). [param from] just needs to be in the tree.
static func play(from: Node, stream: AudioStream, bus: StringName = &"Master", volume_db := 0.0) -> void:
	if Engine.is_editor_hint() or stream == null or from == null or not from.is_inside_tree():
		return
	_play_stream(from, stream, bus, volume_db)

## the project default sounds again, after you change the project settings from code.
static func reload_defaults() -> void:
	_defaults = {}

## the sound [param o] would play for [param kind] and its volume, or [code][null, 0.0][/code].
## own sound first, then the theme's, then the project's.
static func pick(o: OmniButton, own: AudioStream, kind: Kind) -> Array:
	if own != null:
		return [own, o.sound_volume_db]
	if not o.use_default_sounds or not o._action_enabled(o.ACT_PRESSED):
		return [null, 0.0]
	var defaults := _get_defaults()
	# shared sounds (theme or project) play at the project's volume for that sound
	var stream := _theme_sound(o, kind)
	return [stream if stream != null else defaults[kind][0], defaults[kind][1]]

static func _play(o: OmniButton, own: AudioStream, kind: Kind) -> void:
	if Engine.is_editor_hint() or not o.is_inside_tree():
		return
	var picked := pick(o, own, kind)
	if picked[0] == null:
		return
	_play_stream(o, picked[0], o.sound_bus if o.sound_bus != &"" else _get_defaults()["bus"], picked[1])

## [param kind]'s sound from the theme [param from] sees, or null. a Control looks in its theme type
## variation, then [constant THEME_TYPES]; anything else (a window) looks in the project theme.
static func _theme_sound(from: Node, kind: Kind) -> AudioStream:
	var item: StringName = KINDS[kind][2]
	if from is Control:
		var c := from as Control
		var types: Array[StringName] = []
		if c.theme_type_variation != &"":
			types.append(c.theme_type_variation)
		types.append_array(THEME_TYPES)
		for t in types:
			if c.has_theme_sound(item, t):
				var s := c.get_theme_sound(item, t)
				if s != null:
					return s
		return null
	var project := ThemeDB.get_project_theme()
	if project == null:
		return null
	for t in THEME_TYPES:
		if project.has_sound(item, t) and project.get_sound(item, t) != null:
			return project.get_sound(item, t)
	return null

static func _navigating() -> bool:
	for action in NAV_ACTIONS:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

static func _play_stream(from: Node, stream: AudioStream, bus: StringName, volume_db: float) -> void:
	var player: AudioStreamPlayer = _players.get(stream)
	if player == null or not is_instance_valid(player):
		player = AudioStreamPlayer.new()
		player.name = "OmniButtonSound"
		player.stream = stream
		player.max_polyphony = 4
		player.process_mode = Node.PROCESS_MODE_ALWAYS # menus click while the game is paused
		from.get_tree().root.add_child(player)
		_players[stream] = player
	player.bus = bus
	player.volume_db = volume_db
	player.play()

static func _get_defaults() -> Dictionary:
	if _defaults.is_empty():
		for kind in KINDS:
			_defaults[kind] = [_load(ProjectSettings.get_setting(KINDS[kind][0], "")), float(ProjectSettings.get_setting(KINDS[kind][1], 0.0))]
		# empty bus falls back on the engine's theme sound bus, so stock and omni buttons share one
		var bus := str(ProjectSettings.get_setting(BUS_SETTING, ""))
		if bus == "":
			bus = str(ProjectSettings.get_setting(ENGINE_BUS_SETTING, "Master"))
		_defaults["bus"] = StringName(bus if bus != "" else "Master")
	return _defaults

static func _load(path: Variant) -> AudioStream:
	var p := str(path)
	return load(p) as AudioStream if p != "" and ResourceLoader.exists(p) else null
