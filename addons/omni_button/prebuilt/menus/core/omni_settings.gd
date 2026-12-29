class_name OmniSettings
extends RefCounted
## the game's player settings (volume, window mode, text speed...). you define them once, they get
## saved to a file, and they're applied to the game whenever they change. it's static, so use it
## from anywhere, no node needed.
##
## each setting has a key ([code]"audio/music"[/code]), a default, and if you want a function that
## applies it. the options screen ([OmniOptionsMenu]) builds its rows from these, so a setting your
## game adds with [method define] shows up there without any extra ui work:
## [codeblock]
## OmniSettings.define("gameplay/screen_shake", true, {
##     "page": "Gameplay", "label": "Screen shake",
##     "apply": func(on: bool): Camera.shake_enabled = on,
## })
## var shake: bool = OmniSettings.get_value("gameplay/screen_shake")
## [/codeblock]
## the [code]OmniMenus[/code] autoload loads and applies the settings when the game starts, or the
## first menu that needs them does ([method ensure_loaded]). they get saved to
## [code]user://settings.cfg[/code] ([b]Project Settings > omni_button/menus/settings_path[/b]).

## how the options screen shows a setting.
enum Kind {
	SLIDER, ## a 0-100 % slider (values 0 to 1, or [code]min[/code] to [code]max[/code]).
	TOGGLE, ## on / off.
	CHOICE, ## one out of a list (the [code]choices[/code] option).
	BINDING, ## an input action's keys and controller buttons ([OmniControls] makes these).
}

## project setting with the settings file path.
const PATH_SETTING := "omni_button/menus/settings_path"
## settings file to use when the project setting is empty.
const DEFAULT_PATH := "user://settings.cfg"
## the windowed sizes are whole-number multiples of this, so pixel art stays crisp: 640x360,
## 1280x720, 1920x1080... the [code]display/window_size[/code] setting picks one (or "Fit screen",
## the biggest that fits the screen minus the taskbar and title bar). change it with
## [method set_window_base_size]. it's the landscape size: in portrait ([code]display/orientation[/code])
## the windows are it turned on its side, 360x640 and up.
static var window_base_size := Vector2i(640, 360)
## the options screen tabs in this order, like [code]["Gameplay", "Display", "Audio"][/code]. tabs not
## in the list come after, in the order their first setting was defined. empty keeps that order.
## a settings file sets it with [code]"page_order"[/code].
static var page_order := PackedStringArray()

static var _defs: Dictionary = {}
static var _values: Dictionary = {}
static var _order := 0
static var _loaded := false
static var _watchers: Array[Callable] = []
## page -> a Callable that says whether it shows right now (set_page_shown).
static var _page_rules: Dictionary = {}
## everything read from the settings file, so settings defined after loading still get their saved value.
static var _file_values: Dictionary = {}
## bus name -> the level it had before a volume slider first touched it (your bus layout), in dB.
static var _bus_base_db: Dictionary = {}
## key -> when its preview last played (msec), so dragging a slider doesn't machine gun it.
static var _last_preview: Dictionary = {}
## the shortest gap between two previews of one setting, in msec.
const PREVIEW_GAP_MS := 150

static func _static_init() -> void:
	_define_builtins()

#region Defining

## adds a setting (or updates its definition, a value that's already set or loaded stays). if you
## define a setting after the settings file loaded (normal for your game's own settings) it picks up
## its saved value and applies it.
## [param options] (all optional):[br]
## - [code]page[/code]: which options screen tab, like [code]"Audio"[/code]. empty keeps it off the options screen.[br]
## - [code]label[/code]: the row text. defaults to something made from the key.[br]
## - [code]kind[/code]: a [enum Kind]. defaults to TOGGLE for bools, CHOICE if you gave [code]choices[/code], otherwise SLIDER.[br]
## - [code]choices[/code]: for CHOICE, an Array of [code][label, value][/code] pairs.[br]
## - [code]min[/code], [code]max[/code], [code]step[/code]: for SLIDER (defaults 0, 1, 0.05, shown as a percent).[br]
## - [code]format[/code]: for SLIDER, a [Callable] that turns the value into the text next to it, like [code]func(v): return "x%.1f" % v[/code].[br]
## - [code]apply[/code]: a [Callable] that gets the value whenever it's set or loaded. if a node that
## can get freed defines the setting, give it one of that node's methods rather than a lambda: a
## freed node's method is skipped, a lambda from it errors.[br]
## - [code]hidden[/code]: [code]true[/code] keeps it off the options screen (like on a platform that can't use it).
## a [Callable] that returns true while it should stay off works too: it's asked each time the
## options screen builds its pages (a dev tools page that shows only while a dev mode is on).[br]
## - [code]group[/code]: a heading on its page to go under, with the others that name it. headings start folded, so a
## page with a lot on it opens as a short list. rows without one go straight on the page. [code]"Combat/Hit"[/code] is a heading inside another.[br]
## - [code]preview[/code]: for SLIDER, a sound (an [AudioStream] or its path) that plays as the slider moves,
## so you hear the new level. it plays on the setting's bus ([code]bus:[/code] apply), or on
## [code]preview_bus[/code] if you give one.
static func define(key: String, default_value: Variant, options: Dictionary = {}) -> void:
	var def := options.duplicate()
	def["key"] = key
	def["default"] = default_value
	if not def.has("kind"):
		if typeof(default_value) == TYPE_BOOL:
			def["kind"] = Kind.TOGGLE
		elif def.has("choices"):
			def["kind"] = Kind.CHOICE
		else:
			def["kind"] = Kind.SLIDER
	if not def.has("label"):
		def["label"] = key.get_slice("/", key.get_slice_count("/") - 1).capitalize()
	def["order"] = _defs[key]["order"] if _defs.has(key) else _next_order()
	var old_default_kept: bool = _defs.has(key) and _values.has(key) and _values[key] == _defs[key]["default"]
	_defs[key] = def
	# a value still on the old default (not from the settings file) follows a new default
	if not _values.has(key) or (old_default_kept and not _file_values.has(key)):
		_values[key] = _in_range(def, _file_values.get(key, default_value))
		if _loaded:
			_apply(key)

## defines settings (and options screen pages) from a JSON file, so they live in data instead of
## code. gives back how many settings it defined. the file looks like:
## [codeblock]
## {
##     "settings": [
##         {"key": "gameplay/difficulty", "default": 1, "type": "int", "page": "Gameplay",
##          "choices": [["Easy", 0], ["Normal", 1], ["Hard", 2]]},
##         {"key": "gameplay/game_speed", "default": 1.0, "page": "Gameplay", "min": 0.5, "max": 2.0,
##          "step": 0.1, "format": "x%.1f", "apply": "engine:time_scale"}
##     ],
##     "pages": [{"page": "Credits", "scene": "res://ui/credits.tscn"}]
## }
## [/codeblock]
## each setting takes the same options as [method define], plus:[br]
## - [code]type[/code]: [code]"int"[/code], [code]"float"[/code], [code]"bool"[/code] or [code]"string"[/code]. JSON numbers are all floats, so say [code]"int"[/code] for whole numbers.[br]
## - [code]format[/code]: a format string for the slider text ([code]"x%.1f"[/code]), [code]"percent"[/code] for the value times 100,
## or [code]"signed"[/code] for a whole number with its sign ([code]-2[/code], [code]0[/code], [code]+3[/code]).[br]
## - [code]beside[/code]: another setting's key: this one's control goes on that setting's row, after
## its control, instead of a row of its own (an on/off one shows as a checkbox with its name). on a
## tall screen, where rows stack, it goes under that control. that setting has to come first on the
## same page.[br]
## - [code]apply[/code]: where the value goes. [code]"bus:Music"[/code] (a bus volume), [code]"engine:time_scale"[/code]
## (an [Engine] property), [code]"project:some/setting"[/code] (a project setting), [code]"styles:"[/code]
## (the UI style by name, [method OmniStyles.use]), or
## [code]"node:/root/Game:property"[/code] (a property on a node, or a method of that name, called with the value).[br]
## - [code]preview[/code]: a sound file path to play while the slider moves (see [method define]).[br]
## - [code]debug_only[/code]: [code]true[/code] keeps it off the options screen outside debug builds (a cheat or test switch).[br]
## - [code]default_mobile[/code]: the default on a phone or tablet, in place of [code]default[/code] (lighter effects, say).[br]
## - [code]platform[/code]: a feature tag like [code]"mobile"[/code] or [code]"web"[/code]: it only shows on the options
## screen where [method OS.has_feature] has it, and in debug builds, so you can still try it from the
## editor. a page whose settings all hide this way hides too (a phone only tab).[br]
## a key that's already defined (like a built-in) keeps everything the entry doesn't give, so
## [code]{"key": "display/window_size", "default": 1, "type": "int"}[/code] only changes its default.[br]
## each page takes [code]page[/code], [code]scene[/code] and [code]debug_only[/code] (only shows in debug builds), see [method OmniOptionsMenu.define_page].[br]
## [code]"page_order"[/code] (next to [code]"settings"[/code]) lists the tabs in the order you want, see [member page_order].
static func define_from_file(path: String) -> int:
	if not FileAccess.file_exists(path):
		push_error("OmniSettings: no settings file at '%s'." % path)
		return 0
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("OmniSettings: '%s' isn't a JSON object." % path)
		return 0
	var count := 0
	for entry in data.get("settings", []):
		if not entry is Dictionary or str(entry.get("key", "")) == "" or not entry.has("default"):
			push_error("OmniSettings: a setting in '%s' needs a key and a default: %s" % [path, entry])
			continue
		var options: Dictionary = entry.duplicate()
		var key := str(options["key"])
		var type := _json_type(str(options.get("type", "")))
		var default_value: Variant = options["default"]
		if options.has("default_mobile") and OS.has_feature("mobile"):
			default_value = options["default_mobile"]
		if type != TYPE_NIL:
			default_value = type_convert(default_value, type)
			if options.has("choices"):
				options["choices"] = options["choices"].map(func(c): return [str(c[0]), type_convert(c[1], type)])
		if options.get("format") is String:
			options["format"] = _json_format(options["format"])
		if options.get("apply") is String:
			options["apply"] = _json_target(options["apply"])
		if options.get("debug_only", false):
			options["hidden"] = bool(options.get("hidden", false)) or not OS.is_debug_build()
		if options.has("platform"):
			var here := OS.has_feature(str(options["platform"])) or OS.is_debug_build()
			options["hidden"] = bool(options.get("hidden", false)) or not here
		for k in ["key", "default", "default_mobile", "type", "debug_only", "platform"]:
			options.erase(k)
		# one that's already defined (like a built-in) keeps what the entry doesn't give
		if _defs.has(key):
			var merged: Dictionary = _defs[key].duplicate()
			merged.erase("key")
			merged.erase("default")
			merged.merge(options, true)
			options = merged
		define(key, default_value, options)
		count += 1
	if data.get("page_order") is Array:
		page_order = PackedStringArray(data["page_order"])
	for entry in data.get("pages", []):
		if not entry is Dictionary or str(entry.get("page", "")) == "" or not ResourceLoader.exists(str(entry.get("scene", ""))):
			push_error("OmniSettings: a page in '%s' needs a page name and a scene that exists: %s" % [path, entry])
			continue
		var page_options := {}
		if entry.get("debug_only", false):
			page_options["visible"] = func(): return OS.is_debug_build()
		OmniOptionsMenu.define_page(str(entry["page"]), load(str(entry["scene"])), page_options)
	return count

static func _json_type(name: String) -> int:
	match name:
		"int": return TYPE_INT
		"float": return TYPE_FLOAT
		"bool": return TYPE_BOOL
		"string": return TYPE_STRING
	return TYPE_NIL

static func _json_format(format: String) -> Callable:
	if format == "percent":
		return func(v): return "%d%%" % roundi(float(v) * 100.0)
	if format == "signed":
		return func(v): return ("%+d" % roundi(float(v))) if roundi(float(v)) != 0 else "0"
	return func(v): return format % v

## turns an "apply" target string into the function that applies the value.
static func _json_target(target: String) -> Callable:
	var kind := target.get_slice(":", 0)
	var rest := target.substr(kind.length() + 1)
	match kind:
		"bus":
			return _apply_bus.bind(rest)
		"engine":
			return func(v): Engine.set(rest, v)
		"project":
			return func(v): ProjectSettings.set_setting(rest, v)
		"styles":
			# the UI style by name (OmniStyles.use)
			return func(v): OmniStyles.use(str(v))
		"node":
			# the last ":" splits the node path from the property, and the node gets looked up each
			# time so it can be an autoload that isn't there yet when the file loads.
			var split := rest.rfind(":")
			var node_path := rest.substr(0, split)
			var member := rest.substr(split + 1)
			return func(v):
				var tree := Engine.get_main_loop() as SceneTree
				var node := tree.root.get_node_or_null(node_path) if tree != null else null
				if node == null:
					return
				if node.has_method(member):
					node.call(member, v)
				else:
					node.set(member, v)
	push_error("OmniSettings: unknown apply target '%s' (use bus:, engine:, project:, styles: or node:)." % target)
	return Callable()

## plays [param key]'s [code]preview[/code] sound on its bus, if it has one. the options screen calls this
## when a slider moves. it skips a preview that comes too soon after the last one.
static func play_preview(key: String) -> void:
	var def: Dictionary = _defs.get(key, {})
	var preview: Variant = def.get("preview")
	if preview == null or str(preview) == "":
		return
	var stream: AudioStream = preview if preview is AudioStream else null
	if stream == null and ResourceLoader.exists(str(preview)):
		stream = load(str(preview)) as AudioStream
	var tree := Engine.get_main_loop() as SceneTree
	if stream == null or tree == null:
		return
	var now := Time.get_ticks_msec()
	if _last_preview.has(key) and now - int(_last_preview[key]) < PREVIEW_GAP_MS:
		return
	_last_preview[key] = now
	var bus := str(def.get("preview_bus", _bus_of(def)))
	OmniButtonSound.play(tree.root, stream, StringName(bus))

## the bus a setting's [code]bus:[/code] apply sets, or "Master".
static func _bus_of(def: Dictionary) -> String:
	var apply: Variant = def.get("apply")
	if apply is Callable and (apply as Callable).get_method() == &"_apply_bus":
		var args := (apply as Callable).get_bound_arguments()
		if not args.is_empty():
			return str(args[0])
	return "Master"

## true if [param key] has been defined.
static func has_setting(key: String) -> bool:
	return _defs.has(key)

## a setting's definition: the [param options] you gave [method define], plus [code]key[/code],
## [code]default[/code], [code]kind[/code] and [code]label[/code].
static func get_definition(key: String) -> Dictionary:
	return _defs.get(key, {})

## swaps a choice setting's [param choices] ([label, value] pairs), say for only the difficulties
## the player has unlocked. the options screen shows the new list the next time it opens. the saved
## value stays as it is, even when it's not in the list.
static func set_choices(key: String, choices: Array) -> void:
	if not _defs.has(key):
		push_warning("OmniSettings: no setting '%s' to set choices on." % key)
		return
	var type := typeof(_defs[key].get("default"))
	_defs[key]["choices"] = choices.map(func(c): return [str(c[0]), type_convert(c[1], type)])

## the definitions on [param page] of the options screen, in the order they were defined.
static func get_definitions(page: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def: Dictionary in _defs.values():
		if def.get("page", "") == page and not is_hidden(def) and is_page_shown(page):
			out.append(def)
	out.sort_custom(func(a, b): return a["order"] < b["order"])
	return out

## shows [param page] on the options screen only while [param shown] returns true, like a dev tools
## page that's there only while a dev mode is on. it's asked each time the screen builds its pages
## (call [method OmniOptionsMenu.rebuild] on an open one when the answer changes). an empty
## [Callable] takes the rule away.
static func set_page_shown(page: String, shown: Callable) -> void:
	if shown.is_valid():
		_page_rules[page] = shown
	else:
		_page_rules.erase(page)

## false while [method set_page_shown]'s rule keeps [param page] off the options screen.
static func is_page_shown(page: String) -> bool:
	var rule: Callable = _page_rules.get(page, Callable())
	return not rule.is_valid() or bool(rule.call())

## true while [param def] stays off the options screen: its [code]hidden[/code], asked now when it's a [Callable].
static func is_hidden(def: Dictionary) -> bool:
	var hidden: Variant = def.get("hidden", false)
	return bool(hidden.call()) if hidden is Callable else bool(hidden)

## the options screen pages, in [member page_order], then the order their first setting was defined.
static func get_pages() -> PackedStringArray:
	var firsts := {}
	for def: Dictionary in _defs.values():
		var page: String = def.get("page", "")
		if page == "" or is_hidden(def) or not is_page_shown(page):
			continue
		if not firsts.has(page) or def["order"] < firsts[page]:
			firsts[page] = def["order"]
	var pages := firsts.keys()
	pages.sort_custom(func(a, b): return firsts[a] < firsts[b])
	return sort_pages(PackedStringArray(pages))

## [param pages] in [member page_order]: the listed ones first, in its order, then the rest as they came.
static func sort_pages(pages: PackedStringArray) -> PackedStringArray:
	var listed := PackedStringArray()
	for page in page_order:
		if pages.has(page):
			listed.append(page)
	for page in pages:
		if not listed.has(page):
			listed.append(page)
	return listed

#endregion

#region Values

## the current value of [param key], or [param fallback] if it isn't defined.
static func get_value(key: String, fallback: Variant = null) -> Variant:
	return _values.get(key, fallback)

## changes a setting and applies it. call [method save] to keep it (the options screen saves when it closes).
static func set_value(key: String, value: Variant) -> void:
	if not _defs.has(key):
		push_warning("OmniSettings: '%s' isn't defined; call OmniSettings.define() first." % key)
		return
	_values[key] = value
	_apply(key)
	_tell_watchers(key, value)

static func _tell_watchers(key: String, value: Variant) -> void:
	for w in _watchers.duplicate():
		if w.is_valid():
			w.call(key, value)
		else:
			_watchers.erase(w)

## calls [param callback] with [code](key, value)[/code] whenever a setting changes.
static func watch(callback: Callable) -> void:
	if not _watchers.has(callback):
		_watchers.append(callback)

## stops calling [param callback].
static func unwatch(callback: Callable) -> void:
	_watchers.erase(callback)

## puts settings back to their defaults (only the ones on [param page] if you give one) and applies them.
static func reset_to_defaults(page: String = "") -> void:
	for def: Dictionary in _defs.values():
		if page == "" or def.get("page", "") == page:
			set_value(def["key"], def["default"])

#endregion

#region Saving and loading

## the settings file path ([b]Project Settings > omni_button/menus/settings_path[/b]).
static func get_path() -> String:
	var path := str(ProjectSettings.get_setting(PATH_SETTING, ""))
	return path if path != "" else DEFAULT_PATH

## loads the settings file (anything missing keeps its default) and applies every setting.
static func load_settings(path: String = "") -> void:
	var file := ConfigFile.new()
	var err := file.load(path if path != "" else get_path())
	if err == OK:
		_file_values.clear()
		for section in file.get_sections():
			for name in file.get_section_keys(section):
				_file_values[section + "/" + name] = file.get_value(section, name)
		for key: String in _defs:
			if _file_values.has(key):
				_values[key] = _in_range(_defs[key], _file_values[key])
	elif err != ERR_FILE_NOT_FOUND:
		push_warning("OmniSettings: couldn't read '%s' (error %d); using defaults." % [path if path != "" else get_path(), err])
	_loaded = true
	apply_all()

## a slider's saved [param value] kept inside the min and max it was given, so a range made smaller
## later (or a hand edited file) can't load past it. anything else comes back as it is.
static func _in_range(def: Dictionary, value: Variant) -> Variant:
	if def.get("kind") != Kind.SLIDER or not (value is float or value is int):
		return value
	if def.has("min"):
		value = maxf(value, def["min"]) if value is float else maxi(value, int(def["min"]))
	if def.has("max"):
		value = minf(value, def["max"]) if value is float else mini(value, int(def["max"]))
	return value

## writes every setting to the settings file.
static func save(path: String = "") -> void:
	var file := ConfigFile.new()
	# keep saved settings that nothing's defined yet this run so they don't get lost.
	var all := _file_values.duplicate()
	all.merge(_values, true)
	_file_values = all
	# controls nobody changed stay out of the file, so they follow the game's defaults when those change
	for key: String in _defs:
		if _defs[key]["kind"] == Kind.BINDING and all.get(key) == _defs[key]["default"]:
			all.erase(key)
	for key: String in all:
		var section := key.get_slice("/", 0)
		file.set_value(section, key.trim_prefix(section + "/"), all[key])
	var target := path if path != "" else get_path()
	var err := file.save(target)
	if err != OK:
		push_warning("OmniSettings: couldn't save '%s' (error %d)." % [target, err])

## loads and applies the settings the first time it's called, does nothing after that.
static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()

## true once the settings file's been read (see [method ensure_loaded]).
static func is_loaded() -> bool:
	return _loaded

## applies every setting to the game (volumes, window, text speed, your own apply functions).
static func apply_all() -> void:
	for key: String in _defs:
		_apply(key)

#endregion

#region Built-in settings

static func _define_builtins() -> void:
	define("audio/master", 1.0, {"page": "Audio", "label": "Master volume", "apply": _apply_bus.bind("Master")})
	define("audio/music", 0.8, {"page": "Audio", "label": "Music", "apply": _apply_bus.bind("Music")})
	define("audio/sfx", 0.8, {"page": "Audio", "label": "Sound effects", "apply": _apply_bus.bind("SFX")})
	var desktop := not (OS.has_feature("web") or OS.has_feature("mobile"))
	# phones always run fullscreen (see _apply_window_mode), so that's their default too
	define("display/window_mode", "fullscreen" if OS.has_feature("mobile") else "windowed", {
		"page": "Display", "label": "Window mode", "hidden": not desktop,
		"choices": [["Windowed", "windowed"], ["Fullscreen", "fullscreen"]],
		"apply": _apply_window_mode,
	})
	define("display/window_size", 0, {
		"page": "Display", "label": "Window size", "hidden": not desktop,
		"choices": _window_size_choices(),
		"apply": _apply_window_size,
	})
	define("display/vsync", true, {"page": "Display", "label": "VSync", "hidden": not desktop, "apply": _apply_vsync})
	# no page, so it's off the options screen until your game gives it one (most games only do one
	# way round). see _apply_orientation
	define("display/orientation", "landscape", {
		"label": "Screen orientation",
		"choices": [["Landscape", "landscape"], ["Portrait", "portrait"]],
		"apply": _apply_orientation,
	})
	define("gameplay/text_speed", 1.0, {
		"page": "Gameplay", "label": "Text speed",
		"choices": [["Slow", 0.5], ["Normal", 1.0], ["Fast", 2.0], ["Instant", 0.0]],
		"apply": func(v: float): OmniTextWindow.text_speed_scale = v,
	})

## a volume slider is a percent of the bus's own level: 100% plays it at the level you gave it in the
## Audio panel (your bus layout), 50% about 6 dB under that, 0% mutes it.
static func _apply_bus(value: float, bus_name: String) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return # the project doesn't have a bus with this name, the setting still saves though.
	AudioServer.set_bus_volume_db(index, get_bus_base_db(bus_name) + linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(index, value <= 0.001)

## the level a volume slider at 100% plays [param bus_name] at, in dB: what the bus was at before a
## slider first touched it, so the level from your bus layout (the Audio panel).
static func get_bus_base_db(bus_name: String) -> float:
	if not _bus_base_db.has(bus_name):
		var index := AudioServer.get_bus_index(bus_name)
		_bus_base_db[bus_name] = AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0
	return _bus_base_db[bus_name]

## changes the 100% level of [param bus_name] from code, and puts the volume slider's percent on top again.
static func set_bus_base_db(bus_name: String, db: float) -> void:
	_bus_base_db[bus_name] = db
	for key in _defs:
		var apply: Variant = _defs[key].get("apply")
		if apply is Callable and (apply as Callable).get_bound_arguments() == [bus_name]:
			_apply_bus(float(get_value(key)), bus_name)

static func _apply_window_mode(value: String) -> void:
	if not _can_change_window():
		return
	# a phone has no windows, only fullscreen, even if a save from a computer says windowed
	if OS.has_feature("mobile"):
		value = "fullscreen"
	if value == "fullscreen":
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var was_windowed := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED
	if not was_windowed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# coming out of fullscreen, or a window too big for the screen (its title bar ends up off the
	# top): size it from window_base_size and center it. a window that fits is left as it is.
	if not was_windowed or not _window_fits():
		_fit_window()

## catches the window going in or out of fullscreen some other way, like godot's own Alt+Enter
## (ui_toggle_fullscreen, new in 4.8), and puts that in display/window_mode and saves it, so the
## options screen shows it and the next start keeps it. the OmniMenus autoload calls it whenever the
## window changes size.
static func sync_window_mode() -> void:
	if not _loaded or not _defs.has("display/window_mode") or not _can_change_window() or OS.has_feature("mobile"):
		return
	var now := ""
	match DisplayServer.window_get_mode():
		DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			now = "fullscreen"
		DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_MAXIMIZED:
			now = "windowed"
		_:
			return # minimized, leave it
	if now == str(get_value("display/window_mode")):
		return
	# the window's already there, so no applying, just remember it
	_values["display/window_mode"] = now
	_tell_watchers("display/window_mode", now)
	save()

## the window's title bar and borders, a typical windows one when it can't tell yet (right after
## leaving fullscreen).
static func _window_decorations() -> Vector2i:
	var deco := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
	return deco if deco.y > 0 else Vector2i(16, 39)

static func _usable_rect() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())

static func _window_fits() -> bool:
	var usable := _usable_rect().size
	var whole := DisplayServer.window_get_size() + _window_decorations()
	return whole.x <= usable.x and whole.y <= usable.y

## picks the window size: 0 is "Fit screen", 1 is window_base_size, 2 twice that and so on. only
## does anything in windowed mode.
static func _apply_window_size(_scale: int) -> void:
	if _can_change_window() and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		_fit_window()

## the window size choices: "Fit screen", then every multiple of [member window_base_size] that
## fits the screen (up to 4 when there's no screen to ask, like headless).
static func _window_size_choices() -> Array:
	var choices: Array = [["Fit screen", 0]]
	var most := 4
	if DisplayServer.get_name() != "headless" and DisplayServer.get_screen_count() > 0:
		var room := _usable_rect().size - Vector2i(16, 39)
		most = fitted_window_size(room, _window_base()).x / maxi(1, _window_base().x)
	for n in range(1, maxi(1, most) + 1):
		var size := _window_base() * n
		choices.append(["%dx%d" % [size.x, size.y], n])
	return choices

## changes the base the windowed sizes are made from (640x360 unless you change it) and rebuilds the
## window size choices. call it from your own autoload, before the options screen opens.
static func set_window_base_size(size: Vector2i) -> void:
	window_base_size = size
	if _defs.has("display/window_size"):
		_defs["display/window_size"]["choices"] = _window_size_choices()
		if _loaded:
			_apply("display/window_size")

## the biggest whole-number multiple of [member window_base_size] that fits [param room].
static func fitted_window_size(room: Vector2i, base: Vector2i = window_base_size) -> Vector2i:
	if base.x <= 0 or base.y <= 0:
		return room
	return base * maxi(1, mini(room.x / base.x, room.y / base.y))

static func _fit_window() -> void:
	var usable := _usable_rect()
	var deco := _window_decorations()
	var room := usable.size - deco
	# the picked size, or the biggest that fits when it's "Fit screen" or too big for this screen
	var size := fitted_window_size(room, _window_base())
	var wanted := _window_base() * int(_values.get("display/window_size", 0))
	if wanted.x > 0 and wanted.x <= room.x and wanted.y <= room.y:
		size = wanted
	DisplayServer.window_set_size(size)
	# the position is the inside of the window, keep the title bar below the top of the screen
	var pos := usable.position + (usable.size - size) / 2
	pos.y = maxi(pos.y, usable.position.y + deco.y - deco.x / 2)
	DisplayServer.window_set_position(pos)

## true when [code]display/orientation[/code] is portrait.
static func is_portrait() -> bool:
	return str(_values.get("display/orientation", "landscape")) == "portrait"

## [member window_base_size], on its side in portrait.
static func _window_base() -> Vector2i:
	var long := maxi(window_base_size.x, window_base_size.y)
	var short := mini(window_base_size.x, window_base_size.y)
	return Vector2i(short, long) if is_portrait() else Vector2i(long, short)

## turns the game on its side: the game's size (Project Settings > Display > Window > Size, with a
## stretch mode on) goes tall, 640x360 to 360x640, anchored ui follows it by itself. a phone turns the
## screen (either way up, with the sensor), a computer makes the window tall.
static func _apply_orientation(value: String) -> void:
	var portrait := value == "portrait"
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var w := int(ProjectSettings.get_setting("display/window/size/viewport_width", 640))
		var h := int(ProjectSettings.get_setting("display/window/size/viewport_height", 360))
		var long := maxi(w, h)
		var short := mini(w, h)
		tree.root.content_scale_size = Vector2i(short, long) if portrait else Vector2i(long, short)
	if _defs.has("display/window_size"):
		_defs["display/window_size"]["choices"] = _window_size_choices()
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT if portrait else DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	elif _can_change_window() and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		_fit_window()

static func _apply_vsync(on: bool) -> void:
	if not _can_change_window():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)

## there's no window to change when running headless, and the editor's embedded game view handles its own.
static func _can_change_window() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return not Engine.is_embedded_in_editor()

#endregion

static func _apply(key: String) -> void:
	var def: Dictionary = _defs.get(key, {})
	var apply = def.get("apply")
	if not apply is Callable or not (apply as Callable).is_valid():
		return
	(apply as Callable).call(_values[key])

static func _next_order() -> int:
	_order += 1
	return _order
