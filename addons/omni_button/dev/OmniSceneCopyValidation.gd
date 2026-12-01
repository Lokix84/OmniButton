extends SceneTree
# checks OmniSceneCopy: inherited and standalone copies of every prebuilt window and menu load,
# keep their script, and point the project setting at the copy.
# usage: godot --headless --path . -s res://addons/omni_button/dev/OmniSceneCopyValidation.gd

const OUT := "res://_omni_scene_copy_test/"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saved := {}
	for key in OmniSceneCopy.SCENES:
		var setting: String = OmniSceneCopy.SCENES[key][2]
		if setting != "":
			saved[setting] = ProjectSettings.get_setting(setting) if ProjectSettings.has_setting(setting) else null
	for key in OmniSceneCopy.SCENES:
		var source := load(OmniSceneCopy.SCENES[key][1]) as PackedScene
		var source_node := source.instantiate()
		var source_script: Script = source_node.get_script()
		source_node.free()
		for kind in [OmniSceneCopy.INHERITED, OmniSceneCopy.STANDALONE]:
			var path := OUT + "%s_%d.tscn" % [key, kind]
			var result := OmniSceneCopy.make(key, path, kind, false)
			_check(result.error == OK, "%s (%d) is made: %s" % [key, kind, result.message])
			var copy := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
			var node := copy.instantiate() if copy else null
			_check(node != null and node.get_script() == source_script, "%s (%d) loads with the prebuilt script" % [key, kind])
			var text := FileAccess.get_file_as_string(path)
			if kind == OmniSceneCopy.INHERITED:
				_check(text.length() < 400 and text.contains("instance=ExtResource"), "%s inherited copy only points at the prebuilt scene" % key)
			else:
				var root_line := ""
				for line in text.split("\n"):
					if line.begins_with("[node "):
						root_line = line
						break
				_check(not root_line.contains("instance="), "%s standalone copy doesn't inherit" % key)
				_check(node != null and node.get_child_count() > 0, "%s standalone copy keeps its nodes" % key)
			if node:
				node.free()
	# using it points the setting at the copy
	var used := OmniSceneCopy.make("popup", OUT + "used_popup.tscn", OmniSceneCopy.INHERITED, true)
	_check(used.error == OK and ProjectSettings.get_setting("omni_button/dialog/popup_scene") == OUT + "used_popup.tscn", "use_it points the popup setting at the copy")
	# make_all copies everything into one folder, uses the panel options screen (the game's is a
	# panel one), and skips what's already there
	var all := OmniSceneCopy.make_all(OUT + "all", OmniSceneCopy.INHERITED, true)
	_check(all.error == OK and all.made.size() == OmniSceneCopy.SCENES.size() and all.skipped.is_empty(), "make_all makes every scene: " + str(all.message))
	_check(ProjectSettings.get_setting("omni_button/dialog/toast_scene") == OUT + "all/my_toast.tscn" and ProjectSettings.get_setting("omni_button/menus/options_scene") == OUT + "all/my_options.tscn", "make_all points the settings at the copies")
	var again := OmniSceneCopy.make_all(OUT + "all", OmniSceneCopy.STANDALONE, true)
	_check(again.error == OK and again.made.is_empty() and again.skipped.size() == OmniSceneCopy.SCENES.size(), "make_all again skips every file already there")
	# with a stylized options screen in use, the stylized copy becomes the game's
	ProjectSettings.set_setting("omni_button/menus/options_scene", OmniSceneCopy.SCENES["options_stylized"][1])
	var styl := OmniSceneCopy.make_all(OUT + "styl", OmniSceneCopy.STANDALONE, true)
	_check(styl.error == OK and ProjectSettings.get_setting("omni_button/menus/options_scene") == OUT + "styl/my_options_stylized.tscn", "make_all keeps a stylized options screen stylized")
	_check(OmniSceneCopy.make_all("res://addons/nope").failed.size() == 1, "make_all stops at a bad folder")

	# refusals
	_check(OmniSceneCopy.make("popup", OUT + "used_popup.tscn").error == ERR_ALREADY_EXISTS, "won't overwrite a file")
	_check(OmniSceneCopy.make("popup", "res://addons/x.tscn").error == ERR_INVALID_PARAMETER, "won't save inside addons/")
	_check(OmniSceneCopy.make("nope", OUT + "x.tscn").error == ERR_INVALID_PARAMETER, "unknown scene is refused")

	# looks: each one copies to its own file with its own uid, keeps its values, and use_it sets
	# the project look
	saved[OmniDialogTheme.SETTING] = ProjectSettings.get_setting(OmniDialogTheme.SETTING) if ProjectSettings.has_setting(OmniDialogTheme.SETTING) else null
	for key in OmniSceneCopy.LOOKS:
		var source := load(OmniSceneCopy.LOOKS[key][1]) as OmniDialogTheme
		var path := OUT + "looks/" + OmniSceneCopy.default_look_file_name(key)
		var result := OmniSceneCopy.make_look(key, path)
		_check(result.error == OK, "%s look is made: %s" % [key, result.message])
		var copy := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as OmniDialogTheme
		_check(copy != null and copy.accent_color == source.accent_color and copy.font_size == source.font_size and copy.slant == source.slant, "%s look copy keeps its values" % key)
		var text := FileAccess.get_file_as_string(path)
		var source_uid := ResourceUID.id_to_text(ResourceLoader.get_resource_uid(OmniSceneCopy.LOOKS[key][1]))
		_check(not text.contains(source_uid), "%s look copy has its own uid" % key)
		_check(not text.contains("path=\"%s\"" % OmniSceneCopy.LOOKS[key][1]), "%s look copy doesn't point back at the prebuilt look" % key)
	var used_look := OmniSceneCopy.make_look("retro", OUT + "looks/used.tres", true)
	_check(used_look.error == OK and ProjectSettings.get_setting(OmniDialogTheme.SETTING) == OUT + "looks/used.tres", "use_it points the project look at the copy")
	_check(OmniSceneCopy.make_look("bold", OUT + "looks/used.tres").error == ERR_ALREADY_EXISTS, "won't overwrite a look")
	_check(OmniSceneCopy.make_look("bold", "res://addons/x.tres").error == ERR_INVALID_PARAMETER, "won't save a look inside addons/")
	_check(OmniSceneCopy.make_look("nope", OUT + "looks/x.tres").error == ERR_INVALID_PARAMETER, "unknown look is refused")

	# put things back
	for setting in saved:
		ProjectSettings.set_setting(setting, saved[setting])
	ProjectSettings.save()
	_remove_dir(OUT)
	if _failures.is_empty():
		print("OmniSceneCopy validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniSceneCopy validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for f in dir.get_files():
		dir.remove(f)
	DirAccess.remove_absolute(path)

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
