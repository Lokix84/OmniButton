extends SceneTree
# checks OmniButton's press and hover sounds: a button's own sound wins, pressable buttons fall back
# on the project's sounds, plain text and opted out buttons stay quiet, and the bus is right.
# usage: godot --headless --path . -s res://addons/omni_button/dev/OmniButtonSoundValidation.gd

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var own_press := _tone(880.0)
	var own_hover := _tone(660.0)
	var def_press := _tone(440.0)
	var def_hover := _tone(330.0)
	var dir := "res://_omni_sound_test/"
	DirAccess.make_dir_recursive_absolute(dir)
	ResourceSaver.save(def_press, dir + "press.tres")
	ResourceSaver.save(def_hover, dir + "hover.tres")
	var old := [ProjectSettings.get_setting(OmniButtonSound.PRESS_SETTING, ""), ProjectSettings.get_setting(OmniButtonSound.HOVER_SETTING, ""), ProjectSettings.get_setting(OmniButtonSound.BUS_SETTING, "Master")]
	AudioServer.add_bus(AudioServer.bus_count)
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "TestUI")

	# no project sounds: nothing plays unless the button has its own
	_set_defaults("", "", "Master")
	var quiet := _button(true)
	OmniButtonInput._emit_pressed(quiet, "test")
	_check(not _playing(def_press), "no project sound set, a plain pressable button is quiet")
	var own := _button(true)
	own.press_sound = own_press
	own.hover_sound = own_hover
	OmniButtonInput._emit_pressed(own, "test")
	_check(_playing(own_press), "a button's own press sound plays")
	OmniButtonInput.on_mouse_entered(own)
	_check(_playing(own_hover), "a button's own hover sound plays")
	_check(_player(own_press).bus == &"Master", "own sounds use the project bus when the button doesn't set one")

	# project sounds on a bus
	_set_defaults(dir + "press.tres", dir + "hover.tres", "TestUI")
	var pressable := _button(true)
	OmniButtonInput._emit_pressed(pressable, "test")
	_check(_playing(_loaded(dir + "press.tres")), "a pressable button uses the project press sound")
	_check(_player(_loaded(dir + "press.tres")).bus == &"TestUI", "project sounds play on omni_button/sound/bus")
	_stop_all()
	OmniButtonInput.on_mouse_entered(pressable)
	_check(_playing(_loaded(dir + "hover.tres")), "a pressable button uses the project hover sound")
	_stop_all()
	var text_only := _button(false)
	OmniButtonInput.on_mouse_entered(text_only)
	_check(not _playing(_loaded(dir + "hover.tres")), "plain text (not pressable) doesn't get the project hover sound")
	var opted_out := _button(true)
	opted_out.use_default_sounds = false
	OmniButtonInput._emit_pressed(opted_out, "test")
	_check(not _playing(_loaded(dir + "press.tres")), "use_default_sounds off keeps it quiet")
	_stop_all()
	OmniButtonInput._emit_pressed(own, "test")
	_check(_playing(own_press) and not _playing(_loaded(dir + "press.tres")), "a button's own sound wins over the project's")
	own.sound_bus = &"Master"
	OmniButtonInput._emit_pressed(own, "test")
	_check(_player(own_press).bus == &"Master", "sound_bus picks the button's own bus over the project one")
	var disabled := _button(true)
	disabled.disabled = true
	_stop_all()
	OmniButtonInput.on_mouse_entered(disabled)
	_check(not _playing(_loaded(dir + "hover.tres")), "a disabled button doesn't play its hover sound")

	# the prebuilt text boxes you click to move on opt out
	for path in ["res://addons/omni_button/prebuilt/dialog/parts/omni_toast_item.tscn"]:
		var n = load(path).instantiate()
		_check(n.use_default_sounds == false, path.get_file() + " opts out of the project sounds")
		n.free()

	_set_defaults(old[0], old[1], old[2])
	for f in ["press.tres", "hover.tres"]:
		DirAccess.remove_absolute(dir + f)
	DirAccess.remove_absolute(dir)
	if _failures.is_empty():
		print("OmniButton sound validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniButton sound validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

func _button(pressable: bool) -> OmniButton:
	var b := OmniButton.new()
	b.size = Vector2(100, 40)
	b.text = "b"
	b.enable_pressed_actions = pressable
	root.add_child(b)
	return b

func _set_defaults(press: String, hover: String, bus: String) -> void:
	ProjectSettings.set_setting(OmniButtonSound.PRESS_SETTING, press)
	ProjectSettings.set_setting(OmniButtonSound.HOVER_SETTING, hover)
	ProjectSettings.set_setting(OmniButtonSound.BUS_SETTING, bus)
	OmniButtonSound.reload_defaults()

func _loaded(path: String) -> AudioStream:
	return load(path) as AudioStream

func _player(stream: AudioStream) -> AudioStreamPlayer:
	return OmniButtonSound._players.get(stream)

func _playing(stream: AudioStream) -> bool:
	var p := _player(stream)
	return p != null and p.playing

func _stop_all() -> void:
	for p in OmniButtonSound._players.values():
		if is_instance_valid(p):
			p.stop()

## a short beep, so the test doesn't need a sound file.
func _tone(freq: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var rate := 22050
	for i in int(rate * 0.2):
		var v := int(sin(TAU * freq * i / rate) * 12000.0)
		data.append(v & 0xff)
		data.append((v >> 8) & 0xff)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
