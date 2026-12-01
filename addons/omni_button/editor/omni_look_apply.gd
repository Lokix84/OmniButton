@tool
class_name OmniLookApply
extends RefCounted
## sets the look ([member OmniOverlay.dialog_theme]) on the windows and menus in your own scenes in
## one go. each scene keeps its own look slot, this just rewrites them for you. used by
## [b]Project > Tools > OmniButton - Apply Look[/b], but works from code too:
## [codeblock]
## var found := OmniLookApply.find("res://ui/")
## var result := OmniLookApply.apply(found.filter(func(f): return f.own), "res://ui/my_look.tres")
## print(result.message)
## [/codeblock]
## it edits the scene files as text and only touches the [code]dialog_theme[/code] lines (and the
## look's ext_resource line), so nothing else in your scenes changes.

const LOOK_MARK := 'script_class="OmniDialogTheme"'

## every look file you can pick: the prebuilt ones, then the ones in your project.
static func find_looks(folder: String = "res://") -> PackedStringArray:
	var out: PackedStringArray = []
	for key in OmniSceneCopy.LOOKS:
		out.append(OmniSceneCopy.LOOKS[key][1])
	for path in _files(folder, "tres"):
		if not out.has(path) and _is_look(path):
			out.append(path)
	return out

## every window or menu in the scenes under [param folder] (addons/ left out) you can set a look
## on: {scene, node, look, own}. [code]node[/code] is its path in the scene ("." for the root),
## [code]look[/code] the file it uses now ("" when it falls back to the project look) and
## [code]own[/code] is true when this scene sets it (not its base scene).
static func find(folder: String = "res://") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for path in _files(folder, "tscn"):
		# fresh from the file, a cached copy would still show the look from before an apply
		var scene := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if scene == null:
			continue
		var root := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		if root == null:
			continue
		var lines := _read_lines(path)
		var blocks := _blocks(lines)
		var nodes: Array[Node] = [root]
		nodes.append_array(root.find_children("*", "", true, false))
		for node in nodes:
			if not node is OmniOverlay:
				continue
			var node_path := str(root.get_path_to(node))
			if not blocks.has(node_path):
				continue # deep inside an instance, set it in that instance's own scene
			var look: Resource = node.dialog_theme
			out.append({
				"scene": path,
				"node": node_path,
				"look": look.resource_path if look != null else "",
				"own": _property_line(lines, blocks[node_path], "dialog_theme") >= 0,
			})
		root.free()
	return out

## sets [param look_path] as the look of every {scene, node} in [param targets] (from [method find]).
## an empty [param look_path] removes their look so they use the project look again.
## returns {error, changed, message}.
static func apply(targets: Array, look_path: String) -> Dictionary:
	if look_path != "" and not (ResourceLoader.exists(look_path) and load(look_path) is OmniDialogTheme):
		return {"error": ERR_INVALID_PARAMETER, "changed": PackedStringArray(), "message": "%s isn't a look (OmniDialogTheme)." % look_path}
	var by_scene := {}
	for t in targets:
		if not by_scene.has(t.scene):
			by_scene[t.scene] = []
		by_scene[t.scene].append(t.node)
	var changed: PackedStringArray = []
	var report: PackedStringArray = []
	var error := OK
	for scene in by_scene:
		var result := _apply_scene(scene, by_scene[scene], look_path)
		changed.append_array(result.changed)
		if result.error != OK:
			error = result.error
			report.append("couldn't change %s: %s" % [scene, result.message])
	var what := look_path.get_file() if look_path != "" else "the project look"
	report.insert(0, "set %s on %d window(s) and menu(s) in %d scene(s)." % [what, changed.size(), by_scene.size()])
	return {"error": error, "changed": changed, "message": "\n".join(report)}

static func _apply_scene(scene: String, nodes: Array, look_path: String) -> Dictionary:
	var lines := _read_lines(scene)
	if lines.size() < 2:
		return {"error": ERR_CANT_OPEN, "changed": PackedStringArray(), "message": "couldn't read it."}
	var look_id := ""
	if look_path != "":
		look_id = _ext_id(lines, look_path)
		if look_id == "":
			look_id = _add_ext(lines, look_path)
	var old_ids := {}
	var changed: PackedStringArray = []
	var id_re := RegEx.create_from_string('ExtResource\\("([^"]+)"\\)')
	for node in nodes:
		var blocks := _blocks(lines) # again each time, lines move around
		if not blocks.has(node):
			continue
		var block: Vector2i = blocks[node]
		var at := _property_line(lines, block, "dialog_theme")
		if at >= 0:
			var m := id_re.search(lines[at])
			if m != null:
				old_ids[m.get_string(1)] = true
			if look_id == "":
				lines.remove_at(at)
			else:
				lines[at] = 'dialog_theme = ExtResource("%s")' % look_id
		elif look_id != "":
			var insert := block.y
			while insert > block.x + 1 and str(lines[insert - 1]).strip_edges() == "":
				insert -= 1
			lines.insert(insert, 'dialog_theme = ExtResource("%s")' % look_id)
		else:
			continue
		changed.append("%s:%s" % [scene, node])
	# the old look's ext_resource goes once nothing uses it
	for id in old_ids:
		if id != look_id and not _joined(lines).contains('ExtResource("%s")' % id):
			for i in lines.size():
				if str(lines[i]).begins_with("[ext_resource") and str(lines[i]).contains(' id="%s"' % id):
					lines.remove_at(i)
					break
	var f := FileAccess.open(scene, FileAccess.WRITE)
	if f == null:
		return {"error": FileAccess.get_open_error(), "changed": PackedStringArray(), "message": "couldn't write it."}
	f.store_string(_joined(lines))
	f.close()
	return {"error": OK, "changed": changed, "message": ""}

static func _read_lines(path: String) -> Array:
	return Array(FileAccess.get_file_as_string(path).split("\n"))

static func _joined(lines: Array) -> String:
	return "\n".join(PackedStringArray(lines))

## node path in the scene -> Vector2i(header line, line after the block) for every [node] block.
static func _blocks(lines: Array) -> Dictionary:
	var out := {}
	var current := ""
	var start := -1
	var header := RegEx.create_from_string("^\\[[a-z_]+[ \\]]")
	for i in lines.size() + 1:
		if i < lines.size() and header.search(lines[i]) == null:
			continue
		if start >= 0:
			out[current] = Vector2i(start, i)
			start = -1
		if i < lines.size() and str(lines[i]).begins_with("[node "):
			current = _node_path(lines[i])
			start = i
	return out

## [node name="B" parent="A"] -> "A/B", the root -> ".".
static func _node_path(header: String) -> String:
	if not header.contains(' parent="'):
		return "."
	var name := _attr(header, "name")
	var parent := _attr(header, "parent")
	return name if parent == "." else parent + "/" + name

static func _attr(line: String, attr: String) -> String:
	var m := RegEx.create_from_string(' %s="([^"]*)"' % attr).search(line)
	return m.get_string(1) if m != null else ""

## the line in [param block] that sets [param property], -1 when it isn't set there.
static func _property_line(lines: Array, block: Vector2i, property: String) -> int:
	for i in range(block.x + 1, block.y):
		if str(lines[i]).begins_with(property + " = "):
			return i
	return -1

## the id of the ext_resource that loads [param path], "" when there isn't one.
static func _ext_id(lines: Array, path: String) -> String:
	for line in lines:
		if str(line).begins_with("[ext_resource") and str(line).contains(' path="%s"' % path):
			return _attr(line, "id")
	return ""

## adds an ext_resource line for the look after the others and returns its id.
static func _add_ext(lines: Array, path: String) -> String:
	var text := _joined(lines)
	var id := "omni_look"
	var n := 1
	while text.contains(' id="%s"' % id):
		n += 1
		id = "omni_look_%d" % n
	var uid := ResourceLoader.get_resource_uid(path)
	var uid_text := ' uid="%s"' % ResourceUID.id_to_text(uid) if uid != ResourceUID.INVALID_ID else ""
	var entry := '[ext_resource type="Resource"%s path="%s" id="%s"]' % [uid_text, path, id]
	var last := -1
	for i in lines.size():
		if str(lines[i]).begins_with("[ext_resource"):
			last = i
	if last >= 0:
		lines.insert(last + 1, entry)
	else:
		lines.insert(1, "")
		lines.insert(2, entry)
	# old files count their resources in the header
	var steps := RegEx.create_from_string("load_steps=(\\d+)").search(lines[0])
	if steps != null:
		lines[0] = str(lines[0]).replace(steps.get_string(), "load_steps=%d" % (int(steps.get_string(1)) + 1))
	return id

static func _is_look(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_line().contains(LOOK_MARK)

## every file with [param extension] under [param folder], leaving out addons/ and hidden folders.
static func _files(folder: String, extension: String) -> PackedStringArray:
	var out: PackedStringArray = []
	folder = folder.strip_edges().trim_suffix("/") + "/"
	if folder.begins_with("res://addons/") or folder.begins_with("res://."):
		return out
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	for sub in dir.get_directories():
		if not sub.begins_with(".") and folder + sub != "res://addons":
			out.append_array(_files(folder + sub, extension))
	for file in dir.get_files():
		if file.get_extension() == extension:
			out.append(folder + file)
	return out
