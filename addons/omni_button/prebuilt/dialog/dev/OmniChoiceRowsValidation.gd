extends SceneTree
# checks the pick one per row window (omni_choice_rows.tscn).
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/dialog/dev/OmniChoiceRowsValidation.gd

const RowsScene := preload("res://addons/omni_button/prebuilt/dialog/windows/choice_rows/omni_choice_rows.tscn")
const LONG := "a choice with far more text than fits on one line, so it has to wrap onto a few lines and the button has to grow taller to hold all of it"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var rows: OmniChoiceRows = RowsScene.instantiate()
	rows.animation_duration = 0.0
	root.add_child(rows)
	await process_frame

	var face := PlaceholderTexture2D.new()
	face.size = Vector2(32, 32)
	var heart := PlaceholderTexture2D.new()
	heart.size = Vector2(16, 16)
	var result := [null]
	var run := func(): result[0] = await rows.choose_each("Level Up!", [
		{"image": face, "text": "Dawn\nLv 2", "choices": [{"title": "+HP", "text": "+8% max HP.", "icon": heart}, "Heal", {"title": "Long", "text": LONG}]},
		{"text": "Finren", "choices": ["+Damage", "+Speed"]}])
	run.call()
	for i in 30:
		await process_frame
	_check(rows.is_open() and rows.get_picks() == [-1, -1], "it opens with nothing picked")
	var confirm := _find_button(rows, rows.confirm_text)
	_check(confirm != null and confirm.disabled, "confirm is off until every row has a pick")
	var long_button := _find_button(rows, "Long\n" + LONG)
	var short_button := _find_button(rows, "Heal")
	# the other row's: choices in one row share its height
	var other_row := _find_button(rows, "+Damage")
	_check(long_button != null and other_row != null and long_button.size.y > other_row.size.y,
			"a choice with long text gets taller (%s vs %s)" % [long_button.size.y if long_button else -1.0, other_row.size.y if other_row else -1.0])
	var room := rows.get_room()
	var panel_rect := rows.panel.get_global_rect()
	_check(panel_rect.size.x <= room.x - rows.edge * 2.0 + 1.0, "the window leaves the edges free (%s of %s)" % [panel_rect.size.x, room.x])
	var faces := rows.content.find_children("*", "TextureRect", true, false).filter(func(r): return r.texture == face)
	_check(faces.size() == 1, "a row with an image shows it, one without doesn't")
	var hp_button := _find_button(rows, "+HP\n+8% max HP.")
	var icons := rows.content.find_children("ChoiceIcon", "TextureRect", true, false)
	_check(icons.size() == 1 and hp_button != null and icons[0].get_parent() == hp_button and icons[0].texture == heart,
			"a choice with an icon shows it on its button, the others don't (%d)" % icons.size())
	_check(hp_button != null and hp_button.label_additional_padding_left >= rows.icon_size and icons[0].get_global_rect().end.x <= hp_button.get_global_rect().position.x + hp_button.label_additional_padding_left + 1.0,
			"its text starts past the icon")
	_check(hp_button != null and hp_button.get_global_rect().encloses(icons[0].get_global_rect()) and not hp_button.managed_draw_on_top, "the icon fits inside its button and draws over it")

	short_button.pressed.emit()
	_check(rows.get_picks() == [1, -1] and confirm.disabled, "clicking a choice picks it, confirm waits for the other rows")
	rows.pick(1, 0)
	_check(rows.get_picks() == [1, 0] and not confirm.disabled, "pick() picks too, and confirm turns on")
	rows.pick(1, 9)
	_check(rows.get_picks() == [1, 0], "a pick that isn't there is ignored")
	var sent := []
	rows.confirmed.connect(func(p): sent.append(p))
	confirm.pressed.emit()
	for i in 4:
		await process_frame
	_check(not rows.is_open() and result[0] == [1, 0] and sent == [[1, 0]], "confirm closes it and returns the picks (%s)" % [result[0]])

	# canceled when cancel is turned on: no picks
	rows.close_on_cancel = true
	result[0] = null
	run.call()
	await process_frame
	rows.cancel()
	for i in 4:
		await process_frame
	_check(not rows.is_open() and result[0] == [], "canceling returns no picks")

	rows.queue_free()
	await process_frame
	if _failures.is_empty():
		print("OmniChoiceRows validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniChoiceRows validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

func _find_button(rows: OmniChoiceRows, text: String) -> OmniButton:
	for b in rows.content.find_children("*", "", true, false):
		if b is OmniButton and b.text == text:
			return b
	return null

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
