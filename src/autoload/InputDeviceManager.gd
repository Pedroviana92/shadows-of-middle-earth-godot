extends Node
## Seamless Automatic Input Device Manager: Keyboard + Mouse, PlayStation (PS5 DualSense / PS4 DualShock) & Xbox (One / Series X|S).
## Decouples visual `current_mode` (button prompt style) from `aim_source` ("mouse" vs "gamepad") so locking PlayStation/Xbox prompts
## NEVER breaks Mouse+Keyboard aiming, and moving the Mouse or Right Stick always lets you walk one way and aim another!

var current_mode: String = "keyboard" # Visual prompt style: "keyboard" | "ps5" | "xbox"
var aim_source: String = "mouse"      # Active aiming device: "mouse" | "gamepad" (NEVER locked by prompt override!)
var active_joy_device: int = -1
var _manual_override: String = ""     # Optional manual prompt lock ("", "keyboard", "ps5", "xbox")
var _poll_accum: float = 0.0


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
		_ensure_ui_focus_for_gamepad()
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.32:
		active_joy_device = event.device
		aim_source = "gamepad"
		if _manual_override.is_empty():
			_set_mode(_detect_pad_brand(event.device))
		return


func _ensure_ui_focus_for_gamepad() -> void:
	var vp := get_viewport()
	if vp == null:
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
