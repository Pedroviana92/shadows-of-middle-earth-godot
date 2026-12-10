extends CanvasLayer
## Title Screen with 3 Independent Chronicles (New Game / Load Game / Delete with confirm)
## + Live Adaptive Controller Badge (Keyboard & Mouse / PS5 DualSense / Xbox).

signal slot_selected(slot_id: int, is_new: bool)
signal open_controls_requested()

var root_bg: ColorRect
var slots_row: HBoxContainer
var device_badge: Label
var confirm_delete_slot: int = -1


func _ready() -> void:
	layer = 20
	_build_ui()
	GameEvents.input_scheme_changed.connect(func(_s): refresh())
	GameEvents.modal_closed.connect(func():
		if visible and root_bg != null:
			UITheme.set_active_modal_root(root_bg)
			UITheme.focus_first_button(slots_row)
	)
	visibility_changed.connect(func():
		if visible and root_bg != null:
			UITheme.set_active_modal_root(root_bg)
			UITheme.focus_first_button(slots_row)
		else:
			UITheme.clear_active_modal_root(root_bg)
	)
	refresh()


func _build_ui() -> void:
	root_bg = ColorRect.new()
	root_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_bg.color = Color(0.035, 0.045, 0.08, 0.92)
	add_child(root_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_bg.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 540)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.075, 0.13, 0.97), Color("#d4af37"), 12, 26))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	var eyebrow := Label.new()
	eyebrow.text = "THE THIRD AGE OF MIDDLE-EARTH • ACTION ROGUELIKE"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 12)
	eyebrow.add_theme_color_override("font_color", Color("#f4d06f"))
	vb.add_child(eyebrow)

	var title := Label.new()
	title.text = "SHADOWS OF MIDDLE-EARTH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color("#fef08a"))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Load an existing Chronicle to continue your quest, or select an empty slot to begin a fresh journey in Rivendell."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color("#cbd5e1"))
	vb.add_child(sub)

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	vb.add_child(top_bar)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "? Controls Guide"
	UITheme.style_button(ctrl_btn, false)
	ctrl_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		open_controls_requested.emit()
	)
	top_bar.add_child(ctrl_btn)

	device_badge = Label.new()
	device_badge.add_theme_font_size_override("font_size", 13)
	device_badge.add_theme_color_override("font_color", Color("#7dd3fc"))
	top_bar.add_child(device_badge)

	slots_row = HBoxContainer.new()
	slots_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots_row.add_theme_constant_override("separation", 16)
	vb.add_child(slots_row)

	var foot := Label.new()
	foot.text = "Progress saves automatically (3 independent Chronicles) • Full Keyboard + Mouse, PlayStation (PS4/PS5) & Xbox Controller support"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", Color("#94a3b8"))
	vb.add_child(foot)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		open_controls_requested.emit()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	if slots_row == null:
		return
	for ch in slots_row.get_children():
		ch.queue_free()

	device_badge.text = InputDeviceManager.get_scheme()["badge"]
	var roman := {1: "I", 2: "II", 3: "III"}
	var slots := SaveManager.list_save_slots()

	for entry in slots:
		var slot_id: int = entry["slot_id"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_empty: bool = entry["empty"]
		var is_active := (not is_empty and slot_id == SaveManager.active_slot)
		card.add_theme_stylebox_override("panel", UITheme.make_panel(
			Color(0.08, 0.1, 0.16, 0.94),
			Color("#fde047") if is_active else Color("#475569", 0.6),
			9, 16
		))
		slots_row.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 10)
		card.add_child(cvb)

		var head := Label.new()
		head.text = "CHRONICLE %s  •  %s" % [roman[slot_id], "EMPTY SLOT" if is_empty else ("LAST PLAYED" if is_active else "SAVED")]
		head.add_theme_font_size_override("font_size", 13)
		head.add_theme_color_override("font_color", Color("#fde047") if is_active else Color("#94a3b8"))
		cvb.add_child(head)

		if is_empty:
			var empty_lbl := Label.new()
			empty_lbl.text = "\n(O)\nFresh First-Time Adventure\n\nBegin in Rivendell with Aragorn, Legolas & Gimli, painted 2D lighting, and guided weapon setup."
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			empty_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
			cvb.add_child(empty_lbl)

			var new_btn := Button.new()
			new_btn.text = "* NEW GAME"
			UITheme.style_button(new_btn, true)
			new_btn.pressed.connect(func():
				AudioManager.play_sfx("boon")
				slot_selected.emit(slot_id, true)
			)
			cvb.add_child(new_btn)
		else:
			var sum: Dictionary = entry["summary"]
			var hero := DataRegistry.get_hero(sum["hero_id"])
			var weapon := DataRegistry.get_weapon(sum["weapon_id"])

			var hero_row := HBoxContainer.new()
			hero_row.add_theme_constant_override("separation", 10)
			cvb.add_child(hero_row)

			var tex_rect := TextureRect.new()
			tex_rect.custom_minimum_size = Vector2(64, 64)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if ResourceLoader.exists(String(hero["sprite"])):
				tex_rect.texture = load(String(hero["sprite"]))
			hero_row.add_child(tex_rect)

			var name_lbl := Label.new()
			name_lbl.text = "%s\n%s %s" % [hero["name"], weapon["icon"], weapon["short_name"]]
			name_lbl.add_theme_font_size_override("font_size", 15)
			name_lbl.add_theme_color_override("font_color", Color("#fef08a"))
			hero_row.add_child(name_lbl)

			var stats_lbl := Label.new()
			stats_lbl.text = "* Mithril: %d\n Bosses: %d / 4\n[+] Heroes: %d / 7\n/ Weapons: %d / %d" % [
				sum["mithril"], sum["bosses_defeated"], sum["heroes_count"], sum["weapons_count"], DataRegistry.WEAPONS.size()
			]
			stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			stats_lbl.add_theme_font_size_override("font_size", 13)
			stats_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
			cvb.add_child(stats_lbl)

			var act_row := HBoxContainer.new()
			act_row.add_theme_constant_override("separation", 8)
			cvb.add_child(act_row)

			var load_btn := Button.new()
			load_btn.text = "> LOAD GAME"
			load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UITheme.style_button(load_btn, true)
			load_btn.pressed.connect(func():
				AudioManager.play_sfx("boon")
				slot_selected.emit(slot_id, false)
			)
			act_row.add_child(load_btn)

			var del_btn := Button.new()
			del_btn.text = "Confirm?" if confirm_delete_slot == slot_id else "↺ Delete"
			UITheme.style_button(del_btn, false, Color("#ef4444"))
			del_btn.pressed.connect(func():
				if confirm_delete_slot != slot_id:
					confirm_delete_slot = slot_id
					refresh()
				else:
					SaveManager.delete_slot(slot_id)
					confirm_delete_slot = -1
					AudioManager.play_sfx("ui_click")
					refresh()
			)
			act_row.add_child(del_btn)

	if visible and root_bg != null and UITheme.get_active_modal_root() == null:
		UITheme.set_active_modal_root(root_bg)
	UITheme.focus_first_button(slots_row)
