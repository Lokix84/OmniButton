extends SceneTree
# checks the save slots screen (omni_save_slots_menu.tscn).
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/menus/dev/OmniSaveSlotsValidation.gd

const Scene := preload("res://addons/omni_button/prebuilt/menus/screens/omni_save_slots_menu.tscn")
const DIR := "user://omni_save_slots_validation/"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_write(1, '{"level": 4}')
	_write(2, "not json {")
	var menu: OmniSaveSlotsMenu = Scene.instantiate()
	menu.animation_duration = 0.0
	menu.path_pattern = DIR + "slot_%d.json"
	root.add_child(menu)
	var heard: Array = []
	menu.slot_chosen.connect(func(action, slot): heard.append([action, slot]))
	menu.open()
	await _frames(3)

	# start mode: what each slot shows
	_check(menu.tabs.visible == false or menu.tabs.get_child_count() == 0, "start mode has no tabs")
	_check(_texts(menu) == ["Slot 1  -  Empty", "Slot 2  -  Saved", "Slot 3  -  Damaged"], "every slot is listed with what's in it (%s)" % [_texts(menu)])
	_check(menu.slot_info(1)["data"] == {"level": 4.0} and menu.slot_info(2)["state"] == "broken", "slot_info reads the file")
	menu.select_item(OmniSaveSlotsMenu.item_id(0))
	_check(_actions(menu) == ["New game"], "an empty slot offers New game")
	menu.select_item(OmniSaveSlotsMenu.item_id(1))
	_check(_actions(menu) == ["Continue", "Delete"], "a save offers Continue and Delete")
	menu.select_item(OmniSaveSlotsMenu.item_id(2))
	_check(_actions(menu) == ["Delete"], "a broken save only offers Delete")
	menu.select_item(OmniSaveSlotsMenu.item_id(1))
	menu.action_pressed.emit(&"continue", menu.get_selected_item())
	_check(heard == [[&"continue", 1]], "Continue goes straight out")

	# delete asks first
	menu.select_item(OmniSaveSlotsMenu.item_id(2))
	_press(menu, "Delete")
	await _frames(3)
	var ask: OmniPopup = menu._popup
	_check(ask != null and ask.is_open() and ask.layer > menu.layer, "Delete asks in a popup above the menu")
	if ask != null:
		ask.animation_duration = 0.0
	ask._button_nodes[1].pressed.emit() # Cancel
	await _frames(3)
	_check(FileAccess.file_exists(menu.slot_path(2)) and heard.size() == 1, "Cancel keeps the save")
	await create_timer(0.1).timeout
	_press(menu, "Delete")
	await _frames(3)
	menu._popup._button_nodes[0].pressed.emit() # Delete
	await _frames(3)
	_check(not FileAccess.file_exists(menu.slot_path(2)) and heard.back() == [&"delete", 2], "answering yes deletes the file")
	_check(_texts(menu)[2] == "Slot 3  -  Empty", "and the list shows it empty")

	# save / load mode
	await menu.close()
	menu.mode = OmniSaveSlotsMenu.Mode.SAVE_LOAD
	menu.current_slot = 1
	menu.open()
	await _frames(3)
	_check(menu.get_selected_item() == OmniSaveSlotsMenu.item_id(1), "it opens on the current slot")
	_check(menu.info_label.text == "Playing on Slot 2", "the info line says which slot")
	_check(menu.get_current_tab() == &"save" and _actions(menu) == ["Save here"], "the Save tab saves")
	menu.save_question = ""
	menu.slot_chosen.connect(func(action, slot): if action == &"save": _write(slot, '{"level": 9}'))
	menu.select_item(OmniSaveSlotsMenu.item_id(0))
	menu.action_pressed.emit(&"save", menu.get_selected_item())
	await _frames(2)
	_check(heard.back() == [&"save", 0] and menu.current_slot == 0, "saving makes that slot the current one")
	_check(_texts(menu)[0] == "Slot 1  -  Saved", "and the list reads it again")
	menu.set_current_tab(&"load")
	menu.select_item(OmniSaveSlotsMenu.item_id(2))
	_check(_actions(menu) == ["Load"] and _action_disabled(menu), "Load is off for an empty slot")
	menu.load_question = ""
	menu.select_item(OmniSaveSlotsMenu.item_id(1))
	menu.action_pressed.emit(&"load", menu.get_selected_item())
	await _frames(2)
	_check(heard.back() == [&"load", 1], "Load goes out")

	menu.queue_free()
	for i in 3:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "slot_%d.json" % i))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	await _frames(2)
	if _failures.is_empty():
		print("OmniSaveSlots validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniSaveSlots validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

func _write(slot: int, text: String) -> void:
	var f := FileAccess.open(DIR + "slot_%d.json" % slot, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _texts(menu: OmniSaveSlotsMenu) -> Array:
	return menu.items_box.get_children().filter(func(c): return c is OmniButton and not c.is_queued_for_deletion()).map(func(b): return b.text)

func _action_buttons(menu: OmniSaveSlotsMenu) -> Array:
	return menu.actions_box.get_children().filter(func(c): return c is OmniButton and not c.is_queued_for_deletion())

func _actions(menu: OmniSaveSlotsMenu) -> Array:
	return _action_buttons(menu).map(func(b): return b.text)

func _action_disabled(menu: OmniSaveSlotsMenu) -> bool:
	var list := _action_buttons(menu)
	return not list.is_empty() and list[0].disabled

## like a click: focus on the action button, then press it.
func _press(menu: OmniSaveSlotsMenu, text: String) -> void:
	for b in _action_buttons(menu):
		if b.text == text:
			b.grab_focus()
			b.pressed.emit()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
