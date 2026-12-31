@tool
class_name OmniSaveSlotsMenu
extends OmniCatalogMenu
## the save slots on the catalog screen: a list of slots, the picked one's details and what you
## can do with it. it reads the slot files, asks before anything gets lost and deletes files itself.
## the game does the saving and loading when it hears [signal slot_chosen].
##
## two ways to use it ([member mode]):
## - [b]Start[/b], from the title: Continue a save, start a New game in an empty slot, Delete one.
## - [b]Save / Load[/b], from the pause menu: a Save tab (writes the game into a slot) and a Load tab.
## [codeblock]
## var slots: OmniSaveSlotsMenu = $SaveSlots
## slots.current_slot = game.slot   # save / load: the slot being played
## slots.slot_chosen.connect(func(action, slot):
##     match action:
##         &"save": game.save_to(slot)     # write it right away, the list reads it after
##         &"load", &"continue": game.load_from(slot)
##         &"new_game": game.start_new(slot))
## slots.open()
## [/codeblock]
## a save is one file per slot ([member path_pattern]). to show what's in one (an act, a level,
## play time), extend this and override [method _describe]; [method _slot_name] and
## [method _listed_slots] name and pick the slots.

## the player picked [param action] for [param slot], after any question was answered:
## &"continue", &"new_game", &"save", &"load", or &"delete" (the file is already gone by then).
## on &"save", write the file before this returns: the list reads it right after.
signal slot_chosen(action: StringName, slot: int)

enum Mode {
	## Continue, New game and Delete. for the title screen.
	START,
	## a Save tab and a Load tab. for the pause menu.
	SAVE_LOAD,
}

## what it's for: starting the game, or saving and loading during it.
@export var mode := Mode.START:
	set(value):
		mode = value
		if is_node_ready() and not Engine.is_editor_hint():
			_set_up_tabs()
## how many slots there are (0 to slot_count - 1).
@export_range(1, 99) var slot_count := 3
## where slot n's file is: [code]path_pattern % n[/code].
@export var path_pattern := "user://save_slot_%d.json"

@export_group("Wording")
## asked before saving over another slot's save. %s is the slot's name.
@export_multiline var save_question := "Save over %s?\nThe save that's there will be lost."
## asked before loading. %s is the slot's name.
@export_multiline var load_question := "Load %s?\nAnything since your last save will be lost."
## asked before deleting. %s is the slot's name.
@export_multiline var delete_question := "Delete the save in %s?\nThis can't be undone."
## the toast after saving. %s is the slot's name. empty for none.
@export var saved_toast := "Saved to %s."
## the info line in save / load mode. %s is the current slot's name.
@export var playing_on := "Playing on %s"

## the slot being played: marked "(current)", picked when it opens, saved to without asking.
## -1 for none.
var current_slot := -1

var _slots: Array[Dictionary] = []
var _popup: OmniPopup


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_set_up_tabs()
	tab_changed.connect(func(_tab): _show_selected())
	item_selected.connect(func(_id): _show_selected())
	action_pressed.connect(_on_action)


## reads the slots again and redraws the list (it does this itself every time it opens, picking
## [member current_slot]). keeps the picked slot unless [param pick_current].
func refresh(pick_current := false) -> void:
	_slots.clear()
	for slot in _listed_slots():
		_slots.append(slot_info(slot))
	set_info(playing_on % _slot_name(current_slot) if mode == Mode.SAVE_LOAD and current_slot >= 0 else "")
	set_items(_slots.map(func(s): return {"id": item_id(s["slot"]), "text": _list_text(s)}))
	if pick_current and get_item_button(item_id(current_slot)) != null:
		select_item(item_id(current_slot))
	_show_selected()


## what's in slot [param slot]: {slot, state, date, data}. state is "saved", "empty" or "broken"
## (there but unreadable), date when the file was last written ("" when empty), data what
## [method _read_slot] read ({} unless saved).
func slot_info(slot: int) -> Dictionary:
	var out := {"slot": slot, "state": "empty", "date": "", "data": {}}
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return out
	out["date"] = Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path), true)
	var data: Variant = _read_slot(path)
	if not data is Dictionary:
		out["state"] = "broken"
		return out
	out["state"] = "saved"
	out["data"] = data
	return out


func slot_path(slot: int) -> String:
	return path_pattern % slot


## deletes slot [param slot]'s file. false if it's still there after.
func delete_slot(slot: int) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return true
	var err := DirAccess.remove_absolute(path)
	if err != OK and FileAccess.file_exists(path):
		push_error("OmniSaveSlotsMenu: couldn't delete '%s': %s" % [path, error_string(err)])
		return false
	return true


## the list id of a slot, and back.
static func item_id(slot: int) -> StringName:
	return StringName("slot_%d" % slot)


static func slot_of(item: StringName) -> int:
	var s := String(item)
	return int(s.trim_prefix("slot_")) if s.begins_with("slot_") else -1


#region for subclasses
## the slots listed, in order. all of them by default.
func _listed_slots() -> Array[int]:
	var out: Array[int] = []
	for i in slot_count:
		out.append(i)
	return out


## what slot [param slot] is called.
func _slot_name(slot: int) -> String:
	return tr("Slot %d") % (slot + 1)


## reads a save file: a Dictionary, or anything else when it can't be read (the slot shows as
## broken). JSON by default.
func _read_slot(path: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null


## how [param info] (from [method slot_info]) shows: {"list": what follows the slot's name in the
## list, "stats": [[label, value], ...] for the details, "text": a line for the details}. any left
## out use the default.
func _describe(info: Dictionary) -> Dictionary:
	var out := {"list": {"saved": "Saved", "empty": "Empty"}.get(info["state"], "Damaged"), "stats": [], "text": ""}
	if info["state"] != "empty":
		out["stats"] = [["Saved", info["date"]]]
	return out
#endregion


func _on_open() -> void:
	refresh(true)


func _set_up_tabs() -> void:
	set_tabs([{"id": "save", "text": "Save"}, {"id": "load", "text": "Load"}] if mode == Mode.SAVE_LOAD else [])


func _list_text(s: Dictionary) -> String:
	return "%s  -  %s" % [_slot_name(s["slot"]), tr(str(_describe(s).get("list", "")))]


func _selected_slot() -> Dictionary:
	var slot := slot_of(get_selected_item())
	for s in _slots:
		if s["slot"] == slot:
			return s
	return {}


func _show_selected() -> void:
	var s := _selected_slot()
	if s.is_empty():
		clear_details()
		return
	var d := _describe(s)
	var current: bool = s["slot"] == current_slot
	var text := ""
	var actions: Array = []
	if mode == Mode.START:
		text = {"empty": "An empty slot. Start a new game here.", "broken": "This save couldn't be read."}.get(s["state"], "")
		actions = {
			"empty": [{"id": "new_game", "text": "New game"}],
			"broken": [{"id": "delete", "text": "Delete"}],
		}.get(s["state"], [{"id": "continue", "text": "Continue"}, {"id": "delete", "text": "Delete"}])
	elif get_current_tab() == &"save":
		text = "Save over your current slot." if current else ("An empty slot." if s["state"] == "empty" else "This will replace the save in this slot.")
		actions = [{"id": "save", "text": "Save here"}]
	else:
		text = {"empty": "Nothing saved here yet.", "broken": "This save couldn't be read."}.get(s["state"], "")
		actions = [{"id": "load", "text": "Load", "disabled": s["state"] != "saved"}]
	show_details({
		"title": _slot_name(s["slot"]) + (tr("  (current)") if current and mode == Mode.SAVE_LOAD else ""),
		"text": (str(d.get("text", "")) + " " + tr(text)).strip_edges(),
		"stats": d.get("stats", []),
		"actions": actions,
	})


func _on_action(action: StringName, _item: StringName) -> void:
	var s := _selected_slot()
	if s.is_empty():
		return
	var slot: int = s["slot"]
	var slot_name := _slot_name(slot)
	match action:
		&"save":
			if s["state"] != "empty" and slot != current_slot and not await _ask(save_question, slot_name, "Save"):
				return
			slot_chosen.emit(&"save", slot)
			current_slot = slot
			# the OmniDialog autoload can be turned off
			var dialogs := get_node_or_null(^"/root/OmniDialog")
			if dialogs != null and not saved_toast.is_empty():
				dialogs.toast(saved_toast % slot_name)
			refresh()
		&"load":
			if await _ask(load_question, slot_name, "Load"):
				slot_chosen.emit(&"load", slot)
		&"delete":
			if not await _ask(delete_question, slot_name, "Delete") or not is_inside_tree():
				return
			delete_slot(slot)
			slot_chosen.emit(&"delete", slot)
			refresh()
		&"continue", &"new_game":
			slot_chosen.emit(action, slot)


## asks [param question] (its %s is [param slot_name]) in a popup on top of the menu. an empty
## question doesn't ask.
func _ask(question: String, slot_name: String, yes: String) -> bool:
	if question.is_empty():
		return true
	if _popup == null or not is_instance_valid(_popup):
		_popup = (load(OmniDialogAutoload.scene_path("popup_scene")) as PackedScene).instantiate()
		add_child(_popup)
	_popup.layer = layer + 2
	return await _popup.confirm(question % slot_name if "%s" in question else question, "", yes, "Cancel")
