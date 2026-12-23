@tool
@icon("res://addons/omni_button/prebuilt/dialog/core/icons/toast.svg")
extends OmniOverlay
class_name OmniToast
## short messages near the top of the screen that go away on their own.
##
## toasts never take focus or react to cancel, so a popup that's open at the same time keeps working. a few can show at once, newest at the bottom. each toast is an [code]OmniButton[/code] made from [member item_scene]. its panel comes from the look's [code]OmniDialogToast[/code] style, long text wraps and shrinks to fit, and clicking it gets rid of it.
## [codeblock]
## $Toast.toast("Game saved")
## $Toast.toast("Achievement unlocked", 4.0, true) # also pops up as a desktop notification
## [/codeblock]

## a desktop notification sent by a toast (or [method desktop_toast]) got clicked.
signal desktop_clicked(text: String)

@export_group("Toasts")
## seconds a toast stays up when you don't give it a duration.
@export_range(0.1, 30.0, 0.1, "suffix:s") var default_duration: float = 2.0
## the oldest toasts get removed when more than this many are showing.
@export_range(1, 20) var max_visible: int = 4
## seconds each toast takes to fade in and out.
@export_range(0.0, 2.0, 0.01, "suffix:s") var fade_time: float = 0.2
## how see-through each toast is, text and all: 1 is solid, lower lets the screen show through, so a
## pile of them doesn't hide everything behind.
@export_range(0.1, 1.0, 0.05) var opacity: float = 1.0:
	set(v):
		opacity = v
		for item in _items:
			if is_instance_valid(item):
				item.modulate.a = v
## clicking or tapping a toast gets rid of it. off lets clicks go through toasts to the game.
@export var dismiss_on_click: bool = true
## the scene each toast gets made from ([code]parts/omni_toast_item.tscn[/code]). edit it, or point this at your own, to restyle or resize toasts.
@export var item_scene: PackedScene = preload("res://addons/omni_button/prebuilt/dialog/parts/omni_toast_item.tscn"):
	set(v):
		if v != item_scene:
			_drop_spares()
		item_scene = v
## on a tall screen (a phone held upright), each toast's text times this, for bigger text there: the
## look's body text size times this (the toast's own size times this when the look doesn't set one).
## the toast gets that much wider too, as far as the screen goes, and taller when its text wraps.
## keep it a whole number for a pixel font, or its pixels come out uneven sizes.
@export_range(1.0, 3.0, 0.25) var tall_text_scale: float = 1.0

@export_group("Desktop")
## every toast also pops up as a desktop notification (the system's own, outside the game window).
## off, only the toasts you ask for do (the [code]desktop[/code] argument of [method toast]), so
## save the desktop for the big stuff like achievements. only windows has these for now; elsewhere
## it's just the in-game toast, see [method desktop_supported].
@export var send_desktop: bool = false
## the desktop notification's title. empty uses the game's name (application/config/name).
@export var desktop_title: String = ""
## the picture on desktop notifications, square and at most 512 pixels a side. empty shows none.
@export var desktop_image: Texture2D

## the [VBoxContainer] toasts get added to.
@onready var toast_list: VBoxContainer = %Toasts

var _items: Array[Control] = []
## gone toasts kept hidden for the next ones, since making a button takes a phone a good part of a frame.
var _spares: Array[Control] = []

## same as [method toast].
func show_toast(text: String, duration: float = -1.0, desktop: bool = false) -> void:
	if Engine.is_editor_hint():
		return
	if desktop or send_desktop:
		desktop_toast(text)
	var item := _take_item()
	var turn := int(item.get_meta(TURN, 0)) + 1
	item.set_meta(TURN, turn)
	item.set("text", text)
	var t := get_dialog_theme()
	if t != null:
		t.style_text(item)
	_scale_item(item, t)
	# a screen reader reads new toasts out when they show up, without moving focus to them.
	toast_list.accessibility_live = AccessibilityServer.LIVE_POLITE
	if item.get_parent() == null:
		toast_list.add_child(item)
		if item.has_signal("pressed"):
			item.connect("pressed", _on_item_pressed.bind(item))
	else:
		toast_list.move_child(item, -1)
		item.show()
	if not dismiss_on_click or not item.has_signal("pressed"):
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_items.append(item)
	while _items.size() > max_visible:
		_remove(_items[0], false)
	if not is_open():
		open()
	item.modulate.a = opacity
	if fade_time > 0.0:
		item.modulate.a = 0.0
		create_tween().tween_property(item, "modulate:a", opacity, fade_time)
	var wait := default_duration if duration < 0.0 else duration
	await get_tree().create_timer(wait, true, false, true).timeout
	# it might be showing another toast by now
	if is_instance_valid(item) and _items.has(item) and int(item.get_meta(TURN, 0)) == turn:
		await _remove(item, true)

const TURN := &"toast_turn"
const FRESH := &"toast_fresh"
## what a toast changes on its item, put back before the next one uses it.
const CHANGED := ["min_font_size", "max_font_size", "custom_minimum_size", "mouse_filter"]

## a toast item: a spare one as it was when it was new, or a new one.
func _take_item() -> Control:
	while not _spares.is_empty():
		var old: Control = _spares.pop_back()
		if is_instance_valid(old):
			var fresh: Dictionary = old.get_meta(FRESH, {})
			for key in fresh:
				old.set(key, fresh[key])
			return old
	var item: Control = item_scene.instantiate()
	var now := {}
	for key in CHANGED:
		if key in item:
			now[key] = item.get(key)
	item.set_meta(FRESH, now)
	return item

func _drop_spares() -> void:
	for item in _spares:
		if is_instance_valid(item):
			item.queue_free()
	_spares.clear()

## shows [param text] for [param duration] seconds (negative uses [member default_duration]). only await it if you want to wait until it's gone. pausing and [member Engine.time_scale] don't affect it.
## [param desktop] also sends it as a desktop notification (always on with [member send_desktop]).
func toast(text: String, duration: float = -1.0, desktop: bool = false) -> void:
	await show_toast(text, duration, desktop)

## true when this platform can show desktop notifications (windows, in godot 4.8).
static func desktop_supported() -> bool:
	return OS.has_feature("windows") and DisplayServer.get_name() != "headless"

## sends only a desktop notification, no in-game toast. [param title] empty uses [member desktop_title].
## returns its id (for [method DisplayServer.hide_toast_notification]), or -1 when it couldn't be sent.
func desktop_toast(text: String, title: String = "") -> int:
	if Engine.is_editor_hint() or not desktop_supported():
		return DisplayServer.INVALID_NOTIFICATION_ID
	if title.is_empty():
		title = desktop_title
	if title.is_empty():
		title = str(ProjectSettings.get_setting("application/config/name", ""))
	# the desktop shows plain text, so take the bbcode off
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(text, "", true)
	return DisplayServer.send_toast_notification(title, plain, desktop_image, _on_desktop_status.bind(text))

func _on_desktop_status(_id: int, status: DisplayServer.NotificationStatus, text: String) -> void:
	# this can come from outside the main thread
	if status == DisplayServer.NOTIFICATION_ACTIVATED:
		desktop_clicked.emit.call_deferred(text)

## returns how many toasts are showing.
func count() -> int:
	return _items.size()

## gets rid of every toast at once.
func clear() -> void:
	for item in _items.duplicate():
		_remove(item, false)

## space kept free at each side of a toast made wider by [member tall_text_scale].
const TALL_MARGIN := 24.0

## [param item] tall enough for its text once it wraps, and on a tall screen its text and size times
## [member tall_text_scale] (the look's [method OmniDialogTheme.wide_text_scale] on a wide one): as wide as the screen leaves.
func _scale_item(item: Control, t: OmniDialogTheme) -> void:
	var room := get_room()
	if not item is OmniButton:
		return
	var bigger := tall_text_scale if room.y > room.x else (t.wide_text_scale() if t != null else 1.0)
	var b := item as OmniButton
	if bigger != 1.0 and t != null and t.body_font_size > 0:
		b.max_font_size = roundi(t.body_font_size * bigger)
		b.min_font_size = mini(b.min_font_size, b.max_font_size)
	else:
		b.min_font_size = roundi(b.min_font_size * bigger)
		b.max_font_size = roundi(b.max_font_size * bigger)
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, minf(b.custom_minimum_size.x * bigger, room.x - TALL_MARGIN * 2.0))
	var font: Font = b.label_font if b.label_font != null else b.get_theme_default_font()
	# too long for one line on a wide screen: down to the look's body size, before it wraps
	if bigger == 1.0 and t != null and t.body_font_size > 0 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.max_font_size).x > b.custom_minimum_size.x - b.label_padding.x * 2.0:
		b.max_font_size = mini(b.max_font_size, t.body_font_size)
		b.min_font_size = mini(b.min_font_size, b.max_font_size)
	var text := font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, b.custom_minimum_size.x - b.label_padding.x * 2.0, b.max_font_size)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y * bigger, ceilf(text.y + b.label_padding.y * 2.0))

func _on_dialog_theme(t: OmniDialogTheme) -> void:
	for item in _items:
		if is_instance_valid(item):
			t.style_text(item)

func _on_item_pressed(item: Control) -> void:
	if _items.has(item):
		_remove(item, true)

func _remove(item: Control, fade: bool) -> void:
	_items.erase(item)
	if fade and fade_time > 0.0 and is_instance_valid(item):
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween()
		tw.tween_property(item, "modulate:a", 0.0, fade_time)
		await tw.finished
	if is_instance_valid(item):
		if _spares.size() < max_visible:
			item.hide()
			_spares.append(item)
		else:
			item.queue_free()
	if _items.is_empty() and is_open():
		close()
