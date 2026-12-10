extends Node
## Seamless Automatic Input Device Manager: Keyboard + Mouse, PlayStation (PS5 DualSense / PS4 DualShock) & Xbox (One / Series X|S).
## Decouples visual `current_mode` (button prompt style) from `aim_source` ("mouse" vs "gamepad") so locking PlayStation/Xbox prompts
## NEVER breaks Mouse+Keyboard aiming, and moving the Mouse or Right Stick always lets you walk one way and aim another!

var current_mode: String = "keyboard" # Visual prompt style: "keyboard" | "ps5" | "xbox"
var aim_source: String = "mouse"      # Active aiming device: "mouse" | "gamepad" (NEVER locked by prompt override!)
var active_joy_device: int = -1
var _manual_override: String = ""     # Optional manual prompt lock ("", "keyboard", "ps5", "xbox")
var _poll_accum: float = 0.0
var _ui_nav_dir: Vector2i = Vector2i.ZERO
var _ui_nav_repeat_timer: float = 0.0
var _prev_ui_accept: bool = false
var _prev_ui_cancel: bool = false
var _prev_ui_l1: bool = false
var _prev_ui_r1: bool = false
var _last_accept_msec: int = 0


func _ready() -> void:
	_ensure_gamepad_actions()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		active_joy_device = pads[0]
		if _manual_override.is_empty():
			_set_mode(_detect_pad_brand(active_joy_device))


func _process(delta: float) -> void:
	# Periodically verify connected joypads (important for Web HTML5 Gamepad API where browsers only expose pads after a button press!)
	_poll_accum += delta
	if _poll_accum >= 0.25:
		_poll_accum = 0.0
		var pads := Input.get_connected_joypads()
		if not pads.is_empty() and (active_joy_device < 0 or not (active_joy_device in pads)):
			active_joy_device = pads[0]
			if _manual_override.is_empty():
				_set_mode(_detect_pad_brand(active_joy_device))

	_poll_gamepad_ui_navigation(delta)


func _poll_gamepad_ui_navigation(delta: float) -> void:
	var modal_root := UITheme.get_active_modal_root()
	if modal_root == null:
		_ui_nav_dir = Vector2i.ZERO
		_ui_nav_repeat_timer = 0.0
		_prev_ui_accept = is_any_joy_button_pressed(JOY_BUTTON_A)
		_prev_ui_cancel = is_any_joy_button_pressed(JOY_BUTTON_B)
		_prev_ui_l1 = is_any_joy_button_pressed(JOY_BUTTON_LEFT_SHOULDER)
		_prev_ui_r1 = is_any_joy_button_pressed(JOY_BUTTON_RIGHT_SHOULDER)
		return

	# Ensure focus stays cleanly inside the open modal whenever gamepad is active!
	var vp := get_viewport()
	if vp != null and aim_source == "gamepad":
		var owner := vp.gui_get_focus_owner()
		if owner == null or not modal_root.is_ancestor_of(owner) or not owner.is_visible_in_tree():
			UITheme.focus_first_button(modal_root)

	if Input.get_connected_joypads().is_empty():
		return

	# 1. Directional Navigation (Left Stick + D-Pad) with crisp console repeat!
	var stick := get_best_left_stick()
	var dir := Vector2i.ZERO
	if is_any_joy_button_pressed(JOY_BUTTON_DPAD_LEFT) or stick.x < -0.52:
		dir.x = -1
	elif is_any_joy_button_pressed(JOY_BUTTON_DPAD_RIGHT) or stick.x > 0.52:
		dir.x = 1
	if is_any_joy_button_pressed(JOY_BUTTON_DPAD_UP) or stick.y < -0.52:
		dir.y = -1
	elif is_any_joy_button_pressed(JOY_BUTTON_DPAD_DOWN) or stick.y > 0.52:
		dir.y = 1

	# Favor dominant axis when using analog stick diagonally
	if dir.x != 0 and dir.y != 0:
		if absf(stick.x) >= absf(stick.y):
			dir.y = 0
		else:
			dir.x = 0

	if dir != Vector2i.ZERO:
		if dir != _ui_nav_dir:
			_ui_nav_dir = dir
			_ui_nav_repeat_timer = 0.28
			navigate_ui_focus(Vector2(dir.x, dir.y), modal_root)
		else:
			_ui_nav_repeat_timer -= delta
			if _ui_nav_repeat_timer <= 0.0:
				_ui_nav_repeat_timer = 0.12
				navigate_ui_focus(Vector2(dir.x, dir.y), modal_root)
	else:
		_ui_nav_dir = Vector2i.ZERO
		_ui_nav_repeat_timer = 0.0

	# 2. Direct Rising-Edge Confirm (Cross / A), Cancel (Circle / B), and Shoulder Tabs (L1/R1 or LB/RB)
	var acc_now := is_any_joy_button_pressed(JOY_BUTTON_A)
	var can_now := is_any_joy_button_pressed(JOY_BUTTON_B)
	var l1_now := is_any_joy_button_pressed(JOY_BUTTON_LEFT_SHOULDER)
	var r1_now := is_any_joy_button_pressed(JOY_BUTTON_RIGHT_SHOULDER)

	if acc_now and not _prev_ui_accept:
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_accept_msec > 160:
			_last_accept_msec = now_ms
			activate_focused_ui_button(modal_root)
	if can_now and not _prev_ui_cancel:
		GameEvents.ui_cancel_requested.emit()
	if l1_now and not _prev_ui_l1:
		GameEvents.ui_tab_step_requested.emit(-1)
	if r1_now and not _prev_ui_r1:
		GameEvents.ui_tab_step_requested.emit(1)

	_prev_ui_accept = acc_now
	_prev_ui_cancel = can_now
	_prev_ui_l1 = l1_now
	_prev_ui_r1 = r1_now


func navigate_ui_focus(dir: Vector2, scope_root: Control = null) -> Button:
	var root_ctrl: Control = scope_root if scope_root != null else UITheme.get_active_modal_root()
	if root_ctrl == null:
		return null
	var buttons := UITheme.collect_focusable_buttons(root_ctrl)
	if buttons.is_empty():
		return null
	var vp := get_viewport()
	var current: Control = vp.gui_get_focus_owner() if vp != null else null
	if current == null or not (current in buttons):
		var first: Button = buttons[0]
		first.grab_focus()
		UITheme.ensure_control_visible_in_scrolls(first)
		return first

	var cur_rect: Rect2 = current.get_global_rect()
	var cur_center: Vector2 = cur_rect.get_center()
	var d_norm: Vector2 = dir.normalized()
	var best_btn: Button = null
	var best_score: float = INF

	for b in buttons:
		if b == current:
			continue
		var br: Rect2 = b.get_global_rect()
		var delta_v: Vector2 = br.get_center() - cur_center
		var forward: float = delta_v.dot(d_norm)
		if forward <= 6.0:
			continue
		var perp_v: Vector2 = delta_v - d_norm * forward
		var perp: float = perp_v.length()
		# Prefer well-aligned neighbors in the requested row/column without skipping across the screen
		var score: float = forward + perp * 2.35
		if score < best_score:
			best_score = score
			best_btn = b

	# Smooth row/column fallback if layout sizes are zeroed (e.g. headless tests) or edge reached
	if best_btn == null:
		var idx := buttons.find(current as Button)
		if idx >= 0:
			var step := 1 if (dir.x > 0.0 or dir.y > 0.0) else -1
			best_btn = buttons[posmod(idx + step, buttons.size())]

	if best_btn != null:
		best_btn.grab_focus()
		UITheme.ensure_control_visible_in_scrolls(best_btn)
		AudioManager.play_sfx("ui_click", 0.05, -14.0)
	return best_btn


func activate_focused_ui_button(scope_root: Control = null) -> bool:
	var root_ctrl: Control = scope_root if scope_root != null else UITheme.get_active_modal_root()
	if root_ctrl == null:
		return false
	var vp := get_viewport()
	var current: Control = vp.gui_get_focus_owner() if vp != null else null
	if current is Button and not (current as Button).disabled and root_ctrl.is_ancestor_of(current):
		(current as Button).pressed.emit()
		return true
	var first := UITheme.focus_first_button(root_ctrl)
	if first != null:
		first.pressed.emit()
		return true
	return false


func _ensure_gamepad_actions() -> void:
	# Ensure D-Pad works for movement alongside Left Stick
	_add_joy_btn("move_up", JOY_BUTTON_DPAD_UP)
	_add_joy_btn("move_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_btn("move_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_btn("move_right", JOY_BUTTON_DPAD_RIGHT)

	# Ensure Share/Create (PS) / View (Xbox) opens Build Inspector
	_add_joy_btn("inspect_build", JOY_BUTTON_BACK)

	# Ensure standard Godot UI navigation works with D-Pad, Left Stick, Cross/A (accept), Circle/B (cancel)
	_add_joy_btn("ui_accept", JOY_BUTTON_A)
	_add_joy_btn("ui_cancel", JOY_BUTTON_B)
	_add_joy_btn("ui_up", JOY_BUTTON_DPAD_UP)
	_add_joy_btn("ui_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_btn("ui_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_btn("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_axis("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_axis("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("ui_right", JOY_AXIS_LEFT_X, 1.0)

	# Ensure analog triggers R2/RT (attack) & L2/LT (One Ring) have clean deadzones
	if InputMap.has_action("attack"):
		InputMap.action_set_deadzone("attack", 0.25)
	if InputMap.has_action("one_ring"):
		InputMap.action_set_deadzone("one_ring", 0.25)

	# Shoulder tab-switching actions for Armory & Mirror of Galadriel (L1/R1 or LB/RB)
	if not InputMap.has_action("ui_tab_prev"):
		InputMap.add_action("ui_tab_prev", 0.2)
	_add_joy_btn("ui_tab_prev", JOY_BUTTON_LEFT_SHOULDER)
	if not InputMap.has_action("ui_tab_next"):
		InputMap.add_action("ui_tab_next", 0.2)
	_add_joy_btn("ui_tab_next", JOY_BUTTON_RIGHT_SHOULDER)


func _add_joy_btn(action: String, btn: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == btn:
			return
	var jb := InputEventJoypadButton.new()
	jb.button_index = btn
	jb.device = -1
	InputMap.action_add_event(action, jb)


func _add_joy_axis(action: String, axis: JoyAxis, val: float) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and ev.axis == axis and signf(ev.axis_value) == signf(val):
			return
	var jm := InputEventJoypadMotion.new()
	jm.axis = axis
	jm.axis_value = val
	jm.device = -1
	InputMap.action_add_event(action, jm)


func _input(event: InputEvent) -> void:
	# 1. Always update active aim_source immediately (independent of manual prompt override!)
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 3.5:
		aim_source = "mouse"
		if _manual_override.is_empty() and current_mode != "keyboard":
			_set_mode("keyboard")
		return
	if event is InputEventMouseButton and event.pressed:
		aim_source = "mouse"
		if _manual_override.is_empty() and current_mode != "keyboard":
			_set_mode("keyboard")
		return
	if event is InputEventKey and event.pressed:
		# Keyboard movement/attacks always pair with Mouse aiming!
		aim_source = "mouse"
		if _manual_override.is_empty() and current_mode != "keyboard":
			_set_mode("keyboard")
		return

	if event is InputEventJoypadButton and event.pressed:
		active_joy_device = event.device
		aim_source = "gamepad"
		if _manual_override.is_empty():
			_set_mode(_detect_pad_brand(event.device))
		# Prevent Godot's default ui_accept from double-activating a button we handle cleanly via rising-edge polling!
		if UITheme.get_active_modal_root() != null and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			get_viewport().set_input_as_handled()
		_ensure_ui_focus_for_gamepad()
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.32:
		active_joy_device = event.device
		aim_source = "gamepad"
		if _manual_override.is_empty():
			_set_mode(_detect_pad_brand(event.device))
		if UITheme.get_active_modal_root() != null and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			get_viewport().set_input_as_handled()
		return


func _ensure_ui_focus_for_gamepad() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var modal_root := UITheme.get_active_modal_root()
	if modal_root != null:
		var owner := vp.gui_get_focus_owner()
		if owner == null or not modal_root.is_ancestor_of(owner) or not owner.is_visible_in_tree():
			UITheme.focus_first_button(modal_root)
		return
	if vp.gui_get_focus_owner() == null:
		UITheme.focus_first_button(get_tree().root)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		active_joy_device = device
		aim_source = "gamepad"
		var brand := _detect_pad_brand(device)
		if _manual_override.is_empty():
			_set_mode(brand)
		var label := "PlayStation Controller (PS5 / PS4)" if brand == "ps5" else "Xbox Controller"
		GameEvents.toast_requested.emit("%s connected — controls active!" % label, Color("#7dd3fc"))
		_ensure_ui_focus_for_gamepad()
	elif device == active_joy_device:
		var remaining := Input.get_connected_joypads()
		if not remaining.is_empty():
			active_joy_device = remaining[0]
			if _manual_override.is_empty():
				_set_mode(_detect_pad_brand(active_joy_device))
		else:
			active_joy_device = -1
			aim_source = "mouse"
			if _manual_override.is_empty():
				_set_mode("keyboard")
			GameEvents.toast_requested.emit("Controller disconnected — switched to Keyboard & Mouse.", Color("#fbbf24"))


func _get_web_gamepad_meta(device: int) -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var js := "(function(){try{var p=navigator.getGamepads&&navigator.getGamepads()[%d];if(!p)return '';return JSON.stringify({id:p.id||'',btns:p.buttons?p.buttons.length:0,axes:p.axes?p.axes.length:0,map:p.mapping||''});}catch(e){return '';}})()" % device
	var raw: Variant = JavaScriptBridge.eval(js, true)
	if raw is String and not String(raw).is_empty():
		var parsed: Variant = JSON.parse_string(String(raw))
		if parsed is Dictionary:
			return parsed
	return {}


func _detect_pad_brand(device: int) -> String:
	var joy_name := Input.get_joy_name(device)
	var joy_guid := Input.get_joy_guid(device)
	var web_meta := _get_web_gamepad_meta(device)
	var web_id := String(web_meta.get("id", ""))
	var web_btns := int(web_meta.get("btns", 0))
	return detect_brand_from_name(joy_name + " " + joy_guid + " " + web_id, web_btns)


func detect_brand_from_name(name_str: String, button_count: int = 0) -> String:
	var low := name_str.to_lower()
	# 1. Explicit Xbox identifiers first (so "Xbox Wireless Controller" never matches PlayStation's "Wireless Controller"!)
	if "xbox" in low or "x-box" in low or "xinput" in low or "microsoft" in low or "045e" in low or "5e04" in low:
		return "xbox"
	# 2. Explicit PlayStation identifiers (USB/Bluetooth/Web Vendor 054c, DualSense 0ce6, Edge 0df2, DualShock 09cc/05c4)
	if (
		"dualsense" in low
		or "dualshock" in low
		or "playstation" in low
		or "sony" in low
		or "ps5" in low
		or "ps4" in low
		or "ps3" in low
		or "sixaxis" in low
		or "wireless controller" in low
		or "054c" in low
		or "4c05" in low
		or "0ce6" in low
		or "0df2" in low
		or "09cc" in low
		or "05c4" in low
	):
		return "ps5"
	# 3. Safari / WebKit privacy fallback: Safari strips DualSense/DualShock names to "Extended Gamepad",
	#    but PlayStation controllers expose 18+ buttons (button 17 = Touchpad Click), whereas Xbox exposes 17!
	if button_count >= 18:
		return "ps5"
	return "xbox"


func get_best_right_stick() -> Vector2:
	# Poll active device AND any other connected joypads so index mismatch in browsers never drops Right Stick aim!
	var best := Vector2.ZERO
	var pads := Input.get_connected_joypads()
	if active_joy_device >= 0 and not (active_joy_device in pads):
		pads.append(active_joy_device)
	for d in pads:
		var v := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y)
		)
		if v.length() > best.length():
			best = v
	return best


func get_best_left_stick() -> Vector2:
	var best := Vector2.ZERO
	var pads := Input.get_connected_joypads()
	if active_joy_device >= 0 and not (active_joy_device in pads):
		pads.append(active_joy_device)
	for d in pads:
		var v := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		)
		if v.length() > best.length():
			best = v
	return best


func get_trigger_right() -> float:
	var best := 0.0
	for d in Input.get_connected_joypads():
		best = maxf(best, Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT))
	return best


func get_trigger_left() -> float:
	var best := 0.0
	for d in Input.get_connected_joypads():
		best = maxf(best, Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT))
	return best


func is_any_joy_button_pressed(btn: JoyButton) -> bool:
	for d in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(d, btn):
			return true
	return false


func set_prompt_override(mode: String) -> void:
	# "" = Auto-detect, "keyboard", "ps5", or "xbox" (changes prompt icons without breaking mouse or dual-stick aiming!)
	_manual_override = mode
	if mode.is_empty():
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			active_joy_device = pads[0]
			_set_mode(_detect_pad_brand(active_joy_device))
		else:
			_set_mode("keyboard")
	else:
		_set_mode(mode)


func get_connected_pads_summary() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "None detected (plug in USB or pair Bluetooth PlayStation / Xbox controller & press any button)"
	var names: Array[String] = []
	for d in pads:
		var nm := Input.get_joy_name(d)
		var meta := _get_web_gamepad_meta(d)
		var extra := (" (%d btns)" % int(meta["btns"])) if meta.has("btns") and int(meta["btns"]) > 0 else ""
		var br := "PlayStation" if _detect_pad_brand(d) == "ps5" else "Xbox / Standard"
		names.append("%s%s [%s]" % [nm if not nm.is_empty() else "Gamepad #%d" % d, extra, br])
	return ", ".join(names)


func _set_mode(next_mode: String) -> void:
	if next_mode == current_mode:
		return
	current_mode = next_mode
	GameEvents.input_scheme_changed.emit(get_scheme())


func get_scheme() -> Dictionary:
	if current_mode == "ps5":
		return {
			"mode": "ps5",
			"is_controller": true,
			"badge": "PS DualSense / PS4",
			"move": "L-Stick / D-Pad",
			"aim": "R-Stick",
			"attack": "Square / R2",
			"attack_short": "Sq/R2",
			"charge": "Hold Square / R2",
			"special": "Triangle",
			"special_short": "Tri",
			"cast": "Circle",
			"cast_short": "Cir",
			"dash": "Cross / L1",
			"dash_short": "X/L1",
			"interact": "R1",
			"ring": "L2",
			"ring_short": "L2",
			"pause": "Options",
			"inspect": "Share / Create",
			"confirm": "Cross",
			"back": "Circle",
			"tab_prev": "L1",
			"tab_next": "R1",
		}
	if current_mode == "xbox":
		return {
			"mode": "xbox",
			"is_controller": true,
			"badge": "XBOX Controller",
			"move": "L-Stick / D-Pad",
			"aim": "R-Stick",
			"attack": "X / RT",
			"attack_short": "X/RT",
			"charge": "Hold X / RT",
			"special": "Y",
			"special_short": "Y",
			"cast": "B",
			"cast_short": "B",
			"dash": "A / LB",
			"dash_short": "A/LB",
			"interact": "RB",
			"ring": "LT",
			"ring_short": "LT",
			"pause": "Menu",
			"inspect": "View",
			"confirm": "A",
			"back": "B",
			"tab_prev": "LB",
			"tab_next": "RB",
		}
	return {
		"mode": "keyboard",
		"is_controller": false,
		"badge": "KB Keyboard & Mouse",
		"move": "WASD",
		"aim": "Mouse",
		"attack": "LMB / J",
		"attack_short": "LMB",
		"charge": "Hold LMB",
		"special": "RMB / K",
		"special_short": "RMB",
		"cast": "Q",
		"cast_short": "Q",
		"dash": "SPACE",
		"dash_short": "SPC",
		"interact": "E",
		"ring": "R",
		"ring_short": "R",
		"pause": "ESC",
		"inspect": "Tab / C",
		"confirm": "Click / Enter",
		"back": "ESC",
		"tab_prev": "Q",
		"tab_next": "E",
	}


func rumble(weak: float = 0.35, strong: float = 0.6, duration: float = 0.14) -> void:
	if aim_source != "gamepad" or active_joy_device < 0:
		return
	Input.start_joy_vibration(active_joy_device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)
