extends SceneTree
# checks OmniButton's press, hover, focus, disabled and cancel sounds: a button's own sound wins,
# then the theme's, then the project's; plain text and opted out buttons stay quiet, the bus is
# right, focus only sounds for key/gamepad moves, and Back buttons and windows backing out play the
# cancel sound.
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
	ResourceSaver.save(_tone(220.0), dir + "cancel.tres")
	var old_cancel = ProjectSettings.get_setting(OmniButtonSound.CANCEL_SETTING, "")
	var old := [ProjectSettings.get_setting(OmniButtonSound.PRESS_SETTING, ""), ProjectSettings.get_setting(OmniButtonSound.HOVER_SETTING, ""), ProjectSettings.get_setting(OmniButtonSound.BUS_SETTING, "")]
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

	# volumes: each project sound has its own, a button's own sound uses the button's
	ProjectSettings.set_setting(OmniButtonSound.PRESS_VOLUME_SETTING, -6.0)
	ProjectSettings.set_setting(OmniButtonSound.HOVER_VOLUME_SETTING, -2.0)
	OmniButtonSound.reload_defaults()
	OmniButtonInput._emit_pressed(pressable, "test")
	_check(is_equal_approx(_player(_loaded(dir + "press.tres")).volume_db, -6.0), "the project press sound plays at press_volume_db")
	OmniButtonInput.on_mouse_entered(pressable)
	_check(is_equal_approx(_player(_loaded(dir + "hover.tres")).volume_db, -2.0), "the project hover sound plays at hover_volume_db")
	own.sound_volume_db = -10.0
	OmniButtonInput._emit_pressed(own, "test")
	_check(is_equal_approx(_player(own_press).volume_db, -10.0), "a button's own sound plays at its sound_volume_db")
	ProjectSettings.set_setting(OmniButtonSound.PRESS_VOLUME_SETTING, 0.0)
	ProjectSettings.set_setting(OmniButtonSound.HOVER_VOLUME_SETTING, 0.0)
	OmniButtonSound.reload_defaults()

	# cancel: Back buttons and windows backing out
	ProjectSettings.set_setting(OmniButtonSound.CANCEL_SETTING, dir + "cancel.tres")
	OmniButtonSound.reload_defaults()
	var cancel_sound := _loaded(dir + "cancel.tres")
	_stop_all()
	var back := _button(true)
	back.cancel_button = true
	OmniButtonInput._emit_pressed(back, "test")
	_check(_playing(cancel_sound) and not _playing(_loaded(dir + "press.tres")), "a cancel button plays the cancel sound, not the press sound")
	ProjectSettings.set_setting(OmniButtonSound.CANCEL_VOLUME_SETTING, -4.0)
	OmniButtonSound.reload_defaults()
	OmniButtonInput._emit_pressed(back, "test")
	_check(is_equal_approx(_player(cancel_sound).volume_db, -4.0), "the cancel sound plays at cancel_volume_db")
	ProjectSettings.set_setting(OmniButtonSound.CANCEL_VOLUME_SETTING, 0.0)
	OmniButtonSound.reload_defaults()
	_stop_all()
	var popup: OmniPopup = load("res://addons/omni_button/prebuilt/dialog/windows/popup/omni_popup.tscn").instantiate()
	root.add_child(popup)
	popup.choose("Which?", PackedStringArray(["A", "B"]))
	for i in 5: await process_frame
	popup._cancel_with_sound()
	_check(_playing(cancel_sound), "Esc on a popup you can cancel plays the cancel sound")
	for i in 30: await process_frame
	_stop_all()
	popup.allow_cancel = false
	popup.choose("Which?", PackedStringArray(["A", "B"]))
	for i in 5: await process_frame
	popup._cancel_with_sound()
	_check(not _playing(cancel_sound), "no cancel sound when the popup can't be cancelled")
	popup.queue_free()
	for path in ["res://addons/omni_button/prebuilt/menus/screens/omni_catalog_menu_stylized.tscn", "res://addons/omni_button/prebuilt/menus/screens/omni_options_menu.tscn"]:
		var menu = load(path).instantiate()
		root.add_child(menu)
		await process_frame
		_check(menu.back_button.cancel_button, path.get_file() + "'s Back button plays the cancel sound")
		menu.queue_free()
	ProjectSettings.set_setting(OmniButtonSound.CANCEL_SETTING, old_cancel)
	await _check_theme_sounds(dir)

	_set_defaults(old[0], old[1], old[2])
	for f in ["press.tres", "hover.tres", "cancel.tres"]:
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

## godot 4.8 theme sounds, focus, disabled presses and the engine's theme bus.
func _check_theme_sounds(dir: String) -> void:
	var project_press := _loaded(dir + "press.tres")
	var t_press := _tone(500.0)
	var t_var := _tone(520.0)
	var t_stock := _tone(540.0)
	var t_hover := _tone(560.0)
	var t_focus := _tone(580.0)
	var t_nope := _tone(600.0)
	var t_cancel := _tone(620.0)
	var theme := Theme.new()
	theme.set_sound(&"pressed_sound", &"OmniButton", t_press)
	theme.set_sound(&"hover_sound", &"Button", t_hover)
	theme.set_sound(&"pressed_sound", &"FancyButton", t_var)
	theme.set_type_variation(&"FancyButton", &"OmniButton") # godot only finds a variation the theme declares
	theme.set_sound(&"focus_sound", &"OmniButton", t_focus)
	theme.set_sound(&"pressed_disabled_sound", &"OmniButton", t_nope)
	theme.set_sound(&"cancel_sound", &"OmniButton", t_cancel)
	_set_defaults(dir + "press.tres", dir + "hover.tres", "TestUI")

	_stop_all()
	var themed := _button(true)
	themed.theme = theme
	OmniButtonInput._emit_pressed(themed, "test")
	_check(_playing(t_press) and not _playing(project_press), "the theme's OmniButton pressed_sound wins over the project's")
	OmniButtonInput.on_mouse_entered(themed)
	_check(_playing(t_hover), "a sound set on the stock Button type reaches OmniButtons too")
	var fancy := _button(true)
	fancy.theme = theme
	fancy.theme_type_variation = &"FancyButton"
	OmniButtonInput._emit_pressed(fancy, "test")
	_check(_playing(t_var), "the button's theme type variation wins over the OmniButton type")
	var own := _button(true)
	own.theme = theme
	var mine := _tone(700.0)
	own.press_sound = mine
	_stop_all()
	OmniButtonInput._emit_pressed(own, "test")
	_check(_playing(mine) and not _playing(t_press), "a button's own sound wins over the theme's")
	var text_only := _button(false)
	text_only.theme = theme
	_stop_all()
	OmniButtonInput._emit_pressed(text_only, "test")
	_check(not _playing(t_press), "plain text ignores the theme's sounds")
	ProjectSettings.set_setting(OmniButtonSound.PRESS_VOLUME_SETTING, -5.0)
	OmniButtonSound.reload_defaults()
	OmniButtonInput._emit_pressed(themed, "test")
	_check(is_equal_approx(_player(t_press).volume_db, -5.0), "a theme sound plays at the project's volume for it")
	ProjectSettings.set_setting(OmniButtonSound.PRESS_VOLUME_SETTING, 0.0)
	OmniButtonSound.reload_defaults()

	# focus: only when keys or a gamepad move it
	var a := _button(true)
	a.theme = theme
	a.focus_mode = Control.FOCUS_ALL
	var b := _button(true)
	b.theme = theme
	b.focus_mode = Control.FOCUS_ALL
	await process_frame
	_stop_all()
	a.grab_focus()
	_check(not _playing(t_focus), "grabbing focus from code (a menu opening) is quiet")
	Input.action_press(&"ui_down")
	b.grab_focus()
	_check(_playing(t_focus), "focus moved by a navigation key plays the focus sound")
	Input.action_release(&"ui_down")
	await process_frame
	b.release_focus()

	# disabled: pressing a locked button bumps
	var locked := _button(true)
	locked.theme = theme
	locked.disabled = true
	_stop_all()
	OmniButtonInput.gui_input(locked, _click(locked, false))
	_check(not _playing(t_nope), "moving over a disabled button doesn't bump")
	OmniButtonInput.gui_input(locked, _click(locked, true))
	_check(_playing(t_nope), "pressing a disabled button plays the theme's pressed_disabled_sound")
	var before: int = OmniButtonSound._last_disabled[locked.get_instance_id()]
	OmniButtonInput.gui_input(locked, _click(locked, true))
	_check(OmniButtonSound._last_disabled[locked.get_instance_id()] == before, "a second press right after (a touch's pretend click) doesn't bump again")
	_stop_all()
	OmniButtonInput.gui_input(themed, _click(themed, true))
	_check(not _playing(t_nope), "an enabled button doesn't play the disabled sound")
	var nope_project := _tone(640.0)
	ResourceSaver.save(nope_project, dir + "nope.tres")
	ProjectSettings.set_setting(OmniButtonSound.DISABLED_SETTING, dir + "nope.tres")
	OmniButtonSound.reload_defaults()
	var plain_locked := _button(true)
	plain_locked.disabled = true
	OmniButtonInput.gui_input(plain_locked, _click(plain_locked, true))
	_check(_playing(_loaded(dir + "nope.tres")), "with no theme sound, a disabled press uses omni_button/sound/disabled_sound")
	ProjectSettings.set_setting(OmniButtonSound.DISABLED_SETTING, "")
	DirAccess.remove_absolute(dir + "nope.tres")

	# cancel from a themed control
	_stop_all()
	OmniButtonSound.cancel(themed)
	_check(_playing(t_cancel), "backing out from a themed control plays the theme's cancel_sound")

	# bus: an empty omni_button/sound/bus falls back on the engine's gui_theme_bus
	var old_engine_bus = ProjectSettings.get_setting(OmniButtonSound.ENGINE_BUS_SETTING, "Master")
	ProjectSettings.set_setting(OmniButtonSound.ENGINE_BUS_SETTING, "TestUI")
	_set_defaults(dir + "press.tres", dir + "hover.tres", "")
	OmniButtonInput._emit_pressed(themed, "test")
	_check(_player(t_press).bus == &"TestUI", "an empty omni bus plays on audio/buses/gui_theme_bus")
	ProjectSettings.set_setting(OmniButtonSound.ENGINE_BUS_SETTING, old_engine_bus)
	OmniButtonSound.reload_defaults()

func _click(b: OmniButton, pressed: bool) -> InputEvent:
	if not pressed:
		var m := InputEventMouseMotion.new()
		m.global_position = b.get_global_rect().get_center()
		m.position = m.global_position
		return m
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.global_position = b.get_global_rect().get_center()
	e.position = e.global_position
	return e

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
