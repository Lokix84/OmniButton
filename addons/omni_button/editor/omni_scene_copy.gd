@tool
class_name OmniSceneCopy
extends RefCounted
## makes your own copy of a prebuilt window or menu scene (or a look), outside [code]addons/[/code],
## and points the game at it. used by [b]Project > Tools > OmniButton - Make Local Copies[/b] and
## [b]OmniButton - Make Local Look[/b], but works from code too:
## [codeblock]
## var result := OmniSceneCopy.make("popup", "res://ui/my_popup.tscn", OmniSceneCopy.INHERITED, true)
## if result.error != OK:
##     push_error(result.message)
## [/codeblock]

## keeps following the plugin's scene. your copy only saves what you change.
const INHERITED := 0
## a full copy you can change completely. plugin updates no longer reach its layout.
const STANDALONE := 1

## every scene you can copy: its label, the prebuilt scene and the project setting that picks
## which scene the game uses ("" when there isn't one, you place those in your own scenes).
const SCENES := {
	"popup": ["Popup (confirm, choose, prompt)", "res://addons/omni_button/prebuilt/dialog/windows/popup/omni_popup.tscn", "omni_button/dialog/popup_scene"],
	"toast": ["Toast", "res://addons/omni_button/prebuilt/dialog/windows/toast/omni_toast.tscn", "omni_button/dialog/toast_scene"],
	"dialogue": ["Dialogue box", "res://addons/omni_button/prebuilt/dialog/windows/dialogue_box/omni_dialogue_box.tscn", "omni_button/dialog/dialogue_scene"],
	"narration": ["Narration", "res://addons/omni_button/prebuilt/dialog/windows/narration/omni_narration.tscn", "omni_button/dialog/narration_scene"],
	"options": ["Options screen (panel)", "res://addons/omni_button/prebuilt/menus/screens/omni_options_menu.tscn", "omni_button/menus/options_scene"],
	"options_stylized": ["Options screen (stylized)", "res://addons/omni_button/prebuilt/menus/screens/omni_options_menu_stylized.tscn", "omni_button/menus/options_scene"],
	"pause": ["Pause menu (panel)", "res://addons/omni_button/prebuilt/menus/screens/omni_pause_menu.tscn", ""],
	"pause_stylized": ["Pause menu (stylized)", "res://addons/omni_button/prebuilt/menus/screens/omni_pause_menu_stylized.tscn", ""],
	"title": ["Title menu (panel)", "res://addons/omni_button/prebuilt/menus/screens/omni_title_menu.tscn", ""],
	"title_stylized": ["Title menu (stylized)", "res://addons/omni_button/prebuilt/menus/screens/omni_title_menu_stylized.tscn", ""],
	"catalog_stylized": ["Catalog screen (stylized: shops, bestiaries, boards)", "res://addons/omni_button/prebuilt/menus/screens/omni_catalog_menu_stylized.tscn", ""],
}

## the looks you can copy: their label and the prebuilt file.
const LOOKS := {
	"bold": ["Bold", "res://addons/omni_button/prebuilt/style/looks/omni_dialog_bold.tres"],
	"modern": ["Modern", "res://addons/omni_button/prebuilt/style/looks/omni_dialog_modern.tres"],
	"retro": ["Retro", "res://addons/omni_button/prebuilt/style/looks/omni_dialog_retro.tres"],
	"minimal": ["Minimal", "res://addons/omni_button/prebuilt/style/looks/omni_dialog_minimal.tres"],
}

## the file name a copy gets unless you pick one: popup -> my_popup.tscn.
static func default_file_name(key: String) -> String:
	return "my_%s.tscn" % key

## true when the game picks this scene from a project setting (dialog windows, options screen).
static func has_setting(key: String) -> bool:
	return SCENES.has(key) and str(SCENES[key][2]) != ""

## copies the prebuilt scene [param key] to [param target] as an [constant INHERITED] or
## [constant STANDALONE] scene. with [param use_it] on, its project setting points at the copy and
## the project settings are saved. returns {error, message}; message says what happened.
static func make(key: String, target: String, kind: int = INHERITED, use_it: bool = true) -> Dictionary:
	if not SCENES.has(key):
		return _fail(ERR_INVALID_PARAMETER, "no prebuilt scene called '%s'." % key)
	var bad := _check_target(target, "tscn")
	if not bad.is_empty():
		return bad
	var source: String = SCENES[key][1]
	var scene := load(source) as PackedScene
	if scene == null:
		return _fail(ERR_CANT_OPEN, "could not load %s." % source)
	var dir_err := DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if dir_err != OK:
		return _fail(dir_err, "could not make the folder %s." % target.get_base_dir())
	var err := _write_inherited(scene, source, target) if kind == INHERITED else _write_standalone(scene, target)
	if err != OK:
		return _fail(err, "could not save %s (%s)." % [target, error_string(err)])
	var message := "made %s from %s." % [target, source.get_file()]
	if not has_setting(key):
		return {"error": OK, "message": message + " place it in your own scene to use it."}
	return _use(SCENES[key][2], target, message) if use_it else {"error": OK, "message": message}

## copies every prebuilt scene into [param folder] at once (my_popup.tscn, my_toast.tscn, ...).
## files already there are left alone and skipped. with [param use_it] on, the dialog windows and
## the options screen settings point at the copies. both options screens get copied but only one
## can be the game's: the stylized copy if the game uses a stylized options screen now, otherwise
## the panel one. returns {error, made, skipped, failed, message}.
static func make_all(folder: String, kind: int = INHERITED, use_it: bool = true) -> Dictionary:
	folder = folder.strip_edges().trim_suffix("/") + "/"
	var options_key := "options_stylized" if _uses_stylized_options() else "options"
	var made: PackedStringArray = []
	var skipped: PackedStringArray = []
	var failed: PackedStringArray = []
	var lines: PackedStringArray = []
	for key in SCENES:
		var target := folder + default_file_name(key)
		if FileAccess.file_exists(target):
			skipped.append(target)
			lines.append("skipped %s, it's already there." % target)
			continue
		var result := make(key, target, kind, false)
		if result.error != OK:
			failed.append(target)
			lines.append(str(result.message))
			if result.error == ERR_INVALID_PARAMETER:
				break # a bad folder fails every one the same way
			continue
		made.append(target)
		lines.append(str(result.message))
	# point the settings at the copies (new or already there), one save at the end
	var used: PackedStringArray = []
	if use_it and failed.is_empty():
		for key in SCENES:
			if not has_setting(key) or (key.begins_with("options") and key != options_key):
				continue
			var target := folder + default_file_name(key)
			if FileAccess.file_exists(target):
				ProjectSettings.set_setting(SCENES[key][2], target)
				used.append(SCENES[key][2].get_file())
		if not used.is_empty() and ProjectSettings.save() != OK:
			failed.append("project.godot")
			lines.append("could not save the project settings.")
		elif not used.is_empty():
			lines.append("the game uses them now (%s)." % ", ".join(used))
	var summary := "made %d, skipped %d, failed %d in %s." % [made.size(), skipped.size(), failed.size(), folder]
	lines.insert(0, summary)
	return {"error": OK if failed.is_empty() else FAILED, "made": made, "skipped": skipped, "failed": failed, "message": "\n".join(lines)}

## true when the options screen the game uses now is a stylized one (it has a Stylizer).
static func _uses_stylized_options() -> bool:
	var path := str(ProjectSettings.get_setting("omni_button/menus/options_scene", ""))
	if path == "" or not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	var root := scene.instantiate() if scene else null
	if root == null:
		return false
	var found := false
	for node in root.find_children("*", "", true, false):
		if node is OmniMenuStylizer:
			found = true
			break
	root.free()
	return found

## a tiny scene that just inherits the prebuilt one, so nothing of the plugin's is copied into it.
static func _write_inherited(scene: PackedScene, source: String, target: String) -> Error:
	var root_name := str(scene.get_state().get_node_name(0)) if scene.get_state().get_node_count() > 0 else "Root"
	var uid := ResourceLoader.get_resource_uid(source)
	var uid_text := ' uid="%s"' % ResourceUID.id_to_text(uid) if uid != ResourceUID.INVALID_ID else ""
	var text := "[gd_scene format=3]\n\n[ext_resource type=\"PackedScene\"%s path=\"%s\" id=\"1_base\"]\n\n[node name=\"%s\" instance=ExtResource(\"1_base\")]\n" % [uid_text, source, root_name]
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK

## the whole scene as one file. it's built without being added to the tree, so no look or editor
## preview styling gets baked into it; the look is still applied when the game runs.
static func _write_standalone(scene: PackedScene, target: String) -> Error:
	var root := scene.instantiate()
	if root == null:
		return ERR_CANT_CREATE
	root.scene_file_path = ""
	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()
	if err != OK:
		return err
	return ResourceSaver.save(packed, target)

## the file name a look copy gets unless you pick one: bold -> my_bold_look.tres.
static func default_look_file_name(key: String) -> String:
	return "my_%s_look.tres" % key

## copies the prebuilt look [param key] to [param target] as your own .tres (its own file, nothing
## shared with the plugin's). with [param use_it] on, [b]omni_button/dialog/theme[/b] points at it
## and the project settings are saved, so every window and menu without its own look uses it.
## returns {error, message}.
static func make_look(key: String, target: String, use_it: bool = false) -> Dictionary:
	if not LOOKS.has(key):
		return _fail(ERR_INVALID_PARAMETER, "no prebuilt look called '%s'." % key)
	var bad := _check_target(target, "tres")
	if not bad.is_empty():
		return bad
	var source: String = LOOKS[key][1]
	var look := load(source) as OmniDialogTheme
	if look == null:
		return _fail(ERR_CANT_OPEN, "could not load %s." % source)
	var dir_err := DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if dir_err != OK:
		return _fail(dir_err, "could not make the folder %s." % target.get_base_dir())
	# a deep copy so its fonts and pieces are its own too, saved under a new uid
	var err := ResourceSaver.save(look.duplicate(true), target)
	if err != OK:
		return _fail(err, "could not save %s (%s)." % [target, error_string(err)])
	var message := "made %s from %s." % [target, source.get_file()]
	return _use(OmniDialogTheme.SETTING, target, message) if use_it else {"error": OK, "message": message}

## {} when [param target] is a fine place for a new .[param extension] file, otherwise the failure.
static func _check_target(target: String, extension: String) -> Dictionary:
	if not target.begins_with("res://") or target.get_extension() != extension:
		return _fail(ERR_INVALID_PARAMETER, "save it as a .%s file inside the project (res://...)." % extension)
	if target.begins_with("res://addons/"):
		return _fail(ERR_INVALID_PARAMETER, "save it outside addons/, updating the plugin replaces that folder.")
	if FileAccess.file_exists(target):
		return _fail(ERR_ALREADY_EXISTS, "%s already exists, pick another name." % target)
	return {}


## points project setting [param setting] at [param target] and saves the project settings.
static func _use(setting: String, target: String, message: String) -> Dictionary:
	ProjectSettings.set_setting(setting, target)
	var err := ProjectSettings.save()
	if err != OK:
		return _fail(err, message + " but could not save the project settings.")
	return {"error": OK, "message": message + " the game uses it now (%s)." % setting}


## a label and [param control] side by side in [param box], for the editor dialogs' forms.
static func form_row(box: VBoxContainer, label_text: String, control: Control, label_width := 90.0) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = label_width
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	box.add_child(row)


static func _fail(error: Error, message: String) -> Dictionary:
	return {"error": error, "message": message}
