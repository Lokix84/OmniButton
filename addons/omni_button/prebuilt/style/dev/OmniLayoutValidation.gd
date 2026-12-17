extends SceneTree
# checks the per screen sizes (OmniLayout) and the windows that read them.
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/style/dev/OmniLayoutValidation.gd

const PopupScene := preload("res://addons/omni_button/prebuilt/dialog/windows/popup/omni_popup.tscn")
const BoxScene := preload("res://addons/omni_button/prebuilt/dialog/windows/dialogue_box/omni_dialogue_box.tscn")
const PATH := "user://omni_layout_validation.json"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# nothing loaded: windows keep their own settings
	_check(OmniLayout.get_value("popup_size", 1.0) == 1.0 and not OmniLayout.has("popup_size"), "no file, the fallback")
	var popup: OmniPopup = PopupScene.instantiate()
	root.add_child(popup)
	var box: OmniDialogueBox = BoxScene.instantiate()
	root.add_child(box)
	await process_frame
	var plain_scale := popup.get_screen_scale()
	var plain_box := box.panel.custom_minimum_size.y

	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"page": "LayoutTest", "knobs": [
		{"key": "popup_size", "min": 0.5, "max": 3.0, "desktop": 2.0, "mobile": 1.5, "mobile_tall": 1.25},
		{"key": "dialogue_height", "min": 0.0, "max": 0.6, "desktop": 0.33, "mobile": 0.33, "mobile_tall": 0.0}]}, "\t"))
	f.close()
	var heard := [0]
	var hear := func(): heard[0] += 1
	OmniLayout.watch(hear)
	_check(OmniLayout.load_file(PATH) == 2, "loads the knobs")
	_check(heard[0] > 0, "watchers hear a load")
	_check(OmniSettings.get_value("layout/mobile_tall/popup_size") == 1.25, "each screen's value is a setting")
	_check(OmniLayout.screen() == "desktop" and OmniLayout.get_value("popup_size", 1.0) == 2.0, "a wide computer screen is desktop")
	OmniSettings.set_value(OmniLayout.PREVIEW_SETTING, true)
	_check(OmniLayout.screen() == "mobile" and OmniLayout.get_value("popup_size", 1.0) == 1.5, "use phone sizes picks mobile")
	OmniSettings.set_value(OmniLayout.PREVIEW_SETTING, false)
	await process_frame
	_check(is_equal_approx(popup.get_screen_scale(), plain_scale * 2.0), "popup_size draws the popup bigger (%s)" % popup.get_screen_scale())
	_check(is_equal_approx(box.panel.custom_minimum_size.y, roundf(box.get_room().y * 0.33)), "dialogue_height is a share of the screen (%s, was %s)" % [box.panel.custom_minimum_size.y, plain_box])
	# a tuned value goes back into the file in an editor run
	OmniSettings.set_value("layout/desktop/popup_size", 1.75)
	await process_frame
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_check(not OS.has_feature("editor") or float(saved["knobs"][0]["desktop"]) == 1.75, "a change is written back to the file")
	_check(is_equal_approx(popup.get_screen_scale(), plain_scale * 1.75), "the popup follows the change")
	# a narrow screen: the big popup's message narrows to fit across
	root.content_scale_size = Vector2i(360, 640)
	root.size = Vector2i(360, 640)
	await process_frame
	await process_frame
	var room := popup.get_room()
	_check(OmniLayout.screen() == "mobile_tall", "a tall screen is mobile_tall")
	_check(popup.panel.get_combined_minimum_size().x <= room.x, "the popup fits across a tall screen (%s of %s)" % [popup.panel.get_combined_minimum_size().x, room.x])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

	if _failures.is_empty():
		print("OmniLayout validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for m in _failures:
			print("FAIL: ", m)
		print("OmniLayout validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)
