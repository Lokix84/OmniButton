class_name OmniStyles
extends RefCounted
## switches a game's whole UI between styles ([OmniStyleSet]) while it runs: every window, menu,
## theme and piece that's open, everything that loads after, and the tooltips.
##
## scenes are made with one set's pieces, the [member base] set. as each node joins the tree, any
## of the base set's pieces it holds (a menu's [code]dialog_theme[/code], a control's
## [code]theme[/code]) get swapped for the current set's, and [method use] swaps them on everything
## that's already there. so a scene is only ever made once, with the base style.
## [codeblock]
## # once, at startup (an autoload of yours): the base set, and the folder the sets are in by name
## OmniStyles.start(load("res://styles/Original.tres"), "res://styles/")
## OmniStyles.use("Retro")   # res://styles/Retro.tres, or pass an OmniStyleSet
## [/codeblock]
## code that builds its own UI reads [method current] and hears switches with [method watch].
## a setting can switch it: [code]"apply": "styles:"[/code] in a settings file (see OmniSettings).

## the set scenes are made with. its pieces get swapped for [method current]'s.
static var base: OmniStyleSet
## where [method use] finds a set by name: [code]folder + name + ".tres"[/code].
static var folder := ""
## which node properties hold which of a set's pieces: [code]{property: [piece, ...]}[/code]. add
## your own set's pieces here (or give them to [method start]), like
## [code]{&"panel_style_box": [&"hud_plate"]}[/code].
static var slots := {&"dialog_theme": [&"dialog_look", &"menu_look"], &"theme": [&"controls_theme"]}
## gives tooltips the current set's dialog look ([method OmniDialogTheme.style_tooltips]) on every switch.
static var style_tooltips := true

static var _current: OmniStyleSet
static var _current_name := ""
## a name asked for before [method start], used once it's called.
static var _pending := ""
static var _watchers: Array[Callable] = []


## sets it up: [param base_set] is the set scenes are made with, [param sets_folder] where
## [method use] finds sets by name, and [param extra_slots] your own set's pieces (added to
## [member slots]). from then on every node that joins the tree gets the current set's pieces.
static func start(base_set: OmniStyleSet, sets_folder := "", extra_slots := {}) -> void:
	base = base_set
	folder = sets_folder
	slots.merge(extra_slots, true)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.node_added.is_connected(restyle):
		tree.node_added.connect(restyle)
	if _current == null:
		_current = base
	if not _pending.is_empty():
		var wanted := _pending
		_pending = ""
		use(wanted)


## the set the game is using (the base one until something else is used).
static func current() -> OmniStyleSet:
	return _current if _current != null else base


## the name the current set was picked by ("" when it was given as a set, or it's the base).
static func current_name() -> String:
	return _current_name


## switches to [param style], a set or its name in [member folder], and restyles everything that's
## open. gives back false if it's already on or can't be found (then it stays on the one it had).
## everything gets restyled either way.
static func use(style: Variant) -> bool:
	var set_: OmniStyleSet = style if style is OmniStyleSet else null
	var set_name := ""
	if set_ == null:
		set_name = str(style)
		if base == null:
			# a setting applied before start(): wait for it
			_pending = set_name
			return false
		var path := folder.path_join(set_name + ".tres")
		set_ = load(path) as OmniStyleSet if ResourceLoader.exists(path) else null
		if set_ == null:
			push_error("OmniStyles: no style set at '%s'." % path)
	var changed := set_ != null and set_ != _current
	if changed:
		_current = set_
		_current_name = set_name
	if style_tooltips and current() != null and current().dialog_look != null:
		current().dialog_look.style_tooltips()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		restyle_tree(tree.root)
	if changed:
		for w in _watchers.duplicate():
			if w.is_valid():
				w.call(_current)
			else:
				_watchers.erase(w)
	return changed


## calls [param callback] with the new set whenever [method use] switches to another one.
static func watch(callback: Callable) -> void:
	if not _watchers.has(callback):
		_watchers.append(callback)


static func unwatch(callback: Callable) -> void:
	_watchers.erase(callback)


## puts the current set's pieces on [param node] and everything under it.
static func restyle_tree(node: Node) -> void:
	restyle(node)
	for child in node.get_children():
		restyle_tree(child)


## puts the current set's pieces on [param node]. which piece is in each of its slots is worked
## out the first time (from the base set, or the current one for a piece code put there) and kept
## on the node, so switching back and forth keeps working.
static func restyle(node: Node) -> void:
	if not (node is Control or node is CanvasLayer) or current() == null:
		return
	for prop: StringName in slots:
		if not prop in node:
			continue
		var meta := StringName("omni_style_piece_" + prop)
		var piece := StringName(node.get_meta(meta, &""))
		if piece.is_empty():
			piece = _piece_in(node, prop)
			if piece.is_empty():
				continue
			node.set_meta(meta, piece)
		var want: Variant = current().get(piece)
		if want == null or node.get(prop) == want:
			continue
		node.set(prop, want)
		if prop == &"dialog_theme" and node.is_node_ready():
			# an open stylized menu: its bands and items too
			for child in node.get_children():
				if child is OmniMenuStylizer:
					child.apply_look()
			# the options screen sizes its rows to the look, so it makes them over
			if node is OmniOptionsMenu:
				node.call_deferred("rebuild")


## the piece [param node] has in [param prop], or &"" if it isn't one.
static func _piece_in(node: Node, prop: StringName) -> StringName:
	var value: Variant = node.get(prop)
	if value == null:
		return &""
	for set_: OmniStyleSet in [base, current()]:
		if set_ == null:
			continue
		for piece: StringName in slots[prop]:
			if value == set_.get(piece):
				return piece
	return &""
