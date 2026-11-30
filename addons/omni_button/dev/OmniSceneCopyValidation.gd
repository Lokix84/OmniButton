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
	# refusals
	_check(OmniSceneCopy.make("popup", OUT + "used_popup.tscn").error == ERR_ALREADY_EXISTS, "won't overwrite a file")
	_check(OmniSceneCopy.make("popup", "res://addons/x.tscn").error == ERR_INVALID_PARAMETER, "won't save inside addons/")
	_check(OmniSceneCopy.make("nope", OUT + "x.tscn").error == ERR_INVALID_PARAMETER, "unknown scene is refused")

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
	for f in dir.get_files():
		dir.remove(f)
	DirAccess.remove_absolute(path)

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
