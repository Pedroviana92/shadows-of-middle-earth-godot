extends Node
## Seamless Automatic Input Device Manager: Keyboard + Mouse, PS5 DualSense & Xbox Controller.

var current_mode: String = "keyboard" # "keyboard" | "ps5" | "xbox"
var active_joy_device: int = -1


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		active_joy_device = pads[0]


func _input(event: InputEvent) -> void:
	if event is InputEventKey or (event is InputEventMouseButton and event.pressed):
		if current_mode != "keyboard":
			_set_mode("keyboard")
	elif event is InputEventJoypadButton and event.pressed:
		active_joy_device = event.device
		_set_mode(_detect_pad_brand(event.device))
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.35:
		active_joy_device = event.device
		_set_mode(_detect_pad_brand(event.device))


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		active_joy_device = device
		var brand := _detect_pad_brand(device)
		_set_mode(brand)
		var label := "PS5 DualSense" if brand == "ps5" else "Gamepad"
		GameEvents.toast_requested.emit("%s connected — controls switched!" % label, Color("#7dd3fc"))
	elif device == active_joy_device:
		active_joy_device = -1
		_set_mode("keyboard")


func _detect_pad_brand(device: int) -> String:
	var joy_name := Input.get_joy_name(device).to_lower()
	if "dualsense" in joy_name or "dualshock" in joy_name or "playstation" in joy_name or "ps5" in joy_name or "ps4" in joy_name or "054c" in joy_name:
		return "ps5"
	return "xbox"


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
			"badge": "PAD PS5 DualSense",
			"move": "L-Stick",
			"aim": "R-Stick",
			"attack": "□ / R2",
			"charge": "Hold □ / R2",
			"special": "△",
			"cast": "○",
			"dash": " / L1",
			"interact": "R1",
			"ring": "L2",
			"pause": "Options",
			"confirm": "",
			"back": "○",
		}
	if current_mode == "xbox":
		return {
			"mode": "xbox",
			"is_controller": true,
			"badge": "PAD Controller",
			"move": "L-Stick",
			"aim": "R-Stick",
			"attack": "X / RT",
			"charge": "Hold X / RT",
			"special": "Y",
			"cast": "B",
			"dash": "A / LB",
			"interact": "RB",
			"ring": "LT",
			"pause": "Menu",
			"confirm": "A",
			"back": "B",
		}
	return {
		"mode": "keyboard",
		"is_controller": false,
		"badge": "KB Keyboard & Mouse",
		"move": "WASD",
		"aim": "Mouse",
		"attack": "LMB / J",
		"charge": "Hold LMB",
		"special": "RMB / K",
		"cast": "Q",
		"dash": "SPACE",
		"interact": "E",
		"ring": "R",
		"pause": "ESC / TAB",
		"confirm": "Click / Enter",
		"back": "ESC",
	}


func rumble(weak: float = 0.35, strong: float = 0.6, duration: float = 0.14) -> void:
	if current_mode == "keyboard" or active_joy_device < 0:
		return
	Input.start_joy_vibration(active_joy_device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)
