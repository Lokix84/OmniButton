class_name OmniLayout
extends RefCounted
## sizes tuned per kind of screen: a computer, a phone held sideways, a phone held upright. each
## size (a "knob", like how big the dialogue box's text is) has a value for each, and the windows ask
## [method get_value] for the one that fits the screen they're on. a window whose knob isn't loaded
## keeps its own settings, so nothing changes until a game loads some.
## [codeblock]
## # once, at startup (an autoload of yours), after OmniSettings has loaded
## OmniLayout.load_file("res://data/layout.json")
## [/codeblock]
## the file lists the knobs, each with its slider (label, min, max, step, format) and a value per
## screen ([code]desktop[/code], [code]mobile[/code], [code]mobile_tall[/code]):
## [codeblock]
## {"page": "Layout", "knobs": [
##     {"key": "popup_size", "label": "Popups", "min": 0.5, "max": 3, "step": 0.05, "format": "x%.2f",
##         "desktop": 1.5, "mobile": 1.6, "mobile_tall": 1.3}
## ]}
## [/codeblock]
## every knob becomes a setting ([code]layout/<screen>/<key>[/code], see [OmniSettings]) on that
## page, shown while [member shown] says so (debug builds, unless you give your own), so you can tune
## them while the game runs. in a run from the editor a
## change is written back into the file too, so what you tuned is what ships.
## the knobs the prebuilt windows read:[br]
## - [code]dialogue_text[/code]: the dialogue box's text, times its look's size ([OmniDialogueBox]).[br]
## - [code]dialogue_height[/code]: the dialogue box's height, a share of the screen (0 keeps the scene's).[br]
## - [code]dialogue_art[/code]: how tall the stage art is, a share of the screen (0 keeps the scene's).[br]
## - [code]narration_text[/code]: narration's text, times its look's size ([OmniNarration]).[br]
## - [code]popup_size[/code]: popups, all of them (panel, text, buttons) times this ([OmniPopup]).[br]
## add your own and read them the same way.

## the kinds of screen, in the order the settings page lists them.
const SCREENS := ["desktop", "mobile", "mobile_tall"]
## what the settings page calls each kind of screen.
const SCREEN_NAMES := {"desktop": "PC", "mobile": "Phone wide", "mobile_tall": "Phone tall"}
## a debug setting that shows a computer the phone sizes (turn the screen with display/orientation).
const PREVIEW_SETTING := "layout/preview_phone"

## knob key -> its entry from the file.
static var _knobs: Dictionary = {}
static var _path := ""
static var _watchers: Array[Callable] = []
static var _hooked := false
## when the knobs' page shows on the options screen: a [Callable] that returns true while it should
## (a game's dev mode, say). empty shows it in debug builds. it's asked each time the screen builds.
static var shown := Callable()

## loads the knobs from [param path] and makes each one a debug setting. returns how many it loaded.
static func load_file(path: String) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("knobs") is Array:
		push_warning("OmniLayout: couldn't read %s." % path)
		return 0
	_path = path
	_knobs.clear()
	var page := str(data.get("page", "Layout"))
	var off := func() -> bool: return not _page_shown()
	var preview_off := func() -> bool: return OS.has_feature("mobile") or not _page_shown()
	OmniSettings.define(PREVIEW_SETTING, false, {"page": page, "label": "Use phone sizes", "hidden": preview_off})
	for screen: String in SCREENS:
		for knob: Dictionary in data["knobs"]:
			var key := str(knob.get("key", ""))
			if key == "":
				continue
			_knobs[key] = knob
			var options := {"page": page, "hidden": off,
				"label": "%s: %s" % [SCREEN_NAMES[screen], knob.get("label", key.capitalize())]}
			for k in ["min", "max", "step"]:
				if knob.has(k):
					options[k] = knob[k]
			# "percent", "x%.2f"... the same as a settings file's
			if knob.get("format") is String:
				options["format"] = OmniSettings._json_format(knob["format"])
			OmniSettings.define(_setting(screen, key), float(knob.get(screen, 1.0)), options)
	if not _hooked:
		_hooked = true
		OmniSettings.watch(_on_setting)
	_tell()
	return _knobs.size()

## the kind of screen this is: [code]desktop[/code], [code]mobile[/code] or [code]mobile_tall[/code].
## a tall window on a computer counts as a phone held upright.
static func screen() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var view := tree.root.get_visible_rect().size if tree != null and tree.root != null else Vector2.ZERO
	if view.y > view.x:
		return "mobile_tall"
	var phone := OS.has_feature("mobile") or bool(OmniSettings.get_value(PREVIEW_SETTING, false))
	return "mobile" if phone else "desktop"

## [param key]'s value for this screen, or [param fallback] when no file has it.
static func get_value(key: String, fallback: float) -> float:
	if not _knobs.has(key):
		return fallback
	return float(OmniSettings.get_value(_setting(screen(), key), fallback))

## true when a file has loaded [param key].
static func has(key: String) -> bool:
	return _knobs.has(key)

## calls [param callback] (no arguments) whenever a knob's value changes. a window lays itself out
## again from it. callbacks on freed objects drop off by themselves.
static func watch(callback: Callable) -> void:
	if not _watchers.has(callback):
		_watchers.append(callback)

## stops calling [param callback].
static func unwatch(callback: Callable) -> void:
	_watchers.erase(callback)

static func _page_shown() -> bool:
	return bool(shown.call()) if shown.is_valid() else OS.is_debug_build()

static func _setting(screen_kind: String, key: String) -> String:
	return "layout/%s/%s" % [screen_kind, key]

static func _on_setting(key: String, value: Variant) -> void:
	if not key.begins_with("layout/"):
		return
	_write_back(key, value)
	_tell()

static func _tell() -> void:
	for w in _watchers.duplicate():
		if w.is_valid():
			w.call()
		else:
			_watchers.erase(w)

## run from the editor, a tuned value goes into the file as that screen's value, so it ships.
static func _write_back(key: String, value: Variant) -> void:
	if _path == "" or not OS.has_feature("editor"):
		return
	var parts := key.split("/")
	if parts.size() != 3 or not _knobs.has(parts[2]):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
	if not data is Dictionary:
		return
	for knob: Dictionary in data.get("knobs", []):
		if str(knob.get("key", "")) == parts[2]:
			knob[parts[1]] = snappedf(float(value), 0.001)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f != null:
		f.store_string(_file_text(data))

## the file as it's written by hand: its keys a line each, and each knob on one line, so a tuned
## value shows up in a diff as the one line it changed.
static func _file_text(data: Dictionary) -> String:
	var lines := PackedStringArray()
	for key in data:
		if key == "knobs":
			var knobs := PackedStringArray()
			for knob in data["knobs"]:
				knobs.append("\t\t" + JSON.stringify(knob, "", false))
			lines.append("\t\"knobs\": [\n%s\n\t]" % ",\n".join(knobs))
		else:
			lines.append("\t%s: %s" % [JSON.stringify(key), JSON.stringify(data[key], "", false)])
	return "{\n%s\n}\n" % ",\n".join(lines)
