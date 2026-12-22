extends SceneTree
# checks the dialogue box's visual novel stage: full size art on the left and right, 3 places a
# side with the front one covering the ones behind, who's talking lit up, people stepping in, out
# and swapping places, and the story file fields (slot, art, enter, leave) and their checks.
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/dialog/dev/OmniDialogStageValidation.gd

const DialogScript := preload("res://addons/omni_button/prebuilt/dialog/core/omni_dialog.gd")
const ART_A := "res://addons/omni_button/prebuilt/dialog/demo/icons/Icon-Sword1.png"
const ART_B := "res://addons/omni_button/prebuilt/dialog/demo/icons/Icon-Potion6.png"
const FILE := "user://omni_stage_validation.json"

var _failures: Array[String] = []
var _checks := 0
var _driving := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func(): push_error("stage validation timed out"); quit(2))
	var dlg = DialogScript.new()
	root.add_child(dlg)
	await process_frame
	var box: OmniDialogueBox = dlg.get_dialogue()
	box.animation_duration = 0.0
	box.characters_per_second = 0.0
	box.stage_move_time = 0.0

	# in the box (the default): no stage
	_check(box.portrait_style == OmniDialogueBox.PortraitStyle.IN_BOX and box.stage == null, "IN_BOX makes no stage")
	box.portrait_style = OmniDialogueBox.PortraitStyle.STAGE
	var stage := box.stage
	_check(stage != null and stage.get_parent() == box.root_control, "STAGE makes a stage on the box's root")
	_check(stage.get_index() == box.backdrop.get_index() + 1 and stage.get_index() < box.panel.get_index(), "the stage sits in front of the backdrop and behind the box")
	_check(stage.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the stage doesn't catch clicks")

	# a line puts the speaker up; the box's portraits stay hidden
	var line := func(who: String, side := "", place := -1, art: Variant = null):
		var f := func(): await box.show_line(who, "hi", ART_A, side, PackedStringArray(), 0.0, null, place, art)
		f.call()
		await process_frame
		box.advance(); box.advance()
		await process_frame
	await line.call("Ann", "left")
	_check(stage.has("Ann") and stage.find("Ann") == ["left", 0], "the first speaker on the left takes the front place")
	_check(not box.portrait_left.visible and not box.portrait_right.visible, "the portraits in the box stay hidden on the stage")
	_check(box.name_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT, "the name sits on the speaker's side")

	# filling a side: front-most free place, then the back one gets bumped
	await line.call("Bo", "left")
	await line.call("Cy", "left")
	_check(stage.who_at("left", 1) == "Bo" and stage.who_at("left", 2) == "Cy", "more people on a side take the next places back")
	await line.call("Di", "left")
	_check(not stage.has("Cy") and stage.who_at("left", 2) == "Di", "a full side sends its back person off for someone new")
	await line.call("Ann")
	_check(stage.find("Ann") == ["left", 0], "talking again with no side keeps someone where they stand")

	# layout (defaults): the first one in stands at the outer edge, each next one a step in, all the
	# same size, each covering part of the next
	var a := stage.art_of("Ann")
	var b := stage.art_of("Bo")
	var d := stage.art_of("Di")
	var cx := func(r: TextureRect) -> float: return r.position.x + r.size.x * 0.5
	_check(cx.call(a) < cx.call(b) and cx.call(b) < cx.call(d), "the first person on the left stands outermost, each next one a step in")
	_check(is_equal_approx(a.size.y, b.size.y) and is_equal_approx(b.size.y, d.size.y), "everyone's drawn the same size")
	_check(is_equal_approx(a.position.y + a.size.y, stage.size.y), "art stands on the bottom of the screen")
	_check(a.get_index() > b.get_index() and b.get_index() > d.get_index(), "the first person covers part of the next")
	_check(absf(cx.call(a) - cx.call(b)) < (a.size.x + b.size.x) * 0.5, "neighbouring places overlap")

	# whoever's talking is drawn in front, even from the back place, and keeps their place
	await line.call("Di")
	_check(d.get_index() > a.get_index() and d.get_index() > b.get_index(), "the speaker in the third place is drawn in front of the others")
	_check(stage.find("Di") == ["left", 2], "and stays in their place")
	await line.call("Ann")
	_check(a.get_index() > b.get_index() and b.get_index() > d.get_index(), "once someone else talks the usual order comes back")

	# who's talking is lit, the rest dimmed
	_check(a.self_modulate == Color.WHITE, "the speaker is at full brightness")
	_check(b.self_modulate.is_equal_approx(box.stage_depth_modulate * box.listener_modulate), "a listener one place back is darkened by depth and dimmed")
	await line.call("")
	_check(a.self_modulate != Color.WHITE, "a line with no speaker (narration in the box) dims everyone")

	# right side, flipped
	box.flip_right_portrait = true
	await line.call("Eve", "right")
	var e := stage.art_of("Eve")
	_check(stage.find("Eve") == ["right", 0] and e.flip_h, "the right side's art is flipped with flip_right_portrait")
	_check(cx.call(e) > stage.size.x * 0.5, "the right side stands on the right")
	_check(box.name_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT, "the name moves right for someone on the right")

	# moving: an explicit slot swaps
	await line.call("Di", "", 0)
	_check(stage.who_at("left", 0) == "Di" and stage.who_at("left", 2) == "Ann", "stepping into a taken place swaps with whoever stood there")
	await line.call("Bo", "right", 1)
	_check(stage.find("Bo") == ["right", 1] and stage.who_at("left", 1) == "", "a new side moves someone across")

	# "portrait": false is just the name, even for someone with art of their own
	box.speaker_art["Kit"] = ART_A
	var bare := func(portrait: Variant):
		var f := func(): await box.show_line("Kit", "hi", portrait, "", PackedStringArray(), 0.0, null, -1, null)
		f.call()
		await process_frame
	await bare.call(false)
	_check(not stage.has("Kit") and box.name_label.text == "Kit" and box.name_label.visible, "portrait false shows the name and nobody on the stage")
	box.advance(); box.advance()
	await process_frame
	await bare.call(null)
	_check(stage.has("Kit"), "the next line without it puts them back")
	box.advance(); box.advance()
	await process_frame
	await bare.call(false)
	_check(not stage.has("Kit"), "and it takes someone who's already up off")
	box.advance(); box.advance()
	await process_frame
	box.speaker_art.erase("Kit")

	# speaker to front
	box.stage_speaker_to_front = true
	await line.call("Ann")
	_check(stage.who_at("left", 0) == "Ann" and stage.who_at("left", 2) == "Di", "with speaker_to_front, whoever talks swaps up to the front")
	box.stage_speaker_to_front = false

	# turned round: the first place nearest the middle, later places smaller with back_scale
	box.stage_front_at_center = true
	box.stage_back_scale = 0.9
	await line.call("Ann")
	_check(cx.call(stage.art_of("Ann")) > cx.call(stage.art_of("Di")), "with front_at_center on, place 0 is nearest the middle")
	_check(stage.art_of("Ann").size.y > stage.art_of("Di").size.y, "back_scale below 1 shrinks the later places")
	box.stage_front_at_center = false
	box.stage_back_scale = 1.0

	# nobody's art goes past the screen's edge, even with the outer place pushed off it
	box.stage_front_x = 0.05
	await line.call("Ann")
	var edge_ok := true
	for who in stage.names():
		var r := stage.art_of(who)
		if r.position.x < -0.5 or r.position.x + r.size.x > stage.size.x + 0.5:
			edge_ok = false
	_check(edge_ok, "art wider than its place's room is nudged in, never cut off by the screen's edge")
	box.stage_front_x = 0.34

	# a tall screen: the Tall Screen settings take over, and go back once it's wide again
	var wide_size := root.size
	var wide_art := stage.art_of("Ann").size.y / stage.size.y
	var wide_text := int(box.body.get("fixed_font_size"))
	var wide_name := box.name_label.get_theme_font_size(&"font_size")
	box.tall_text_scale = 1.5
	box.tall_box_height = 300.0
	box.tall_side_margin = 8.0
	var asking := func(): await box.show_line("Ann", "hi", ART_A, "left", PackedStringArray(["one", "two"]))
	asking.call()
	await process_frame
	box.advance()
	for i in 10: await process_frame
	var wide_scale := root.content_scale_size
	root.size = Vector2i(wide_size.y, wide_size.x)
	if wide_scale != Vector2i.ZERO:
		root.content_scale_size = Vector2i(wide_scale.y, wide_scale.x)
	for i in 30: await process_frame
	_check(box.is_tall(), "a screen taller than it's wide is tall")
	_check(is_equal_approx(stage.art_of("Ann").size.y / stage.size.y, box.tall_stage_art_height), "tall_stage_art_height sizes the art on a tall screen")
	_check(box.options_column.get_parent() == box.body.get_parent() and box.options_column.get_index() == box.body.get_index() + 1, "tall_answers_below puts the answers under the text")
	_check(box.options_column.custom_minimum_size.y > 0.0 and box.options_column.custom_minimum_size.y <= box.get_room().y * box.tall_answers_max_height + 0.5, "the answers under the text get room, up to tall_answers_max_height")
	_check(int(box.body.get("fixed_font_size")) == roundi(wide_text * 1.5) and box.name_label.get_theme_font_size(&"font_size") == roundi(wide_name * 1.5), "tall_text_scale grows the text and the name")
	_check(is_equal_approx(box.panel.custom_minimum_size.y, 300.0) and is_equal_approx(box.panel.offset_left, 8.0) and is_equal_approx(box.panel.offset_right, -8.0), "tall_box_height and tall_side_margin shape the box")
	root.size = wide_size
	root.content_scale_size = wide_scale
	for i in 30: await process_frame
	_check(not box.is_tall() and is_equal_approx(stage.art_of("Ann").size.y / stage.size.y, wide_art), "turning wide again puts the stage back")
	_check(box.options_column.get_parent() == box.body.get_parent().get_parent(), "and the answers back in their column")
	_check(int(box.body.get("fixed_font_size")) == wide_text and box.name_label.get_theme_font_size(&"font_size") == wide_name, "and the text back to its size")
	_check(is_equal_approx(box.panel.offset_left, 40.0) and is_equal_approx(box.panel.custom_minimum_size.y, 190.0), "and the box back to the scene's")
	box.tall_text_scale = 1.0
	box.tall_box_height = 0.0
	box.tall_side_margin = -1.0
	box._on_option_pressed(0)
	for i in 5: await process_frame
	await line.call("Ann")

	# art: a line's own, then speaker_art, then the portrait
	box.speaker_art = {"Fay": ART_B}
	await line.call("Fay", "right")
	_check(stage.art_of("Fay").texture.resource_path == ART_B, "speaker_art wins over the line's portrait")
	await line.call("Fay", "", -1, ART_A)
	_check(stage.art_of("Fay").texture.resource_path == ART_A, "a line's own art wins over speaker_art")

	# pixel art blown up stays sharp, big art drawn smaller stays smooth
	var small := ImageTexture.create_from_image(Image.create(10, 20, false, Image.FORMAT_RGBA8))
	var big := ImageTexture.create_from_image(Image.create(1000, 2000, false, Image.FORMAT_RGBA8))
	box.stage_enter("Pix", "right", 0, small)
	box.stage_enter("Big", "right", 1, big)
	_check(stage.art_of("Pix").texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "small art drawn big keeps sharp pixels")
	_check(stage.art_of("Big").texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE, "big art drawn smaller stays smooth")
	box.stage_sharp_pixels = false
	box.stage_enter("Pix", "", -1, small)
	_check(stage.art_of("Pix").texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE, "stage_sharp_pixels off smooths pixel art too")
	box.stage_sharp_pixels = true
	box.stage_leave("Pix"); box.stage_leave("Big")

	# one person, two names
	box.stage_leave("Fay")
	box.speaker_ids = {"Fay": "fay", "Fay Morrow": "fay"}
	await line.call("Fay Morrow")
	_check(stage.has("fay") and not stage.has("Fay") and not stage.has("Fay Morrow") and stage.names().count("fay") == 1, "speaker_ids keeps someone who goes by two names on stage once")
	_check(stage.speaker() == "fay", "and lights them up under either name")
	box.stage_leave("Fay")
	_check(not stage.has("fay"), "leaving works by either name")
	box.speaker_ids = {}

	# no side given: someone new goes to the side with fewer people, left on a tie
	stage.clear("both", true)
	await line.call("Gil")
	await line.call("Hal")
	_check(stage.find("Gil") == ["left", 0] and stage.find("Hal") == ["right", 0], "with no side, the first two people to talk face each other")
	await line.call("Ivy")
	_check(stage.find("Ivy") == ["left", 1], "a third joins the left, the side they tie on")
	await line.call("Jo")
	_check(stage.find("Jo") == ["right", 1], "a fourth evens it up on the right")
	await line.call("Hal")
	_check(stage.find("Hal") == ["right", 0], "someone already up stays where they are")
	stage.clear("both", true)
	# back as it was for the checks after
	box.stage_enter("Ann", "left", 0, ART_A, true)

	# entering quietly, leaving, clearing
	box.stage_enter("Gus", "right", 2, ART_B)
	_check(stage.find("Gus") == ["right", 2], "stage_enter puts someone up without them talking")
	_check(stage.art_of("Gus").self_modulate != Color.WHITE, "someone who walked on quietly stays dimmed")
	box.stage_leave("Gus")
	_check(not stage.has("Gus"), "stage_leave takes them off")
	box.clear_portraits("right")
	_check(stage.find("Eve").is_empty() and stage.find("Fay").is_empty() and stage.has("Ann"), "clear_portraits on the stage sends one side off")

	# slide animation leaves no strays
	box.stage_move_time = 0.05
	box.stage_enter("Hal", "right", 0, ART_A)
	_check(stage.art_of("Hal").modulate.a < 1.0, "someone new fades in")
	await create_timer(0.2).timeout
	_check(is_equal_approx(stage.art_of("Hal").modulate.a, 1.0), "and ends up fully shown")
	var leaving := stage.art_of("Hal")
	box.stage_leave("Hal")
	await create_timer(0.2).timeout
	_check(not is_instance_valid(leaving), "someone leaving is freed once they've slid out")
	box.stage_move_time = 0.0

	# closing clears the stage
	await box.close()
	await process_frame
	_check(stage.names().is_empty(), "closing the box clears the stage")

	# story files: slot, art, enter, leave, and skipping still sets the stage up
	var data := {"scene": [
		{"name": "Ann", "text": "one", "side": "left", "portrait": ART_A},
		{"name": "Bo", "text": "two", "side": "right", "slot": 1, "art": ART_B, "enter": [{"name": "Cy", "side": "right", "slot": 0, "art": ART_A}, "Ann"]},
		{"name": "Ann", "text": "three", "leave": "Cy"},
	]}
	_write(data)
	var runner: OmniDialogRunner = dlg.runner
	_drive(box)
	await dlg.play(FILE, "scene")
	for i in 5: await process_frame
	_check(stage.names().is_empty(), "the stage clears when the dialog ends")
	_check(_last_stage.get("right0") == "", "a leave line took Cy off")
	_check(_saw_cy_front and _saw_bo_back, "enter and slot put people where the file says")

	# skipping still places everyone so the stage is right when the skip stops
	_driving = false
	var skip_data := {"scene": [
		{"name": "Ann", "text": "one", "side": "left", "portrait": ART_A},
		{"name": "Bo", "text": "two", "side": "right", "art": ART_B},
		{"name": "Cy", "text": "three", "side": "right", "slot": 1, "art": ART_A},
		{"name": "Ann", "text": "stop here", "choices": {"options": [{"text": "ok"}]}},
	]}
	_write(skip_data)
	var p := func(): await dlg.play(FILE, "scene")
	p.call()
	await process_frame
	runner.skip()
	for i in 60:
		await process_frame
		if box.state == OmniTextWindow.State.CHOOSING and not box._option_nodes.is_empty():
			break
		if box.state in [OmniTextWindow.State.REVEALING, OmniTextWindow.State.WAITING]:
			box.advance()
	_check(stage.who_at("left", 0) == "Ann" and stage.who_at("right", 0) == "Bo" and stage.who_at("right", 1) == "Cy", "skipped lines still put their speakers on the stage")
	if not box._option_nodes.is_empty():
		box._option_nodes[0].pressed.emit()
	for i in 10: await process_frame

	# the validator
	var problems := _validate({"scene": [
		{"name": "A", "text": "x", "slot": 1, "art": ART_A, "enter": ["B", {"name": "C", "side": "right", "slot": 2}], "leave": ["B"]},
	]})
	_check(problems.is_empty(), "a line using slot, art, enter and leave checks out (%s)" % [problems])
	problems = _validate({"scene": [
		{"name": "A", "text": "x", "slot": 3},
		{"name": "A", "text": "x", "slot": 1.5},
		{"name": "A", "text": "x", "art": "res://no/such/art.png"},
		{"name": "A", "text": "x", "enter": [{"side": "left"}]},
		{"name": "A", "text": "x", "enter": {"name": "B", "side": "up"}},
		{"name": "A", "text": "x", "enter": {"name": "B", "pose": "sad"}},
		{"name": "A", "text": "x", "leave": 4},
	]})
	var lines_flagged := {}
	for pr in problems:
		lines_flagged[pr.get("line", -1)] = true
	_check(lines_flagged.size() == 7, "the validator flags a bad slot, a missing art file, a nameless or bad enter and a bad leave (%d of 7)" % lines_flagged.size())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	if _failures.is_empty():
		print("OmniDialog stage validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniDialog stage validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

var _last_stage := {}
var _saw_cy_front := false
var _saw_bo_back := false

## moves the dialogue box along like a player, and notes who's standing where on each line.
func _drive(box: OmniDialogueBox) -> void:
	_driving = true
	while _driving:
		await process_frame
		if not box.is_open() or box.stage == null:
			continue
		var s := box.stage
		_last_stage = {"right0": s.who_at("right", 0), "right1": s.who_at("right", 1)}
		if s.who_at("right", 0) == "Cy":
			_saw_cy_front = true
		if s.who_at("right", 1) == "Bo":
			_saw_bo_back = true
		if box.state in [OmniTextWindow.State.REVEALING, OmniTextWindow.State.WAITING]:
			box.advance()

func _write(data: Dictionary) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	OmniDialogFile.clear_cache()

func _validate(data: Dictionary) -> Array:
	_write(data)
	return OmniDialogValidator.check_file(FILE)

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
