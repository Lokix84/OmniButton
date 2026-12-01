@tool
extends ConfirmationDialog
## project > tools > OmniButton - Apply Look: pick a look and a folder, it lists the windows and
## menus in your scenes there, and sets the look on the ones you tick. the ones that set their own
## look start ticked.

const Apply := preload("res://addons/omni_button/editor/omni_look_apply.gd")

var _look_pick: OptionButton
var _folder: LineEdit
var _list: Tree
var _count: Label
var _folder_dialog: EditorFileDialog
var _looks: PackedStringArray = []

func _init() -> void:
	title = "OmniButton - Apply Look"
	ok_button_text = "Apply"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	_look_pick = OptionButton.new()
	_row(box, "Look", _look_pick)

	var folder_row := HBoxContainer.new()
	_folder = LineEdit.new()
	_folder.text = "res://"
	_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder.text_submitted.connect(func(_t): _find())
	folder_row.add_child(_folder)
	var browse := Button.new()
	browse.text = "..."
	browse.pressed.connect(func(): _folder_dialog.popup_file_dialog())
	folder_row.add_child(browse)
	var find := Button.new()
	find.text = "Find"
	find.pressed.connect(_find)
	folder_row.add_child(find)
	_row(box, "Folder", folder_row)

	var help := Label.new()
	help.text = "Ticked ones get the look. The ones that set their own look start ticked; the rest use their scene's or the project's look. Scenes open in the editor get reloaded, so save them first."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a wrapping label with no width asks for one word per line, which makes the dialog very tall
	help.custom_minimum_size.x = 520
	help.modulate = Color(1, 1, 1, 0.7)
	box.add_child(help)

	_list = Tree.new()
	_list.hide_root = true
	_list.custom_minimum_size = Vector2(520, 260)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_edited.connect(_update_count)
	box.add_child(_list)

	var tick_row := HBoxContainer.new()
	for pair in [["All", true], ["None", false]]:
		var b := Button.new()
		b.text = pair[0]
		b.pressed.connect(_tick_all.bind(pair[1]))
		tick_row.add_child(b)
	_count = Label.new()
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tick_row.add_child(_count)
	box.add_child(tick_row)

	_folder_dialog = EditorFileDialog.new()
	_folder_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_folder_dialog.dir_selected.connect(func(dir: String):
		_folder.text = dir.trim_suffix("/") + "/"
		_find())
	add_child(_folder_dialog)

	about_to_popup.connect(_refresh)
	confirmed.connect(_apply)

func _row(box: VBoxContainer, label_text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 70
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	box.add_child(row)

## the looks and the list are fresh every time it opens.
func _refresh() -> void:
	var keep := _looks[_look_pick.selected - 1] if _look_pick.selected > 0 and _look_pick.selected - 1 < _looks.size() else ""
	_looks = Apply.find_looks()
	_look_pick.clear()
	_look_pick.add_item("(none, use the project look)")
	for path in _looks:
		_look_pick.add_item(path.get_file().get_basename() + ("  (prebuilt)" if path.begins_with("res://addons/") else "  " + path.get_base_dir()))
	# the one picked last time, else the first of yours, else the first prebuilt one
	var pick := _looks.find(keep) if keep != "" else -1
	if pick < 0:
		pick = OmniSceneCopy.LOOKS.size() if _looks.size() > OmniSceneCopy.LOOKS.size() else 0
	_look_pick.select(pick + 1)
	_find()

func _find() -> void:
	_list.clear()
	var root := _list.create_item()
	for f in Apply.find(_folder.text):
		var item := _list.create_item(root)
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_checked(0, f.own)
		var node_name: String = f.scene.get_file().get_basename() if f.node == "." else f.node
		var now: String = f.look.get_file() if f.look != "" else "project look"
		item.set_text(0, "%s  >  %s     (now: %s%s)" % [f.scene.get_file(), node_name, now, "" if f.own else ", not its own"])
		item.set_tooltip_text(0, "%s : %s" % [f.scene, f.node])
		item.set_metadata(0, f)
	_update_count()

func _tick_all(on: bool) -> void:
	for item in _items():
		item.set_checked(0, on)
	_update_count()

func _items() -> Array[TreeItem]:
	var out: Array[TreeItem] = []
	var root := _list.get_root()
	if root != null:
		for item in root.get_children():
			out.append(item)
	return out

func _update_count() -> void:
	var ticked := _items().filter(func(i: TreeItem): return i.is_checked(0)).size()
	_count.text = "%d of %d ticked" % [ticked, _items().size()]
	get_ok_button().disabled = ticked == 0

func _apply() -> void:
	var targets := _items().filter(func(i: TreeItem): return i.is_checked(0)).map(func(i: TreeItem): return i.get_metadata(0))
	var look := _looks[_look_pick.selected - 1] if _look_pick.selected > 0 else ""
	var result := Apply.apply(targets, look)
	print("OmniButton: " + str(result.message))
	if result.error != OK:
		push_error("OmniButton: some scenes couldn't be changed, see the Output panel.")
	EditorInterface.get_resource_filesystem().scan()
	var open := EditorInterface.get_open_scenes()
	var reloaded := {}
	for t in targets:
		if open.has(t.scene) and not reloaded.has(t.scene):
			reloaded[t.scene] = true
			EditorInterface.reload_scene_from_path(t.scene)
	var note := AcceptDialog.new()
	note.title = "Look applied" if result.error == OK else "Some couldn't be changed"
	note.dialog_text = str(result.message)
	note.confirmed.connect(note.queue_free)
	note.canceled.connect(note.queue_free)
	EditorInterface.get_base_control().add_child(note)
	note.popup_centered()
