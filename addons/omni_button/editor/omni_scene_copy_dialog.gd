@tool
extends ConfirmationDialog
## project > tools > OmniButton - Make Local Copies: pick a window or menu, how to copy it and where,
## and it makes the copy, points the game at it and opens it.

const Copy := preload("res://addons/omni_button/editor/omni_scene_copy.gd")

var _scene_pick: OptionButton
var _kind_pick: OptionButton
var _kind_help: Label
var _folder: LineEdit
var _file_name: LineEdit
var _use_it: CheckBox
var _folder_dialog: EditorFileDialog
var _keys: Array = []

func _init() -> void:
	title = "OmniButton - Make Local Copies"
	ok_button_text = "Make it"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	_scene_pick = OptionButton.new()
	for key in Copy.SCENES:
		_keys.append(key)
		_scene_pick.add_item(Copy.SCENES[key][0])
	_scene_pick.item_selected.connect(func(_i): _refresh())
	_row(box, "Scene", _scene_pick)

	_kind_pick = OptionButton.new()
	_kind_pick.add_item("Inherited (follows plugin updates)", Copy.INHERITED)
	_kind_pick.add_item("Standalone (full copy, change anything)", Copy.STANDALONE)
	_kind_pick.item_selected.connect(func(_i): _refresh())
	_row(box, "Copy as", _kind_pick)
	_kind_help = Label.new()
	_kind_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a wrapping label with no width asks for one word per line, which made the dialog very tall
	_kind_help.custom_minimum_size.x = 480
	_kind_help.modulate = Color(1, 1, 1, 0.7)
	box.add_child(_kind_help)

	var folder_row := HBoxContainer.new()
	_folder = LineEdit.new()
	_folder.text = "res://ui/"
	_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder_row.add_child(_folder)
	var browse := Button.new()
	browse.text = "..."
	browse.pressed.connect(func(): _folder_dialog.popup_file_dialog())
	folder_row.add_child(browse)
	_row(box, "Folder", folder_row)

	_file_name = LineEdit.new()
	_row(box, "File name", _file_name)

	_use_it = CheckBox.new()
	_use_it.button_pressed = true
	box.add_child(_use_it)

	_folder_dialog = EditorFileDialog.new()
	_folder_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_folder_dialog.dir_selected.connect(func(dir: String): _folder.text = dir.trim_suffix("/") + "/")
	add_child(_folder_dialog)

	confirmed.connect(_make)
	add_button("Copy all files in this folder", false, "make_all")
	custom_action.connect(func(action: StringName): if action == &"make_all": _make_all())
	_refresh()

func _row(box: VBoxContainer, label_text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 90
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	box.add_child(row)

## file name and the "use it" box follow the picked scene.
func _refresh() -> void:
	var key: String = _keys[_scene_pick.selected]
	_file_name.text = Copy.default_file_name(key)
	if Copy.has_setting(key):
		_use_it.disabled = false
		_use_it.text = "Use it in the game (sets %s)" % Copy.SCENES[key][2]
	else:
		_use_it.disabled = true
		_use_it.text = "No setting for this one, place it in your own scene"
	if _kind_pick.get_selected_id() == Copy.INHERITED:
		_kind_help.text = "Saves only what you change. Hide plugin nodes you don't want instead of deleting them."
	else:
		_kind_help.text = "Change anything. Keep the root's script and the nodes it looks for (title, message, buttons, body)."

func _make() -> void:
	var key: String = _keys[_scene_pick.selected]
	var file := _file_name.text.strip_edges()
	if file.get_extension() != "tscn":
		file += ".tscn"
	var target := _folder.text.strip_edges().trim_suffix("/") + "/" + file
	var result := Copy.make(key, target, _kind_pick.get_selected_id(), _use_it.button_pressed and not _use_it.disabled)
	if result.error != OK:
		push_error("OmniButton: " + str(result.message))
		_tell("Couldn't make it", str(result.message))
		return
	print("OmniButton: " + str(result.message))
	_rescan()
	EditorInterface.open_scene_from_path(target)

## "copy all files in this folder": every window and menu as my_<name>.tscn, skipping files already there.
func _make_all() -> void:
	hide()
	var result := Copy.make_all(_folder.text, _kind_pick.get_selected_id(), _use_it.button_pressed)
	print("OmniButton: " + str(result.message))
	if result.error != OK:
		push_error("OmniButton: some scenes couldn't be made, see the Output panel.")
	_rescan()
	_tell("Made all" if result.error == OK else "Some couldn't be made", str(result.message))

func _rescan() -> void:
	EditorInterface.get_resource_filesystem().scan()

func _tell(heading: String, text: String) -> void:
	var note := AcceptDialog.new()
	note.title = heading
	note.dialog_text = text
	note.confirmed.connect(note.queue_free)
	note.canceled.connect(note.queue_free)
	EditorInterface.get_base_control().add_child(note)
	note.popup_centered()
