extends CanvasLayer
## Rivendell Courtyard HUD + Interactive Station Modals:
## Fellowship Council, Armory (with live Hero x Weapon Signature Special preview!),
## Mirror of Galadriel (with exact Current -> Next Rank breakdowns),
## Pedestal of the One Ring, Elrond's Spoiler-Free Chronicle, Story Prologue & Controls Guide.

var hub_ref: Node = null
var hud_root: Control
var modal_backdrop: ColorRect
var modal_scroll: ScrollContainer
var modal_content: VBoxContainer

var controls_lbl: Label
var mithril_lbl: Label
var loadout_lbl: Label
var special_lbl: Label
var portrait_rect: TextureRect
var interact_btn: Button
var onboarding_panel: PanelContainer
var onboarding_box: VBoxContainer
var toast_box: VBoxContainer
var active_weapon_group: String = "all"
var active_modal: String = ""


func _ready() -> void:
	layer = 30
	_build_hud()
	_build_modal_shell()
	GameEvents.input_scheme_changed.connect(func(_s): refresh_hud())
	GameEvents.save_updated.connect(func(_s): refresh_hud())
	GameEvents.loadout_changed.connect(func(_h, _w): refresh_hud())
	GameEvents.toast_requested.connect(show_toast)
	refresh_hud()


func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	# Top-Left Rivendell Banner + Adaptive Commands Bar + Onboarding Checklist
	var tl := VBoxContainer.new()
	tl.position = Vector2(18, 14)
	tl.add_theme_constant_override("separation", 8)
	hud_root.add_child(tl)

	var title_lbl := Label.new()
	title_lbl.text = "THE HOUSE OF ELROND • RIVENDELL COURTYARD"
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", Color("#fde047"))
	tl.add_child(title_lbl)

	var main_h := Label.new()
	main_h.text = "SHADOWS OF MIDDLE-EARTH"
	main_h.add_theme_font_size_override("font_size", 24)
	main_h.add_theme_color_override("font_color", Color("#fef08a"))
	main_h.add_theme_color_override("font_outline_color", Color("#09090d"))
	main_h.add_theme_constant_override("outline_size", 5)
	tl.add_child(main_h)

	var ctrl_panel := PanelContainer.new()
	ctrl_panel.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.06, 0.11, 0.82), Color("#c9a14a", 0.35), 6, 7))
	tl.add_child(ctrl_panel)
	controls_lbl = Label.new()
	controls_lbl.add_theme_font_size_override("font_size", 11.5)
	controls_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	ctrl_panel.add_child(controls_lbl)

	# Top-Right Currency + Quick Nav Buttons + Onboarding Checklist (docked cleanly inside right edge so nothing ever clips or overlaps the hero!)
	var tr := VBoxContainer.new()
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.offset_left = -520
	tr.offset_right = -14
	tr.offset_top = 12
	tr.add_theme_constant_override("separation", 6)
	hud_root.add_child(tr)

	var top_btns := HBoxContainer.new()
	top_btns.alignment = BoxContainer.ALIGNMENT_END
	top_btns.add_theme_constant_override("separation", 6)
	tr.add_child(top_btns)

	mithril_lbl = Label.new()
	mithril_lbl.add_theme_font_size_override("font_size", 13)
	mithril_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	top_btns.add_child(mithril_lbl)

	for pair in [
		[" Slots", Callable(self, "_on_slots_pressed")],
		[" Story", Callable(self, "open_prologue_modal")],
		["? Controls", Callable(self, "open_controls_modal")],
		["SFX:ON Mute", Callable(self, "_on_mute_pressed")],
	]:
		var b := Button.new()
		b.text = pair[0]
		b.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(b, false)
		b.pressed.connect(pair[1])
		top_btns.add_child(b)

	var nav_row := HBoxContainer.new()
	nav_row.alignment = BoxContainer.ALIGNMENT_END
	nav_row.add_theme_constant_override("separation", 5)
	tr.add_child(nav_row)

	for st_btn in [
		["[+] Council", "heroes"], ["/ Armory", "weapons"], ["* Mirror", "mirror"],
		["(O) Ring", "one_ring"], [" Codex", "codex"], ["-> Embark", "embark"],
	]:
		var nb := Button.new()
		nb.text = st_btn[0]
		nb.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(nb, st_btn[1] == "embark")
		nb.pressed.connect(func(): GameEvents.station_requested.emit(st_btn[1]))
		nav_row.add_child(nb)

	# Compact Onboarding Checklist docked safely at far top-right below nav buttons (never clips or overlaps hero!)
	var ob_align := HBoxContainer.new()
	ob_align.alignment = BoxContainer.ALIGNMENT_END
	tr.add_child(ob_align)
	onboarding_panel = PanelContainer.new()
	onboarding_panel.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.08, 0.14, 0.92), Color("#fde047", 0.7), 8, 8))
	onboarding_panel.custom_minimum_size = Vector2(290, 0)
	ob_align.add_child(onboarding_panel)
	onboarding_box = VBoxContainer.new()
	onboarding_box.add_theme_constant_override("separation", 4)
	onboarding_panel.add_child(onboarding_box)

	# Bottom-Left Hero Portrait + Active Hero x Weapon Special Readout
	var bl := PanelContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.position = Vector2(18, -106)
	bl.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.065, 0.11, 0.9), Color("#c9a14a", 0.65), 10, 10))
	hud_root.add_child(bl)

	var bl_row := HBoxContainer.new()
	bl_row.add_theme_constant_override("separation", 12)
	bl.add_child(bl_row)

	portrait_rect = TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2(68, 68)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bl_row.add_child(portrait_rect)

	var info_col := VBoxContainer.new()
	bl_row.add_child(info_col)
	loadout_lbl = Label.new()
	loadout_lbl.add_theme_font_size_override("font_size", 16)
	loadout_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	info_col.add_child(loadout_lbl)

	special_lbl = Label.new()
	special_lbl.add_theme_font_size_override("font_size", 12.5)
	special_lbl.add_theme_color_override("font_color", Color("#86efac"))
	info_col.add_child(special_lbl)

	# Bottom-Center Context Interact Prompt
	interact_btn = Button.new()
	interact_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_btn.position = Vector2(-180, -72)
	interact_btn.custom_minimum_size = Vector2(360, 44)
	interact_btn.visible = false
	UITheme.style_button(interact_btn, true)
	interact_btn.pressed.connect(func():
		if hub_ref != null and not hub_ref.nearest_station.is_empty():
			GameEvents.station_requested.emit(String(hub_ref.nearest_station["id"]))
	)
	hud_root.add_child(interact_btn)

	# Top-Center Toast Container
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.position = Vector2(-240, 74)
	toast_box.custom_minimum_size = Vector2(480, 0)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(toast_box)


func _build_modal_shell() -> void:
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.02, 0.03, 0.06, 0.78)
	modal_backdrop.visible = false
	add_child(modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1060, 590)
	frame.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.075, 0.13, 0.98), Color("#d4af37"), 12, 18))
	center.add_child(frame)

	modal_scroll = ScrollContainer.new()
	modal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(modal_scroll)

	modal_content = VBoxContainer.new()
	modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_content.add_theme_constant_override("separation", 12)
	modal_scroll.add_child(modal_content)


func _on_slots_pressed() -> void:
	GameEvents.return_to_title_requested.emit()


func _on_mute_pressed() -> void:
	var m := AudioManager.toggle_mute()
	show_toast("Audio muted" if m else "Audio enabled", Color("#7dd3fc"))


func _process(_delta: float) -> void:
	if hub_ref != null and not modal_backdrop.visible:
		if not hub_ref.nearest_station.is_empty():
			var st: Dictionary = hub_ref.nearest_station
			var sc := InputDeviceManager.get_scheme()
			interact_btn.text = "[%s] %s — %s" % [sc["interact"], st["label"], st["action"]]
			interact_btn.visible = true
		else:
			interact_btn.visible = false
	else:
		interact_btn.visible = false


func _input(event: InputEvent) -> void:
	if modal_backdrop.visible and event.is_action_pressed("pause"):
		close_modal()
		get_viewport().set_input_as_handled()


func refresh_hud() -> void:
	if controls_lbl == null:
		return
	var sc := InputDeviceManager.get_scheme()
	controls_lbl.text = "%s  |  [%s] Walk  •  [%s] Attack / Hold Charge  •  [%s] Special  •  [%s] Cast  •  [%s] Dash  •  [%s] Interact" % [
		sc["badge"], sc["move"], sc["attack"], sc["special"], sc["cast"], sc["dash"], sc["interact"]
	]
	var save := SaveManager.current_save
	mithril_lbl.text = "* Mithril: %d" % int(save.get("mithril", 0))
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var weapon := DataRegistry.get_weapon(String(save["selected_weapon_id"]))
	var aff := DataRegistry.get_weapon_affinity(hero, weapon["id"])
	var spec := DataRegistry.get_hero_weapon_special(hero["id"], weapon["id"])
	var totals := DataRegistry.get_hero_mirror_totals(hero["id"])

	if ResourceLoader.exists(String(hero["sprite"])):
		portrait_rect.texture = load(String(hero["sprite"]))
	loadout_lbl.text = "%s • %s   (HP %d · %s)" % [
		hero["name"], weapon["short_name"], int(hero["max_hp"]) + int(totals["bonus_hp"]), aff["label"]
	]
	special_lbl.text = "* Signature Special (%s): %s [%s]" % [sc["special"], spec["name"], spec["style_tag"]]

	_refresh_onboarding()


func _refresh_onboarding() -> void:
	for ch in onboarding_box.get_children():
		ch.queue_free()
	var ob: Dictionary = SaveManager.current_save.get("onboarding", {})
	if ob.get("completed", false):
		onboarding_panel.visible = false
		return
	onboarding_panel.visible = true
	var t := Label.new()
	t.text = "* PREPARE FOR THE QUEST"
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", Color("#fde047"))
	onboarding_box.add_child(t)

	var p_hero: bool = ob.get("picked_hero", false)
	var p_weap: bool = ob.get("picked_weapon", false)
	for step in [
		[p_hero, "1. Pick Character (Council)", "heroes"],
		[p_weap, "2. Pick Weapon (Armory)", "weapons"],
		[false, "3. Embark Through Gates", "embark"],
	]:
		var b := Button.new()
		b.text = ("%s %s" % ["[OK]" if step[0] else "->", step[1]])
		b.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(b, false, Color("#4ade80") if step[0] else Color("#fde047"))
		b.pressed.connect(func(): GameEvents.station_requested.emit(step[2]))
		onboarding_box.add_child(b)


func show_toast(msg: String, accent: Color = Color("#fde047")) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.08, 0.14, 0.94), accent, 6, 8))
	var l := Label.new()
	l.text = msg
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", accent)
	p.add_child(l)
	toast_box.add_child(p)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func _open_modal_base(modal_id: String, eyebrow_txt: String, title_txt: String) -> void:
	active_modal = modal_id
	modal_backdrop.visible = true
	if hub_ref != null and hub_ref.hero != null:
		hub_ref.hero.input_locked = true
	for ch in modal_content.get_children():
		ch.queue_free()

	var bar := HBoxContainer.new()
	modal_content.add_child(bar)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title_col)

	var eb := Label.new()
	eb.text = eyebrow_txt
	eb.add_theme_font_size_override("font_size", 11)
	eb.add_theme_color_override("font_color", Color("#7dd3fc"))
	title_col.add_child(eb)

	var ttl := Label.new()
	ttl.text = title_txt
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ttl.add_theme_font_size_override("font_size", 20)
	ttl.add_theme_color_override("font_color", Color("#fef08a"))
	title_col.add_child(ttl)

	var close_btn := Button.new()
	close_btn.text = "Return to Courtyard (%s)" % InputDeviceManager.get_scheme()["back"]
	UITheme.style_button(close_btn, true)
	close_btn.pressed.connect(close_modal)
	bar.add_child(close_btn)


func close_modal() -> void:
	if active_modal == "prologue":
		SaveManager.current_save["onboarding"]["intro_seen"] = true
		SaveManager.persist()
	active_modal = ""
	modal_backdrop.visible = false
	if hub_ref != null and hub_ref.hero != null:
		hub_ref.hero.input_locked = false
	GameEvents.modal_closed.emit()
	refresh_hud()


func open_station_modal(station_id: String) -> void:
	if station_id == "heroes":
		open_heroes_modal()
	elif station_id == "weapons":
		open_weapons_modal()
	elif station_id == "mirror":
		open_mirror_modal()
	elif station_id == "one_ring":
		open_one_ring_modal()
	elif station_id == "codex":
		open_codex_modal()
	elif station_id == "controls":
		open_controls_modal()
	elif station_id == "embark":
		_handle_embark_click()


func _handle_embark_click() -> void:
	var ob: Dictionary = SaveManager.current_save["onboarding"]
	if not ob.get("completed", false):
		if not ob.get("picked_hero", false):
			show_toast("Step 1: Pick your Character at the Fellowship Council first!", Color("#fde047"))
			open_heroes_modal()
			return
		if not ob.get("picked_weapon", false):
			show_toast("Step 2: Pick your Weapon at the Armory of Rivendell first!", Color("#fde047"))
			open_weapons_modal()
			return
		ob["completed"] = true
		ob["intro_seen"] = true
		SaveManager.persist()
		if hub_ref != null:
			hub_ref.refresh_onboarding_target()
		refresh_hud()
	AudioManager.play_sfx("boon")
	GameEvents.embark_requested.emit()


func open_heroes_modal() -> void:
	var save := SaveManager.current_save
	if not bool(save["onboarding"].get("picked_hero", false)):
		save["onboarding"]["picked_hero"] = true
		SaveManager.persist()
	var unlocked: Array = save["unlocked_heroes"]
	_open_modal_base("heroes", "RIVENDELL • FELLOWSHIP COUNCIL", "Hover any Hero to inspect details • Click to select (%d / %d Unlocked)" % [unlocked.size(), DataRegistry.HEROES.size()])

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	modal_content.add_child(split)

	# LEFT: Compact 2-column Hero Selector Grid (fits all 7 heroes cleanly with ZERO scroll!)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(540, 0)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	split.add_child(grid)

	# RIGHT: Secondary Hover Inspector Tab!
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail.add_child(dv)

	var d_top := HBoxContainer.new()
	d_top.add_theme_constant_override("separation", 12)
	dv.add_child(d_top)
	var d_port := TextureRect.new()
	d_port.custom_minimum_size = Vector2(104, 104)
	d_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_top.add_child(d_port)
	var d_head := Label.new()
	d_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_head.add_theme_font_size_override("font_size", 15)
	d_head.add_theme_color_override("font_color", Color("#fef08a"))
	d_top.add_child(d_head)

	var d_body := Label.new()
	d_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_body.add_theme_font_size_override("font_size", 13)
	d_body.add_theme_color_override("font_color", Color("#e2e8f0"))
	dv.add_child(d_body)

	var sel_weapon := DataRegistry.get_weapon(String(save["selected_weapon_id"]))
	var show_hero_info := func(h_dict: Dictionary) -> void:
		var is_u: bool = h_dict["id"] in unlocked
		var spec := DataRegistry.get_hero_weapon_special(String(h_dict["id"]), String(sel_weapon["id"]))
		detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.065, 0.11, 0.96), h_dict["color"], 10, 14))
		if ResourceLoader.exists(String(h_dict["sprite"])):
			d_port.texture = load(String(h_dict["sprite"]))
		d_port.modulate = Color.WHITE if is_u else Color(0.35, 0.35, 0.4, 0.9)
		d_head.text = "%s\n%s\n%s" % [h_dict["name"], h_dict["title"], "[OK] UNLOCKED" if is_u else "[LOCKED] Vanquish Bosses to Unlock"]
		d_body.text = "* Passive — %s\n%s\n\nBase Vitals: HP %d  |  Speed %d  |  Crit %d%%  |  Armor %d%%\n\n* %s × %s Signature Special:\n%s [%s]\n%s" % [
			h_dict["passive_name"], h_dict["passive_desc"],
			int(h_dict["max_hp"]), int(h_dict["move_speed"]), int(float(h_dict["crit_chance"]) * 100.0), int(float(h_dict["armor"]) * 100.0),
			h_dict["name"], sel_weapon["short_name"], spec["name"], spec["style_tag"], spec["desc"]
		]

	for h in DataRegistry.HEROES:
		var is_u: bool = h["id"] in unlocked
		var is_sel: bool = String(h["id"]) == String(save["selected_hero_id"])
		var h_cap: Dictionary = h
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(262, 102)
		btn.text = "%s%s\n%s\n%s" % [h["name"], " [*]" if is_sel else "", h["title"].split("•")[0].strip_edges(), ("HP %d • SPD %d" % [int(h["max_hp"]), int(h["move_speed"])]) if is_u else "[LOCKED] Boss Unlock"]
		btn.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(btn, is_sel, Color("#fde047") if is_sel else (h["color"] if is_u else Color("#7f1d1d")))
		btn.disabled = not is_u
		btn.mouse_entered.connect(func(): show_hero_info.call(h_cap))
		btn.focus_entered.connect(func(): show_hero_info.call(h_cap))
		btn.pressed.connect(func():
			save["selected_hero_id"] = h_cap["id"]
			save["onboarding"]["picked_hero"] = true
			SaveManager.persist()
			AudioManager.play_sfx("ui_click")
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_heroes_modal()
		)
		grid.add_child(btn)

	show_hero_info.call(DataRegistry.get_hero(String(save["selected_hero_id"])))


func open_weapons_modal() -> void:
	var save := SaveManager.current_save
	if not bool(save["onboarding"].get("picked_weapon", false)):
		save["onboarding"]["picked_weapon"] = true
		SaveManager.persist()
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var unlocked: Array = save["unlocked_weapons"]
	_open_modal_base("weapons", "RIVENDELL • ARMORY OF THE LAST HOMELY HOUSE", "Hover any Weapon to inspect Special & Synergy • Click to equip (%d / %d Unlocked)" % [unlocked.size(), DataRegistry.WEAPONS.size()])

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	modal_content.add_child(filter_row)
	for grp in DataRegistry.WEAPON_GROUPS:
		var fb := Button.new()
		fb.text = grp["label"]
		fb.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(fb, active_weapon_group == grp["id"])
		fb.pressed.connect(func():
			active_weapon_group = grp["id"]
			open_weapons_modal()
		)
		filter_row.add_child(fb)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	modal_content.add_child(split)

	# LEFT: Compact 2-column Weapon Selector Grid (all 14 weapons fit cleanly with ZERO scroll!)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(540, 0)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	split.add_child(grid)

	# RIGHT: Secondary Hover Inspector Tab!
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail.add_child(dv)
	var d_title := Label.new()
	d_title.add_theme_font_size_override("font_size", 16)
	d_title.add_theme_color_override("font_color", Color("#fef08a"))
	d_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(d_title)
	var d_lbl := Label.new()
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 12.5)
	d_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	dv.add_child(d_lbl)

	var show_weapon_info := func(w_dict: Dictionary) -> void:
		var is_u: bool = w_dict["id"] in unlocked
		var aff := DataRegistry.get_weapon_affinity(hero, String(w_dict["id"]))
		var spec := DataRegistry.get_hero_weapon_special(String(hero["id"]), String(w_dict["id"]))
		var syn: Dictionary = spec.get("synergy", {})
		detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.065, 0.11, 0.96), spec["color"], 10, 14))
		d_title.text = "%s %s (%s)" % [w_dict["icon"], w_dict["name"], w_dict["category"]]
		d_lbl.text = "Status: %s  |  Affinity: %s\nAttack — %s: %s\nDamage: %d  |  Crit: +%d%%  |  Special CD: %.1fs\n\n* %s × %s Signature Special:\n%s [%s]\n%s\n\n* Synergy (%s): %s\n\nCast — %s:\n%s" % [
			"UNLOCKED" if is_u else "[LOCKED] Boss Unlock", aff["label"],
			w_dict["attack_name"], w_dict["attack_style"],
			int(w_dict["attack_dmg"]), int(float(w_dict["crit_chance"]) * 100.0), float(w_dict["special_cd"]),
			hero["name"], w_dict["short_name"], spec["name"], spec["style_tag"], spec["desc"],
			syn.get("tag", "Standard"), syn.get("note", ""),
			w_dict["cast_name"], w_dict["cast_desc"]
		]

	for w in DataRegistry.WEAPONS:
		if active_weapon_group != "all" and w["group"] != active_weapon_group:
			continue
		var is_u: bool = w["id"] in unlocked
		var is_sel: bool = String(w["id"]) == String(save["selected_weapon_id"])
		var aff := DataRegistry.get_weapon_affinity(hero, w["id"])
		var w_cap: Dictionary = w
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(262, 54)
		btn.text = "%s %s%s  •  %s" % [w["icon"], w["short_name"], " [OK]" if is_sel else "", aff["label"] if is_u else "[LOCKED]"]
		btn.add_theme_font_size_override("font_size", 11.5)
		UITheme.style_button(btn, is_sel, aff["color"] if is_u else Color("#7f1d1d"))
		btn.disabled = not is_u
		btn.mouse_entered.connect(func(): show_weapon_info.call(w_cap))
		btn.focus_entered.connect(func(): show_weapon_info.call(w_cap))
		btn.pressed.connect(func():
			save["selected_weapon_id"] = w_cap["id"]
			save["onboarding"]["picked_weapon"] = true
			SaveManager.persist()
			AudioManager.play_sfx("ui_click")
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_weapons_modal()
		)
		grid.add_child(btn)

	show_weapon_info.call(DataRegistry.get_weapon(String(save["selected_weapon_id"])))


func open_mirror_modal() -> void:
	var save := SaveManager.current_save
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var totals := DataRegistry.get_hero_mirror_totals(hero["id"])
	_open_modal_base("mirror", "RIVENDELL • MIRROR OF GALADRIEL • HOVER A SKILL TO INSPECT", "%s's Permanent Blessings (* %d Mithril · %d/%d Ranks)" % [hero["name"], int(save["mithril"]), totals["total_ranks"], totals["max_ranks"]])

	# Hero Switcher Pill Bar (.mirror-hero-bar)
	var hero_bar := HBoxContainer.new()
	hero_bar.add_theme_constant_override("separation", 6)
	modal_content.add_child(hero_bar)
	var unlocked: Array = save.get("unlocked_heroes", [])
	for h in DataRegistry.HEROES:
		if not (h["id"] in unlocked):
			continue
		var is_cur: bool = String(h["id"]) == String(hero["id"])
		var h_tot := DataRegistry.get_hero_mirror_totals(String(h["id"]))
		var h_cap: Dictionary = h
		var hb := Button.new()
		hb.text = "%s (%d/%d)" % [h["name"], h_tot["total_ranks"], h_tot["max_ranks"]]
		hb.add_theme_font_size_override("font_size", 11.5)
		UITheme.style_button(hb, is_cur, h["color"] if is_cur else Color("#475569"))
		hb.pressed.connect(func():
			save["selected_hero_id"] = h_cap["id"]
			SaveManager.persist()
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_mirror_modal()
		)
		hero_bar.add_child(hb)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	modal_content.add_child(split)

	# LEFT: Compact 2x4 Skill Selector Grid (all 8 skills fit cleanly with ZERO scroll!)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(560, 0)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	split.add_child(grid)

	# RIGHT: Secondary Hover Inspector Tab!
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail.add_child(dv)
	var d_title := Label.new()
	d_title.add_theme_font_size_override("font_size", 16)
	d_title.add_theme_color_override("font_color", Color("#fef08a"))
	d_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(d_title)
	var d_body := Label.new()
	d_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_body.add_theme_font_size_override("font_size", 13)
	d_body.add_theme_color_override("font_color", Color("#86efac"))
	dv.add_child(d_body)

	var show_skill_info := func(sk_dict: Dictionary) -> void:
		var r := SaveManager.get_hero_skill_rank(hero["id"], String(sk_dict["id"]))
		var bd := DataRegistry.get_mirror_skill_breakdown(sk_dict, r)
		var maxed: bool = bd["maxed"]
		var cost: int = bd["cost"]
		detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.065, 0.11, 0.96), Color("#fde047") if maxed else Color("#7dd3fc"), 10, 14))
		d_title.text = "%s • %s\nRank %d / %d" % [sk_dict["cat"], sk_dict["name"], r, int(sk_dict["max_rank"])]
		var lines: Array[String] = []
		for row in bd["rows"]:
			if maxed:
				lines.append("• %s: %s (MAXED)" % [row["label"], row["curr_text"]])
			elif r == 0:
				lines.append("• %s: %s at Rank 1" % [row["label"], row["next_text"]])
			else:
				lines.append("• %s: %s -> %s (%s)" % [row["label"], row["curr_text"], row["next_text"], row["delta_text"]])
		lines.append("")
		lines.append("Status: [OK] MAXIMUM RANK" if maxed else "Next Rank Cost: * %d Mithril (You have %d)" % [cost, int(save["mithril"])])
		lines.append("\nTip: Click the Upgrade button on the left card to invest Mithril permanently into %s!" % hero["name"])
		d_body.text = "\n".join(lines)

	var skills := DataRegistry.get_hero_mirror_skills(hero["id"])
	for sk in skills:
		var sk_cap: Dictionary = sk
		var r := SaveManager.get_hero_skill_rank(hero["id"], String(sk["id"]))
		var bd := DataRegistry.get_mirror_skill_breakdown(sk, r)
		var maxed: bool = bd["maxed"]
		var cost: int = bd["cost"]
		var can_buy := (not maxed and int(save["mithril"]) >= cost)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(272, 92)
		card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.08, 0.1, 0.16, 0.94), Color("#fde047") if maxed else (Color("#7dd3fc") if r > 0 else Color("#475569")), 8, 8))
		card.mouse_entered.connect(func(): show_skill_info.call(sk_cap))
		grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var header := Label.new()
		header.text = "%s (%d/%d)" % [sk["name"], r, int(sk["max_rank"])]
		header.add_theme_font_size_override("font_size", 12.5)
		header.add_theme_color_override("font_color", Color("#fef08a"))
		vb.add_child(header)

		var buy_btn := Button.new()
		buy_btn.text = "[OK] MAXED" if maxed else ("UPGRADE * %d M" % cost if can_buy else "NEED * %d M" % cost)
		buy_btn.add_theme_font_size_override("font_size", 11.5)
		UITheme.style_button(buy_btn, can_buy)
		buy_btn.disabled = not can_buy
		buy_btn.mouse_entered.connect(func(): show_skill_info.call(sk_cap))
		buy_btn.focus_entered.connect(func(): show_skill_info.call(sk_cap))
		buy_btn.pressed.connect(func():
			save["mithril"] = int(save["mithril"]) - cost
			SaveManager.set_hero_skill_rank(hero["id"], String(sk_cap["id"]), r + 1)
			AudioManager.play_sfx("boon")
			open_mirror_modal()
		)
		vb.add_child(buy_btn)

	if not skills.is_empty():
		show_skill_info.call(skills[0])


func open_one_ring_modal() -> void:
	var save := SaveManager.current_save
	_open_modal_base("one_ring", "RIVENDELL • PEDESTAL OF THE ONE RING", "The Ruling Ring of Sauron")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "“One Ring to rule them all, One Ring to find them…”\n\nSlipping on the One Ring in combat draws you into the Unseen World for 6 seconds: enemies lose sight of you and all strikes deal +120%% guaranteed Critical damage while draining your life force.\n\nStatus: %s" % ("UNLOCKED" if save.get("one_ring_unlocked", false) else "[LOCKED] SEALED — Vanquish Sauron in Mordor (Act IV) to claim The One Ring.")
	modal_content.add_child(l)


func open_codex_modal() -> void:
	var save := SaveManager.current_save
	var def_bosses: Dictionary = save.get("defeated_bosses", {})
	var seen_bosses: Array = save.get("encountered", {}).get("bosses", [])
	_open_modal_base("codex", "RIVENDELL • ELROND'S SPOILER-FREE CHRONICLE", "Hover an Act Guardian to inspect Chronicle lore (%d / 4 Discovered)" % seen_bosses.size())

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	modal_content.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	left.add_theme_constant_override("separation", 10)
	split.add_child(left)

	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail)
	var d_lbl := Label.new()
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 14)
	detail.add_child(d_lbl)

	var show_entry := func(ent: Dictionary) -> void:
		var seen: bool = (ent["id"] in seen_bosses) or bool(def_bosses.get(ent["id"], false))
		var defeated := bool(def_bosses.get(ent["id"], false))
		detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.065, 0.11, 0.96), Color("#86efac") if defeated else Color("#f472b6"), 10, 16))
		if not seen:
			d_lbl.text = "%s Guardian: ???  [UNSEEN]\n\nRealm: %s\n\nAn unknown guardian awaits beyond %s. Confront this foe in battle to uncover its Chronicle entry without spoilers." % [ent["act"], ent["realm"], ent["realm"]]
		else:
			d_lbl.text = "%s Guardian: %s\nStatus: %s\nRealm: %s\n\n%s\n\nRewards:\n%s" % [ent["act"], ent["title"], "[OK] VANQUISHED" if defeated else "ENCOUNTERED", ent["realm"], ent["desc"], ent["rewards"]]

	for entry in DataRegistry.BOSS_CATALOG:
		var e_cap: Dictionary = entry
		var seen: bool = (entry["id"] in seen_bosses) or bool(def_bosses.get(entry["id"], false))
		var defeated := bool(def_bosses.get(entry["id"], false))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(390, 74)
		btn.text = "%s — %s\n%s" % [entry["act"], entry["title"] if seen else "??? [UNSEEN]", "[OK] VANQUISHED" if defeated else ("ENCOUNTERED" if seen else entry["realm"])]
		UITheme.style_button(btn, defeated, Color("#86efac") if defeated else Color("#64748b"))
		btn.mouse_entered.connect(func(): show_entry.call(e_cap))
		btn.focus_entered.connect(func(): show_entry.call(e_cap))
		btn.pressed.connect(func(): show_entry.call(e_cap))
		left.add_child(btn)

	if not DataRegistry.BOSS_CATALOG.is_empty():
		show_entry.call(DataRegistry.BOSS_CATALOG[0])


func open_prologue_modal() -> void:
	_open_modal_base("prologue", "THE THIRD AGE OF MIDDLE-EARTH • COUNCIL OF ELROND", "THE SHADOW RISES ANEW")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "Three thousand years after Isildur cut the One Ring from the Dark Lord's hand, Sauron stirs once more behind the Black Gate of Mordor.\n\nYour Quest: From the sanctuary of Rivendell, embark across four perilous realms — Mines of Moria & Amon Hen, Weathertop, Isengard, and Mount Doom — to halt Sauron's return.\n\nBefore You Embark:\n  1. Walk West to the Fellowship Council to choose your Hero.\n  2. Walk East to the Armory to choose your Weapon and test your Hero × Weapon Signature Special on the Orc Training Dummy!\n  3. Walk North to the Gates of Rivendell to embark."
	modal_content.add_child(l)


func open_controls_modal() -> void:
	var sc := InputDeviceManager.get_scheme()
	_open_modal_base("controls", "ADAPTIVE COMMANDS • %s" % sc["badge"], "Controls & Combat Guide")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "Active Input Mode: %s (auto-switches live when pressing Keyboard/Mouse or PS5 DualSense / Xbox Controller!)\n\n• Move: %s\n• Aim: %s\n• Primary Attack / Hold to Charge: %s / %s\n• Hero × Weapon Signature Special: %s\n• Arcane Cast: %s\n• Dash / Dodge: %s\n• Interact at Stations & Doors: %s\n• The One Ring: %s\n• Pause / Build Inspector: %s" % [
		sc["badge"], sc["move"], sc["aim"], sc["attack"], sc["charge"], sc["special"], sc["cast"], sc["dash"], sc["interact"], sc["ring"], sc["pause"]
	]
	modal_content.add_child(l)
