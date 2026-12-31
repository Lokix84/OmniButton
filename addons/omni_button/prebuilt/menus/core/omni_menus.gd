class_name OmniMenusAutoload
extends Node
## the optional [code]OmniMenus[/code] autoload. loads and applies the player's settings when the game
## starts, and can open the options screen from anywhere.
##
## the menus work without it (each one loads the settings the first time it needs them). the
## autoload just makes sure volume, window mode and text speed are set from the very first frame,
## even in a game that doesn't open a menu before you start playing. turn it off with
## [b]Project Settings > omni_button/menus/enable_autoload[/b].[br][br]
## on phones it also stops the back button from quitting the game: back presses Esc instead, so it
## opens the pause menu, backs out of a menu or closes a window, like Esc does on a computer.
## [codeblock]
## OmniMenus.open_options()
## OmniMenus.setting_changed.connect(func(key, value): print(key, " = ", value))
## [/codeblock]

## a setting changed (from the options screen or [method OmniSettings.set_value]).
signal setting_changed(key: String, value: Variant)

## project setting prefix for the menu scenes.
const SETTING_PREFIX := "omni_button/menus/"
## the prebuilt scene for each menu, used when its project setting is empty.
const DEFAULT_SCENES := {
	"options_scene": "res://addons/omni_button/prebuilt/menus/screens/omni_options_menu.tscn",
}
## layer for the options screen this opens (above dialog windows and the pause menu).
const OPTIONS_LAYER := 30

## the canvas layer [method open_options] puts the options screen on. raise it if your game's
## screens sit on higher layers than the default 30, or the options screen opens underneath them.
var options_layer := OPTIONS_LAYER

var _options: OmniOptionsMenu

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OmniSettings.ensure_loaded()
	OmniLayout.forget_old_values()
	OmniSettings.watch(_on_setting_changed)
	get_tree().root.size_changed.connect(OmniSettings.sync_window_mode)
	# the camera hole's side is only known a moment after the screen turns
	get_tree().root.size_changed.connect(_check_margins_soon)
	_check_margins_soon()
	if OS.has_feature("mobile"):
		get_tree().quit_on_go_back = false

func _check_margins_soon() -> void:
	if not OS.has_feature("mobile"):
		return
	for wait in [0.1, 0.6]:
		get_tree().create_timer(wait, true, false, true).timeout.connect(OmniLayout.check_safe_margins)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not get_tree().quit_on_go_back:
		press_back()

## presses Esc (down and up), what the phone back button does. opens the pause menu in play, backs
## out of a menu, closes a window.
func press_back() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = down
		# not a real keyboard, so it doesn't look like one's being played with (OmniControls.using_touch)
		key.device = InputEvent.DEVICE_ID_EMULATION
		Input.parse_input_event(key)

func _exit_tree() -> void:
	OmniSettings.unwatch(_on_setting_changed)

## opens the options screen (makes it the first time) and gives it back. await [signal OmniOverlay.closed] to wait for it.
func open_options() -> OmniOptionsMenu:
	if _options == null or not is_instance_valid(_options):
		var scene := load(scene_path("options_scene")) as PackedScene
		if scene == null:
			push_error("OmniMenus: could not load the options screen '%s'." % scene_path("options_scene"))
			return null
		_options = scene.instantiate()
		add_child(_options)
	_options.layer = options_layer
	_options.open()
	return _options

## scene path for a menu ([param key] is a key of [constant DEFAULT_SCENES]), from project settings or the prebuilt default.
static func scene_path(key: String) -> String:
	var path := str(ProjectSettings.get_setting(SETTING_PREFIX + key, ""))
	return path if path != "" else str(DEFAULT_SCENES[key])

func _on_setting_changed(key: String, value: Variant) -> void:
	setting_changed.emit(key, value)
