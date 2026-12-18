@tool
extends Control
class_name OmniCharacterStage
## visual novel stage for [OmniDialogueBox]: full size character art standing on the left and right
## of the screen, behind the box.
##
## each side has 3 places, filled in the order people turn up. place 0 is at the outer edge, and
## each place after it stands a bit further in toward the middle and a bit darker, with the one before
## it covering part of it. everyone's drawn the same size, so nobody's height gets made up.
## up to 6 people on screen.
## the box makes one of these when [member OmniDialogueBox.portrait_style] is STAGE and copies its
## stage settings over, so you don't usually touch it yourself.

const SIDES: Array[String] = ["left", "right"]
const PLACES := 3

## off (the default): place 0 is at the outer edge and the places after it step in toward the
## middle. on turns that round: place 0 nearest the middle, the places after it stepping out.
var front_at_center := false
## whoever talks steps up to the front place of their side, swapping with whoever was there.
var speaker_to_front := false
## how tall the front place's art is, as a share of the screen's height.
var art_height := 0.85
## how far the innermost place's middle is from its side's edge, as a share of the screen's width.
var front_x := 0.34
## how far apart the places are, as a share of the screen's width. smaller overlaps more.
var spacing := 0.12
## each place after the first gets scaled by this again. 1 keeps everyone the same size.
var back_scale := 1.0
## each place further back gets multiplied by this again, so the back row looks further away.
var depth_modulate := Color(0.85, 0.85, 0.85, 1.0)
## multiplied into everyone who isn't talking.
var listener_modulate := Color(0.5, 0.5, 0.5, 1.0)
## mirrors the right side's art, so art drawn facing right faces the middle from both sides.
var flip_right := false
## how long stepping in, out and between places takes, in seconds. 0 snaps.
var move_time := 0.25
## how far someone slides in from (and out to), in pixels, toward their side's edge.
var slide_distance := 60.0
## art drawn bigger than its own size (pixel art blown up to stand on the screen) keeps sharp pixels
## instead of going blurry. big art drawn smaller stays smooth either way.
var sharp_pixels := true

## side -> 3 places, each null or {"name": String, "rect": TextureRect}.
var _places := {"left": [null, null, null], "right": [null, null, null]}
var _speaker := ""

func _init() -> void:
	name = "Stage"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout(true)

#region Who's where

## puts [param who] on stage with [param art], or changes their art if they're already up.
## [param side] ([code]"left"[/code] / [code]"right"[/code], empty keeps where they are, or for
## someone new the side with fewer people on it, left on a tie: the first two face each other and a
## third joins one of them) and [param place] (0 front to 2 back, -1 the front-most free one) move them. someone
## already in the place they want swaps over. a full side sends its back person off.
func enter(who: String, art: Texture2D, side := "", place := -1, instant := false) -> void:
	if who == "":
		return
	side = side.to_lower()
	var at := find(who)
	if not side in SIDES:
		side = at[0] if not at.is_empty() else ("right" if _count("right") < _count("left") else "left")
	var entry: Dictionary
	if at.is_empty():
		if art == null:
			return
		entry = {"name": who, "rect": _make_rect(art)}
	else:
		entry = _places[at[0]][at[1]]
		if art != null:
			entry["rect"].texture = art
		if at[0] == side and (place < 0 or place == at[1]):
			_layout(instant)
			return
		_places[at[0]][at[1]] = null
	if place < 0 or place >= PLACES:
		place = _first_free(side)
		if place < 0:
			place = PLACES - 1
	_put(side, place, entry, at)
	if at.is_empty():
		_slide_in(entry["rect"], side, place, instant)
	_layout(instant)

## takes [param who] off the stage.
func leave(who: String, instant := false) -> void:
	var at := find(who)
	if at.is_empty():
		return
	var entry: Dictionary = _places[at[0]][at[1]]
	_places[at[0]][at[1]] = null
	_slide_out(entry["rect"], at[0], instant)
	if _speaker == who:
		_speaker = ""
	_layout(instant)

## takes everyone off [param side]: [code]"left"[/code], [code]"right"[/code] or [code]"both"[/code].
func clear(side := "both", instant := false) -> void:
	for s in SIDES:
		if side != "both" and side != s:
			continue
		for p in PLACES:
			var entry = _places[s][p]
			if entry != null:
				_places[s][p] = null
				_slide_out(entry["rect"], s, instant)
	_layout(instant)

## lights up [param who] and dims everyone else. empty (narration, or someone with no art) dims
## everyone.
func set_speaker(who: String, instant := false) -> void:
	_speaker = who if has(who) else ""
	if speaker_to_front and _speaker != "":
		var at := find(_speaker)
		if at[1] != 0:
			var entry: Dictionary = _places[at[0]][at[1]]
			_places[at[0]][at[1]] = null
			_put(at[0], 0, entry, at)
	_layout(instant)

## true while [param who] is on stage.
func has(who: String) -> bool:
	return not find(who).is_empty()

## [code][side, place][/code] for [param who], or an empty array if they're not up.
func find(who: String) -> Array:
	for s in SIDES:
		for p in PLACES:
			var entry = _places[s][p]
			if entry != null and entry["name"] == who:
				return [s, p]
	return []

## the name standing in [param place] on [param side], or empty.
func who_at(side: String, place: int) -> String:
	var entry = _places.get(side, [null, null, null])[place] if place >= 0 and place < PLACES else null
	return "" if entry == null else str(entry["name"])

## the art [param who] stands in, or null.
func art_of(who: String) -> TextureRect:
	var at := find(who)
	return null if at.is_empty() else _places[at[0]][at[1]]["rect"]

## everyone on stage.
func names() -> PackedStringArray:
	var out := PackedStringArray()
	for s in SIDES:
		for p in PLACES:
			if _places[s][p] != null:
				out.append(_places[s][p]["name"])
	return out

## who's talking right now, or empty.
func speaker() -> String:
	return _speaker

#endregion

#region Inside

## sets [param entry] in [param side]'s [param place]. whoever was there moves to [param old]
## (where [param entry] came from) if that's free, else the front-most free place on [param side],
## else they leave.
func _put(side: String, place: int, entry: Dictionary, old: Array) -> void:
	var bumped = _places[side][place]
	_places[side][place] = entry
	if bumped == null:
		return
	if not old.is_empty() and _places[old[0]][old[1]] == null:
		_places[old[0]][old[1]] = bumped
		return
	var free := _first_free(side)
	if free >= 0:
		_places[side][free] = bumped
	else:
		_slide_out(bumped["rect"], side, false)

## how many people are on [param side].
func _count(side: String) -> int:
	return _places[side].filter(func(e): return e != null).size()

func _first_free(side: String) -> int:
	for p in PLACES:
		if _places[side][p] == null:
			return p
	return -1

func _make_rect(art: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = art
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(r)
	return r

## where the middle of [param place] on [param side] is, as a share of the screen's width from the left.
func _place_x(side: String, place: int) -> float:
	# front at center: the front is front_x in and each place back steps out toward the edge.
	# front at edge: the same three spots, the other way round.
	var from_edge := front_x - place * spacing if front_at_center else front_x - (PLACES - 1 - place) * spacing
	return from_edge if side == "left" else 1.0 - from_edge

func _target_rect(r: TextureRect, side: String, place: int) -> Rect2:
	var h := size.y * art_height * pow(back_scale, place)
	var tex_size := r.texture.get_size() if r.texture != null else Vector2(1, 2)
	var w := h * tex_size.x / maxf(tex_size.y, 1.0)
	var x := size.x * _place_x(side, place)
	# never past the screen's edge: when the outermost place's art (drawn this wide) would stick out,
	# the whole side moves in by that much, so the places keep their steps
	var outer := 0 if not front_at_center else PLACES - 1
	var outer_w := w * pow(back_scale, outer - place)
	var outer_x := size.x * _place_x(side, outer)
	var room := outer_x if side == "left" else size.x - outer_x
	var nudge := maxf(outer_w * 0.5 - room, 0.0)
	x += nudge if side == "left" else -nudge
	var left := clampf(x - w * 0.5, 0.0, maxf(size.x - w, 0.0))
	return Rect2(Vector2(left, size.y - h), Vector2(w, h))

## puts everyone back in place straight away, after its settings change.
func relayout() -> void:
	_layout(true)

func _tint(who: String, place: int) -> Color:
	var c := Color.WHITE
	for i in place:
		c *= depth_modulate
	if who != _speaker:
		c *= listener_modulate
	c.a = 1.0
	return c

## moves everyone to their place, later places drawn first so earlier ones cover them, and whoever's
## talking drawn over everyone, so they're never hidden behind someone (they keep their place).
func _layout(instant: bool) -> void:
	for p in range(PLACES - 1, -1, -1):
		for s in SIDES:
			var entry = _places[s][p]
			if entry == null:
				continue
			var r: TextureRect = entry["rect"]
			move_child(r, -1)
			r.flip_h = flip_right and s == "right"
			var target := _target_rect(r, s, p)
			var tint := _tint(entry["name"], p)
			var enlarged := r.texture != null and target.size.y > r.texture.get_height()
			r.texture_filter = TEXTURE_FILTER_NEAREST if sharp_pixels and enlarged else TEXTURE_FILTER_PARENT_NODE
			if size == Vector2.ZERO:
				continue
			var snap := instant or move_time <= 0.0 or not r.is_inside_tree()
			var t := _restart_tween(r, not snap)
			if snap:
				r.modulate.a = 1.0
				r.position = target.position
				r.size = target.size
				r.self_modulate = tint
				continue
			t.tween_property(r, "position", target.position, move_time)
			t.tween_property(r, "size", target.size, move_time)
			t.tween_property(r, "self_modulate", tint, move_time)
			t.tween_property(r, "modulate:a", 1.0, move_time)
	var talking := art_of(_speaker) if _speaker != "" else null
	if talking != null:
		move_child(talking, -1)

func _slide_in(r: TextureRect, side: String, place: int, instant: bool) -> void:
	if instant or move_time <= 0.0 or size == Vector2.ZERO:
		r.modulate.a = 1.0
		return
	var target := _target_rect(r, side, place)
	r.size = target.size
	r.position = target.position + Vector2(-slide_distance if side == "left" else slide_distance, 0.0)
	r.self_modulate = _tint("", place)
	r.modulate.a = 0.0

func _slide_out(r: TextureRect, side: String, instant: bool) -> void:
	if instant or move_time <= 0.0 or not is_inside_tree():
		r.queue_free()
		return
	var t := _restart_tween(r)
	t.tween_property(r, "position:x", r.position.x + (-slide_distance if side == "left" else slide_distance), move_time)
	t.tween_property(r, "modulate:a", 0.0, move_time)
	t.chain().tween_callback(r.queue_free)

## stops [param r]'s running move, and starts a new one if [param make].
func _restart_tween(r: TextureRect, make := true) -> Tween:
	var old: Tween = r.get_meta("stage_tween") if r.has_meta("stage_tween") else null
	if old != null and old.is_valid():
		old.kill()
	if not make or not r.is_inside_tree():
		return null
	var t := r.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	r.set_meta("stage_tween", t)
	return t

#endregion
