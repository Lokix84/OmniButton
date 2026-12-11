@tool
extends RefCounted
class_name OmniButtonAccessibility
## screen reader support (godot's AccessKit). the button tells the screen reader what it is (a button,
## a toggle, or just text), what it's called, whether it's on or disabled, and lets the screen reader
## press it. static, every function takes the button as the first argument (_o).

## fills in the button's accessibility element. runs on NOTIFICATION_ACCESSIBILITY_UPDATE, after godot's
## own Control part (which already sets accessibility_name, the description and the tooltip).
static func update(_o: OmniButton) -> void:
	var ae := _o.get_accessibility_element()
	if not ae.is_valid():
		return
	var role := role_for(_o)
	if role == AccessibilityServer.ROLE_CONTAINER:
		# just text (a dialog line, a toast): the label under it reads itself out, a name here would read it twice.
		return
	AccessibilityServer.update_set_role(ae, role)
	if _o.accessibility_name.is_empty():
		var name := name_for(_o)
		if not name.is_empty():
			AccessibilityServer.update_set_name(ae, name)
	if role == AccessibilityServer.ROLE_CHECK_BUTTON:
		AccessibilityServer.update_set_checked(ae, _o.is_toggled)
	if _o.disabled:
		AccessibilityServer.update_set_flag(ae, AccessibilityServer.FLAG_DISABLED, true)
	AccessibilityServer.update_add_action(ae, AccessibilityServer.ACTION_CLICK, click.bind(_o))

## what the screen reader calls it: a toggle button when it flips on and off, a button when it does
## something when pressed, and a plain container (letting the label speak) when it's only there to show text.
static func role_for(_o: OmniButton) -> AccessibilityServer.AccessibilityRole:
	if is_toggle(_o):
		return AccessibilityServer.ROLE_CHECK_BUTTON
	if _o.enable_pressed_actions or _o.enable_released_actions or _o.enable_hold_actions or _o.cancel_button:
		return AccessibilityServer.ROLE_BUTTON
	return AccessibilityServer.ROLE_CONTAINER

static func is_toggle(_o: OmniButton) -> bool:
	return _o.interaction_mode != _o.InteractionMode.MOMENTARY or _o.enable_toggle_actions

## what gets read out when accessibility_name is empty: the text without its bbcode (the whole line, even
## mid typewriter), or the tooltip for a button that's only an icon.
static func name_for(_o: OmniButton) -> String:
	var t := _o.text
	if _o._tw_active and _o._typewriter != null:
		t = _o._typewriter.full_text
	t = OmniButtonText.strip_bbcode(_o, t).strip_edges()
	if t.is_empty():
		t = _o.tooltip_text.strip_edges()
	return t

## the screen reader's press: does what a tap does, press then release, toggle and cooldown included.
## a disabled or cooling down button ignores it. [param _data] is whatever the screen reader sends along.
static func click(_data: Variant, _o: OmniButton) -> void:
	if not is_instance_valid(_o) or _o.disabled or not _o.is_visible_in_tree():
		return
	if _o.finish_typewriter_on_press and _o._tw_active:
		_o.skip_typewriter()
		return
	if _o._follow_mode != _o.FollowMode.NONE or _o._is_pressed:
		return
	if _o._cooldown_trigger != _o.CooldownTrigger.NONE and _o._cooldown_active:
		return
	OmniButtonInput._count_press(_o, "screen reader")
	OmniButtonInput._emit_released(_o, "screen reader", true)
	if _o.interaction_mode == _o.InteractionMode.TOGGLE_ON_RELEASE:
		OmniButtonInput._toggle_and_emit(_o, "screen reader")
	if _o._cooldown_trigger == _o.CooldownTrigger.ON_RELEASE or _o._cooldown_trigger == _o.CooldownTrigger.ON_PRESS_AND_RELEASE:
		OmniButtonTiming.start_cooldown(_o)
	_o._invalidate_state_visuals()
