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
	frame.custom_minimum_size = Vector2(980, 610)
	frame.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.075, 0.13, 0.98), Color("#d4af37"), 12, 18))
	center.add_child(frame)

	modal_scroll = ScrollContainer.new()
	modal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	ttl.add_theme_font_size_override("font_size", 24)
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
	_open_modal_base("heroes", "RIVENDELL • FELLOWSHIP COUNCIL", "Choose Your Hero (%d / %d Unlocked)" % [unlocked.size(), DataRegistry.HEROES.size()])

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	modal_content.add_child(grid)

	var sel_hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var sel_weapon := DataRegistry.get_weapon(String(save["selected_weapon_id"]))
	var spec := DataRegistry.get_hero_weapon_special(sel_hero["id"], sel_weapon["id"])

	for h in DataRegistry.HEROES:
		var is_u: bool = h["id"] in unlocked
		var is_sel: bool = String(h["id"]) == String(save["selected_hero_id"])
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(210, 114)
		card.add_theme_stylebox_override("panel", UITheme.make_panel(
			Color(0.09, 0.11, 0.17, 0.96) if is_sel else Color(0.06, 0.075, 0.12, 0.92),
			Color("#fde047") if is_sel else (h["color"] if is_u else Color("#7f1d1d", 0.7)),
			8, 8
		))
		grid.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		cv.add_child(top_r)

		var p_img := TextureRect.new()
		p_img.custom_minimum_size = Vector2(54, 54)
		p_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(String(h["sprite"])):
			p_img.texture = load(String(h["sprite"]))
		if not is_u:
			p_img.modulate = Color(0.25, 0.25, 0.3, 0.8)
		top_r.add_child(p_img)

		var h_lbl := Label.new()
		h_lbl.text = "%s%s\n%s\nHP %d • SPD %d" % [h["name"], " [*]" if is_sel else "", h["title"].split("•")[0].strip_edges(), int(h["max_hp"]), int(h["move_speed"])]
		h_lbl.add_theme_font_size_override("font_size", 11.5)
		h_lbl.add_theme_color_override("font_color", Color("#fef08a") if is_sel else (Color("#e2e8f0") if is_u else Color("#94a3b8")))
		top_r.add_child(h_lbl)

		var btn := Button.new()
		btn.text = "[OK] ACTIVE HERO" if is_sel else ("SELECT HERO" if is_u else "[LOCKED] Boss Unlock")
		btn.add_theme_font_size_override("font_size", 11.5)
		UITheme.style_button(btn, is_sel, Color("#fde047") if is_sel else (Color("#64748b") if is_u else Color("#7f1d1d")))
		btn.disabled = not is_u
		btn.pressed.connect(func():
			save["selected_hero_id"] = h["id"]
			save["onboarding"]["picked_hero"] = true
			SaveManager.persist()
			AudioManager.play_sfx("ui_click")
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_heroes_modal()
		)
		cv.add_child(btn)

	var detail := PanelContainer.new()
	detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.06, 0.1, 0.94), sel_hero["color"], 8, 14))
	modal_content.add_child(detail)
	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 14)
	detail.add_child(d_row)
	var d_port := TextureRect.new()
	d_port.custom_minimum_size = Vector2(96, 96)
	d_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(String(sel_hero["sprite"])):
		d_port.texture = load(String(sel_hero["sprite"]))
	d_row.add_child(d_port)
	var d_lbl := Label.new()
	d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.text = "%s — %s\n* Passive (%s): %s\nBase HP: %d  |  Speed: %d  |  Crit: %d%%\n\n* Active %s × %s Special: %s [%s]\n%s" % [
		sel_hero["name"], sel_hero["title"], sel_hero["passive_name"], sel_hero["passive_desc"],
		sel_hero["max_hp"], int(sel_hero["move_speed"]), int(sel_hero["crit_chance"] * 100.0),
		sel_hero["name"], sel_weapon["short_name"], spec["name"], spec["style_tag"], spec["desc"]
	]
	d_row.add_child(d_lbl)


func open_weapons_modal() -> void:
	var save := SaveManager.current_save
	if not bool(save["onboarding"].get("picked_weapon", false)):
		save["onboarding"]["picked_weapon"] = true
		SaveManager.persist()
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var unlocked: Array = save["unlocked_weapons"]
	_open_modal_base("weapons", "RIVENDELL • ARMORY OF THE LAST HOMELY HOUSE", "Choose Weapon for %s (%d / %d Unlocked)" % [hero["name"], unlocked.size(), DataRegistry.WEAPONS.size()])

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	modal_content.add_child(filter_row)
	for grp in DataRegistry.WEAPON_GROUPS:
		var fb := Button.new()
		fb.text = grp["label"]
		UITheme.style_button(fb, active_weapon_group == grp["id"])
		fb.pressed.connect(func():
			active_weapon_group = grp["id"]
			open_weapons_modal()
		)
		filter_row.add_child(fb)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	modal_content.add_child(grid)

	for w in DataRegistry.WEAPONS:
		if active_weapon_group != "all" and w["group"] != active_weapon_group:
			continue
		var is_u: bool = w["id"] in unlocked
		var is_sel: bool = String(w["id"]) == String(save["selected_weapon_id"])
		var aff := DataRegistry.get_weapon_affinity(hero, w["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(205, 86)
		btn.text = "%s %s%s\n%s\n%s" % [w["icon"], w["short_name"], " [OK]" if is_sel else "", w["category"], aff["label"] if is_u else "[LOCKED] Boss Unlock"]
		UITheme.style_button(btn, is_sel, aff["color"] if is_u else Color("#7f1d1d"))
		btn.disabled = not is_u
		btn.pressed.connect(func():
			save["selected_weapon_id"] = w["id"]
			save["onboarding"]["picked_weapon"] = true
			SaveManager.persist()
			AudioManager.play_sfx("ui_click")
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_weapons_modal()
		)
		grid.add_child(btn)

	var active_w := DataRegistry.get_weapon(String(save["selected_weapon_id"]))
	var spec := DataRegistry.get_hero_weapon_special(hero["id"], active_w["id"])
	var syn: Dictionary = spec.get("synergy", {})
	var detail := PanelContainer.new()
	detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.06, 0.1, 0.92), spec["color"], 8, 14))
	modal_content.add_child(detail)
	var d_lbl := Label.new()
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.text = "%s %s (%s)\nAttack — %s: %s\n\n* %s × %s Signature Special — %s [%s]\n%s\n* Weapon Synergy (%s): %s\n\nCast — %s: %s" % [
		active_w["icon"], active_w["name"], active_w["category"],
		active_w["attack_name"], active_w["attack_style"],
		hero["name"], active_w["short_name"], spec["name"], spec["style_tag"], spec["desc"],
		syn.get("tag", "Standard"), syn.get("note", ""),
		active_w["cast_name"], active_w["cast_desc"]
	]
	detail.add_child(d_lbl)


func open_mirror_modal() -> void:
	var save := SaveManager.current_save
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var totals := DataRegistry.get_hero_mirror_totals(hero["id"])
	_open_modal_base("mirror", "RIVENDELL • MIRROR OF GALADRIEL", "%s's Permanent Blessings  (* %d Mithril · %d/%d Ranks)" % [hero["name"], int(save["mithril"]), totals["total_ranks"], totals["max_ranks"]])

	# Mirror First-Game Hero Switcher Pill Bar (.mirror-hero-bar) so players can upgrade any unlocked hero!
	var hero_bar := HBoxContainer.new()
	hero_bar.add_theme_constant_override("separation", 6)
	modal_content.add_child(hero_bar)
	var unlocked: Array = save.get("unlocked_heroes", [])
	for h in DataRegistry.HEROES:
		if not (h["id"] in unlocked):
			continue
		var is_cur: bool = String(h["id"]) == String(hero["id"])
		var h_tot := DataRegistry.get_hero_mirror_totals(String(h["id"]))
		var hb := Button.new()
		hb.text = "%s (%d/%d)" % [h["name"], h_tot["total_ranks"], h_tot["max_ranks"]]
		hb.add_theme_font_size_override("font_size", 12)
		UITheme.style_button(hb, is_cur, h["color"] if is_cur else Color("#475569"))
		hb.pressed.connect(func():
			save["selected_hero_id"] = h["id"]
			SaveManager.persist()
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_mirror_modal()
		)
		hero_bar.add_child(hb)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	modal_content.add_child(grid)

	for sk in DataRegistry.get_hero_mirror_skills(hero["id"]):
		var r := SaveManager.get_hero_skill_rank(hero["id"], String(sk["id"]))
		var bd := DataRegistry.get_mirror_skill_breakdown(sk, r)
		var maxed: bool = bd["maxed"]
		var cost: int = bd["cost"]
		var can_buy := (not maxed and int(save["mithril"]) >= cost)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.08, 0.1, 0.16, 0.94), Color("#fde047") if maxed else (Color("#7dd3fc") if r > 0 else Color("#475569")), 8, 12))
		grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var header := Label.new()
		header.text = "%s  •  %s  (Rank %d / %d)" % [sk["cat"], sk["name"], r, int(sk["max_rank"])]
		header.add_theme_font_size_override("font_size", 14)
		header.add_theme_color_override("font_color", Color("#fef08a"))
		vb.add_child(header)

		for row in bd["rows"]:
			var rl := Label.new()
			if maxed:
				rl.text = "  • %s: %s (MAXED)" % [row["label"], row["curr_text"]]
			elif r == 0:
				rl.text = "  • %s: %s at Rank 1" % [row["label"], row["next_text"]]
			else:
				rl.text = "  • %s: %s -> %s (%s)" % [row["label"], row["curr_text"], row["next_text"], row["delta_text"]]
			rl.add_theme_font_size_override("font_size", 12.5)
			rl.add_theme_color_override("font_color", Color("#86efac") if not maxed else Color("#fde047"))
			vb.add_child(rl)

		var buy_btn := Button.new()
		buy_btn.text = "[OK] MAXED" if maxed else ("UPGRADE * %d Mithril" % cost if can_buy else "NEED * %d Mithril" % cost)
		UITheme.style_button(buy_btn, can_buy)
		buy_btn.disabled = not can_buy
		buy_btn.pressed.connect(func():
			save["mithril"] = int(save["mithril"]) - cost
			SaveManager.set_hero_skill_rank(hero["id"], String(sk["id"]), r + 1)
			AudioManager.play_sfx("boon")
			open_mirror_modal()
		)
		vb.add_child(buy_btn)


func open_one_ring_modal() -> void:
	var save := SaveManager.current_save
	_open_modal_base("one_ring", "RIVENDELL • PEDESTAL OF THE ONE RING", "The Ruling Ring of Sauron")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "“One Ring to rule them all, One Ring to find them…”\n\nSlipping on the One Ring in combat draws you into the Unseen World (custom spectral GLSL shader!) for 6 seconds: enemies lose sight of you and all strikes deal +120%% guaranteed Critical damage while draining your life force.\n\nStatus: %s" % ("UNLOCKED" if save.get("one_ring_unlocked", false) else "[LOCKED] SEALED — Vanquish Sauron in Mordor (Act IV) to claim The One Ring.")
	modal_content.add_child(l)


func open_codex_modal() -> void:
	var save := SaveManager.current_save
	var def_bosses: Dictionary = save.get("defeated_bosses", {})
	var seen_bosses: Array = save.get("encountered", {}).get("bosses", [])
	_open_modal_base("codex", "RIVENDELL • ELROND'S SPOILER-FREE CHRONICLE", "Guardians & Bestiary (%d / 4 Discovered)" % seen_bosses.size())

	for entry in DataRegistry.BOSS_CATALOG:
		var seen: bool = (entry["id"] in seen_bosses) or bool(def_bosses.get(entry["id"], false))
		var defeated := bool(def_bosses.get(entry["id"], false))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.07, 0.09, 0.14, 0.92), Color("#86efac") if defeated else Color("#475569"), 8, 12))
		modal_content.add_child(card)
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not seen:
			l.text = "%s Guardian: ???  [UNSEEN]\nAn unknown guardian awaits beyond %s. Confront this foe in battle to uncover its Chronicle entry without spoilers." % [entry["act"], entry["realm"]]
		else:
			l.text = "%s Boss: %s  [%s]\n%s\n%s" % [entry["act"], entry["title"], "[OK] VANQUISHED" if defeated else "ENCOUNTERED", entry["desc"], entry["rewards"]]
		card.add_child(l)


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
