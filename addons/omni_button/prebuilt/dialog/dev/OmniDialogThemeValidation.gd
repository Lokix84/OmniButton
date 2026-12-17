extends SceneTree
# checks the dialog looks (OmniDialogTheme): the project default, switching while running, and
# per window overrides.
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/dialog/dev/OmniDialogThemeValidation.gd

const DialogScript := preload("res://addons/omni_button/prebuilt/dialog/core/omni_dialog.gd")
const MODERN := preload("res://addons/omni_button/prebuilt/style/looks/omni_dialog_modern.tres")
const RETRO := preload("res://addons/omni_button/prebuilt/style/looks/omni_dialog_retro.tres")
const BOLD := preload("res://addons/omni_button/prebuilt/style/looks/omni_dialog_bold.tres")
const MINIMAL := preload("res://addons/omni_button/prebuilt/style/looks/omni_dialog_minimal.tres")
const PopupScene := preload("res://addons/omni_button/prebuilt/dialog/windows/popup/omni_popup.tscn")

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(MODERN is OmniDialogTheme and RETRO is OmniDialogTheme and BOLD is OmniDialogTheme and MINIMAL is OmniDialogTheme, "the shipped looks load as OmniDialogTheme")
	_check(OmniDialogTheme.get_default() == MODERN, "the project default is the modern look")
	for t: OmniDialogTheme in [MODERN, RETRO, BOLD, MINIMAL]:
		var th := t.theme
		var complete := th != null and th.has_stylebox("panel", "PanelContainer") \
			and th.has_stylebox("panel", "OmniDialogToast") and th.has_font_size("font_size", "OmniDialogTitle") \
			and th.has_color("font_color", "OmniDialogName") and th.has_color("font_color", "OmniDialogIndicator") \
			and t.option_normal != null and t.option_hover != null and t.option_pressed != null and t.option_focus != null
		_check(complete, "%s defines panels, variations and option styles" % t.resource_path.get_file())

	# minimal: borderless and see-through, focus still shows; solid looks stay solid
	var m_panel := MINIMAL.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	var m_toast := MINIMAL.theme.get_stylebox("panel", "OmniDialogToast") as StyleBoxFlat
	_check(m_panel.border_width_left == 0 and m_toast.border_width_left == 0 and (MINIMAL.option_normal as StyleBoxFlat).border_width_left == 0, "minimal: panels, toasts and buttons have no border")
	_check(m_panel.bg_color.a < 0.7 and m_toast.bg_color.a < 0.7 and (MINIMAL.option_normal as StyleBoxFlat).bg_color.a < 0.2, "minimal: panels and buttons are see-through")
	_check(m_panel.shadow_size == 0, "minimal: no shadow under panels")
	_check((MINIMAL.option_focus as StyleBoxFlat).border_width_left == 2, "minimal: focus keeps a 2 pixel outline")
	var solid := MODERN.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	_check(is_equal_approx(solid.bg_color.a, 0.96) and solid.border_width_left == MODERN.border_width + 1, "solid looks keep their panels as before")

	var dlg = DialogScript.new()
	root.add_child(dlg)
	await process_frame
	var popup: OmniPopup = dlg.get_popup()
	popup.animation_duration = 0.0
	var box: OmniDialogueBox = dlg.get_dialogue()
	box.animation_duration = 0.0
	var toast: OmniToast = dlg.get_toast()

	# default look
	_check(popup.root_control.theme == MODERN.theme and box.root_control.theme == MODERN.theme, "windows start with the default look")
	var run := func(c: Callable): await c.call()
	run.call(func(): return await dlg.confirm("Look test", "Title"))
	await process_frame
	_check(popup._button_nodes[0].panel_style_box == MODERN.option_normal and popup._button_nodes[0].panel_focus_style_box == MODERN.option_focus, "popup buttons use the look's option styles")
	_check(popup.title_label.get_theme_font_size("font_size") == MODERN.theme.get_font_size("font_size", "OmniDialogTitle"), "popup title uses the OmniDialogTitle variation")

	# switch while the popup is open
	dlg.set_dialog_theme(RETRO)
	await process_frame
	_check(popup.root_control.theme == RETRO.theme and box.root_control.theme == RETRO.theme and toast.root_control.theme == RETRO.theme, "set_dialog_theme switches every managed window")
	_check(popup._button_nodes[0].panel_style_box == RETRO.option_normal and popup._button_nodes[0].label_font == RETRO.option_font, "open popup buttons are restyled")
	_check(popup.message_label.label_font == RETRO.text_font and popup.message_label.label_text_color == RETRO.text_color, "popup message uses the look's text settings")
	_check(popup.title_label.get_theme_font_size("font_size") == RETRO.theme.get_font_size("font_size", "OmniDialogTitle"), "title size follows the new look")
	popup._button_nodes[0].pressed.emit()
	await process_frame
	await process_frame

	# buttons made after the switch
	run.call(func(): return await dlg.choose("After switch", PackedStringArray(["a", "b", "c"])))
	await process_frame
	_check(popup._button_nodes[2].panel_style_box == RETRO.option_normal and popup._button_nodes[2].custom_minimum_size.y == RETRO.option_height, "new buttons get the current look")
	popup.cancel()
	await process_frame
	await process_frame

	# dialogue body and replies
	_check(box.body.label_text_color == RETRO.text_color and box.body.label_font == RETRO.text_font, "dialogue text uses the look's text settings")
	run.call(func(): return await dlg.ask("Guard", "Well?", PackedStringArray(["Yes", "No"])))
	await process_frame
	box.advance()
	await process_frame
	_check(box._option_nodes.size() == 2 and box._option_nodes[0].panel_style_box == RETRO.option_normal, "dialogue replies use the look's option styles")
	_check(box.name_label.get_theme_color("font_color") == RETRO.theme.get_color("font_color", "OmniDialogName"), "speaker name uses the OmniDialogName variation")
	box._option_nodes[0].pressed.emit()
	await process_frame
	await process_frame

	# toasts take the look's text settings
	dlg.toast("Look toast", 5.0)
	await process_frame
	var item = toast.toast_list.get_child(toast.toast_list.get_child_count() - 1)
	_check(item.label_font == RETRO.text_font, "toasts use the look's text settings")
	toast.clear()

	# windows made after the switch
	var narration: OmniNarration = dlg.get_narration()
	_check(narration.root_control.theme == RETRO.theme and narration.body.label_font == RETRO.text_font, "windows created later get the current look")

	# back to the default
	dlg.set_dialog_theme(null)
	await process_frame
	_check(popup.root_control.theme == MODERN.theme and box.body.label_text_color == MODERN.text_color, "set_dialog_theme(null) goes back to the project default")

	# a window's own dialog_theme wins
	var own: OmniPopup = PopupScene.instantiate()
	own.dialog_theme = RETRO
	root.add_child(own)
	await process_frame
	_check(own.root_control.theme == RETRO.theme, "a window's own dialog_theme overrides the project default")
	own.queue_free()

	dlg.queue_free()
	await process_frame
	_check_palette()
	if _failures.is_empty():
		print("OmniDialogTheme validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniDialogTheme validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

## a look built from a palette and a shape, pieces dropped into it, and older looks still loading.
func _check_palette() -> void:
	var t := OmniDialogTheme.new()
	t.accent_color = Color(0.2, 0.8, 0.3)
	t.slant = 0.15
	t.corner_radius = 4
	var pressed := t.option_pressed as StyleBoxFlat
	_check(pressed != null and pressed.bg_color.is_equal_approx(Color(0.2, 0.8, 0.3).darkened(0.2)) and is_equal_approx(pressed.skew.x, 0.15) and pressed.corner_radius_top_left == 4, "palette: the pressed button comes from the accent, slant and corner radius")
	var slider_fill := t.theme.get_stylebox("grabber_area", "HSlider") as StyleBoxFlat
	_check(slider_fill.bg_color == Color(0.2, 0.8, 0.3) and t.theme.get_color("font_color", "OmniDialogIndicator") == Color(0.2, 0.8, 0.3), "palette: the slider fill and continue marker use the accent too")
	_check(t.theme == t.theme and t.option_normal == t.option_normal, "palette: the built pieces are kept, not remade on every read")
	var before := t.theme
	t.accent_color = Color(0.9, 0.5, 0.1)
	_check(t.theme != before and (t.option_pressed as StyleBoxFlat).bg_color.is_equal_approx(Color(0.9, 0.5, 0.1).darkened(0.2)), "palette: changing a color rebuilds the pieces")
	t.border_width = 3
	_check((t.option_normal as StyleBoxFlat).border_width_left == 3 and (t.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).border_width_left == 4, "shape: border width sets buttons, panels get one more")
	_check(t.menu_band_color == t.band_color and t.menu_text_color == t.text_color and t.menu_background_color == t.background_color.darkened(0.45), "palette: the stylized menus' colors come from it")

	# a piece brings its shape, the palette its colors
	var outline: StyleBoxFlat = load("res://addons/omni_button/prebuilt/style/pieces/outline.tres")
	t.button_normal = outline
	var normal := t.option_normal as StyleBoxFlat
	_check(normal != outline and normal.bg_color.a == 0.0 and normal.border_width_left == outline.border_width_left and normal.corner_radius_top_left == outline.corner_radius_top_left, "pieces: a dropped in piece keeps its shape (see-through fill, its border and corners)")
	_check(normal.border_color != outline.border_color and outline.border_color == Color(1, 1, 1, 1), "pieces: it's recolored from the palette, the piece file isn't touched")
	_check(t.option_hover != outline and (t.option_hover as StyleBoxFlat).bg_color.a > 0.0, "pieces: only that state changes")
	t.recolor_pieces = false
	_check(t.option_normal == outline, "pieces: with recolor_pieces off it's used as it is")
	t.recolor_pieces = true
	t.panel_box = load("res://addons/omni_button/prebuilt/style/pieces/card.tres")
	var card := t.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	_check(card.corner_radius_top_left == 14 and card.bg_color.is_equal_approx(Color(t.background_color, 0.96 * 0.96)), "pieces: panels take pieces too")

	# an older look (a whole Theme and its own button boxes) still loads and keeps its colors
	var old := OmniDialogTheme.new()
	var own_theme := Theme.new()
	var own_box := StyleBoxFlat.new()
	own_box.bg_color = Color(0.5, 0.1, 0.5)
	old.set("theme", own_theme)
	old.set("option_normal", own_box)
	old.set("menu_band_color", Color(0.3, 0.3, 0.9))
	_check(old.theme == own_theme and old.option_normal == own_box and old.band_color == Color(0.3, 0.3, 0.9), "older looks: their Theme, button boxes and menu colors still apply as they are")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
