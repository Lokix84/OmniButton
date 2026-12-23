@tool
@icon("res://addons/omni_button/prebuilt/dialog/core/icons/dialogue_box.svg")
extends OmniTextWindow
class_name OmniDialogueBox
## rpg style dialogue box: speaker name, a portrait on either side, typing text and answers.
##
## a wide panel along the bottom of the screen that stays the same size the whole time. every line sets its own name and portrait so the speaker can change line to line, and an empty name or no portrait hides that part. on a line with answers the question types out on the left and the answers show up in a column on the right. long answers wrap, share one font size, and scroll if there's a lot of them (or grow the box, see [member answers_max_height]).
## with [member portrait_style] on STAGE the portraits in the box hide, and full size art stands on the left and right of the screen instead, visual novel style: 3 places a side, the front one covering part of the ones behind (see [OmniCharacterStage]).
## use it through the autoload ([method OmniDialogAutoload.say]) or drop [code]omni_dialogue_box.tscn[/code] into a scene and call the same methods on it:
## [codeblock]
## await $DialogueBox.say("Guard", "Halt! Who goes there?", "res://portraits/guard.png")
## var pick := await $DialogueBox.ask("Guard", "State your business.", ["Trade", "Leave"])
## [/codeblock]

## the [Label] with the speaker's name (type variation [code]OmniDialogName[/code]).
@onready var name_label: Label = %Name
## portrait for speakers on the left.
@onready var portrait_left: TextureRect = %PortraitLeft
## portrait for speakers on the right.
@onready var portrait_right: TextureRect = %PortraitRight
## the column on the right for answers. it shows for the whole line if the line has answers, so nothing moves when they pop in, and it scrolls if there's more than fit.
@onready var options_column: Control = %OptionsColumn

## how speakers' pictures show.
enum PortraitStyle {
	## a portrait inside the box, on the speaker's side.
	IN_BOX,
	## full size art standing on the left and right of the screen, behind the box (visual novel style).
	STAGE,
}

@export_group("Portraits")
## IN_BOX puts a portrait in the box. STAGE hides those and stands full size art on the screen
## instead, up to 3 a side (see the Stage settings).
@export var portrait_style: PortraitStyle = PortraitStyle.IN_BOX:
	set(value):
		portrait_style = value
		if is_node_ready():
			_apply_portrait_style()
## keeps each side's portrait up until someone else speaks on that side, so two people can be on screen at once. whoever isn't talking gets dimmed with [member listener_modulate]. off means only the speaker's portrait shows. portraits clear when the box closes, or call [method clear_portraits].
@export var keep_portraits: bool = false
## what the portrait of whoever isn't talking gets multiplied by while [member keep_portraits] is on. white leaves it alone.
@export var listener_modulate: Color = Color(0.5, 0.5, 0.5, 1.0)
## mirrors the right side's portrait (and the right side's art on the stage), so pictures drawn facing right face the middle from both sides.
@export var flip_right_portrait: bool = false
## speaker name -> their portrait (a [Texture2D] or a resource path), for lines that don't give one. a line's own portrait still wins. fill it once and story files only need the name.
@export var speaker_portraits: Dictionary = {}

@export_group("Stage")
## speaker name -> their full size art (a [Texture2D] or a resource path) for the stage. a line's own
## [code]art[/code] wins, and anyone not in here stands in their portrait.
@export var speaker_art: Dictionary = {}
## speaker name -> who they are on the stage, for people who go by more than one name ("Dawn" and
## "Dawn Loftinsen" both -> "dawn"), so they stand there once. anyone not in here is just their name.
@export var speaker_ids: Dictionary = {}
## off (the default): the first person on a side stands at the outer edge, the next a step in toward
## the middle, the third another step in, each one covering part of the next. on turns that round:
## the first person nearest the middle, the others stepping out toward the edge.
@export var stage_front_at_center: bool = false
## whoever talks swaps into place 0 of their side (the outer edge, unless front at center is on).
@export var stage_speaker_to_front: bool = false
## how tall the front place's art is, as a share of the screen's height.
@export_range(0.2, 1.5, 0.01) var stage_art_height: float = 0.85
## how far the innermost place's middle sits from its side's edge, as a share of the screen's width.
@export_range(0.0, 0.5, 0.005) var stage_front_x: float = 0.34
## how far apart the places are, as a share of the screen's width. smaller overlaps more.
@export_range(0.0, 0.3, 0.005) var stage_spacing: float = 0.12
## each place after the first gets scaled by this again. 1 (the default) keeps everyone the same
## size, so nobody's height gets made up.
@export_range(0.5, 1.0, 0.01) var stage_back_scale: float = 1.0
## each place further back gets multiplied by this again, so the back row looks further away.
@export var stage_depth_modulate: Color = Color(0.85, 0.85, 0.85, 1.0)
## how long people take to step in, out and between places, in seconds. 0 snaps.
@export_range(0.0, 2.0, 0.01, "suffix:s") var stage_move_time: float = 0.25
## art drawn bigger than its own size (pixel art) keeps sharp pixels instead of going blurry.
@export var stage_sharp_pixels: bool = true

## the stage, while [member portrait_style] is STAGE (made when the box is ready, never saved).
var stage: OmniCharacterStage

## lets answers beside the text make the box taller when they need it, up to this much of the
## screen's height. past that they scroll. 0 keeps the box the same size.
@export_range(0.0, 0.8, 0.01) var answers_max_height: float = 0.0

@export_group("Tall Screen")
## on a tall screen (a phone held upright), these take over from the settings above and the scene's
## own layout. turning the screen switches between them while the box is open.
## the speaker's name, the text and the answers times this. keep it a whole number for a pixel font,
## or its pixels come out uneven sizes.
@export_range(1.0, 3.0, 0.05) var tall_text_scale: float = 1.0:
	set(v):
		tall_text_scale = v
		_reshape()
## the answers go under the text, the box's full width, instead of in a column beside it.
@export var tall_answers_below: bool = true:
	set(v):
		tall_answers_below = v
		_reshape()
## the most of the screen's height the answers take when they're under the text. past that they scroll.
@export_range(0.1, 0.8, 0.01) var tall_answers_max_height: float = 0.4
## the box's least height. 0 keeps the scene's.
@export_range(0.0, 600.0, 1.0, "or_greater", "suffix:px") var tall_box_height: float = 0.0
## the gap between the box and the screen's sides. -1 keeps the scene's.
@export_range(-1.0, 100.0, 1.0, "suffix:px") var tall_side_margin: float = -1.0
## [member stage_art_height] on a tall screen.
@export_range(0.2, 1.5, 0.01) var tall_stage_art_height: float = 0.6
## [member stage_front_x] on a tall screen.
@export_range(0.0, 0.5, 0.005) var tall_stage_front_x: float = 0.34
## [member stage_spacing] on a tall screen.
@export_range(0.0, 0.3, 0.005) var tall_stage_spacing: float = 0.12

## true while the screen is taller than it's wide.
var _tall := false
## the scene's own layout, put back on a wide screen: panel's least height, its side gaps, the text size.
var _wide_box_height := 0.0
var _wide_margins := Vector2.ZERO
var _scene_body_size := -1
var _wide_text_height := 0.0

@export_group("Voices")
## speaker name -> their typing sound (an [AudioStream] or a resource path), so everyone can tick differently. anyone not in here uses [member OmniTextWindow.typing_sound]. a line's own voice still wins.
@export var speaker_sounds: Dictionary = {}
## speaker name -> the pitch their typing sound plays at (1 is normal, 0.8 lower, 1.2 higher). one sound file can be a different voice for each speaker this way. [member OmniTextWindow.typing_pitch_variation] still wobbles it a bit.
@export var speaker_pitches: Dictionary = {}

func _ready() -> void:
	_wide_box_height = panel.custom_minimum_size.y
	_wide_text_height = body.custom_minimum_size.y
	_wide_margins = Vector2(panel.offset_left, -panel.offset_right)
	super()
	_apply_portrait_style()
	closed.connect(_on_closed_clear_stage)
	if not Engine.is_editor_hint():
		get_viewport().size_changed.connect(_apply_screen_shape)
		OmniLayout.watch(_reshape)
		_apply_screen_shape()

## true while the screen is taller than it's wide, when the Tall Screen settings are in use.
func is_tall() -> bool:
	var room := get_room()
	return room.y > room.x

func _reshape() -> void:
	if is_node_ready() and not Engine.is_editor_hint():
		_apply_screen_shape()

## switches between the wide and tall layouts: box size, where the answers go, text size and the stage.
func _apply_screen_shape() -> void:
	if not is_inside_tree():
		return
	_tall = is_tall()
	# OmniLayout's dialogue_height (a share of the screen) over the scene's own heights
	var share := OmniLayout.get_value("dialogue_height", 0.0)
	if share > 0.0:
		panel.custom_minimum_size.y = roundf(get_room().y * share)
	else:
		panel.custom_minimum_size.y = tall_box_height if _tall and tall_box_height > 0.0 else _wide_box_height
	var margin := tall_side_margin if _tall and tall_side_margin >= 0.0 else -1.0
	panel.offset_left = margin if margin >= 0.0 else _wide_margins.x
	panel.offset_right = -(margin if margin >= 0.0 else _wide_margins.y)
	_place_answers(_tall and tall_answers_below)
	_scale_text()
	if not _option_nodes.is_empty():
		_fit_options()
	if stage != null:
		_copy_stage_settings()
		stage.relayout()

## answers under the text ([param below]) or in their column beside it.
func _place_answers(below: bool) -> void:
	var text_column := body.get_parent()
	var row := text_column.get_parent()
	if below and options_column.get_parent() != text_column:
		options_column.reparent(text_column, false)
		text_column.move_child(options_column, body.get_index() + 1)
	elif not below and options_column.get_parent() != row:
		options_column.reparent(row, false)
		row.move_child(options_column, text_column.get_index() + 1)
		options_column.custom_minimum_size.y = 0.0

## [member tall_text_scale] on a tall screen, 1 on a wide one, or [OmniLayout]'s dialogue_text when it's loaded.
func _option_scale() -> float:
	return OmniLayout.get_value("dialogue_text", tall_text_scale if _tall else 1.0)

func _on_dialog_theme(t: OmniDialogTheme) -> void:
	if _scene_body_size < 0:
		_scene_body_size = int(body.get("fixed_font_size"))
	super(t)
	_scale_text()

## the text and the speaker's name at the look's size, times [method _option_scale]. the text's room
## grows with it, so the same lines still fit.
func _scale_text() -> void:
	if _scene_body_size < 0 or name_label == null:
		return
	var t := get_dialog_theme()
	var base := t.body_font_size if t != null and t.body_font_size > 0 else _scene_body_size
	var s := _option_scale()
	body.set("fixed_font_size", roundi(base * s))
	body.custom_minimum_size.y = roundf(_wide_text_height * s)
	name_label.remove_theme_font_size_override(&"font_size")
	if s != 1.0:
		name_label.add_theme_font_size_override(&"font_size", roundi(name_label.get_theme_font_size(&"font_size") * s))

## the answers get the room they need: up to [member tall_answers_max_height] of the screen under
## the text, [member answers_max_height] beside it.
func _fit_options() -> void:
	await super()
	if not is_instance_valid(options_column):
		return
	var beside := options_column.get_parent() == body.get_parent().get_parent()
	var need := options_box.get_combined_minimum_size().y
	options_column.custom_minimum_size.y = minf(need, get_room().y * (answers_max_height if beside else tall_answers_max_height))

## shows one line, then closes unless another line comes right after (so a bunch of [method say] calls in a row reads as one conversation). [param portrait] is a [Texture2D] or a resource path, [param side] is [code]"left"[/code] or [code]"right"[/code] (empty: where they already are, or someone new goes across from who's there, so two people face each other; on the stage, the side with fewer people).
func say(speaker: String, text: String, portrait: Variant = null, side: String = "") -> void:
	await show_line(speaker, text, portrait, side)
	close_if_idle()

## shows a line with [param options] as answers and returns the index picked.
func ask(speaker: String, text: String, options: PackedStringArray, portrait: Variant = null, side: String = "") -> int:
	var pick := await show_line(speaker, text, portrait, side, options)
	close_if_idle()
	return pick

## shows one line and leaves the box open, call [method OmniTextWindow.close_if_idle] after the last one. returns the answer picked, or [code]-1[/code] if the line has no [param options]. [param speed] overrides [member OmniTextWindow.characters_per_second] for just this line. [param voice] (an [AudioStream] or a resource path) overrides the speaker's typing sound for just this line. on the stage, [param place] (0 front to 2 back, -1 keeps theirs or takes the front-most free one) picks where the speaker stands and [param art] overrides their full size art.
func show_line(speaker: String, text: String, portrait: Variant = null, side: String = "", options: PackedStringArray = PackedStringArray(), speed: float = 0.0, voice: Variant = null, place: int = -1, art: Variant = null) -> int:
	return await _show_text(text, options, speed, _set_speaker.bind(speaker, portrait, side, voice, place, art))

## puts [param who] on the stage without them talking (someone walking in, or standing there
## quietly). [param art] overrides their [member speaker_art]. does nothing in IN_BOX.
func stage_enter(who: String, side: String = "", place: int = -1, art: Variant = null, instant: bool = false) -> void:
	if stage == null or who == "":
		return
	_copy_stage_settings()
	stage.enter(stage_id(who), _art_for(who, art, null), side, place, instant)
	stage.set_speaker(stage.speaker(), instant)

## takes [param who] off the stage. does nothing in IN_BOX.
func stage_leave(who: String, instant: bool = false) -> void:
	if stage != null:
		_copy_stage_settings()
		stage.leave(stage_id(who), instant)

## who [param speaker] is on the stage: their [member speaker_ids] entry, or the name itself.
func stage_id(speaker: String) -> String:
	return str(speaker_ids.get(speaker, speaker)) if speaker != "" else ""

## the full size art for [param who]: [param art], their [member speaker_art], [param portrait],
## then their [member speaker_portraits].
func _art_for(who: String, art: Variant, portrait: Variant) -> Texture2D:
	for v in [art, speaker_art.get(who), portrait, speaker_portraits.get(who)]:
		var tex := to_texture(v)
		if tex != null:
			return tex
	return null

func _apply_portrait_style() -> void:
	if Engine.is_editor_hint():
		return
	if portrait_style == PortraitStyle.STAGE:
		if stage == null:
			stage = OmniCharacterStage.new()
			root_control.add_child(stage)
			# behind the box, in front of the backdrop
			root_control.move_child(stage, backdrop.get_index() + 1)
		_copy_stage_settings()
		portrait_left.visible = false
		portrait_right.visible = false
	elif stage != null:
		stage.queue_free()
		stage = null

func _copy_stage_settings() -> void:
	stage.front_at_center = stage_front_at_center
	stage.speaker_to_front = stage_speaker_to_front
	var art := OmniLayout.get_value("dialogue_art", 0.0)
	stage.art_height = art if art > 0.0 else (tall_stage_art_height if _tall else stage_art_height)
	stage.front_x = tall_stage_front_x if _tall else stage_front_x
	stage.spacing = tall_stage_spacing if _tall else stage_spacing
	stage.back_scale = stage_back_scale
	stage.depth_modulate = stage_depth_modulate
	stage.listener_modulate = listener_modulate
	stage.flip_right = flip_right_portrait
	stage.move_time = stage_move_time
	stage.sharp_pixels = stage_sharp_pixels

func _on_closed_clear_stage() -> void:
	if stage != null:
		stage.clear("both", true)

func _layout_for_line(has_options: bool) -> void:
	options_column.visible = has_options

## takes the portrait off [param side]: [code]"left"[/code], [code]"right"[/code] or [code]"both"[/code]. handy with [member keep_portraits] when someone leaves the scene. on the stage it sends everyone on that side off.
func clear_portraits(side: String = "both") -> void:
	side = side.to_lower()
	if stage != null:
		stage.clear(side)
	if side != "right":
		portrait_left.texture = null
		portrait_left.visible = false
	if side != "left":
		portrait_right.texture = null
		portrait_right.visible = false
	if side == "both":
		_portrait_sides.clear()
		_last_side = ""

func _on_close() -> void:
	super()
	clear_portraits()

## which side each speaker's portrait went on in the box (not the stage), for a line with no side.
var _portrait_sides := {}
var _last_side := ""

## a line's [code]portrait[/code] is [code]false[/code]: just the name, whatever pictures they have.
static func _no_picture(portrait: Variant) -> bool:
	return portrait is bool and not portrait

func _set_speaker(speaker: String, portrait: Variant, side: String, voice: Variant = null, place: int = -1, art: Variant = null) -> void:
	var sound := to_sound(voice)
	if sound == null:
		sound = to_sound(speaker_sounds.get(speaker))
	_set_line_voice(sound, float(speaker_pitches.get(speaker, 1.0)))
	name_label.text = speaker
	name_label.visible = speaker != ""
	if stage != null:
		_copy_stage_settings()
		var id := stage_id(speaker)
		if _no_picture(portrait):
			stage.leave(id)
		else:
			stage.enter(id, _art_for(speaker, art, portrait), side, place)
		stage.set_speaker(id)
		# the name sits on the side they stand on
		var at := stage.find(id)
		var on_right: bool = (side.to_lower() == "right") if at.is_empty() else at[0] == "right"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if on_right else HORIZONTAL_ALIGNMENT_LEFT
		return
	if portrait == null or (portrait is String and portrait == ""):
		portrait = speaker_portraits.get(speaker)
	var tex := to_texture(portrait) if not _no_picture(portrait) else null
	side = side.to_lower()
	if not side in ["left", "right"]:
		# where they were, or across from whoever spoke last
		side = _portrait_sides.get(speaker, "right" if _last_side == "left" else "left")
	if speaker != "":
		_portrait_sides[speaker] = side
		_last_side = side
	var right := side == "right"
	portrait_right.flip_h = flip_right_portrait
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	if not keep_portraits:
		portrait_left.texture = tex if not right else null
		portrait_right.texture = tex if right else null
		portrait_left.visible = tex != null and not right
		portrait_right.visible = tex != null and right
		portrait_left.self_modulate = Color.WHITE
		portrait_right.self_modulate = Color.WHITE
		return
	# the speaker's portrait takes its side, the other side stays up but dimmed. a line with no
	# portrait (like narration in the box) dims both.
	var speaking: TextureRect = null
	if tex != null:
		speaking = portrait_right if right else portrait_left
		speaking.texture = tex
	for p: TextureRect in [portrait_left, portrait_right]:
		p.visible = p.texture != null
		p.self_modulate = Color.WHITE if p == speaking else listener_modulate
