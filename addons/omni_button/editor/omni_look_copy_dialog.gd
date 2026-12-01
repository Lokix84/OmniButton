@tool
extends ConfirmationDialog
## project > tools > OmniButton - Make Local Look: pick one of the prebuilt looks (bold, modern,
## retro) and where to put it, and it saves your own copy of it and opens it in the inspector.

const Copy := preload("res://addons/omni_button/editor/omni_scene_copy.gd")

var _look_pick: OptionButton
var _folder: LineEdit
var _file_name: LineEdit
var _use_it: CheckBox
var _folder_dialog: EditorFileDialog
var _keys: Array = []

func _init() -> void:
	title = "OmniButton - Make Local Look"
	ok_button_text = "Make it"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	_look_pick = OptionButton.new()
	for key in Copy.LOOKS:
		_keys.append(key)
		_look_pick.add_item(Copy.LOOKS[key][0])
	_look_pick.item_selected.connect(func(_i): _refresh())
	_row(box, "Copy from", _look_pick)

	var help := Label.new()
	help.text = "Makes your own look file to change colors, shapes and fonts in the inspector. Give a window or menu its own look with its dialog_theme slot."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a wrapping label with no width asks for one word per line, which makes the dialog very tall
	help.custom_minimum_size.x = 480
	help.modulate = Color(1, 1, 1, 0.7)
	box.add_child(help)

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
	_use_it.text = "Use it as the game's look (sets %s)" % OmniDialogTheme.SETTING
	box.add_child(_use_it)

	_folder_dialog = EditorFileDialog.new()
	_folder_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_folder_dialog.dir_selected.connect(func(dir: String): _folder.text = dir.trim_suffix("/") + "/")
	add_child(_folder_dialog)

	confirmed.connect(_make)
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

## the file name follows the picked look.
func _refresh() -> void:
	_file_name.text = Copy.default_look_file_name(_keys[_look_pick.selected])

func _make() -> void:
	var file := _file_name.text.strip_edges()
	if file.get_extension() != "tres":
		file += ".tres"
	var target := _folder.text.strip_edges().trim_suffix("/") + "/" + file
	var result := Copy.make_look(_keys[_look_pick.selected], target, _use_it.button_pressed)
	if result.error != OK:
		push_error("OmniButton: " + str(result.message))
		var note := AcceptDialog.new()
		note.title = "Couldn't make it"
		note.dialog_text = str(result.message)
		note.confirmed.connect(note.queue_free)
		note.canceled.connect(note.queue_free)
		EditorInterface.get_base_control().add_child(note)
		note.popup_centered()
		return
	print("OmniButton: " + str(result.message))
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.edit_resource(load(target))
