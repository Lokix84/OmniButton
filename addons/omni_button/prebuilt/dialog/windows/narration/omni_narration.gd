@tool
@icon("res://addons/omni_button/prebuilt/dialog/core/icons/narration.svg")
extends OmniTextWindow
class_name OmniNarration
## full screen narration: centered typing text over a solid backdrop, with a background image if you want one.
##
## clicking anywhere moves on. a line without a background keeps whatever one is already showing, and the background gets cleared when narration closes.
## [codeblock]
## await $Narration.narrate("The city of Vell.", "res://backgrounds/vell.png")
## await $Narration.narrate("Three days after the fire...")
## [/codeblock]

## the [TextureRect] for the background image (scaled to cover).
@onready var background: TextureRect = %Background
## dark layer over the background so the text stays readable.
@onready var shade: Control = %Shade
## shows when no line has set a background yet, and comes back after narration closes. handy for
## a scene that wants its own backdrop behind the narration. [code]null[/code] is the plain backdrop.
var default_background: Texture2D
## the room at the panel's left and right on a tall screen (a phone held upright), in place of the
## scene's, so the text gets the width there. below 0 keeps the scene's.
@export var tall_side_margin := 24.0
## the text this many times the look's body text size (or the scene's, when the look doesn't set
## one). narration has the screen to itself, so it can go bigger than the dialogue box's.
## [OmniLayout]'s narration_text takes over when it's loaded.
@export_range(0.5, 4.0, 0.25) var body_scale := 1.0

## the scene's left and right offsets, for a wide screen.
var _wide_sides := Vector2.ZERO
## the body's own text size from the scene, before any look or scale.
var _scene_body_size := -1
## the look's body text size (or the scene's), before the scale.
var _base_body_size := -1

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_wide_sides = Vector2(panel.offset_left, panel.offset_right)
	get_viewport().size_changed.connect(_fit_sides)
	get_viewport().size_changed.connect(_size_body)
	OmniLayout.watch(_size_body)
	_fit_sides()

## the tall screen's side room, or the scene's back on a wide one.
func _fit_sides() -> void:
	if tall_side_margin < 0.0:
		return
	var view := get_viewport().get_visible_rect().size
	var tall := view.y > view.x
	panel.offset_left = tall_side_margin if tall else _wide_sides.x
	panel.offset_right = -tall_side_margin if tall else _wide_sides.y

## shows one narration line, then closes unless another line comes right after. [param background_image] is a [Texture2D] or a resource path, [code]null[/code] keeps the current one.
func narrate(text: String, background_image: Variant = null) -> void:
	await show_text(text, background_image)
	close_if_idle()

## shows one narration line and leaves narration open, call [method OmniTextWindow.close_if_idle] after the last one. returns the answer picked, or [code]-1[/code] if there are no [param options].
func show_text(text: String, background_image: Variant = null, options: PackedStringArray = PackedStringArray(), speed: float = 0.0) -> int:
	return await _show_text(text, options, speed, _set_background.bind(background_image))

func _set_background(image: Variant) -> void:
	var tex := to_texture(image)
	if tex != null:
		background.texture = tex
	elif background.texture == null:
		background.texture = default_background
	background.visible = background.texture != null
	shade.visible = background.visible

func _on_dialog_theme(t: OmniDialogTheme) -> void:
	if _scene_body_size < 0:
		_scene_body_size = int(body.get("fixed_font_size"))
	super(t)
	_base_body_size = t.body_font_size if t.body_font_size > 0 else _scene_body_size
	_size_body()

## the body text at its size for this screen.
func _size_body() -> void:
	if _base_body_size > 0:
		body.set("fixed_font_size", roundi(_base_body_size * OmniLayout.get_value("narration_text", body_scale)))

func _on_close() -> void:
	super()
	background.texture = null

## anywhere on the screen counts as the body.
func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not is_top():
		return
	if is_backdrop_tap(event):
		backdrop.accept_event()
		advance()
