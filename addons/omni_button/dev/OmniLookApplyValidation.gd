extends SceneTree
# checks OmniLookApply: finds the windows and menus in your scenes, sets a look on them by editing
# only their dialog_theme lines, swaps and clears it, and leaves the rest of the file alone.
# usage: godot --headless --path . -s res://addons/omni_button/dev/OmniLookApplyValidation.gd

const OUT := "res://_omni_look_apply_test/"
const CATALOG := "res://addons/omni_button/prebuilt/menus/screens/omni_catalog_menu_stylized.tscn"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var bold: String = OmniSceneCopy.LOOKS["bold"][1]
	var my_look := OUT + "looks/my_look.tres"
	OmniSceneCopy.make_look("modern", my_look)
	# a copy of the catalog: the overlay is the root and doesn't set a look
	OmniSceneCopy.make("catalog_stylized", OUT + "copy.tscn", OmniSceneCopy.INHERITED, false)
	# a screen with the catalog in it on the bold look, plus a property after it and a connection
	_write(OUT + "screen.tscn", "\n".join([
		'[gd_scene format=3]', '',
		'[ext_resource type="PackedScene" path="%s" id="2_catalog"]' % CATALOG,
		'[ext_resource type="Resource" path="%s" id="4_look"]' % bold, '',
		'[node name="Screen" type="CanvasLayer"]', '',
		'[node name="Catalog" parent="." instance=ExtResource("2_catalog")]',
		'title = "Shop"', 'dialog_theme = ExtResource("4_look")', 'background_dim = 0.4', '',
		'[connection signal="canceled" from="Catalog" to="." method="queue_free"]', ''
	]))
	# an old style file (load_steps) with the catalog deeper down and no look
	_write(OUT + "old.tscn", "\n".join([
		'[gd_scene load_steps=2 format=3]', '',
		'[ext_resource type="PackedScene" path="%s" id="1"]' % CATALOG, '',
		'[node name="Old" type="Node"]', '',
		'[node name="Holder" type="Node" parent="."]', '',
		'[node name="Menu" parent="Holder" instance=ExtResource("1")]', 'title = "Old"', ''
	]))
	# no windows in this one
	_write(OUT + "plain.tscn", '[gd_scene format=3]\n\n[node name="Plain" type="Node"]\n')

	var looks := OmniLookApply.find_looks()
	_check(looks.has(bold) and looks.has(my_look) and looks.find(my_look) >= OmniSceneCopy.LOOKS.size(), "find_looks lists the prebuilt looks, then yours")
	_check(not looks.has(OUT + "screen.tscn"), "find_looks only lists looks")

	var found := OmniLookApply.find(OUT)
	var by := {}
	for f in found:
		by[f.scene.get_file() + ":" + f.node] = f
	_check(found.size() == 3, "find finds the three windows: %s" % str(by.keys()))
	_check(by.has("copy.tscn:.") and not by["copy.tscn:."].own and by["copy.tscn:."].look == "", "the copy's root uses the project look, not its own")
	_check(by.has("screen.tscn:Catalog") and by["screen.tscn:Catalog"].own and by["screen.tscn:Catalog"].look == bold, "the screen's catalog sets its own bold look")
	_check(by.has("old.tscn:Holder/Menu") and not by["old.tscn:Holder/Menu"].own, "finds the menu deeper down in the old file")
	_check(OmniLookApply.find("res://addons/omni_button/").is_empty(), "find leaves addons/ out")

	# set my look on all of them
	var result := OmniLookApply.apply(found, my_look)
	_check(result.error == OK and result.changed.size() == 3, "apply sets the look on all three: " + str(result.message))
	for f in found:
		_check(_look_of(f.scene, f.node) == my_look, "%s:%s uses my look now" % [f.scene.get_file(), f.node])
	var screen := FileAccess.get_file_as_string(OUT + "screen.tscn")
	_check(not screen.contains(bold), "the old bold look's ext_resource is gone")
	_check(screen.contains('title = "Shop"') and screen.contains("background_dim = 0.4") and screen.contains("[connection signal=\"canceled\""), "the rest of the screen is untouched")
	_check(FileAccess.get_file_as_string(OUT + "old.tscn").begins_with("[gd_scene load_steps=3 "), "old files get their load_steps counted up")
	_check(OmniLookApply.find(OUT).all(func(f): return f.own and f.look == my_look), "find sees the new look right away")

	# again: nothing doubles up
	OmniLookApply.apply(found, my_look)
	screen = FileAccess.get_file_as_string(OUT + "screen.tscn")
	_check(screen.count(my_look) == 1 and screen.count("dialog_theme = ") == 1, "applying again doesn't double anything")

	# swap to bold, then clear back to the project look
	OmniLookApply.apply(found, bold)
	_check(_look_of(OUT + "copy.tscn", ".") == bold and not FileAccess.get_file_as_string(OUT + "copy.tscn").contains(my_look), "swapping replaces the look and drops the old one")
	var cleared := OmniLookApply.apply(found, "")
	_check(cleared.error == OK, "clearing works: " + str(cleared.message))
	for f in found:
		_check(_look_of(f.scene, f.node) == "", "%s:%s uses the project look again" % [f.scene.get_file(), f.node])
	_check(not FileAccess.get_file_as_string(OUT + "screen.tscn").contains("dialog_theme"), "clearing removes the line and the ext_resource")
	_check(OmniLookApply.find(OUT).all(func(f): return not f.own), "nothing sets its own look after clearing")

	# refusals
	_check(OmniLookApply.apply(found, OUT + "plain.tscn").error == ERR_INVALID_PARAMETER, "won't apply something that isn't a look")

	_remove_dir(OUT)
	if _failures.is_empty():
		print("OmniLookApply validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniLookApply validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

## the look file the node at [param node] in [param scene] uses, loaded fresh. "" for none.
func _look_of(scene: String, node: String) -> String:
	var packed := ResourceLoader.load(scene, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var root := packed.instantiate() if packed else null
	if root == null:
		return "<didn't load>"
	var overlay := root.get_node_or_null(node) as OmniOverlay
	var look := overlay.dialog_theme.resource_path if overlay != null and overlay.dialog_theme != null else ""
	root.free()
	return look

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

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
