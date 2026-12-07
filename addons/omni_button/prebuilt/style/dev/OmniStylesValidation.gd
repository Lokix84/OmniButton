extends SceneTree
# checks switching a whole UI between style sets (OmniStyles, OmniStyleSet).
# usage: godot --headless --path . -s res://addons/omni_button/prebuilt/style/dev/OmniStylesValidation.gd

const OverlayScene := preload("res://addons/omni_button/prebuilt/dialog/core/overlay/omni_overlay.tscn")
const DIR := "user://omni_styles_validation/"

var _failures: Array[String] = []
var _checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var a := _make_set(Color(0.9, 0.9, 0.9))
	var b := _make_set(Color(0.9, 0.3, 0.2))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	ResourceSaver.save(b, DIR + "B.tres")
	ResourceSaver.save(a, DIR + "A.tres")
	a = load(DIR + "A.tres")
	var b_disk: OmniStyleSet = load(DIR + "B.tres")

	# a setting applied before start() waits for it
	_check(OmniStyles.use("B") == false and OmniStyles.current() == null, "a name used before start waits")
	OmniStyles.start(a, DIR)
	_check(OmniStyles.current() == b_disk and OmniStyles.current_name() == "B", "start uses the name that waited")
	OmniStyles.use(a)
	_check(OmniStyles.current() == a, "a set can be used directly")

	# pieces on nodes that are already there
	var plain := Control.new()
	plain.theme = a.controls_theme
	root.add_child(plain)
	var window: OmniOverlay = OverlayScene.instantiate()
	window.dialog_theme = a.menu_look
	root.add_child(window)
	var other := Control.new()
	other.theme = Theme.new()
	root.add_child(other)
	await process_frame
	var heard: Array = []
	var listener := func(s): heard.append(s)
	OmniStyles.watch(listener)
	_check(OmniStyles.use("B") == true, "use by name finds the set in the folder")
	_check(plain.theme == b_disk.controls_theme and window.dialog_theme == b_disk.menu_look, "the base set's pieces get swapped for the current one's")
	_check(other.theme != b_disk.controls_theme, "a node with something else is left alone")
	_check(heard == [b_disk], "watchers hear the switch")
	_check(ThemeDB.get_default_theme().get_color("font_color", "TooltipLabel") == b_disk.dialog_look.text_color, "tooltips get the current set's dialog look")

	# nodes that load after
	var later := Control.new()
	later.theme = a.controls_theme
	root.add_child(later)
	_check(later.theme == b_disk.controls_theme, "a node that joins the tree gets the current set's piece")

	# switching again
	_check(OmniStyles.use("B") == false and heard.size() == 1, "using the set that's on changes nothing")
	_check(OmniStyles.use("Nope") == false and OmniStyles.current() == b_disk, "a name that isn't there keeps the set that's on")
	OmniStyles.use(a)
	_check(plain.theme == a.controls_theme and window.dialog_theme == a.menu_look and later.theme == a.controls_theme, "switching back puts the base pieces back")

	# your own pieces in slots of your own
	var slots_before := OmniStyles.slots.size()
	OmniStyles.start(a, DIR, {&"tooltip_text": [&"plate"]})
	_check(OmniStyles.slots.size() == slots_before + 1 and OmniStyles.slots.has(&"tooltip_text"), "start adds your own slots")
	OmniStyles.slots.erase(&"tooltip_text")

	# a setting can switch it
	OmniSettings._json_target("styles:").call("B")
	_check(OmniStyles.current() == b_disk, "the styles: apply target switches by name")

	OmniStyles.unwatch(listener)
	OmniStyles.use(a)
	for n in [plain, window, other, later]:
		n.queue_free()
	for f in ["A.tres", "B.tres"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	await process_frame
	if _failures.is_empty():
		print("OmniStyles validation passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("OmniStyles validation failed (%d/%d checks)." % [_failures.size(), _checks])
		quit(1)

func _make_set(text: Color) -> OmniStyleSet:
	var s := OmniStyleSet.new()
	var look := OmniDialogTheme.new()
	look.text_color = text
	s.dialog_look = look
	s.menu_look = look
	s.controls_theme = Theme.new()
	return s

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(description)
