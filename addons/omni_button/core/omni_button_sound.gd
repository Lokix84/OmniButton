class_name OmniButtonSound
extends RefCounted
## press, hover and cancel sounds for OmniButton and the windows. a button's own
## [member OmniButton.press_sound] / [member OmniButton.hover_sound] win, otherwise it uses the project's
## ([b]Project Settings > omni_button/sound[/b]) if it's a button you can press and
## [member OmniButton.use_default_sounds] is on. plain text OmniButtons stay quiet.
## a [member OmniOverlay] backing out on Esc or a backdrop click plays the cancel sound, and so does
## a button with [member OmniButton.cancel_button] on (Back, Close).
## all buttons share a few players, so a button doesn't carry its own.

const PRESS_SETTING := "omni_button/sound/press_sound"
const HOVER_SETTING := "omni_button/sound/hover_sound"
const CANCEL_SETTING := "omni_button/sound/cancel_sound"
const BUS_SETTING := "omni_button/sound/bus"
const PRESS_VOLUME_SETTING := "omni_button/sound/press_volume_db"
const HOVER_VOLUME_SETTING := "omni_button/sound/hover_volume_db"
const CANCEL_VOLUME_SETTING := "omni_button/sound/cancel_volume_db"

## the project defaults, loaded once. [press, hover, cancel, bus, press dB, hover dB, cancel dB]
static var _defaults: Array = []
## stream -> its AudioStreamPlayer, so the same click can overlap itself.
static var _players := {}

## plays the press sound for [param o] (the cancel sound for a cancel button), if it has one.
static func press(o: OmniButton) -> void:
	_play(o, o.press_sound, 2 if o.cancel_button else 0)

## plays the hover sound for [param o], if it has one.
static func hover(o: OmniButton) -> void:
	_play(o, o.hover_sound, 1)

## plays the project cancel sound, for a window backing out. [param from] just needs to be in the tree.
static func cancel(from: Node) -> void:
	if Engine.is_editor_hint() or from == null or not from.is_inside_tree():
		return
	var defaults := _get_defaults()
	if defaults[2] != null:
		_play_stream(from, defaults[2], defaults[3], defaults[6])

## plays [param stream] on [param bus] at [param volume_db], on the same shared players (a settings
## slider's preview uses this). [param from] just needs to be in the tree.
static func play(from: Node, stream: AudioStream, bus: StringName = &"Master", volume_db := 0.0) -> void:
	if Engine.is_editor_hint() or stream == null or from == null or not from.is_inside_tree():
		return
	_play_stream(from, stream, bus, volume_db)

## the project default sounds again, after you change the project settings from code.
static func reload_defaults() -> void:
	_defaults = []

static func _play(o: OmniButton, own: AudioStream, which: int) -> void:
	if Engine.is_editor_hint() or not o.is_inside_tree():
		return
	var stream := own
	var defaults := _get_defaults()
	# its own sound plays at its own volume, a project sound at the project's volume for that sound
	var volume := o.sound_volume_db
	if stream == null and o.use_default_sounds and o._action_enabled(o.ACT_PRESSED):
		stream = defaults[which]
		volume = defaults[4 + which]
	if stream == null:
		return
	_play_stream(o, stream, o.sound_bus if o.sound_bus != &"" else defaults[3], volume)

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

static func _get_defaults() -> Array:
	if _defaults.is_empty():
		_defaults = [
			_load(ProjectSettings.get_setting(PRESS_SETTING, "")),
			_load(ProjectSettings.get_setting(HOVER_SETTING, "")),
			_load(ProjectSettings.get_setting(CANCEL_SETTING, "")),
			StringName(str(ProjectSettings.get_setting(BUS_SETTING, "Master"))),
			float(ProjectSettings.get_setting(PRESS_VOLUME_SETTING, 0.0)),
			float(ProjectSettings.get_setting(HOVER_VOLUME_SETTING, 0.0)),
			float(ProjectSettings.get_setting(CANCEL_VOLUME_SETTING, 0.0)),
		]
	return _defaults

static func _load(path: Variant) -> AudioStream:
	var p := str(path)
	return load(p) as AudioStream if p != "" and ResourceLoader.exists(p) else null
