@tool
extends ConfirmationDialog
## project > tools > OmniButton - Check Dialog Files: pick a folder, check every dialog json file in
## it (and its subfolders), and see the report here and in the Output panel.

var _folder: LineEdit
var _report: TextEdit
var _folder_dialog: EditorFileDialog

func _init() -> void:
	title = "OmniButton - Check Dialog Files"
	ok_button_text = "Check"
	cancel_button_text = "Close"
	dialog_hide_on_ok = false # stay open so the report shows here
	var scale := EditorInterface.get_editor_scale()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Folder"
	row.add_child(label)
	_folder = LineEdit.new()
	_folder.text = "res://"
	_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder.text_submitted.connect(func(_t): _check())
	row.add_child(_folder)
	var browse := Button.new()
	browse.text = "..."
	browse.pressed.connect(func(): _folder_dialog.popup_file_dialog())
	row.add_child(browse)
	box.add_child(row)

	_report = TextEdit.new()
	_report.editable = false
	_report.placeholder_text = "pick a folder and press Check. subfolders are checked too."
	_report.custom_minimum_size = Vector2(640, 320) * scale
	_report.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_report)

	_folder_dialog = EditorFileDialog.new()
	_folder_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_folder_dialog.dir_selected.connect(func(dir: String): _folder.text = dir.trim_suffix("/") + "/")
	add_child(_folder_dialog)

	confirmed.connect(_check)

## checks the folder, shows the report and prints it to the Output panel.
func _check() -> void:
	var folder := _folder.text.strip_edges()
	if not folder.begins_with("res://") or not DirAccess.dir_exists_absolute(folder):
		_report.text = "%s isn't a folder in the project." % folder
		return
	OmniDialogFile.clear_cache()
	var results := OmniDialogValidator.check_folder(folder)
	if results.is_empty():
		_report.text = "no dialog files found in %s." % folder
		print("OmniButton: " + _report.text)
		return
	var total := 0
	var reports: PackedStringArray = []
	for path in results:
		var problems: Array[Dictionary] = []
		problems.assign(results[path])
		total += problems.size()
		reports.append(OmniDialogValidator.format_report(path, problems))
	var summary := "%d dialog file(s) checked in %s, %s." % [results.size(), folder, "%d problem(s)" % total if total > 0 else "no problems found"]
	_report.text = summary + "\n\n" + "\n".join(reports)
	print("OmniButton: " + summary)
	for r in reports:
		print(r)
	if total > 0:
		push_warning("OmniButton: %d problem(s) in dialog files in %s; see the Output panel." % [total, folder])
