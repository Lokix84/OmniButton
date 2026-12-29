extends SceneTree
# checks the menus (prebuilt/menus/): OmniSettings (define, apply, save / load, reset), the title
# screen, the pause menu (opening on esc / start, pausing, confirming before quitting), the options
# screen (rows built from the settings, sliders, choices, tabs, reset, saving), the OmniMenus autoload
# script and the demo. input goes through Input.parse_input_event like a real keyboard or controller.
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/menus/dev/OmniMenusValidation.gd

const M := "res://addons/omni_button/prebuilt/menus/"
const TEST_SETTINGS := "user://omni_menus_validation.cfg"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1152, 648)
	# never touch the real settings file.
	ProjectSettings.set_setting(OmniSettings.PATH_SETTING, TEST_SETTINGS)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	_add_gamepad_accept()

	_check_settings()
	await _check_title()
	await _check_pause()
	await _check_options()
	await _check_groups()
	await _check_custom_pages()
	await _check_controls()
	await _check_add_item()
	await _check_autoload()
	await _check_stylized()
	await _check_when_tall()
	await _check_catalog()
	await _check_demo()
	await _check_settings_file()
	await _check_save_guard()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	if _failures.is_empty():
		print("OmniMenus validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniMenus validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

## a stylized menu on a tall screen (OmniMenuStylizer.when_tall), and back when it turns wide.
func _check_when_tall() -> void:
	var scene := load(M + "screens/omni_pause_menu_stylized.tscn") as PackedScene
	var pause: OmniPauseMenu = scene.instantiate()
	pause.animation_duration = 0.0
	pause.pause_tree = false
	root.add_child(pause)
	await process_frame
	var stylizer: OmniMenuStylizer = pause.get_node("Stylizer")
	var bands: OmniMenuBands = stylizer.bands
	var wide_shape := bands.shape
	var first: OmniButton = pause.get_items()[0]
	_screen(Vector2i(360, 640))
	await process_frame
	await process_frame
	_check(stylizer.when_tall == OmniMenuStylizer.TallLayout.FULL_WIDTH, "when_tall: the stylized pause menu goes full width on a tall screen")
	_check(bands.shape == OmniMenuBands.Shape.FULL and (pause.items_box as OmniStaircaseContainer).step == 0.0, "when_tall: full screen bands and a straight list")
	_check(first.custom_minimum_size.x > stylizer.item_size_px.x and first.label_horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "when_tall: wide items with their text centered (%s)" % first.custom_minimum_size)
	_screen(Vector2i(1152, 648))
	await process_frame
	await process_frame
	_check(bands.shape == wide_shape and first.custom_minimum_size.x == stylizer.item_size_px.x, "when_tall: turning wide puts the scene's layout back")
	pause.queue_free()
	# the bottom half, like a hub's menu over its map
	pause = scene.instantiate()
	pause.animation_duration = 0.0
	pause.pause_tree = false
	var bottom: OmniMenuStylizer = pause.get_node("Stylizer")
	bottom.when_tall = OmniMenuStylizer.TallLayout.BOTTOM
	bottom.tall_share = 0.6
	bottom.tall_text_scale = 2.0
	bottom.tall_item_scale = 1.25
	# small enough to still fit across the screen at twice the size
	bottom.title_size = 32
	_screen(Vector2i(360, 640))
	root.add_child(pause)
	await process_frame
	await process_frame
	var panel := pause.panel
	_check(is_equal_approx(panel.anchor_top, 0.4) and panel.anchor_left == 0.0 and panel.anchor_right == 1.0 and panel.anchor_bottom == 1.0, "when_tall: BOTTOM puts the panel across tall_share of the screen")
	var big: OmniButton = pause.get_items()[0]
	_check(big.fixed_font_size == bottom.item_size * 2, "when_tall: tall_text_scale makes the text bigger (%d)" % big.fixed_font_size)
	var title_px: int = bottom.title_label.get_theme_font_size(&"font_size")
	_check(title_px == bottom.title_size * 2, "when_tall: and the title (%d)" % title_px)
	bottom.title_size = 200
	bottom.apply_look()
	var fitted: int = bottom.title_label.get_theme_font_size(&"font_size")
	var title_wide := func(px: int) -> float: return bottom._font.get_string_size(bottom.title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	# (a few sizes up, since letters round to whole pixels)
	_check(fitted < 200 and title_wide.call(fitted) <= bottom._room_across() and title_wide.call(fitted + 3) > bottom._room_across(), "when_tall: a title too wide for the screen shrinks till it just fits (%d)" % fitted)
	bottom.title_size = 32
	bottom.apply_look()
	_check(big.custom_minimum_size.y == roundf(bottom.item_size_px.y * 1.25), "when_tall: tall_item_scale sets the items' height apart from the text (%s)" % big.custom_minimum_size)
	# a popup layout keeps its text unless tall_popup_too
	var tall_look := pause.get_dialog_theme()
	var popup_look := tall_look.duplicate() as OmniDialogTheme
	popup_look.pause_layout = OmniDialogTheme.PauseLayout.POPUP
	pause.dialog_theme = popup_look
	bottom.apply_look()
	await process_frame
	await process_frame
	_check(big.fixed_font_size == bottom.item_size, "when_tall: a popup keeps its text size (%d)" % big.fixed_font_size)
	bottom.tall_popup_too = true
	bottom.widen_to_fit = true
	bottom.apply_look()
	await process_frame
	await process_frame
	_check(big.fixed_font_size == bottom.item_size * 2 and pause.panel.size.x <= pause.root_control.size.x, "when_tall: tall_popup_too makes a popup's text bigger too, and it stays on screen (%d, %s)" % [big.fixed_font_size, pause.panel.size])
	bottom.tall_popup_too = false
	bottom.widen_to_fit = false
	pause.dialog_theme = tall_look
	bottom.apply_look()
	_screen(Vector2i(1152, 648))
	await process_frame
	await process_frame
	_check(panel.anchor_top == 0.0 and big.fixed_font_size == bottom.item_size and bottom.title_label.get_theme_font_size(&"font_size") == bottom.title_size, "when_tall: and back when it turns wide")
	pause.queue_free()
	await process_frame

## the screen turned to [param size] (with the project's stretch on, the layout size turns too).
func _screen(size: Vector2i) -> void:
	var stretched := root.content_scale_size != Vector2i.ZERO
	root.size = size
	if stretched:
		root.content_scale_size = size

func _check_save_guard() -> void:
	# in the editor the look and the stylizer style the menu for the preview. saving mustn't keep any
	# of that (it baked fonts and colors into scenes, megabytes of glyph images included).
	OmniOverlay.track_styling = true
	var menu: OmniPauseMenu = load(M + "screens/omni_pause_menu_stylized.tscn").instantiate()
	menu.dialog_theme = load("res://addons/omni_button/prebuilt/style/looks/omni_dialog_bold.tres")
	root.add_child(menu)
	await _frames(2)
	var resume := menu.get_item(&"resume")
	var quit_item := menu.get_item(&"quit_to_title")
	var bands: OmniMenuBands = (menu.get_node("Stylizer") as OmniMenuStylizer).bands
	_check(resume.label_font != null and bands.band_color == menu.get_dialog_theme().menu_band_color, "save guard: the menu is styled for the preview")
	quit_item.fixed_font_size = 51 # a change made by hand after the styling
	menu.notification(Node.NOTIFICATION_EDITOR_PRE_SAVE)
	var packed := PackedScene.new()
	packed.pack(menu)
	var path := "user://omni_menus_validation_saved.tscn"
	ResourceSaver.save(packed, path)
	var text := FileAccess.get_file_as_string(path)
	_check(not text.contains("FontVariation") and not text.contains("FontFile") and not text.contains("label_font"), "save guard: the saved scene has none of the styling's fonts")
	_check(not text.contains("band_color") and not text.contains("theme_override_colors/font_shadow_color"), "save guard: or its colors")
	_check(text.contains("fixed_font_size = 51"), "save guard: a value changed by hand gets saved")
	menu.notification(Node.NOTIFICATION_EDITOR_POST_SAVE)
	_check(resume.label_font != null and bands.band_color == menu.get_dialog_theme().menu_band_color and quit_item.fixed_font_size == 51, "save guard: after saving the preview is styled again")
	OmniOverlay.track_styling = false
	menu.queue_free()
	await _frames(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check_settings_file() -> void:
	var path := "user://omni_menus_validation_settings.json"
	var target := Node2D.new()
	target.name = "SettingsTarget"
	root.add_child(target)
	var data := {
		"settings": [
			{"key": "filetest/level", "default": 2, "type": "int", "page": "FileTest", "label": "Level",
				"choices": [["One", 1], ["Two", 2], ["Three", 3]]},
			{"key": "filetest/speed", "default": 1.0, "page": "FileTest", "min": 0.5, "max": 2.0, "step": 0.1,
				"format": "x%.1f", "apply": "engine:time_scale"},
			{"key": "filetest/turn", "default": 0.0, "hidden": true, "apply": "node:/root/SettingsTarget:rotation"},
			{"key": "filetest/spin", "default": 0.0, "hidden": true, "apply": "node:/root/SettingsTarget:rotate"},
			{"key": "filetest/flag", "default": true, "page": "FileTest", "apply": "project:omni_test/flag"},
			{"label": "no key"},
		],
		"pages": [
			{"page": "FileCredits", "scene": "res://addons/omni_button/prebuilt/dialog/parts/omni_option_button.tscn"},
			{"page": "FileDev", "scene": "res://addons/omni_button/prebuilt/dialog/parts/omni_option_button.tscn", "debug_only": true},
		],
		"page_order": ["FileTest", "Audio"],
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var count := OmniSettings.define_from_file(path)
	_check(count == 5, "settings file: defines every entry that has a key and a default")
	_check(typeof(OmniSettings.get_value("filetest/level")) == TYPE_INT and OmniSettings.get_value("filetest/level") == 2, "settings file: type int makes the default an int")
	var level := OmniSettings.get_definition("filetest/level")
	_check(level["kind"] == OmniSettings.Kind.CHOICE and typeof(level["choices"][0][1]) == TYPE_INT, "settings file: choices become a choice row with int values")
	OmniSettings.set_value("filetest/speed", 1.5)
	_check(is_equal_approx(Engine.time_scale, 1.5), "settings file: engine: applies to an Engine property")
	OmniSettings.set_value("filetest/speed", 1.0)
	OmniSettings.set_value("filetest/turn", 0.5)
	_check(is_equal_approx(target.rotation, 0.5), "settings file: node: sets a property on the node")
	OmniSettings.set_value("filetest/spin", 0.25)
	_check(is_equal_approx(target.rotation, 0.75), "settings file: node: calls a method of that name")
	OmniSettings.set_value("filetest/flag", false)
	_check(ProjectSettings.get_setting("omni_test/flag") == false, "settings file: project: sets a project setting")
	var format: Callable = OmniSettings.get_definition("filetest/speed")["format"]
	_check(format.call(1.5) == "x1.5", "settings file: format strings turn into slider text")
	_check(OmniSettings.get_pages().has("FileTest") and not OmniSettings.get_pages().has("filetest"), "settings file: pages come from the entries")
	_check(OmniSettings.page_order == PackedStringArray(["FileTest", "Audio"]) and OmniSettings.get_pages()[0] == "FileTest", "settings file: page_order sets the tab order")
	OmniSettings.page_order = PackedStringArray()
	var pages := OmniOptionsMenu.get_custom_pages().map(func(p): return p["page"])
	_check(pages.has("FileCredits") and pages.has("FileDev"), "settings file: scene pages get defined (debug_only shows in a debug build)")
	_check(OmniSettings.define_from_file("user://does_not_exist.json") == 0, "settings file: a missing file defines nothing")
	# a game changing a built-in's default from its file keeps the built-in's choices and apply
	var before := OmniSettings.get_definition("display/window_size")
	var was: Variant = OmniSettings.get_value("display/window_size")
	OmniSettings._file_values.erase("display/window_size") # a saved value would rightly win over the new default
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"settings": [{"key": "display/window_size", "default": 1, "type": "int"}]}))
	f.close()
	OmniSettings.define_from_file(path)
	var after := OmniSettings.get_definition("display/window_size")
	_check(after["default"] == 1 and after["choices"] == before["choices"] and after["apply"] == before["apply"] and after["page"] == "Display", "settings file: redefining a built-in only changes what the entry gives")
	_check(was != 0 or OmniSettings.get_value("display/window_size") == 1, "settings file: a value still on the old default follows the new one (was %s, now %s)" % [was, OmniSettings.get_value("display/window_size")])
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"settings": [{"key": "display/window_size", "default": 0, "type": "int"}]}))
	f.close()
	OmniSettings.define_from_file(path)
	OmniSettings.set_value("display/window_size", was)
	# a saved slider value past a range made smaller since loads as the end of the range
	OmniSettings._file_values["omni_test/speed"] = 5.0
	OmniSettings.define("omni_test/speed", 1.0, {"min": 0.25, "max": 2.0})
	_check(is_equal_approx(float(OmniSettings.get_value("omni_test/speed")), 2.0), "settings file: a saved slider value past its max loads as the max (got %s)" % OmniSettings.get_value("omni_test/speed"))
	OmniSettings._file_values.erase("omni_test/speed")
	OmniSettings._defs.erase("omni_test/speed")
	OmniSettings._values.erase("omni_test/speed")
	OmniOptionsMenu.remove_page("FileCredits")
	OmniOptionsMenu.remove_page("FileDev")
	ProjectSettings.set_setting("omni_test/flag", null)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	target.queue_free()
	await _frames(1)

func _check_settings() -> void:
	_check(OmniSettings.get_pages() == PackedStringArray(["Audio", "Display", "Gameplay"]), "settings: built-in pages in order")
	OmniSettings.page_order = PackedStringArray(["Gameplay", "Nope", "Audio"])
	_check(OmniSettings.get_pages() == PackedStringArray(["Gameplay", "Audio", "Display"]), "settings: page_order puts its tabs first, the rest after")
	_check(OmniSettings.sort_pages(PackedStringArray(["Credits", "Audio", "Gameplay"])) == PackedStringArray(["Gameplay", "Audio", "Credits"]), "settings: sort_pages places pages that aren't settings pages too")
	OmniSettings.page_order = PackedStringArray()
	_check(OmniSettings.get_value("audio/music") == 0.8 and OmniSettings.get_value("gameplay/text_speed") == 1.0, "settings: built-in defaults")
	# windowed size: biggest whole multiple of 640x360 that fits the room left on the screen
	_check(OmniSettings.window_base_size == Vector2i(640, 360), "settings: windowed base size is 640x360")
	var sizes: Array = OmniSettings.get_definition("display/window_size")["choices"]
	_check(OmniSettings.get_value("display/window_size") == 0 and sizes[0] == ["Fit screen", 0] and sizes[1] == ["640x360", 1] and sizes[2] == ["1280x720", 2], "settings: window size offers Fit screen, then multiples of 640x360")
	OmniSettings.set_window_base_size(Vector2i(320, 180))
	_check(OmniSettings.get_definition("display/window_size")["choices"][1] == ["320x180", 1], "settings: a new base size rebuilds the choices")
	OmniSettings.set_window_base_size(Vector2i(640, 360))
	_check(OmniSettings.fitted_window_size(Vector2i(1904, 993)) == Vector2i(1280, 720), "settings: a 1080p screen gets a 1280x720 window")
	_check(OmniSettings.fitted_window_size(Vector2i(2544, 1393)) == Vector2i(1920, 1080), "settings: a 1440p screen gets 1920x1080")
	_check(OmniSettings.fitted_window_size(Vector2i(600, 300)) == Vector2i(640, 360), "settings: a tiny screen still gets the base size")
	# the window going fullscreen some other way (godot's Alt+Enter) ends up in the setting too
	if OmniSettings._can_change_window() and OmniSettings.get_value("display/window_mode") == "windowed":
		var seen := []
		var spy := func(k, v): seen.append([k, v])
		OmniSettings.watch(spy)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		OmniSettings.sync_window_mode()
		_check(OmniSettings.get_value("display/window_mode") == "fullscreen" and seen == [["display/window_mode", "fullscreen"]], "settings: fullscreen from outside the options gets picked up")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		OmniSettings.sync_window_mode()
		_check(OmniSettings.get_value("display/window_mode") == "windowed", "settings: and so does going back to a window")
		OmniSettings.unwatch(spy)
	var seen := []
	var watcher := func(key: String, value: Variant): seen.append([key, value])
	OmniSettings.watch(watcher)
	OmniSettings.set_value("audio/music", 0.5)
	var music_bus := AudioServer.get_bus_index("Music")
	var base := OmniSettings.get_bus_base_db("Music")
	var db := AudioServer.get_bus_volume_db(music_bus)
	_check(absf(db - (base + linear_to_db(0.5))) < 0.01, "settings: a volume applies to its audio bus")
	OmniSettings.set_bus_base_db("Music", -10.0)
	_check(absf(AudioServer.get_bus_volume_db(music_bus) - (-10.0 + linear_to_db(0.5))) < 0.01, "settings: the slider is a percent of the bus's own level")
	OmniSettings.set_value("audio/music", 1.0)
	_check(absf(AudioServer.get_bus_volume_db(music_bus) - -10.0) < 0.01, "settings: 100% plays the bus at its own level")
	OmniSettings.set_bus_base_db("Music", base)
	OmniSettings.set_value("audio/music", 0.0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "settings: zero volume mutes the bus")
	OmniSettings.set_value("gameplay/text_speed", 2.0)
	_check(OmniTextWindow.text_speed_scale == 2.0, "settings: text speed applies to the dialog windows")
	_check(seen.size() == 4 and seen[3] == ["gameplay/text_speed", 2.0], "settings: watchers hear every change")
	OmniSettings.unwatch(watcher)

	var applied := [null]
	OmniSettings.define("gameplay/screen_shake", true, {"page": "Gameplay", "label": "Screen shake", "apply": func(v): applied[0] = v})
	_check(OmniSettings.get_definition("gameplay/screen_shake")["kind"] == OmniSettings.Kind.TOGGLE, "settings: a bool setting is shown as a toggle")
	OmniSettings.set_value("gameplay/screen_shake", false)
	_check(applied[0] == false, "settings: a game-defined setting calls its apply function")
	var keys := OmniSettings.get_definitions("Gameplay").map(func(d): return d["key"])
	_check(keys == ["gameplay/text_speed", "gameplay/screen_shake"], "settings: game-defined settings join their page, in order")

	OmniSettings.save()
	OmniSettings.set_value("audio/music", 0.9)
	OmniSettings.load_settings()
	_check(OmniSettings.get_value("audio/music") == 0.0 and OmniSettings.get_value("gameplay/screen_shake") == false, "settings: save and load round-trip")
	OmniSettings.reset_to_defaults("Audio")
	_check(OmniSettings.get_value("audio/music") == 0.8 and OmniSettings.get_value("gameplay/text_speed") == 2.0, "settings: reset_to_defaults only resets that page")
	OmniSettings.reset_to_defaults()
	_check(OmniTextWindow.text_speed_scale == 1.0 and applied[0] == true, "settings: a full reset applies every default")

	# a setting defined after the file loaded (the normal case for a game's own settings).
	var file := ConfigFile.new()
	file.set_value("game", "late", 7)
	file.set_value("game", "never_defined", "keep me")
	file.save(TEST_SETTINGS)
	OmniSettings.load_settings()
	var late := [null]
	OmniSettings.define("game/late", 1, {"apply": func(v): late[0] = v})
	_check(OmniSettings.get_value("game/late") == 7 and late[0] == 7, "settings: defining after load picks up the saved value and applies it")
	OmniSettings.save()
	var saved := ConfigFile.new()
	saved.load(TEST_SETTINGS)
	_check(saved.get_value("game", "never_defined", "") == "keep me", "settings: saving keeps saved settings nothing has defined yet")

func _check_title() -> void:
	var title: OmniTitleMenu = load(M + "screens/omni_title_menu.tscn").instantiate()
	title.animation_duration = 0.0
	root.add_child(title)
	await _frames(3)
	_check(title.is_open(), "title: opens by itself")
	_check(not title.get_item(&"continue").visible and title.get_item(&"start").visible, "title: Continue is hidden until can_continue")
	title.can_continue = true
	_check(title.get_item(&"continue").visible, "title: can_continue shows Continue")
	_check(root.gui_get_focus_owner() == title.get_item(&"start"), "title: Start has focus")
	var started := [0]
	title.start_pressed.connect(func(): started[0] += 1)
	_action(&"ui_accept")
	await _frames(3)
	_check(started[0] == 1 and not title.is_open(), "title: confirm on Start emits start_pressed and closes")
	title.open()
	await _frames(2)
	title.get_item(&"options").pressed.emit()
	await _frames(3)
	_check(title.options_menu != null and title.options_menu.is_open() and title.options_menu.layer > title.layer, "title: Options opens the options screen above it")
	_action(&"ui_cancel")
	await _frames(3)
	_check(not title.options_menu.is_open() and title.is_open(), "title: cancel closes the options screen and stays on the title")
	_action(&"ui_cancel")
	await _frames(2)
	_check(title.is_open(), "title: cancel doesn't close the title screen")
	title.queue_free()
	await _frames(1)

func _check_pause() -> void:
	var pause: OmniPauseMenu = load(M + "screens/omni_pause_menu.tscn").instantiate()
	pause.animation_duration = 0.0
	root.add_child(pause)
	await _frames(2)
	_check(not pause.is_open() and not pause.get_item(&"quit_game").visible, "pause: closed at start, Quit game hidden")
	_action(&"ui_cancel")
	await _frames(2)
	_check(pause.is_open() and paused, "pause: Esc opens it and pauses the game")
	var resumed := [0]
	pause.resumed.connect(func(): resumed[0] += 1)
	_action(&"ui_cancel")
	await _frames(3)
	_check(not pause.is_open() and not paused and resumed[0] == 1, "pause: Esc again resumes")
	_joy(JOY_BUTTON_START)
	await _frames(2)
	_check(pause.is_open() and paused, "pause: the controller's Start button opens it")
	_joy(JOY_BUTTON_START)
	await _frames(3)
	_check(not pause.is_open() and not paused, "pause: Start again resumes")

	# doesn't open over another window.
	var popup: OmniPopup = load("res://addons/omni_button/prebuilt/dialog/windows/popup/omni_popup.tscn").instantiate()
	popup.animation_duration = 0.0
	root.add_child(popup)
	var answer := func(): return await popup.confirm("Busy?")
	answer.call()
	await _frames(2)
	_joy(JOY_BUTTON_START)
	await _frames(2)
	_check(not pause.is_open(), "pause: doesn't open while a dialog window is open")
	popup.cancel()
	await _frames(2)

	# Quit to title asks first.
	var quits := [0]
	pause.quit_to_title.connect(func(): quits[0] += 1)
	pause.pause()
	await _frames(2)
	pause.get_item(&"quit_to_title").pressed.emit()
	await _frames(3)
	var ask: OmniPopup = pause._popup
	_check(ask != null and ask.is_open() and ask.layer > pause.layer, "pause: Quit to title asks in a popup above the menu")
	ask._button_nodes[1].pressed.emit() # Cancel
	await _frames(3)
	_check(pause.is_open() and quits[0] == 0, "pause: answering Cancel keeps the menu open")
	await create_timer(0.3).timeout # let the popup finish closing before asking again
	pause.get_item(&"quit_to_title").pressed.emit()
	await _frames(3)
	_check(ask.is_open(), "pause: asking again after Cancel shows the popup again")
	ask._button_nodes[0].pressed.emit() # Quit
	await create_timer(0.3).timeout # the answer comes once the popup's closed
	_check(not pause.is_open() and quits[0] == 1 and not paused, "pause: confirming closes, unpauses and emits quit_to_title")
	pause.queue_free()
	popup.queue_free()
	await _frames(1)

## settings under headings ("group"): folded at first, one inside another, still unfolded after a rebuild.
func _check_groups() -> void:
	OmniSettings.define("t_groups/plain", true, {"page": "TGroups"})
	OmniSettings.define("t_groups/zoom", 0.5, {"page": "TGroups", "group": "Camera"})
	OmniSettings.define("t_groups/hit", 0.5, {"page": "TGroups", "group": "Effects/Hit"})
	var opts: OmniOptionsMenu = load(M + "screens/omni_options_menu.tscn").instantiate()
	opts.animation_duration = 0.0
	root.add_child(opts)
	await _frames(2)
	opts.open()
	opts.show_page("TGroups")
	await _frames(3)
	var box := opts._page_box(opts.tabs.current_tab)
	_check(opts.get_control("t_groups/plain").is_visible_in_tree() and not opts.get_control("t_groups/zoom").is_visible_in_tree(), "groups: headings start folded, rows without one show")
	(box.get_child(1) as OmniButton).pressed.emit()
	_check(opts.get_control("t_groups/zoom").is_visible_in_tree() and not opts.get_control("t_groups/hit").is_visible_in_tree(), "groups: pressing a heading unfolds only its own rows")
	(box.get_child(3) as OmniButton).pressed.emit()
	_check(not opts.get_control("t_groups/hit").is_visible_in_tree(), "groups: a heading inside another starts folded too")
	(box.get_child(4).get_child(0) as OmniButton).pressed.emit()
	_check(opts.get_control("t_groups/hit").is_visible_in_tree(), "groups: and unfolds by itself")
	opts.rebuild()
	await _frames(2)
	_check(opts.get_control("t_groups/hit").is_visible_in_tree(), "groups: unfolded ones stay unfolded after a rebuild")
	(opts._page_box(opts.tabs.current_tab).get_child(1) as OmniButton).pressed.emit()
	_check(not opts.get_control("t_groups/zoom").is_visible_in_tree(), "groups: pressing it again folds it")
	opts.close()
	await _frames(2)
	opts.queue_free()
	OmniOptionsMenu._unfolded.clear()
	for key in ["t_groups/plain", "t_groups/zoom", "t_groups/hit"]:
		OmniSettings._defs.erase(key)
		OmniSettings._values.erase(key)
		OmniSettings._file_values.erase(key)

func _check_options() -> void:
	var opts: OmniOptionsMenu = load(M + "screens/omni_options_menu.tscn").instantiate()
	opts.animation_duration = 0.0
	root.add_child(opts)
	await _frames(2)
	opts.open()
	await _frames(3)
	_check(opts.tabs.get_tabs().size() == 3 and opts.pages.get_child_count() == 3, "options: one tab and page per settings page")
	_check(opts.pages.get_child(0).visible and not opts.pages.get_child(1).visible, "options: only the first page shows")
	var look := opts.get_dialog_theme()
	var widest: OmniButton = opts.tabs.get_tabs()[2] # "Gameplay"
	_check(widest.custom_minimum_size.x >= look.option_width("Gameplay") and look.option_width("Accessibility") > look.option_width("Audio"), "options: each tab is as wide as its name")
	_check(opts._page_box(0).get_child_count() == 3, "options: one row per Audio setting")
	var slider := opts.get_control("audio/music") as HSlider
	_check(slider != null and is_equal_approx(slider.value, 80.0), "options: the music slider shows 80 %")
	_check(root.gui_get_focus_owner() == opts.get_control("audio/master"), "options: the first row has focus")
	var changes := []
	opts.setting_changed.connect(func(k, v): changes.append(k))
	slider.value = 30.0
	_check(is_equal_approx(OmniSettings.get_value("audio/music"), 0.3) and changes == ["audio/music"], "options: moving a slider changes the setting")
	# a slider with a preview plays it on its bus as it moves, but not over and over while dragging
	var beep := AudioStreamWAV.new()
	beep.format = AudioStreamWAV.FORMAT_16_BITS
	beep.mix_rate = 22050
	beep.data = PackedByteArray()
	beep.data.resize(22050)
	OmniSettings._defs["audio/music"]["preview"] = beep
	OmniSettings._last_preview.clear()
	slider.value = 40.0
	var preview_player: AudioStreamPlayer = OmniButtonSound._players.get(beep)
	_check(preview_player != null and preview_player.playing and preview_player.bus == OmniSettings._bus_of(OmniSettings._defs["audio/music"]), "options: a slider plays its preview sound on its bus")
	_check(OmniSettings._bus_of(OmniSettings._defs["audio/music"]) == "Music", "options: the preview bus comes from the bus: apply")
	var first_time: int = OmniSettings._last_preview["audio/music"]
	slider.value = 45.0
	_check(OmniSettings._last_preview["audio/music"] == first_time, "options: a preview right after another one gets skipped")
	OmniSettings._defs["audio/music"].erase("preview")
	slider.value = 30.0
	_joy(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(2)
	_joy(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(3)
	_check(opts.get_current_page() == "Gameplay", "options: the shoulder buttons switch tabs")
	var speed := opts.get_control("gameplay/text_speed") as OmniButton
	_check(speed != null and speed.text.contains("Normal"), "options: text speed shows Normal")
	_check(root.gui_get_focus_owner() == speed, "options: switching tabs focuses the first row")
	_action(&"ui_right")
	await _frames(2)
	_check(OmniSettings.get_value("gameplay/text_speed") == 2.0 and speed.text.contains("Fast"), "options: right on a choice steps forward")
	_action(&"ui_left")
	_action(&"ui_left")
	await _frames(2)
	_check(OmniSettings.get_value("gameplay/text_speed") == 0.5, "options: left steps back")
	speed.pressed.emit()
	await _frames(1)
	_check(OmniSettings.get_value("gameplay/text_speed") == 1.0, "options: confirm on a choice steps forward")
	var shake := opts.get_control("gameplay/screen_shake") as OmniButton
	_check(shake != null and shake.text.contains("On"), "options: a game-defined toggle appears on its page")
	shake.pressed.emit()
	_check(OmniSettings.get_value("gameplay/screen_shake") == false and shake.text.contains("Off"), "options: pressing a toggle flips it")
	OmniSettings.set_value("gameplay/text_speed", 0.0)
	opts.reset_button.pressed.emit()
	await _frames(2)
	_check(OmniSettings.get_value("gameplay/text_speed") == 1.0 and OmniSettings.get_value("gameplay/screen_shake") == true and is_equal_approx(OmniSettings.get_value("audio/music"), 0.3), "options: Reset to defaults resets the current page only")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	opts.back_button.pressed.emit()
	await _frames(3)
	_check(not opts.is_open() and FileAccess.file_exists(TEST_SETTINGS), "options: Back closes the screen and saves the settings")
	opts.queue_free()
	await _frames(1)

## the controls: defaults into the InputMap, picking a new key and button on the options screen, swaps,
## sharing, backing out, saving only what changed, and Reset.
func _check_controls() -> void:
	OmniControls.define("t_jump", ["Space", "Enter"], ["a"], {"label": "Jump"})
	OmniControls.define("t_climb", ["Space"], [], {"label": "Climb"})
	OmniControls.define("t_shoot", ["Q"], ["rt"], {"label": "Shoot"})
	OmniControls.define("t_dash", ["E"], ["x"], {"label": "Dash"})
	_check(InputMap.action_get_events("t_jump").size() == 3, "controls: the defaults are in the InputMap")
	_check(OmniControls.can_share("t_jump", "t_climb") and not OmniControls.can_share("t_jump", "t_dash"), "controls: only actions that share by default may share")
	var opts: OmniOptionsMenu = load(M + "screens/omni_options_menu.tscn").instantiate()
	opts.animation_duration = 0.0
	root.add_child(opts)
	opts.open()
	await _frames(2)
	opts.show_page("Controls")
	await _frames(3)
	var button := func(action: String, slot: String) -> OmniButton:
		return opts._binding_buttons.filter(func(e): return e[1] == action and e[2] == slot)[0][0]
	_check(button.call("t_jump", "keys").text == "Space / Enter" and button.call("t_climb", "pad").text == "–", "controls: a row shows its keys, a dash for none")
	_check(root.gui_get_focus_owner() == button.call("t_jump", "keys"), "controls: the first control has focus")
	# press Dash's key button, then Q, which is Shoot's
	button.call("t_dash", "keys").pressed.emit()
	_check(button.call("t_dash", "keys").text == "Press a key", "controls: a pressed one waits for a key")
	_press_key(KEY_Q)
	await _frames(3)
	_check(OmniControls.get_inputs("t_dash", "keys") == ["Q"] and OmniControls.get_inputs("t_shoot", "keys") == ["E"], "controls: a taken key swaps the two")
	_check(button.call("t_shoot", "keys").text == "E" and root.get_node_or_null("OmniControlListener") == null, "controls: both rows show it, and it's done waiting")
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	_check(q.is_action("t_dash") and not q.is_action("t_shoot"), "controls: the InputMap has the new key")
	# escape backs out and doesn't close the screen
	button.call("t_dash", "keys").pressed.emit()
	_press_key(KEY_ESCAPE)
	await _frames(3)
	_check(opts.is_open() and button.call("t_dash", "keys").text == "Q", "controls: escape backs out of picking, the screen stays")
	# enter starts it with the button focused, and can be picked itself
	button.call("t_climb", "keys").grab_focus()
	_press_key(KEY_ENTER)
	await _frames(2)
	_check(button.call("t_climb", "keys").text == "Press a key", "controls: enter starts picking")
	_press_key(KEY_ENTER)
	await _frames(3)
	_check(OmniControls.get_inputs("t_climb", "keys") == ["Enter"] and OmniControls.get_inputs("t_jump", "keys") == ["Space", "Enter"], "controls: actions that may share don't swap")
	# a third action has the old key: the one that loses its key gets nothing
	OmniControls.rebind("t_jump", "keys", "E")
	_check(OmniControls.get_inputs("t_shoot", "keys") == ["Space"], "controls: the old key goes to the one that lost its own")
	OmniControls.rebind("t_climb", "keys", "Space")
	_check(OmniControls.get_inputs("t_shoot", "keys") == ["Enter"], "controls: and so on")
	# a controller button and a trigger, with a wobble that isn't a press
	button.call("t_dash", "pad").pressed.emit()
	_stick(JOY_AXIS_TRIGGER_RIGHT, 0.2)
	await _frames(2)
	_check(button.call("t_dash", "pad").text == "Press a button", "controls: a trigger barely moved isn't a press")
	_stick(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	_stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(3)
	_check(button.call("t_dash", "pad").text == "RT" and button.call("t_shoot", "pad").text == "X", "controls: triggers can be picked, and swap")
	button.call("t_dash", "pad").pressed.emit()
	_joy(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(3)
	_check(button.call("t_dash", "pad").text == "LB" and opts.get_current_page() == "Controls", "controls: a shoulder button gets picked in place of switching tabs")
	button.call("t_dash", "pad").pressed.emit()
	_joy(JOY_BUTTON_START)
	await _frames(3)
	_check(button.call("t_dash", "pad").text == "LB", "controls: start can't be picked")
	# a press counts once, however often a trigger sends it
	var pull := InputEventJoypadMotion.new()
	pull.axis = JOY_AXIS_TRIGGER_LEFT
	pull.axis_value = 0.8
	OmniControls.rebind("t_dash", "pad", "lt")
	_check(OmniControls.pressed(pull) == ["t_dash"] and OmniControls.pressed(pull).is_empty(), "controls: a held trigger is one press")
	_stick(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(2)
	_check(OmniControls.pressed(pull) == ["t_dash"], "controls: and another once it's let go")
	# only what changed gets saved, and comes back
	OmniSettings.set_value("controls/t_climb", OmniSettings.get_definition("controls/t_climb")["default"])
	OmniSettings.save()
	var file := ConfigFile.new()
	file.load(TEST_SETTINGS)
	_check(file.has_section_key("controls", "t_dash") and not file.has_section_key("controls", "t_climb"), "controls: only the changed ones are saved")
	OmniSettings.set_value("controls/t_dash", {"keys": ["E"], "pad": ["x"]})
	OmniSettings.load_settings()
	_check(OmniControls.get_inputs("t_dash", "keys") == ["Q"] and OmniControls.get_inputs("t_dash", "pad") == ["lt"], "controls: the saved ones come back")
	opts.reset_button.pressed.emit()
	await _frames(3)
	_check(OmniControls.get_inputs("t_dash", "keys") == ["E"] and OmniControls.get_inputs("t_jump", "keys") == ["Space", "Enter"], "controls: Reset puts them back")
	# turning the screen while it waits
	button.call("t_dash", "keys").pressed.emit()
	opts.rebuild()
	await _frames(3)
	_check(root.get_node_or_null("OmniControlListener") == null and button.call("t_dash", "keys").text == "E", "controls: rebuilding the screen stops the wait")
	opts.close()
	await _frames(2)
	opts.queue_free()
	_stick(JOY_AXIS_TRIGGER_LEFT, 0.0)
	OmniControls._held.clear()
	for action in ["t_jump", "t_climb", "t_shoot", "t_dash"]:
		OmniSettings._defs.erase("controls/" + action)
		OmniSettings._values.erase("controls/" + action)
		OmniSettings._file_values.erase("controls/" + action)
		OmniControls._defaults.erase(action)
		InputMap.erase_action(action)
	OmniSettings.save()

func _press_key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)

func _stick(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)

func _check_custom_pages() -> void:
	var show_dev := [false]
	OmniOptionsMenu.define_page("Credits", func():
		var box := VBoxContainer.new()
		box.name = "CreditsBox"
		var b := Button.new()
		b.name = "Thanks"
		box.add_child(Label.new())
		box.add_child(b)
		return box)
	OmniOptionsMenu.define_page("Dev", func(): return Button.new(), {"visible": func(): return show_dev[0]})
	OmniOptionsMenu.define_page("Gameplay", func():
		var l := Label.new()
		l.name = "GameplayExtra"
		return l)
	OmniSettings.define("gameplay/test_multiplier", 1.0, {"page": "Gameplay", "min": 0.5, "max": 2.0, "step": 0.1,
		"format": func(v: float): return "x%.1f" % v})
	OmniSettings.define("gameplay/test_level", 0, {"page": "Gameplay", "min": -5, "max": 5, "step": 1, "format": OmniSettings._json_format("signed")})
	OmniSettings.define("gameplay/test_box", true, {"page": "Gameplay", "label": "Test box", "beside": "gameplay/test_level"})
	var opts: OmniOptionsMenu = load(M + "screens/omni_options_menu.tscn").instantiate()
	opts.animation_duration = 0.0
	root.add_child(opts)
	await _frames(2)
	opts.open()
	await _frames(3)
	var mult := opts.get_control("gameplay/test_multiplier") as HSlider
	var mult_label := mult.get_parent().get_child(1) as Label
	_check(mult_label.text == "x1.0", "slider format: the value shows through format")
	mult.value = 100.0
	_check(mult_label.text == "x2.0" and is_equal_approx(OmniSettings.get_value("gameplay/test_multiplier"), 2.0), "slider format: moving it updates the text and the value")
	var level := opts.get_control("gameplay/test_level") as HSlider
	var level_label := level.get_parent().get_child(1) as Label
	_check(level_label.text == "0", "slider format signed: 0 shows as 0")
	level.value = 80.0
	_check(level_label.text == "+3", "slider format signed: up shows its sign (%s)" % level_label.text)
	level.value = 0.0
	_check(level_label.text == "-5", "slider format signed: down shows its sign (%s)" % level_label.text)
	var box := opts.get_control("gameplay/test_box") as CheckBox
	var level_row := level.get_parent().get_parent()
	_check(box != null and box.text == "Test box" and box.button_pressed, "beside: an on/off setting shows as a checkbox with its name, ticked from its value")
	_check(box != null and level_row.is_ancestor_of(box), "beside: it's on the other setting's row")
	_check(not opts._page_box(2).get_children().any(func(r): return r != level_row and r.is_ancestor_of(box)), "beside: it has no row of its own")
	box.button_pressed = false
	_check(OmniSettings.get_value("gameplay/test_box") == false, "beside: unticking it sets the setting")
	_check(opts.tabs.get_tabs().size() == 4 and opts._page_names[3] == "Credits", "custom pages: a defined page gets its own tab after the settings pages")
	_check(not opts._page_names.has("Dev"), "custom pages: visible returning false leaves the page out")
	var gameplay := opts._page_box(2)
	_check(gameplay.get_child(gameplay.get_child_count() - 1).name == "GameplayExtra" and opts.get_control("gameplay/text_speed") != null, "custom pages: a settings page name puts the content under its rows")
	_check(opts.reset_button.visible, "custom pages: Reset shows on a settings page")
	opts.tabs.current_tab = 3
	await _frames(3)
	var credits := opts._page_box(3)
	_check(credits.is_visible_in_tree() and credits.get_child(0).name == "CreditsBox", "custom pages: the content shows on its tab")
	_check(not opts.reset_button.visible, "custom pages: Reset hides on a page with no settings")
	_check(root.gui_get_focus_owner() == credits.get_child(0).get_node("Thanks"), "custom pages: switching to it focuses its first focusable control")
	opts.close()
	await _frames(3)
	show_dev[0] = true
	opts.open()
	await _frames(3)
	_check(opts._page_names.has("Dev") and opts.tabs.get_tabs().size() == 5, "custom pages: visible gets checked again each time it opens")
	opts.close()
	await _frames(3)
	for page in ["Credits", "Dev", "Gameplay"]:
		OmniOptionsMenu.remove_page(page)
	opts.open()
	await _frames(3)
	_check(opts.tabs.get_tabs().size() == 3 and opts._page_box(2).get_child(opts._page_box(2).get_child_count() - 1).name != "GameplayExtra", "custom pages: remove_page takes them out")
	opts.close()
	await _frames(3)
	opts.queue_free()
	await _frames(1)

func _check_add_item() -> void:
	for path in ["screens/omni_pause_menu.tscn", "screens/omni_pause_menu_stylized.tscn"]:
		var tag := "add_item" if not path.contains("stylized") else "add_item (stylized)"
		var pause: OmniPauseMenu = load(M + path).instantiate()
		pause.animation_duration = 0.0
		root.add_child(pause)
		await _frames(2)
		var hub := pause.add_item(&"go_to_hub", "Go to hub", &"options")
		_check(hub != null and pause.get_item(&"go_to_hub") == hub and hub.text == "Go to hub", tag + ": the new item can be found by its id")
		_check(hub.get_index() == pause.get_item(&"options").get_index() + 1, tag + ": it goes right after the item named in after")
		_check(pause.add_item(&"go_to_hub", "Again") == hub and pause.get_items().size() == 5, tag + ": adding the same id again gives back the same item")
		await _frames(1)
		var labels := hub.find_children("*", "Label", true, false)
		_check(labels.size() == 1 and labels[0].text == "Go to hub", tag + ": the copy shows only its own text, not the template's (%s)" % str(labels.map(func(l): return l.text)))
		pause.pause()
		await _frames(2)
		var heard := []
		pause.item_pressed.connect(func(i): heard.append(i))
		hub.pressed.emit()
		await _frames(1)
		_check(heard == [&"go_to_hub"] and pause.is_open(), tag + ": pressing it sends its own id and nothing else happens")
		if path.contains("stylized"):
			var look := pause.get_dialog_theme()
			_check(hub.panel_style_box is StyleBoxEmpty and (hub.panel_focus_style_box as StyleBoxFlat).bg_color == look.accent_color, tag + ": the stylizer styles the new item")
		else:
			_check(hub.fixed_font_size == pause.get_item(&"resume").fixed_font_size and hub.panel_style_box == pause.get_item(&"resume").panel_style_box, tag + ": styled like the others (same box and font size)")
		pause.mark_item(&"go_to_hub")
		pause.mark_item(&"go_to_hub")
		await _frames(2)
		_check(OmniBadge.is_marked(hub) and not OmniBadge.is_marked(pause.get_item(&"options")) and hub.find_children("*", "OmniBadge", true, false).size() <= 1, tag + ": mark_item puts one dot on that item")
		pause.mark_item(&"go_to_hub", false)
		_check(not OmniBadge.is_marked(hub), tag + ": and takes it off")
		pause.resume()
		await _frames(3)
		pause.queue_free()
		await _frames(1)

func _check_stylized() -> void:
	var title: OmniTitleMenu = load(M + "screens/omni_title_menu_stylized.tscn").instantiate()
	root.add_child(title)
	await _frames(3)
	var look := title.get_dialog_theme()
	var stylizer: OmniMenuStylizer = title.get_node("Stylizer")
	_check(title.is_open() and not title.style_items, "stylized title: opens and styles its own items")
	var start := title.get_item(&"start")
	_check(start.panel_style_box is StyleBoxEmpty and (start.panel_focus_style_box as StyleBoxFlat).bg_color == look.accent_color and (start.panel_focus_style_box as StyleBoxFlat).skew.x > 0.0, "stylized title: items are text with a slanted accent shape when selected")
	_check(root.gui_get_focus_owner() == start and start.label_text_color == look.accent_text_color, "stylized title: the selected item's text uses accent_text_color")
	_check(title.get_item(&"options").label_text_color == look.menu_text_color, "stylized title: other items use menu_text_color")
	_check(title.title_label.has_theme_font_override("font") and title.title_label.get_theme_font_size("font_size") == stylizer.title_size, "stylized title: the title uses the big slanted font")
	var stair := title.items_box as OmniStaircaseContainer
	_check(stair != null and start.position.x > title.get_item(&"options").position.x, "stylized title: each lower item steps along the slant")
	await create_timer(0.6).timeout
	_check(is_equal_approx(stylizer.bands.progress, 1.0) and start.modulate.a > 0.99, "stylized title: the bands sweep in and the items appear")
	_check(stylizer.bands.band_color == look.menu_band_color and stylizer.bands.background_color == look.menu_background_color, "stylized title: the bands use the look's colors")
	_check(stylizer.bands.show_bands, "stylized title: the bands show by default")
	var no_bands := look.duplicate() as OmniDialogTheme
	no_bands.show_menu_bands = false
	title.dialog_theme = no_bands
	stylizer.apply_look()
	await _frames(1)
	_check(not stylizer.bands.show_bands and stylizer.bands.visible, "stylized title: a look with show_menu_bands off hides the bands but keeps the background")
	title.dialog_theme = null
	stylizer.apply_look()
	await _frames(1)
	_check(stylizer.bands.show_bands, "stylized title: back on the project look the bands show again")
	var stair_step := (title.items_box as OmniStaircaseContainer).step
	var straight := look.duplicate() as OmniDialogTheme
	straight.straight_menus = true
	title.dialog_theme = straight
	stylizer.apply_look()
	await _frames(1)
	var straight_item := title.get_item(&"start")
	_check(stylizer.bands.straight and is_zero_approx((title.items_box as OmniStaircaseContainer).step) and is_zero_approx((straight_item.panel_focus_style_box as StyleBoxFlat).skew.x), "stylized title: a look with straight_menus on stands the bands, the list and the highlight up")
	title.dialog_theme = null
	stylizer.apply_look()
	await _frames(1)
	_check(not stylizer.bands.straight and is_equal_approx((title.items_box as OmniStaircaseContainer).step, stair_step) and (title.get_item(&"start").panel_focus_style_box as StyleBoxFlat).skew.x > 0.0, "stylized title: back on the project look the lean comes back")
	title.get_item(&"options").pressed.emit()
	await _frames(3)
	var opts := title.options_menu
	_check(opts != null and opts.scene_file_path.ends_with("omni_options_menu_stylized.tscn") and opts.is_open(), "stylized title: Options opens the stylized options screen")
	_check(opts.panel.has_theme_stylebox_override("panel"), "stylized options: the panel is a slanted plate")
	var boxy := opts.get_dialog_theme().duplicate() as OmniDialogTheme
	boxy.menu_plates_like_buttons = true
	opts.dialog_theme = boxy
	(opts.get_node("Stylizer") as OmniMenuStylizer).apply_look()
	var boxy_plate := opts.panel.get_theme_stylebox("panel") as StyleBoxFlat
	var button_box := boxy.option_normal as StyleBoxFlat
	_check(boxy_plate != null and boxy_plate.bg_color == boxy.background_color and boxy_plate.border_color == button_box.border_color and boxy_plate.border_width_top == button_box.border_width_top and boxy_plate.content_margin_left == 40.0, "stylized options: a look with menu_plates_like_buttons draws the panel as the button box on the background color, keeping the plate's padding")
	var windowy := opts.get_dialog_theme().duplicate() as OmniDialogTheme
	windowy.menu_plates_like_buttons = false
	windowy.menu_plates_like_windows = true
	opts.dialog_theme = windowy
	(opts.get_node("Stylizer") as OmniMenuStylizer).apply_look()
	var window_plate := opts.panel.get_theme_stylebox("panel")
	var window_box := windowy.theme.get_stylebox(&"panel", &"PanelContainer")
	_check(window_plate != null and window_plate.get_class() == window_box.get_class() and window_plate.content_margin_left == 26.0
			and (not window_plate is StyleBoxFlat or (window_plate as StyleBoxFlat).border_width_left == (window_box as StyleBoxFlat).border_width_left),
			"stylized options: a look with menu_plates_like_windows draws the panel as the window panel, even on every side")
	opts.close()
	await create_timer(0.4).timeout
	title.queue_free()

	var pause: OmniPauseMenu = load(M + "screens/omni_pause_menu_stylized.tscn").instantiate()
	pause.animation_duration = 0.0
	root.add_child(pause)
	await _frames(2)
	_action(&"ui_cancel")
	await _frames(2)
	_check(pause.is_open() and paused and (pause.get_node("Stylizer") as OmniMenuStylizer).bands.shape == OmniMenuBands.Shape.SPLIT, "stylized pause: Esc pauses, with the split layout")
	var pause_stylizer := pause.get_node("Stylizer") as OmniMenuStylizer
	var pause_look := pause.get_dialog_theme()
	var buttony := pause_look.duplicate() as OmniDialogTheme
	buttony.pause_layout = OmniDialogTheme.PauseLayout.FULL_SCREEN
	buttony.menu_items_like_buttons = true
	buttony.centered_menus = true
	pause.dialog_theme = buttony
	pause_stylizer.apply_look()
	await _frames(2)
	var first_item: OmniButton = pause.get_items()[0]
	var pause_list := pause.items_box as Control
	var list_middle := pause_list.position.x + pause_list.size.x * 0.5
	var screen_middle := (pause_list.get_parent() as Control).size.x * 0.5
	_check(pause.title_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and absf(list_middle - screen_middle) < 2.0, "stylized pause: a look with centered_menus puts the title and items in the middle (list middle %.0f, row middle %.0f)" % [list_middle, screen_middle])
	_check(pause_stylizer.bands.shape == OmniMenuBands.Shape.FULL and first_item.panel_style_box == buttony.option_normal and first_item.panel_focus_style_box == buttony.option_focus and first_item.label_horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "stylized pause: a look with a full screen pause_layout and menu_items_like_buttons covers the screen and draws the items as buttons")
	var modal := pause_look.duplicate() as OmniDialogTheme
	modal.pause_layout = OmniDialogTheme.PauseLayout.POPUP
	pause.dialog_theme = modal
	pause_stylizer.apply_look()
	await _frames(2)
	var modal_panel := pause.panel as Control
	var modal_middle := modal_panel.position + modal_panel.size * 0.5
	var room_middle := pause.root_control.size * 0.5
	_check(not pause_stylizer.bands.visible and modal_panel.size.x < pause.root_control.size.x * 0.8 and modal_middle.distance_to(room_middle) < 2.0 and not modal_panel.has_theme_stylebox_override(&"panel"), "stylized pause: a look with a popup pause_layout shows it as a popup in the middle with the look's panel (middle %s, screen middle %s)" % [modal_middle, room_middle])
	pause.dialog_theme = pause_look
	pause_stylizer.apply_look()
	await _frames(2)
	_check(pause_stylizer.bands.visible and is_equal_approx(modal_panel.size.x, pause.root_control.size.x) and modal_panel.get_theme_stylebox(&"panel") is StyleBoxEmpty, "stylized pause: back on the project look it covers the screen again")
	_check(pause_stylizer.bands.shape == OmniMenuBands.Shape.SPLIT and first_item.panel_style_box is StyleBoxEmpty and first_item.label_horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and pause.title_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and pause_list.size_flags_horizontal == Control.SIZE_SHRINK_BEGIN, "stylized pause: back on the project look it's the split plate, plain items and left side again")
	_action(&"ui_cancel")
	await _frames(2)
	_check(not pause.is_open() and not paused, "stylized pause: Esc resumes")
	var menus_autoload := root.get_node_or_null("OmniMenus") as OmniMenusAutoload
	if menus_autoload != null:
		menus_autoload.press_back()
		await _frames(3)
		var opened_by_back := pause.is_open()
		menus_autoload.press_back()
		await _frames(3)
		_check(opened_by_back and not pause.is_open(), "phone back button: presses Esc, so it opens the pause menu and closes it again")
	pause.queue_free()
	await _frames(1)

	# an instance override of style_items = true (an editor save can leave one) mustn't undo the stylizer.
	var forced: OmniPauseMenu = load(M + "screens/omni_pause_menu_stylized.tscn").instantiate()
	forced.style_items = true
	forced.animation_duration = 0.0
	root.add_child(forced)
	await _frames(2)
	var item := forced.get_item(&"resume")
	_check(not forced.style_items and item.panel_style_box is StyleBoxEmpty and item.custom_minimum_size.x > 300.0, "stylized pause: the stylizer wins over a style_items = true override")
	forced.style_items = true
	_check(not forced.style_items, "stylized pause: turning style_items on afterwards bounces back off")
	forced.queue_free()
	await _frames(1)

## the catalog screen: fed tabs, items and details, picking, actions, tabs from the shoulder buttons.
func _check_catalog() -> void:
	var cat: OmniCatalogMenu = load(M + "screens/omni_catalog_menu_stylized.tscn").instantiate()
	cat.animation_duration = 0.0
	root.add_child(cat)
	await _frames(1)
	var picked: Array = []
	var tabs_seen: Array = []
	var actions: Array = []
	cat.item_selected.connect(func(item): picked.append(item))
	cat.tab_changed.connect(func(tab): tabs_seen.append(tab))
	cat.action_pressed.connect(func(action, item): actions.append([action, item]))
	cat.configure({"title": "Shop", "info": "Money: 10", "tabs": ["Buy", {"id": "sell", "text": "Sell it"}],
		"items": [{"id": "potion", "text": "Potion"}, {"id": "ether", "text": "Ether", "disabled": true}, "Iron Ore"]})
	cat.open()
	await _frames(3)
	var look := cat.get_dialog_theme()
	_check(cat.title_label.text == "Shop" and cat.info_label.text == "Money: 10" and cat.tabs.get_tabs().size() == 2, "catalog: configure sets the title, info and tabs")
	_check(cat.get_stylized_items().size() == 3 and cat.get_item_button(&"iron_ore") != null and cat.get_item_button(&"ether").disabled, "catalog: items from dictionaries and plain text, with ids and disabled")
	_check(picked == [&"potion"] and cat.get_selected_item() == &"potion" and root.gui_get_focus_owner() == cat.get_item_button(&"potion"), "catalog: the first item is picked and focused")
	var potion := cat.get_item_button(&"potion")
	var iron := cat.get_item_button(&"iron_ore")
	_check(iron.panel_style_box is StyleBoxEmpty and (iron.panel_focus_style_box as StyleBoxFlat).bg_color == look.accent_color, "catalog: the stylizer styles the list items")
	cat.show_details({"title": "Potion", "text": "Heals [b]50[/b].", "stats": [["Price", 20], ["Owned", 1]], "actions": [{"id": "buy", "text": "Buy"}, {"id": "gift", "text": "Gift", "disabled": true}]})
	_check(cat.details_title.text == "Potion" and cat.details_stats.get_child_count() == 4 and cat.actions_box.get_child_count() == 2, "catalog: show_details fills the title, stats and actions")
	_action(&"ui_down")
	await _frames(2)
	_check(cat.get_selected_item() == &"ether", "catalog: moving down picks the next item (greyed out ones can still be looked at)")
	potion.grab_focus()
	await _frames(1)
	potion.pressed.emit()
	await _frames(2)
	var buy := cat.actions_box.get_child(0) as OmniButton
	_check(root.gui_get_focus_owner() == buy, "catalog: confirming an item goes to its first action")
	_check(not (potion.panel_style_box is StyleBoxEmpty) and cat.get_item_button(&"ether").panel_style_box is StyleBoxEmpty, "catalog: the picked item keeps a mark while focus is on its actions")
	var button_items := look.duplicate() as OmniDialogTheme
	button_items.menu_items_like_buttons = true
	cat.dialog_theme = button_items
	(cat.get_node("Stylizer") as OmniMenuStylizer).apply_look()
	cat._mark_current()
	_check(potion.panel_style_box == button_items.option_pressed and cat.get_item_button(&"ether").panel_style_box == button_items.option_normal, "catalog: with items drawn as buttons, the picked one gets the pressed box and the rest keep the normal one")
	cat.dialog_theme = look
	(cat.get_node("Stylizer") as OmniMenuStylizer).apply_look()
	cat._mark_current()
	buy.pressed.emit()
	_check(actions == [[&"buy", &"potion"]], "catalog: an action sends its id and the picked item")
	cat.show_details({"title": "Potion", "actions": [{"id": "buy", "text": "Buy"}]})
	await _frames(1)
	_check(root.gui_get_focus_owner() == cat.actions_box.get_child(0) and cat.actions_box.get_child(0) != buy, "catalog: new details keep focus on the action you were on")
	_joy(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(2)
	_check(cat.get_current_tab() == &"sell" and tabs_seen == [&"sell"], "catalog: the shoulder button switches tabs")
	cat.set_items([{"id": "potion", "text": "Potion x2"}])
	_check(cat.get_selected_item() == &"potion" and cat.get_stylized_items().size() == 1, "catalog: new items keep the picked one when it's still there")
	cat.set_items([])
	await _frames(1)
	_check(cat.empty_label.visible and cat.get_selected_item() == &"" and not cat.actions_box.visible, "catalog: no items shows the empty text and clears the details")
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	cat.background = ImageTexture.create_from_image(img)
	_check(cat.art.visible and is_equal_approx(cat.bands.background_opacity, cat.background_dim), "catalog: a background shows through the bands")
	cat.set_tabs(["A really long tab name one", "A really long tab name two", "A really long tab name three", "A really long tab name four", "A really long tab name five", "A really long tab name six"])
	cat.set_current_tab(&"a_really_long_tab_name_six")
	await _frames(3)
	var tab_scroll := cat.tabs.get_parent() as ScrollContainer
	_check(cat.panel.size.x <= cat.root_control.size.x + 1.0 and cat.tabs.get_node_or_null(^"Rows") != null
			and cat.tabs.size.x <= tab_scroll.size.x + 1.0 and cat.tabs.get_tabs().size() == 6,
			"catalog: a long tab row goes in rows instead of pushing the screen wider")
	cat.set_tabs(["Buy", "Sell"])
	await _frames(3)
	_check(cat.tabs.get_node_or_null(^"Rows") == null and cat.tabs.get_tabs().size() == 2, "catalog: tabs that fit go back in one row")
	# the second tab row
	var subs: Array = []
	cat.sub_tab_changed.connect(func(id): subs.append(id))
	cat.set_sub_tabs(["Chapter One", {"id": "two", "text": "Chapter Two"}, "Chapter Three"], &"two")
	await _frames(2)
	_check(cat.sub_tabs != null and cat.sub_tabs != cat.tabs and cat.sub_tabs.get_tabs().size() == 3 and cat.get_current_sub_tab() == &"two" and subs.is_empty(),
			"catalog: set_sub_tabs makes a second row and turns the given tab on without a signal")
	var sub_row := cat.sub_tabs.get_parent() as Control
	_check(sub_row.get_index() == tab_scroll.get_index() + 1 and sub_row.visible, "catalog: the second row goes right under the first")
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	cat._unhandled_input(key)
	_check(cat.get_current_sub_tab() == &"chapter_three" and subs == [&"chapter_three"], "catalog: C steps the second row and sends sub_tab_changed (%s)" % [subs])
	cat.set_current_sub_tab(&"chapter_one")
	_check(subs.back() == &"chapter_one", "catalog: set_current_sub_tab sends sub_tab_changed")
	cat.mark_sub_tab(&"two")
	var second := cat.sub_tabs.get_tabs()[1] as OmniButton
	_check(OmniBadge.is_marked(second), "catalog: mark_sub_tab puts a dot on the tab")
	cat.mark_sub_tab(&"two", false)
	_check(not OmniBadge.is_marked(second), "catalog: and takes it off")
	cat.set_sub_tabs([])
	_check(not sub_row.visible and cat.get_current_sub_tab() == &"", "catalog: no sub tabs hides the second row")
	var footer_hits: Array = []
	cat.footer_pressed.connect(func(id): footer_hits.append(id))
	cat.set_footer_buttons(["Training Ground"])
	var footer_btn := cat.back_button.get_parent().get_child(cat.back_button.get_index() - 1) as OmniButton
	footer_btn.pressed.emit()
	_check(footer_btn.text == "Training Ground" and footer_hits == [&"training_ground"], "catalog: footer buttons go before Back and send their id")
	cat.set_items([{"id": "a", "text": "A", "icon": cat.background}])
	_check(cat.get_item_icon(&"a") == cat.background and cat.get_item_button(&"a").icon_texture == null, "catalog: items can have a marker icon at the right end")
	# icons in place of words
	var pic := cat.background
	cat.set_items([{"id": "a", "text": "A", "picture": pic, "tooltip": "what a is"}])
	_check(cat.get_item_button(&"a").icon_texture == pic and cat.get_item_icon(&"a") == null and cat.get_item_button(&"a").tooltip_text == "what a is", "catalog: items can have a picture before the text, and a tooltip")
	cat.update_item(&"a", {"text": "B", "icon": pic})
	_check(cat.get_item_button(&"a").text == "B" and cat.get_item_button(&"a").icon_texture == null and cat.get_item_icon(&"a") == pic, "catalog: update_item takes a whole entry too")
	cat.set_tabs([{"id": "one", "text": "", "icon": pic, "tooltip": "One"}, {"id": "two", "text": "Two"}])
	await _frames(3)
	var icon_tab := cat.tabs.get_tabs()[0] as OmniButton
	_check(icon_tab.has_node(^"Picture") and icon_tab.tooltip_text == "One" and icon_tab.custom_minimum_size.x < cat.tabs.get_tabs()[1].custom_minimum_size.x, "catalog: a tab can be only an icon, and is narrower")
	cat.show_details({"title": "A", "stats": [[{"icon": pic, "tooltip": "Price"}, [pic, pic]]], "actions": [{"id": "x", "text": "", "icon": pic, "on": true}, {"id": "y", "text": "", "icon": pic}]})
	await _frames(1)
	_check(cat.details_stats.get_child_count() == 2 and cat.details_stats.get_child(1).get_child_count() == 2, "catalog: a stat's label and value can be icons")
	_check((cat.actions_box.get_child(0) as OmniButton).panel_style_box == cat.get_dialog_theme().option_pressed and (cat.actions_box.get_child(1) as OmniButton).panel_style_box != cat.get_dialog_theme().option_pressed, "catalog: an action that's on is pressed in")
	cat.set_info("10", pic)
	_check(cat.info_label.text == "10" and (cat.info_label.get_node(^"Icon") as TextureRect).texture == pic, "catalog: the info line can have an icon")
	cat.set_info("10")
	_check(not (cat.info_label.get_node(^"Icon") as TextureRect).visible, "catalog: and lose it")
	# short items as tiles, side by side
	cat.item_columns = 2
	cat.set_items([{"id": "a", "text": "1"}, {"id": "b", "text": "2"}, {"id": "c", "text": "3"}])
	await _frames(3)
	var tiles := [&"a", &"b", &"c"].map(func(id): return cat.get_item_button(id))
	_check(tiles[1].position.x > tiles[0].position.x and is_equal_approx(tiles[1].position.y, tiles[0].position.y) and tiles[2].position.y > tiles[0].position.y, "catalog: item_columns puts the items side by side")
	_check(cat.get_selected_item() == &"a" and is_equal_approx(tiles[0].size.x, tiles[1].size.x), "catalog: the tiles are even and one's picked")
	cat.set_tabs([])
	var extra := Label.new()
	cat.show_details({"title": "A", "content": extra})
	_check(extra.get_parent() == cat.details_box, "catalog: details can hold a control of your own")
	cat.show_details({"title": "A"})
	await _frames(1)
	_check(not is_instance_valid(extra), "catalog: it's freed when the details change")
	var backs := [0]
	cat.close_on_cancel = false
	cat.canceled.connect(func(): backs[0] += 1)
	cat.back_button.pressed.emit()
	await _frames(2)
	_check(cat.is_open() and backs[0] == 1, "catalog: with close_on_cancel off, Back sends canceled and stays open")
	cat.close_on_cancel = true
	cat.back_button.pressed.emit()
	await _frames(2)
	_check(not cat.is_open(), "catalog: Back closes it")
	cat.queue_free()
	await _frames(1)
	# tabs that are pages of the picked item go over the details
	var paged: OmniCatalogMenu = load(M + "screens/omni_catalog_menu_stylized.tscn").instantiate()
	paged.tabs_over_details = true
	root.add_child(paged)
	await _frames(1)
	var paged_row := paged.tabs.get_parent()
	_check(paged_row.get_index() == 0 and paged_row.get_parent().is_ancestor_of(paged.details_box), "catalog: tabs_over_details puts the tab row at the top of the details")
	paged.queue_free()
	# tooltips get a look's panel, font and text color
	var tip_look := OmniDialogTheme.new()
	tip_look.text_color = Color(0.9, 0.2, 0.3)
	tip_look.style_tooltips(0.5)
	var default_theme := ThemeDB.get_default_theme()
	_check(default_theme.get_color("font_color", "TooltipLabel") == tip_look.text_color and default_theme.get_font_size("font_size", "TooltipLabel") == maxi(8, roundi(tip_look.font_size * 0.5))
			and default_theme.has_stylebox("panel", "TooltipPanel"), "style_tooltips gives tooltips the look, scaled")
	await _frames(1)

func _check_autoload() -> void:
	var menus := OmniMenusAutoload.new()
	root.add_child(menus)
	await _frames(1)
	var heard := []
	menus.setting_changed.connect(func(k, v): heard.append(k))
	OmniSettings.set_value("audio/sfx", 0.4)
	_check(heard == ["audio/sfx"], "autoload: relays setting changes")
	var opts := menus.open_options()
	await _frames(2)
	_check(opts != null and opts.is_open() and opts.layer == OmniMenusAutoload.OPTIONS_LAYER, "autoload: open_options opens the options screen on top")
	opts.close()
	await create_timer(0.4).timeout
	menus.options_layer = 250
	menus.open_options()
	await _frames(2)
	_check(opts.layer == 250 and opts.is_open(), "autoload: open_options uses options_layer")
	opts.close()
	await create_timer(0.4).timeout
	menus.queue_free()
	await _frames(1)

func _check_demo() -> void:
	var demo: Control = load(M + "demo/omni_menus_demo.tscn").instantiate()
	root.add_child(demo)
	await _frames(3)
	var title: OmniTitleMenu = demo.get_node("%Title")
	var pause: OmniPauseMenu = demo.get_node("%Pause")
	title.animation_duration = 0.0
	pause.animation_duration = 0.0
	_check(title.is_open() and title.options_menu == demo.get_node("%Options") and pause.options_menu == title.options_menu, "demo: title opens first, and both menus share one options screen")
	_action(&"ui_cancel")
	await _frames(2)
	_check(not pause.is_open(), "demo: Esc doesn't pause on the title screen")
	_check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "demo: Music and SFX buses exist while it runs")
	var music: AudioStreamPlayer = demo._music
	_check(music.playing and music.bus == &"Music" and demo._click.bus == &"SFX", "demo: music plays on the Music bus, clicks on SFX")
	OmniSettings.set_value("audio/music", 0.25)
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	_check(absf(music_db - linear_to_db(0.25)) < 0.01 and demo._readout.text.contains("Music: 25%"), "demo: the Music slider changes the music's bus, and the readout shows it")
	_action(&"ui_accept")
	await _frames(3)
	_check(not title.is_open(), "demo: Start begins play")
	OmniSettings.set_value("gameplay/text_speed", 0.0)
	var t := InputEventKey.new()
	t.keycode = KEY_T
	t.pressed = true
	Input.parse_input_event(t)
	await _frames(3)
	var box: OmniDialogueBox = demo._dialogue
	_check(box.is_open() and not box.body.get("_tw_active"), "demo: T shows a line, typed at the text speed (Instant: all at once)")
	_action(&"ui_accept")
	await create_timer(0.4).timeout
	OmniSettings.reset_to_defaults()
	_joy(JOY_BUTTON_START)
	await _frames(2)
	_check(pause.is_open() and paused, "demo: Start on the controller pauses")
	pause.confirm_quit = false
	pause.get_item(&"quit_to_title").pressed.emit()
	await _frames(4)
	_check(title.is_open() and title.can_continue and not paused, "demo: Quit to title goes back to the title, with Continue")

	# the demo's own settings switch the menu style and the look.
	_check(OmniSettings.get_pages().has("Demo"), "demo: its own settings add a Demo tab")
	OmniSettings.set_value("demo/menu_style", "stylized")
	await _frames(3)
	var stylized_title: OmniTitleMenu = demo._sets["stylized"].title
	_check(not title.is_open() and stylized_title.is_open() and stylized_title.can_continue, "demo: switching to Stylized swaps the title screen")
	OmniSettings.set_value("demo/look", "bold")
	await _frames(2)
	var bands: OmniMenuBands = (stylized_title.get_node("Stylizer") as OmniMenuStylizer).bands
	_check(stylized_title.get_dialog_theme().resource_path.ends_with("omni_dialog_bold.tres") and bands.band_color == stylized_title.get_dialog_theme().menu_band_color, "demo: switching the look restyles the open menu")
	OmniSettings.set_value("demo/look", "modern")
	OmniSettings.set_value("demo/menu_style", "panel")
	await _frames(3)
	_check(title.is_open() and not stylized_title.is_open(), "demo: switching back to Panel swaps it back")
	demo.queue_free()
	await _frames(1)

	# Your Look: the demo starts on it, and reloads it when you come back from editing it.
	var look_path := "user://omni_menus_validation_look.tres"
	var mine: OmniDialogTheme = load("res://addons/omni_button/prebuilt/style/looks/omni_dialog_retro.tres").duplicate()
	mine.menu_band_color = Color(0.1, 0.6, 0.2)
	ResourceSaver.save(mine, look_path)
	var yours: Control = load(M + "demo/omni_menus_demo.tscn").instantiate()
	yours.your_look = load(look_path)
	root.add_child(yours)
	await _frames(3)
	OmniSettings.set_value("demo/menu_style", "stylized")
	await _frames(3)
	var s_title: OmniTitleMenu = yours._sets["stylized"].title
	var s_bands: OmniMenuBands = (s_title.get_node("Stylizer") as OmniMenuStylizer).bands
	var choices: Array = OmniSettings.get_definition("demo/look")["choices"]
	_check(OmniSettings.get_value("demo/look") == "yours" and choices[-1] == ["Yours", "yours"], "demo: Your Look adds Yours to the Look choice and starts on it")
	_check(s_title.get_dialog_theme() == yours.your_look and s_bands.band_color == Color(0.1, 0.6, 0.2), "demo: the menus use your look")
	mine.menu_band_color = Color(0.7, 0.2, 0.6)
	ResourceSaver.save(mine, look_path)
	yours.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _frames(2)
	_check(s_bands.band_color == Color(0.7, 0.2, 0.6), "demo: coming back after saving your look shows the change")
	OmniSettings.set_value("demo/look", "bold")
	await _frames(2)
	_check(s_title.dialog_theme == null and s_title.get_dialog_theme().resource_path.ends_with("omni_dialog_bold.tres"), "demo: picking a built in look again drops yours")
	OmniSettings.set_value("demo/look", "modern")
	OmniSettings.set_value("demo/menu_style", "panel")
	yours.queue_free()
	await _frames(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(look_path))

func _action(action: StringName) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)

func _joy(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _add_gamepad_accept() -> void:
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.device = -1
	InputMap.action_add_event(&"ui_accept", a)

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
