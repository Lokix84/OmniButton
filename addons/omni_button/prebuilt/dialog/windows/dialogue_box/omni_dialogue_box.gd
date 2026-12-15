@tool
@icon("res://addons/omni_button/prebuilt/dialog/core/icons/dialogue_box.svg")
extends OmniTextWindow
class_name OmniDialogueBox
## rpg style dialogue box: speaker name, a portrait on either side, typing text and answers.
##
## a wide panel along the bottom of the screen that stays the same size the whole time. every line sets its own name and portrait so the speaker can change line to line, and an empty name or no portrait hides that part. on a line with answers the question types out on the left and the answers show up in a column on the right. long answers wrap, share one font size, and scroll if there's a lot of them.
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

@export_group("Portraits")
## keeps each side's portrait up until someone else speaks on that side, so two people can be on screen at once. whoever isn't talking gets dimmed with [member listener_modulate]. off means only the speaker's portrait shows. portraits clear when the box closes, or call [method clear_portraits].
@export var keep_portraits: bool = false
## what the portrait of whoever isn't talking gets multiplied by while [member keep_portraits] is on. white leaves it alone.
@export var listener_modulate: Color = Color(0.5, 0.5, 0.5, 1.0)
## mirrors the right side's portrait, so pictures drawn facing right face the middle from both sides.
@export var flip_right_portrait: bool = false
## speaker name -> their portrait (a [Texture2D] or a resource path), for lines that don't give one. a line's own portrait still wins. fill it once and story files only need the name.
@export var speaker_portraits: Dictionary = {}

@export_group("Voices")
## speaker name -> their typing sound (an [AudioStream] or a resource path), so everyone can tick differently. anyone not in here uses [member OmniTextWindow.typing_sound]. a line's own voice still wins.
@export var speaker_sounds: Dictionary = {}
## speaker name -> the pitch their typing sound plays at (1 is normal, 0.8 lower, 1.2 higher). one sound file can be a different voice for each speaker this way. [member OmniTextWindow.typing_pitch_variation] still wobbles it a bit.
@export var speaker_pitches: Dictionary = {}

## shows one line, then closes unless another line comes right after (so a bunch of [method say] calls in a row reads as one conversation). [param portrait] is a [Texture2D] or a resource path, [param side] is [code]"left"[/code] or [code]"right"[/code].
func say(speaker: String, text: String, portrait: Variant = null, side: String = "left") -> void:
	await show_line(speaker, text, portrait, side)
	close_if_idle()

## shows a line with [param options] as answers and returns the index picked.
func ask(speaker: String, text: String, options: PackedStringArray, portrait: Variant = null, side: String = "left") -> int:
	var pick := await show_line(speaker, text, portrait, side, options)
	close_if_idle()
	return pick

## shows one line and leaves the box open, call [method OmniTextWindow.close_if_idle] after the last one. returns the answer picked, or [code]-1[/code] if the line has no [param options]. [param speed] overrides [member OmniTextWindow.characters_per_second] for just this line. [param voice] (an [AudioStream] or a resource path) overrides the speaker's typing sound for just this line.
func show_line(speaker: String, text: String, portrait: Variant = null, side: String = "left", options: PackedStringArray = PackedStringArray(), speed: float = 0.0, voice: Variant = null) -> int:
	return await _show_text(text, options, speed, _set_speaker.bind(speaker, portrait, side, voice))

func _layout_for_line(has_options: bool) -> void:
	options_column.visible = has_options

## takes the portrait off [param side]: [code]"left"[/code], [code]"right"[/code] or [code]"both"[/code]. handy with [member keep_portraits] when someone leaves the scene.
func clear_portraits(side: String = "both") -> void:
	side = side.to_lower()
	if side != "right":
		portrait_left.texture = null
		portrait_left.visible = false
	if side != "left":
		portrait_right.texture = null
		portrait_right.visible = false

func _on_close() -> void:
	super()
	clear_portraits()

func _set_speaker(speaker: String, portrait: Variant, side: String, voice: Variant = null) -> void:
	var sound := to_sound(voice)
	if sound == null:
		sound = to_sound(speaker_sounds.get(speaker))
	_set_line_voice(sound, float(speaker_pitches.get(speaker, 1.0)))
	name_label.text = speaker
	name_label.visible = speaker != ""
	if portrait == null or (portrait is String and portrait == ""):
		portrait = speaker_portraits.get(speaker)
	var tex := to_texture(portrait)
	var right := side.to_lower() == "right"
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
