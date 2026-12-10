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
var active_inner_scroll: ScrollContainer = null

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
var active_mirror_category: String = "movement"
var active_achievement_tab: String = "all"
var active_modal: String = ""

# Rivendell Achievement Unlock Celebration Animation (Elvish Runestone Banner!)
class AchGlowRays extends Control:
	var accent: Color = Color("#fde047")
	var phase: float = 0.0
	func _draw() -> void:
		var c := size * 0.5
		for i in range(12):
			var a := phase * 0.9 + float(i) * TAU / 12.0
			var len_r := 180.0 + sin(phase * 3.0 + float(i)) * 18.0
			draw_line(c, c + Vector2(cos(a), sin(a)) * len_r, Color(accent.r, accent.g, accent.b, 0.24), 4.0, true)
		draw_circle(c, 58.0, Color(accent.r, accent.g, accent.b, 0.18))

var ach_banner_wrap: Control
var ach_banner_glow: AchGlowRays
var ach_banner_panel: PanelContainer
var ach_banner_elvish: Label
var ach_banner_title: Label
var ach_banner_desc: Label
var ach_banner_reward: Label
var ach_queue: Array[Dictionary] = []
var ach_timer: float = 0.0
var ach_max_timer: float = 4.2


func _ready() -> void:
	layer = 30
	_build_hud()
	_build_modal_shell()
	_build_achievement_banner()
	GameEvents.input_scheme_changed.connect(func(_s): refresh_hud())
	GameEvents.save_updated.connect(func(_s): refresh_hud())
	GameEvents.loadout_changed.connect(func(_h, _w): refresh_hud())
	GameEvents.toast_requested.connect(show_toast)
	GameEvents.ui_cancel_requested.connect(_on_ui_cancel_requested)
	GameEvents.ui_tab_step_requested.connect(_on_ui_tab_step_requested)
	GameEvents.achievements_unlocked.connect(_on_achievements_unlocked)
	refresh_hud()
	call_deferred("_check_pending_achievements")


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
	tr.offset_left = -610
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
		["* Feats", "achievements"], ["(O) Ring", "one_ring"], [" Codex", "codex"], ["-> Embark", "embark"],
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
	frame.custom_minimum_size = Vector2(1120, 620)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.075, 0.13, 0.98), Color("#d4af37"), 12, 16))
	center.add_child(frame)

	modal_scroll = ScrollContainer.new()
	modal_scroll.custom_minimum_size = Vector2(1088, 588)
	modal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	modal_scroll.follow_focus = true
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


func _process(delta: float) -> void:
	if ach_timer > 0.0 and ach_banner_wrap != null:
		ach_timer -= delta
		var el: float = ach_max_timer - ach_timer
		var a_in: float = clampf(el / 0.35, 0.0, 1.0)
		var a_out: float = clampf(ach_timer / 0.45, 0.0, 1.0)
		ach_banner_wrap.modulate.a = minf(a_in, a_out)
		if ach_banner_panel != null:
			var sc_a := lerpf(0.86, 1.0, minf(1.0, el / 0.30))
			ach_banner_panel.scale = Vector2(sc_a, sc_a)
		if ach_banner_glow != null:
			ach_banner_glow.phase = el
			ach_banner_glow.queue_redraw()
		if ach_timer <= 0.0:
			ach_banner_wrap.visible = false
			_play_next_achievement_banner()
	if modal_backdrop.visible:
		# Smooth Right-Stick scrolling inside any Hub modal (especially Shrine of Completion Runestones!)
		var rs := InputDeviceManager.get_best_right_stick()
		if absf(rs.y) > 0.24:
			var sc_target := _get_active_scroll_container()
			if sc_target != null:
				sc_target.scroll_vertical = maxi(0, sc_target.scroll_vertical + int(round(rs.y * 460.0 * delta)))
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


func _get_active_scroll_container() -> ScrollContainer:
	if active_inner_scroll != null and is_instance_valid(active_inner_scroll) and active_inner_scroll.is_inside_tree():
		return active_inner_scroll
	return modal_scroll


func _input(event: InputEvent) -> void:
	if modal_backdrop.visible:
		if event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				var sc_target := _get_active_scroll_container()
				if sc_target != null:
					var step_px: int = -56 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 56
					var vbar := sc_target.get_v_scroll_bar()
					var max_v: int = int(maxf(0.0, vbar.max_value - vbar.page)) if (vbar != null and vbar.max_value > 1.0) else 4000
					sc_target.scroll_vertical = clampi(sc_target.scroll_vertical + step_px, 0, maxi(0, max_v))
					get_viewport().set_input_as_handled()
					return
		if event is InputEventKey and event.pressed:
			var ke := event as InputEventKey
			if ke.keycode == KEY_PAGEUP or ke.keycode == KEY_PAGEDOWN:
				var sc_target := _get_active_scroll_container()
				if sc_target != null:
					var step_pg: int = -220 if ke.keycode == KEY_PAGEUP else 220
					var vbar_pg := sc_target.get_v_scroll_bar()
					var max_pg: int = int(maxf(0.0, vbar_pg.max_value - vbar_pg.page)) if (vbar_pg != null and vbar_pg.max_value > 1.0) else 4000
					sc_target.scroll_vertical = clampi(sc_target.scroll_vertical + step_pg, 0, maxi(0, max_pg))
					get_viewport().set_input_as_handled()
					return
		if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			close_modal()
			get_viewport().set_input_as_handled()
			return
		if active_modal == "weapons":
			if event.is_action_pressed("ui_tab_next"):
				_cycle_weapon_group(1)
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_tab_prev"):
				_cycle_weapon_group(-1)
				get_viewport().set_input_as_handled()
				return
		elif active_modal == "mirror":
			if event.is_action_pressed("ui_tab_next"):
				_cycle_mirror_category(1)
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_tab_prev"):
				_cycle_mirror_category(-1)
				get_viewport().set_input_as_handled()
				return
		elif active_modal == "achievements":
			if event.is_action_pressed("ui_tab_next"):
				_cycle_achievement_tab(1)
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_tab_prev"):
				_cycle_achievement_tab(-1)
				get_viewport().set_input_as_handled()
				return
	elif visible and event.is_action_pressed("pause"):
		open_controls_modal()
		get_viewport().set_input_as_handled()


func _cycle_weapon_group(step: int) -> void:
	var idx := 0
	for i in range(DataRegistry.WEAPON_GROUPS.size()):
		if String(DataRegistry.WEAPON_GROUPS[i]["id"]) == active_weapon_group:
			idx = i
			break
	idx = posmod(idx + step, DataRegistry.WEAPON_GROUPS.size())
	active_weapon_group = String(DataRegistry.WEAPON_GROUPS[idx]["id"])
	AudioManager.play_sfx("ui_click")
	open_weapons_modal()


func _cycle_mirror_category(step: int) -> void:
	var idx := 0
	for i in range(DataRegistry.MIRROR_CATEGORIES.size()):
		if String(DataRegistry.MIRROR_CATEGORIES[i]["id"]) == active_mirror_category:
			idx = i
			break
	idx = posmod(idx + step, DataRegistry.MIRROR_CATEGORIES.size())
	active_mirror_category = String(DataRegistry.MIRROR_CATEGORIES[idx]["id"])
	AudioManager.play_sfx("ui_click")
	open_mirror_modal()


func _cycle_mirror_hero(step: int) -> void:
	var save := SaveManager.current_save
	var cur_id := String(save.get("selected_hero_id", "aragorn"))
	var idx := 0
	for i in range(DataRegistry.HEROES.size()):
		if String(DataRegistry.HEROES[i]["id"]) == cur_id:
			idx = i
			break
	idx = posmod(idx + step, DataRegistry.HEROES.size())
	var next_id := String(DataRegistry.HEROES[idx]["id"])
	save["selected_hero_id"] = next_id
	SaveManager.persist()
	if next_id in save.get("unlocked_heroes", []):
		GameEvents.loadout_changed.emit(next_id, String(save["selected_weapon_id"]))
	AudioManager.play_sfx("ui_click")
	open_mirror_modal()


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


func _on_ui_cancel_requested() -> void:
	if modal_backdrop.visible:
		close_modal()


func _on_ui_tab_step_requested(step: int) -> void:
	if not modal_backdrop.visible:
		return
	if active_modal == "weapons":
		_cycle_weapon_group(step)
	elif active_modal == "mirror":
		_cycle_mirror_category(step)
	elif active_modal == "achievements":
		_cycle_achievement_tab(step)


func _open_modal_base(modal_id: String, eyebrow_txt: String, title_txt: String) -> void:
	active_modal = modal_id
	active_inner_scroll = null
	modal_backdrop.visible = true
	if modal_scroll != null:
		modal_scroll.scroll_vertical = 0
	UITheme.set_active_modal_root(modal_backdrop)
	if hub_ref != null and hub_ref.hero != null:
		hub_ref.hero.input_locked = true
		hub_ref.hero.velocity = Vector2.ZERO
		hub_ref.hero.is_charging = false
	for ch in modal_content.get_children():
		modal_content.remove_child(ch)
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
	UITheme.apply_display_font(ttl, false)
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
	active_inner_scroll = null
	modal_backdrop.visible = false
	UITheme.clear_active_modal_root(modal_backdrop)
	if hub_ref != null and hub_ref.hero != null:
		hub_ref.hero.absorb_post_modal_input(0.24)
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
	elif station_id == "achievements":
		open_achievements_modal()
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

	# LEFT: Compact 3-column Hero Selector Grid (fits all 6 Core + 3 Mythic Heroes cleanly with ZERO scroll!)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.custom_minimum_size = Vector2(560, 0)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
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
		var is_m: bool = bool(h_dict.get("is_mythic", false))
		var eff_wid := String(h_dict.get("embedded_weapon_id", sel_weapon["id"])) if is_m else String(sel_weapon["id"])
		var eff_w := DataRegistry.get_weapon(eff_wid)
		var spec := DataRegistry.get_hero_weapon_special(String(h_dict["id"]), eff_wid)
		detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.05, 0.065, 0.11, 0.96), h_dict["color"], 10, 14))
		if ResourceLoader.exists(String(h_dict["sprite"])):
			d_port.texture = load(String(h_dict["sprite"]))
		d_port.modulate = Color.WHITE if is_u else Color(0.35, 0.35, 0.4, 0.9)
		var badge_h := ("[MYTHIC • UNLOCKED]" if is_m else "[OK] UNLOCKED") if is_u else ("[LOCKED] " + String(h_dict.get("unlock_hint", "Vanquish Bosses to Unlock")))
		d_head.text = "%s\n%s\n%s" % [h_dict["name"], h_dict["title"], badge_h]
		var extra_note := ("\n* EMBEDDED MYTHIC WEAPON: %s (Cannot equip other weapons; no Mirror upgrades needed; only [Q] Cast upgrades during runs!)" % String(eff_w["name"])) if is_m else ""
		d_body.text = "* Passive — %s\n%s%s\n\nBase Vitals: HP %d  |  Speed %d  |  Crit %d%%  |  Armor %d%%\n\n* %s × %s Signature Special:\n%s [%s]\n%s" % [
			h_dict["passive_name"], h_dict["passive_desc"], extra_note,
			int(h_dict["max_hp"]), int(h_dict["move_speed"]), int(float(h_dict["crit_chance"]) * 100.0), int(float(h_dict["armor"]) * 100.0),
			h_dict["name"], eff_w["short_name"], spec["name"], spec["style_tag"], spec["desc"]
		]

	for h in DataRegistry.HEROES:
		var is_u: bool = h["id"] in unlocked
		var is_m: bool = bool(h.get("is_mythic", false))
		var is_sel: bool = String(h["id"]) == String(save["selected_hero_id"])
		var h_cap: Dictionary = h
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 96)
		var sub_tag := ("HP %d • MYTHIC" % int(h["max_hp"])) if (is_u and is_m) else (("HP %d • SPD %d" % [int(h["max_hp"]), int(h["move_speed"])]) if is_u else ("[MYTHIC LOCKED]" if is_m else "[LOCKED] Boss"))
		btn.text = "%s%s\n%s\n%s" % [h["name"], " [*]" if is_sel else "", h["title"].split("•")[0].strip_edges(), sub_tag]
		btn.add_theme_font_size_override("font_size", 11)
		UITheme.style_button(btn, is_sel, Color("#fde047") if is_sel else (h["color"] if is_u else (Color("#c084fc", 0.55) if is_m else Color("#7f1d1d"))))
		btn.modulate = Color.WHITE if is_u else Color(0.66, 0.68, 0.75, 0.80)
		btn.mouse_entered.connect(func(): show_hero_info.call(h_cap))
		btn.focus_entered.connect(func(): show_hero_info.call(h_cap))
		btn.pressed.connect(func():
			show_hero_info.call(h_cap)
			if not is_u:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				show_toast("%s is locked — %s" % [h_cap["name"], String(h_cap.get("unlock_hint", "Defeat Act Boss"))], Color("#f87171"))
				return
			save["selected_hero_id"] = h_cap["id"]
			if bool(h_cap.get("is_mythic", false)):
				save["selected_weapon_id"] = String(h_cap.get("embedded_weapon_id", "mythic_narsil_king"))
				save["onboarding"]["picked_weapon"] = true
			else:
				var eq_chk := DataRegistry.can_hero_equip_weapon(String(h_cap["id"]), String(save.get("selected_weapon_id", "sword")))
				if not bool(eq_chk.get("ok", true)):
					var def_w := String(h_cap.get("default_weapon_id", "sword"))
					save["selected_weapon_id"] = def_w if (def_w in save.get("unlocked_weapons", [])) else "sword"
			save["onboarding"]["picked_hero"] = true
			SaveManager.persist()
			AudioManager.play_sfx("ui_click")
			GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_heroes_modal()
		)
		grid.add_child(btn)

	show_hero_info.call(DataRegistry.get_hero(String(save["selected_hero_id"])))
	UITheme.focus_first_button(grid)


func open_weapons_modal() -> void:
	var save := SaveManager.current_save
	if not bool(save["onboarding"].get("picked_weapon", false)):
		save["onboarding"]["picked_weapon"] = true
		SaveManager.persist()
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var unlocked: Array = save["unlocked_weapons"]
	_open_modal_base("weapons", "RIVENDELL • ARMORY OF THE LAST HOMELY HOUSE", "Choose Weapon for %s (%d / %d Unlocked)" % [hero["name"], unlocked.size(), DataRegistry.WEAPONS.size()])

	# Filter Row + Quick Change Hero shortcut (mirrors first game!)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	modal_content.add_child(filter_row)
	for grp in DataRegistry.WEAPON_GROUPS:
		var fb := Button.new()
		fb.text = grp["label"]
		fb.add_theme_font_size_override("font_size", 11.5)
		UITheme.style_button(fb, active_weapon_group == grp["id"])
		fb.pressed.connect(func():
			active_weapon_group = grp["id"]
			open_weapons_modal()
		)
		filter_row.add_child(fb)

	var f_sp := Control.new()
	f_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(f_sp)

	var jump_h := Button.new()
	jump_h.text = "[+] Change Hero"
	jump_h.add_theme_font_size_override("font_size", 11.5)
	UITheme.style_button(jump_h, false, Color("#d4af37"))
	jump_h.pressed.connect(open_heroes_modal)
	filter_row.add_child(jump_h)

	# TOP: Compact 7-column Armory Card Grid (all 14 weapons in 2 neat rows — mirrors .armory-grid-large!)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	modal_content.add_child(grid)

	# BOTTOM: First-game-style Rich Weapon Detail Box (.hero-detail with 3 Stat Chips + Gold-Border Kit List!)
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_content.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 7)
	detail.add_child(dv)

	var d_head := HBoxContainer.new()
	d_head.add_theme_constant_override("separation", 10)
	dv.add_child(d_head)
	var d_title := UITheme.make_tolkien_label("", 17, Color("#fef08a"), false)
	d_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_head.add_child(d_title)
	var d_aff := Label.new()
	d_aff.add_theme_font_size_override("font_size", 12)
	d_head.add_child(d_aff)

	var d_lock := Label.new()
	d_lock.visible = false
	d_lock.add_theme_font_size_override("font_size", 11.5)
	d_lock.add_theme_color_override("font_color", Color("#fca5a5"))
	dv.add_child(d_lock)

	# 3 Stat Chips Row (Attack DMG, Special DMG, Weapon Crit)
	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 10)
	dv.add_child(chip_row)
	var chip_atk := Label.new()
	var chip_spec := Label.new()
	var chip_crit := Label.new()
	for pair in [["ATTACK DMG", chip_atk], ["SPECIAL DMG", chip_spec], ["WEAPON CRIT", chip_crit]]:
		var cp := PanelContainer.new()
		cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cp.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.09, 0.11, 0.17, 0.92), Color(0.55, 0.62, 0.75, 0.25), 1, 6, 6))
		chip_row.add_child(cp)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 1)
		cp.add_child(cv)
		cv.add_child(UITheme.make_label(String(pair[0]), 9.5, UITheme.COL_MUTED))
		var val_l: Label = pair[1]
		val_l.add_theme_font_size_override("font_size", 14)
		val_l.add_theme_color_override("font_color", Color.WHITE)
		cv.add_child(val_l)

	# Gold-Left-Border Kit List (Attack / Hero × Weapon Signature Special / Cast Power)
	var kit_atk_p := PanelContainer.new()
	var kit_atk_l := Label.new()
	var kit_spec_p := PanelContainer.new()
	var kit_spec_l := Label.new()
	var kit_cast_p := PanelContainer.new()
	var kit_cast_l := Label.new()
	for kpair in [[kit_atk_p, kit_atk_l, Color("#c9a14a")], [kit_spec_p, kit_spec_l, Color("#fde047")], [kit_cast_p, kit_cast_l, Color("#7dd3fc")]]:
		var kp: PanelContainer = kpair[0]
		var kl: Label = kpair[1]
		var kcol: Color = kpair[2]
		var ksb := StyleBoxFlat.new()
		ksb.bg_color = Color(0.08, 0.10, 0.16, 0.85)
		ksb.border_color = kcol
		ksb.border_width_left = 3
		ksb.content_margin_left = 10
		ksb.content_margin_right = 10
		ksb.content_margin_top = 6
		ksb.content_margin_bottom = 6
		kp.add_theme_stylebox_override("panel", ksb)
		dv.add_child(kp)
		kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kl.add_theme_font_size_override("font_size", 11.5)
		kl.add_theme_color_override("font_color", Color("#e2e8f0"))
		kp.add_child(kl)

	var sc_map := InputDeviceManager.get_scheme()
	var show_weapon_info := func(w_dict: Dictionary) -> void:
		var is_u: bool = w_dict["id"] in unlocked
		var eq_res := DataRegistry.can_hero_equip_weapon(String(hero["id"]), String(w_dict["id"]))
		var aff := DataRegistry.get_weapon_affinity(hero, String(w_dict["id"]))
		var spec := DataRegistry.get_hero_weapon_special(String(hero["id"]), String(w_dict["id"]))
		var syn: Dictionary = spec.get("synergy", {})
		var dmg_m: float = float(aff.get("dmg_mult", 1.0))
		var spd_m: float = float(aff.get("spd_mult", 1.0))
		var crit_b: float = float(aff.get("crit_bonus", 0.0))
		var is_uniq: bool = bool(w_dict.get("is_unique", false))
		detail.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.045, 0.055, 0.095, 0.96), Color("#fde047") if is_uniq else (Color("#f87171") if String(aff["tier"]) == "mismatch" else spec["color"]), 10, 12))
		d_title.text = "%s %s  (%s)" % [w_dict["icon"], w_dict["name"], w_dict["category"]]
		d_aff.text = ("* UNIQUE RELIC — NON-UPGRADEABLE" if is_uniq else String(aff["label"]))
		d_aff.add_theme_color_override("font_color", Color("#fde047") if is_uniq else aff["color"])
		d_lock.visible = (not is_u) or (not bool(eq_res["ok"])) or (String(aff["tier"]) == "mismatch") or is_uniq
		if not is_u:
			d_lock.text = "[LOCKED] %s" % String(w_dict.get("unlock_hint", "Defeat Act Boss to unlock"))
		elif not bool(eq_res["ok"]):
			d_lock.text = "[EXCLUSIVE] %s" % String(eq_res["reason"])
		elif is_uniq:
			d_lock.text = "* ETERNAL RELIC: Extreme bespoke moveset! Cannot be upgraded during runs (only non-weapon blessings allowed)."
		elif String(aff["tier"]) == "mismatch":
			d_lock.text = "! AFFINITY WARNING: %s (Still usable, but much weaker for %s!)" % [String(aff.get("note", "")), hero["name"]]
		chip_atk.text = "%d  (×%.2f SPD)" % [int(round(float(w_dict["attack_dmg"]) * dmg_m)), float(w_dict["attack_spd"]) * spd_m]
		chip_spec.text = "%d  (%.1fs CD)" % [int(round(float(w_dict["special_dmg"]) * dmg_m)), float(w_dict["special_cd"])]
		chip_crit.text = "+%d%%" % int(round(maxf(0.0, float(w_dict["crit_chance"]) + crit_b) * 100.0))
		kit_atk_l.text = "Attack (%s) — %s: %s  (Hold for Charged Strike!)" % [sc_map["attack"], w_dict["attack_name"], w_dict["attack_style"]]
		var sp_sb := StyleBoxFlat.new()
		sp_sb.bg_color = Color(0.10, 0.11, 0.18, 0.92)
		sp_sb.border_color = spec["color"]
		sp_sb.border_width_left = 3
		sp_sb.content_margin_left = 10
		sp_sb.content_margin_right = 10
		sp_sb.content_margin_top = 6
		sp_sb.content_margin_bottom = 6
		kit_spec_p.add_theme_stylebox_override("panel", sp_sb)
		kit_spec_l.text = "%s × %s Special (%s) — %s [%s]\n%s\n* Weapon Synergy (%s): %s" % [
			hero["name"], w_dict["short_name"], sc_map["special"], spec["name"], spec["style_tag"],
			spec["desc"], syn.get("tag", "Standard"), syn.get("note", "")
		]
		kit_cast_l.text = "Cast Power (%s) — Equippable Middle-earth Powers: Discover Summons (Mountain Troll, Great Eagles, Oathbreakers) & Istari Spells in Chambers & Mini-Boss drops!" % sc_map["cast"]

	var hero_is_mythic: bool = bool(hero.get("is_mythic", false))
	var selected_w_btn: Button = null
	for w in DataRegistry.WEAPONS:
		var is_emb: bool = bool(w.get("is_mythic_embedded", false))
		var is_uniq_w: bool = bool(w.get("is_unique", false))
		if hero_is_mythic:
			if String(w["id"]) != String(hero.get("embedded_weapon_id", "")):
				continue
		else:
			if is_emb:
				continue
			if active_weapon_group == "unique":
				if not is_uniq_w:
					continue
			elif active_weapon_group != "all" and w["group"] != active_weapon_group:
				continue
		var is_u: bool = w["id"] in unlocked
		var eq_res := DataRegistry.can_hero_equip_weapon(String(hero["id"]), String(w["id"]))
		var can_equip: bool = is_u and bool(eq_res["ok"])
		var is_sel: bool = String(w["id"]) == String(save["selected_weapon_id"])
		var aff := DataRegistry.get_weapon_affinity(hero, w["id"])
		var aff_short := String(aff.get("short", "Standard"))
		var w_cap: Dictionary = w
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(148, 58)
		var tag_line := "* UNIQUE" if (is_uniq_w and can_equip) else (("[ONLY %s]" % String(DataRegistry.get_hero(String(w.get("exclusive_hero_id", "")))["name"]).to_upper()) if (is_uniq_w and is_u and not can_equip) else (aff_short if is_u else "[LOCKED]"))
		btn.text = "%s %s%s\n%s" % [w["icon"], w["short_name"], " [OK]" if is_sel else "", tag_line]
		btn.add_theme_font_size_override("font_size", 10.0)
		UITheme.style_button(btn, is_sel, Color("#fde047") if (is_uniq_w and can_equip) else (aff["color"] if can_equip else Color("#64748b", 0.45)))
		btn.modulate = Color.WHITE if can_equip else Color(0.62, 0.65, 0.72, 0.75)
		btn.mouse_entered.connect(func(): show_weapon_info.call(w_cap))
		btn.focus_entered.connect(func(): show_weapon_info.call(w_cap))
		btn.pressed.connect(func():
			show_weapon_info.call(w_cap)
			if can_equip:
				save["selected_weapon_id"] = w_cap["id"]
				save["onboarding"]["picked_weapon"] = true
				SaveManager.persist()
				AudioManager.play_sfx("ui_click")
				GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
				open_weapons_modal()
			else:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				show_toast(String(eq_res["reason"]) if (is_u and not bool(eq_res["ok"])) else String(w_cap.get("unlock_hint", "Locked weapon")), Color("#f87171"))
		)
		grid.add_child(btn)
		if is_sel:
			selected_w_btn = btn

	show_weapon_info.call(DataRegistry.get_weapon(String(save["selected_weapon_id"])))
	if selected_w_btn != null:
		selected_w_btn.call_deferred("grab_focus")
	else:
		UITheme.focus_first_button(grid)


func open_mirror_modal() -> void:
	var save := SaveManager.current_save
	var hero := DataRegistry.get_hero(String(save["selected_hero_id"]))
	var unlocked: Array = save.get("unlocked_heroes", [])
	var hero_unlocked: bool = String(hero["id"]) in unlocked
	var totals := DataRegistry.get_hero_mirror_totals(hero["id"])
	var sc := InputDeviceManager.get_scheme()
	_open_modal_base("mirror", "RIVENDELL • MIRROR OF GALADRIEL  (%s/%s Switch Category • D-Pad/Stick Navigate)" % [sc["tab_prev"], sc["tab_next"]], "Permanent Hero Blessings   (* %d Mithril)" % int(save["mithril"]))

	# 1. Hero Switcher Pill Bar (all 7 heroes cleanly selectable via controller or mouse)
	var hero_bar := HBoxContainer.new()
	hero_bar.add_theme_constant_override("separation", 5)
	modal_content.add_child(hero_bar)
	for h in DataRegistry.HEROES:
		var is_u: bool = String(h["id"]) in unlocked
		var is_cur: bool = String(h["id"]) == String(hero["id"])
		var h_tot := DataRegistry.get_hero_mirror_totals(String(h["id"]))
		var h_cap: Dictionary = h
		var hb := Button.new()
		hb.text = "%s (%d/%d)%s" % [h["name"], h_tot["total_ranks"], h_tot["max_ranks"], "" if is_u else " [L]"]
		hb.add_theme_font_size_override("font_size", 10.5)
		UITheme.style_button(hb, is_cur, h["color"] if is_cur else Color("#475569"))
		hb.modulate = Color.WHITE if is_u else Color(0.65, 0.68, 0.75, 0.72)
		hb.pressed.connect(func():
			save["selected_hero_id"] = h_cap["id"]
			SaveManager.persist()
			if is_u:
				GameEvents.loadout_changed.emit(String(save["selected_hero_id"]), String(save["selected_weapon_id"]))
			open_mirror_modal()
		)
		hero_bar.add_child(hb)

	# 2. 6-Category Skill Tabs (Movement Speed | Attack Speed | Attack Power | Area Attacks [Boss 1] | Charge Attacks [Boss 1] | Special & Weapon Charges)
	var cat_bar := HBoxContainer.new()
	cat_bar.add_theme_constant_override("separation", 5)
	modal_content.add_child(cat_bar)
	var active_cat_def: Dictionary = DataRegistry.MIRROR_CATEGORIES[0]
	for cat_def in DataRegistry.MIRROR_CATEGORIES:
		var cid := String(cat_def["id"])
		var is_sel_cat := (cid == active_mirror_category)
		if is_sel_cat:
			active_cat_def = cat_def
		var cat_unlocked := DataRegistry.is_mirror_category_unlocked(cat_def)
		var cat_skills := DataRegistry.get_hero_mirror_skills(hero["id"], cid)
		var c_ranks := 0
		var c_max := 0
		for cs in cat_skills:
			c_ranks += SaveManager.get_hero_skill_rank(hero["id"], String(cs["id"]))
			c_max += int(cs["max_rank"])
		var cb := Button.new()
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cat_gate := DataRegistry.get_boss_gate_info(String(cat_def.get("requires_boss", "")))
		var cat_badge: String = "" if cat_unlocked else (" " + String(cat_gate["badge"]))
		cb.text = "%s%s\n(%d/%d)" % [String(cat_def["short"]), cat_badge, c_ranks, c_max]
		cb.add_theme_font_size_override("font_size", 10.5)
		UITheme.style_button(cb, is_sel_cat, cat_def["color"] if cat_unlocked else Color("#f87171", 0.65))
		cb.modulate = Color.WHITE if cat_unlocked else Color(0.76, 0.72, 0.76, 0.88)
		var cid_cap := cid
		cb.pressed.connect(func():
			active_mirror_category = cid_cap
			AudioManager.play_sfx("ui_click")
			open_mirror_modal()
		)
		cat_bar.add_child(cb)

	# 3. Active Category Info + Hero Permanent Bonuses Strip
	var cat_is_open := DataRegistry.is_mirror_category_unlocked(active_cat_def)
	var banner := PanelContainer.new()
	var ban_border: Color = active_cat_def["color"] if cat_is_open else Color("#f87171")
	banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.065, 0.11, 0.94), ban_border, 1, 8, 8))
	modal_content.add_child(banner)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	banner.add_child(bh)

	if ResourceLoader.exists(String(hero["sprite"])):
		var port := TextureRect.new()
		port.texture = load(String(hero["sprite"]))
		port.custom_minimum_size = Vector2(42, 42)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bh.add_child(port)

	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_theme_constant_override("separation", 2)
	bh.add_child(bv)

	var hero_is_mythic: bool = bool(hero.get("is_mythic", false))
	var bt_row := HBoxContainer.new()
	bv.add_child(bt_row)
	var b_ttl := UITheme.make_tolkien_label("%s — %s%s" % [hero["name"], String(active_cat_def["label"]), "  [MYTHIC • NO SHRINE UPGRADES NEEDED]" if hero_is_mythic else ("" if hero_unlocked else "  [LOCKED HERO]")], 14.5, Color("#62f2b0") if hero_is_mythic else Color("#fef08a"), false)
	b_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt_row.add_child(b_ttl)
	bt_row.add_child(UITheme.make_label("Innate Perfection" if hero_is_mythic else ("Total Ranks: %d / %d" % [int(totals["total_ranks"]), int(totals["max_ranks"])]), 11, Color("#62f2b0") if hero_is_mythic else Color("#7dd3fc")))

	var act_cat_gate := DataRegistry.get_boss_gate_info(String(active_cat_def.get("requires_boss", "")))
	var cat_sub_txt := ("Mythic Secret Heroes enter battle at peak sovereign mastery with embedded weapons & skills — they need no Mirror of Galadriel upgrades!" if hero_is_mythic else (String(active_cat_def["desc"]) if cat_is_open else "[LOCKED] Defeat %s to begin unlocking upgrades in this discipline! You can still use base attacks in combat." % String(act_cat_gate["full"])))
	var b_sub := UITheme.make_label(cat_sub_txt, 11, Color("#fca5a5") if not cat_is_open else Color("#cbd5e1"))
	b_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(b_sub)

	# 4. 3-Column Controller-Navigable Skill Card Grid (ALL cards ALWAYS focusable so D-Pad/Left Stick glides cleanly!)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	modal_content.add_child(grid)

	var skills := DataRegistry.get_hero_mirror_skills(hero["id"], active_mirror_category)
	var first_skill_btn: Button = null
	for sk in skills:
		var sk_cap: Dictionary = sk
		var r := SaveManager.get_hero_skill_rank(hero["id"], String(sk["id"]))
		var max_r := int(sk["max_rank"])
		var bd := DataRegistry.get_mirror_skill_breakdown(sk, r)
		var maxed: bool = bd["maxed"]
		var cost: int = bd["cost"]
		var skill_unlocked: bool = DataRegistry.is_mirror_skill_unlocked(sk)
		var can_buy := (hero_unlocked and not hero_is_mythic and skill_unlocked and not maxed and int(save["mithril"]) >= cost)

		var base_border := Color("#fde047") if maxed else (Color("#f87171", 0.55) if not skill_unlocked else (Color("#7dd3fc") if r > 0 else Color("#475569", 0.7)))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(340, 152 if skills.size() > 3 else 210)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_normal_sb := UITheme.make_panel(Color(0.08, 0.095, 0.15, 0.95), base_border, 8, 9)
		var card_focus_sb := UITheme.make_panel(Color(0.12, 0.145, 0.23, 0.98), Color("#fde047"), 8, 9)
		card_focus_sb.set_border_width_all(3)
		card.add_theme_stylebox_override("panel", card_normal_sb)
		grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var top_r := HBoxContainer.new()
		vb.add_child(top_r)
		var sk_gate := DataRegistry.get_boss_gate_info(String(sk.get("requires_boss", "")))
		var sk_badge: String = "" if skill_unlocked else (" " + String(sk_gate["badge"]))
		var cat_l := UITheme.make_label(String(sk["cat"]) + sk_badge, 9.5, Color("#f87171") if not skill_unlocked else (Color("#7dd3fc") if r > 0 else Color("#c9a14a")))
		cat_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(cat_l)

		var pip_row := HBoxContainer.new()
		pip_row.add_theme_constant_override("separation", 2)
		top_r.add_child(pip_row)
		for pi in range(max_r):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(8.0, 8.0)
			pip.color = Color("#fde047") if pi < r else (Color("#7dd3fc", 0.55) if (pi == r and can_buy) else Color("#334155"))
			pip_row.add_child(pip)
		top_r.add_child(UITheme.make_label(" %d/%d" % [r, max_r], 9.5, Color("#7dd3fc")))

		var header := UITheme.make_tolkien_label(String(sk["name"]), 13.5, Color("#fef08a") if skill_unlocked else Color("#cbd5e1"), false)
		header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(header)

		var desc_l := UITheme.make_label(String(sk.get("desc", "")), 10, Color("#94a3b8"))
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc_l)

		for row in bd["rows"]:
			var line_txt := ""
			var line_col := Color("#86efac")
			if maxed:
				line_txt = "%s: %s [MAX]" % [row["label"], row["curr_text"]]
				line_col = Color("#fde047")
			elif r == 0:
				line_txt = "%s: %s (Rk 1)" % [row["label"], row["next_text"]]
			else:
				line_txt = "%s: %s -> %s (%s)" % [row["label"], row["curr_text"], row["next_text"], row["delta_text"]]
			var rl := UITheme.make_label(line_txt, 10.5, line_col)
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(rl)

		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(sp)

		var btn_txt := ""
		if hero_is_mythic:
			btn_txt = "[MYTHIC • INNATE PERFECTION]"
		elif not hero_unlocked:
			btn_txt = "[LOCKED HERO]"
		elif not skill_unlocked:
			btn_txt = "[LOCKED] DEFEAT %s" % String(sk_gate["short"]).to_upper()
		elif maxed:
			btn_txt = "[OK] MAX RANK"
		elif can_buy:
			btn_txt = "UPGRADE * %d MITHRIL" % cost
		else:
			btn_txt = "NEED * %d MITHRIL" % cost

		var buy_btn := Button.new()
		buy_btn.text = btn_txt
		buy_btn.add_theme_font_size_override("font_size", 10.5)
		buy_btn.custom_minimum_size = Vector2(0.0, 28.0)
		UITheme.style_button(buy_btn, can_buy, Color("#f87171", 0.55) if not skill_unlocked else (Color("#fde047") if can_buy else Color("#64748b")))
		# NEVER set disabled=true so controllers can smoothly navigate across EVERY skill card!
		buy_btn.modulate = Color.WHITE if (can_buy or maxed) else Color(0.76, 0.78, 0.85, 0.88)
		buy_btn.focus_entered.connect(func(): card.add_theme_stylebox_override("panel", card_focus_sb))
		buy_btn.focus_exited.connect(func(): card.add_theme_stylebox_override("panel", card_normal_sb))
		buy_btn.mouse_entered.connect(func(): card.add_theme_stylebox_override("panel", card_focus_sb))
		buy_btn.mouse_exited.connect(func():
			if not buy_btn.has_focus():
				card.add_theme_stylebox_override("panel", card_normal_sb)
		)
		buy_btn.pressed.connect(func():
			if hero_is_mythic:
				AudioManager.play_sfx("ui_click", 0.05, -10.0)
				show_toast("%s is a Mythic Hero and needs no Shrine upgrades!" % hero["name"], Color("#62f2b0"))
				return
			if not hero_unlocked:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				show_toast("Unlock %s first by defeating Act Bosses!" % hero["name"], Color("#f87171"))
				return
			if not skill_unlocked:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				var g_info := DataRegistry.get_boss_gate_info(String(sk_cap.get("requires_boss", "")))
				show_toast("Defeat %s to unlock %s!" % [String(g_info["full"]), String(sk_cap["name"])], Color("#f87171"))
				return
			if maxed:
				AudioManager.play_sfx("ui_click", 0.05, -10.0)
				return
			if int(save["mithril"]) < cost:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				show_toast("Need %d more Mithril for %s!" % [cost - int(save["mithril"]), String(sk_cap["name"])], Color("#fbbf24"))
				return
			save["mithril"] = int(save["mithril"]) - cost
			SaveManager.set_hero_skill_rank(hero["id"], String(sk_cap["id"]), r + 1)
			SaveManager.evaluate_achievements()
			AudioManager.play_sfx("boon")
			open_mirror_modal()
		)
		vb.add_child(buy_btn)
		if first_skill_btn == null:
			first_skill_btn = buy_btn

	if first_skill_btn != null:
		first_skill_btn.call_deferred("grab_focus")
	else:
		UITheme.focus_first_button(modal_content)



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
	UITheme.focus_first_button(left)


func open_prologue_modal() -> void:
	_open_modal_base("prologue", "THE THIRD AGE OF MIDDLE-EARTH • COUNCIL OF ELROND", "THE SHADOW RISES ANEW")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "Three thousand years after Isildur cut the One Ring from the Dark Lord's hand, Sauron stirs once more behind the Black Gate of Mordor.\n\nYour Quest: From the sanctuary of Rivendell, embark across four perilous realms — Mines of Moria & Amon Hen, Weathertop, Isengard, and Mount Doom — to halt Sauron's return.\n\nBefore You Embark:\n  1. Walk West to the Fellowship Council to choose your Hero.\n  2. Walk East to the Armory to choose your Weapon and test your Hero × Weapon Signature Special on the Orc Training Dummy!\n  3. Walk North to the Gates of Rivendell to embark."
	modal_content.add_child(l)
	UITheme.focus_first_button(modal_content)



func open_controls_modal() -> void:
	var sc := InputDeviceManager.get_scheme()
	_open_modal_base("controls", "ADAPTIVE COMMANDS • %s" % sc["badge"], "Controls, PlayStation & Xbox Controller Guide")

	var status_p := PanelContainer.new()
	status_p.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.08, 0.14, 0.94), Color("#7dd3fc", 0.65), 1, 8, 10))
	modal_content.add_child(status_p)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	status_p.add_child(sv)
	var pad_lbl := UITheme.make_label("Active Prompt Style: %s   |   Connected Gamepads: %s" % [sc["badge"], InputDeviceManager.get_connected_pads_summary()], 12, Color("#7dd3fc"))
	pad_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(pad_lbl)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	sv.add_child(mode_row)
	mode_row.add_child(UITheme.make_label("Prompt Style:", 11.5, UITheme.COL_MUTED))
	for pair in [["Auto-Detect", ""], ["KB & Mouse", "keyboard"], ["PlayStation (PS4/PS5)", "ps5"], ["Xbox (One/Series)", "xbox"]]:
		var m_lbl: String = pair[0]
		var m_val: String = pair[1]
		var is_active: bool = (InputDeviceManager._manual_override == m_val)
		var mb := UITheme.make_button(m_lbl, is_active, Color("#fde047") if is_active else Color("#64748b"))
		mb.add_theme_font_size_override("font_size", 11)
		mb.pressed.connect(func():
			InputDeviceManager.set_prompt_override(m_val)
			AudioManager.play_sfx("ui_click")
			open_controls_modal()
		)
		mode_row.add_child(mb)

	# 3-Column Comparison Grid: Keyboard & Mouse | PlayStation (DualSense / DualShock) | Xbox (One / Series)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	modal_content.add_child(cols)

	var specs: Array[Dictionary] = [
		{
			"title": "Keyboard & Mouse",
			"color": Color("#fde047"),
			"active": sc["mode"] == "keyboard",
			"lines": [
				"Move:  WASD / Arrow Keys",
				"Aim:  Mouse Cursor",
				"Attack / Charge:  LMB / J  (Hold to Charge)",
				"Signature Special:  RMB / K",
				"Middle-earth Power:  Q",
				"Dash / Dodge:  SPACE",
				"Interact / Door / Chest:  E",
				"The One Ring:  R",
				"Pause / Build Inspector:  ESC / TAB",
				"Menu Confirm / Back:  Click / ESC",
			],
		},
		{
			"title": "PlayStation (PS5 / PS4)",
			"color": Color("#60a5fa"),
			"active": sc["mode"] == "ps5",
			"lines": [
				"Move:  Left Stick or D-Pad",
				"Aim:  Right Stick (with subtle Aim Assist)",
				"Attack / Charge:  Square or R2 (Hold)",
				"Signature Special:  Triangle",
				"Middle-earth Power:  Circle",
				"Dash / Dodge:  Cross or L1",
				"Interact / Door / Chest:  R1",
				"The One Ring:  L2",
				"Pause / Build:  Options / Share-Create",
				"Menus:  D-Pad/Stick • Cross OK • Circle Back • L1/R1 Tabs",
			],
		},
		{
			"title": "Xbox (One / Series X|S)",
			"color": Color("#4ade80"),
			"active": sc["mode"] == "xbox",
			"lines": [
				"Move:  Left Stick or D-Pad",
				"Aim:  Right Stick (with subtle Aim Assist)",
				"Attack / Charge:  X or RT (Hold)",
				"Signature Special:  Y",
				"Middle-earth Power:  B",
				"Dash / Dodge:  A or LB",
				"Interact / Door / Chest:  RB",
				"The One Ring:  LT",
				"Pause / Build:  Menu / View",
				"Menus:  D-Pad/Stick • A OK • B Back • LB/RB Tabs",
			],
		},
	]
	for sp in specs:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col_c: Color = sp["color"]
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.08, 0.14, 0.95), col_c if bool(sp["active"]) else Color(col_c.r, col_c.g, col_c.b, 0.45), 2 if bool(sp["active"]) else 1, 8, 12))
		cols.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		card.add_child(cv)
		cv.add_child(UITheme.make_tolkien_label(String(sp["title"]) + (" [ACTIVE]" if bool(sp["active"]) else ""), 14, col_c, false))
		for ln in sp["lines"]:
			var ll := UITheme.make_label("• " + String(ln), 11.5, UITheme.COL_TEXT)
			ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(ll)

	UITheme.focus_first_button(modal_content)


# ==============================================================================
# SHRINE OF COMPLETION — 100% ELVISH SCRIPT RUNESTONES (ACHIEVEMENTS)
# ==============================================================================
func _cycle_achievement_tab(step: int) -> void:
	var tabs := ["all", "heroes", "weapons", "mastery", "secret"]
	var idx := tabs.find(active_achievement_tab)
	if idx < 0:
		idx = 0
	active_achievement_tab = tabs[(idx + step + tabs.size()) % tabs.size()]
	AudioManager.play_sfx("ui_click")
	open_achievements_modal()


func open_achievements_modal() -> void:
	var save := SaveManager.current_save
	var unlocked: Array = save.get("unlocked_achievements", [])
	var comp := DataRegistry.get_completion_summary(save)
	var sc := InputDeviceManager.get_scheme()
	_open_modal_base(
		"achievements",
		"RIVENDELL • SHRINE OF COMPLETION  (%s/%s Switch Tab • Carved Elvish Runestones)" % [sc["tab_prev"], sc["tab_next"]],
		"Hall of Elvish Runestones — %d%% Complete (%d / %d Illuminated)" % [int(comp["percent"]), int(comp["unlocked_count"]), int(comp["total_count"])]
	)

	# Overall 100% Completion Progress Bar + Sealed Hidden Runestone Notice
	var prog_box := PanelContainer.new()
	prog_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.055, 0.10, 0.96), Color("#c084fc"), 1, 8, 10))
	modal_content.add_child(prog_box)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	prog_box.add_child(pv)

	var p_hdr := HBoxContainer.new()
	pv.add_child(p_hdr)
	var p_lbl := UITheme.make_tolkien_label("MIDDLE-EARTH COMPLETION: %d%%" % int(comp["percent"]), 14, Color("#fde047"), false)
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hdr.add_child(p_lbl)
	var hid_cnt: int = int(comp["hidden_remaining"])
	var hid_txt := ("%d Secret Runestones Sealed (Complete Mastery Goals to Reveal)" % hid_cnt) if hid_cnt > 0 else "All Secret Runestones Revealed!"
	p_hdr.add_child(UITheme.make_label(hid_txt, 11, Color("#e9d5ff") if hid_cnt > 0 else Color("#86efac")))

	var pbar := ProgressBar.new()
	pbar.custom_minimum_size = Vector2(0.0, 14.0)
	pbar.max_value = float(maxi(1, int(comp["total_count"])))
	pbar.value = float(int(comp["unlocked_count"]))
	pbar.show_percentage = false
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = Color("#c084fc")
	pfill.set_corner_radius_all(4)
	pbar.add_theme_stylebox_override("fill", pfill)
	pv.add_child(pbar)

	# Category Filter Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	modal_content.add_child(tab_row)
	for pair in [
		["all", "All Runestones"],
		["heroes", "Core Heroes (6)"],
		["weapons", "Armory Mastery"],
		["mastery", "Grand Mastery"],
		["secret", "Secret Relics & Mythic"],
	]:
		var tid := String(pair[0])
		var tb := Button.new()
		tb.text = String(pair[1])
		tb.add_theme_font_size_override("font_size", 11)
		UITheme.style_button(tb, active_achievement_tab == tid, Color("#c084fc") if active_achievement_tab == tid else Color("#64748b"))
		tb.pressed.connect(func():
			active_achievement_tab = tid
			AudioManager.play_sfx("ui_click")
			open_achievements_modal()
		)
		tab_row.add_child(tb)

	# Dedicated ScrollContainer so Header, 100% Progress Bar & Category Tabs stay pinned while Runestones scroll smoothly!
	var ach_scroll := ScrollContainer.new()
	ach_scroll.name = "AchievementsScroll"
	ach_scroll.custom_minimum_size = Vector2(1060, 385)
	ach_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ach_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ach_scroll.follow_focus = true
	modal_content.add_child(ach_scroll)
	active_inner_scroll = ach_scroll

	# 3-Column Carved Elvish Runestone Grid (Hidden Achievements stay 100% hidden until prerequisite unlocked!)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	ach_scroll.add_child(grid)

	var shown_any := false
	for ach in DataRegistry.ACHIEVEMENTS:
		if not DataRegistry.is_achievement_visible(ach, unlocked):
			continue
		if active_achievement_tab != "all" and String(ach.get("category", "")) != active_achievement_tab:
			continue
		shown_any = true
		var is_done: bool = String(ach["id"]) in unlocked
		var prog := SaveManager.get_achievement_progress(ach)
		var is_sec: bool = not String(ach.get("hidden_until", "")).is_empty()

		# Sculpted Carved Elvish Stone Slab Styling (MOUSE_FILTER_PASS so wheel scrolling NEVER gets swallowed!)
		var stone_bg := Color(0.11, 0.10, 0.17, 0.98) if is_done else Color(0.065, 0.072, 0.10, 0.94)
		var stone_border := Color("#fde047") if (is_done and not is_sec) else (Color("#62f2b0") if (is_done and is_sec) else Color("#475569"))
		var stone := PanelContainer.new()
		stone.custom_minimum_size = Vector2(334, 158)
		stone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stone.mouse_filter = Control.MOUSE_FILTER_PASS
		var ssb := UITheme.make_panel_style(stone_bg, stone_border, 2 if is_done else 1, 10, 10)
		stone.add_theme_stylebox_override("panel", ssb)
		grid.add_child(stone)

		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 4)
		sv.mouse_filter = Control.MOUSE_FILTER_PASS
		stone.add_child(sv)

		# Carved Elvish Script Inscription Row
		var top_r := HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(top_r)
		var elv := UITheme.make_tolkien_label("~ %s ~" % String(ach.get("elvish", "ELENATH")), 9.5, Color("#fde047") if is_done else Color("#94a3b8", 0.72), true)
		elv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(elv)
		var seal := UITheme.make_label("[ILLUMINATED]" if is_done else String(prog["text"]), 9.5, Color("#4ade80") if is_done else Color("#7dd3fc"))
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(seal)

		# Achievement Title
		var nm := UITheme.make_tolkien_label(String(ach["name"]), 14.5, Color("#fef08a") if is_done else Color("#e2e8f0"), false)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(nm)

		# Stone Divider
		var div := ColorRect.new()
		div.custom_minimum_size = Vector2(0.0, 1.5)
		div.color = Color(stone_border.r, stone_border.g, stone_border.b, 0.45)
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(div)

		var ds := UITheme.make_label(String(ach["desc"]), 10.5, Color("#cbd5e1") if is_done else Color("#94a3b8"))
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(ds)

		var sp_s := Control.new()
		sp_s.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp_s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(sp_s)

		# Focusable Runestone Footer Button so D-Pad / Left Stick smoothly navigates & auto-scrolls every Runestone!
		var rew_btn := Button.new()
		rew_btn.text = "* %s" % String(ach.get("reward_text", "Runestone Mastery"))
		rew_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rew_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rew_btn.add_theme_font_size_override("font_size", 10)
		rew_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		UITheme.style_button(rew_btn, is_done, Color("#fde047") if is_done else Color("#c084fc"))
		var cap_name := String(ach["name"])
		var cap_prog := "[ILLUMINATED]" if is_done else String(prog["text"])
		var cap_rew := String(ach.get("reward_text", ""))
		rew_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			show_toast("%s (%s) — %s" % [cap_name, cap_prog, cap_rew], Color("#fde047") if is_done else Color("#c084fc"))
		)
		sv.add_child(rew_btn)

	if not shown_any:
		ach_scroll.visible = false
		var empty_l := UITheme.make_label("No Secret Runestones revealed yet! Complete 'Masters of the Fellowship' (all 6 Core Heroes) or 'Armory of the Elder Days' (all 14 Standard Weapons) to reveal the hidden Elvish Runestones.", 13, Color("#c084fc"))
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		modal_content.add_child(empty_l)

	UITheme.focus_first_button(modal_content)


# ==============================================================================
# RIVENDELL ACHIEVEMENT UNLOCK CELEBRATION ANIMATION (ELVISH RUNESTONE BANNER)
# ==============================================================================
func _build_achievement_banner() -> void:
	ach_banner_wrap = Control.new()
	ach_banner_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ach_banner_wrap.offset_left = -310.0
	ach_banner_wrap.offset_right = 310.0
	ach_banner_wrap.offset_top = 86.0
	ach_banner_wrap.offset_bottom = 256.0
	ach_banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ach_banner_wrap.visible = false
	hud_root.add_child(ach_banner_wrap)

	ach_banner_glow = AchGlowRays.new()
	ach_banner_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_banner_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ach_banner_wrap.add_child(ach_banner_glow)

	ach_banner_panel = PanelContainer.new()
	ach_banner_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_banner_panel.pivot_offset = Vector2(310.0, 85.0)
	ach_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ach_banner_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.075, 0.065, 0.135, 0.97), Color("#fde047"), 3, 12, 14))
	ach_banner_wrap.add_child(ach_banner_panel)

	var av := VBoxContainer.new()
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	av.add_theme_constant_override("separation", 4)
	ach_banner_panel.add_child(av)

	ach_banner_elvish = UITheme.make_tolkien_label("* ELVISH RUNESTONE ILLUMINATED *", 11.5, Color("#c084fc"), true)
	ach_banner_elvish.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(ach_banner_elvish)

	ach_banner_title = UITheme.make_tolkien_label("ACHIEVEMENT UNLOCKED", 22, Color("#fef08a"), true)
	ach_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(ach_banner_title)

	ach_banner_desc = UITheme.make_label("", 12, Color("#e2e8f0"))
	ach_banner_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ach_banner_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(ach_banner_desc)

	ach_banner_reward = UITheme.make_label("", 12.5, Color("#fde047"))
	ach_banner_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ach_banner_reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(ach_banner_reward)


func _check_pending_achievements() -> void:
	var pending_ids := SaveManager.pop_pending_achievement_popups()
	for aid in pending_ids:
		var ach := DataRegistry.get_achievement(aid)
		if not ach.is_empty():
			ach_queue.append(ach)
	if ach_timer <= 0.0 and not ach_queue.is_empty():
		_play_next_achievement_banner()


func _on_achievements_unlocked(newly_unlocked: Array) -> void:
	# If unlocked directly inside Rivendell (e.g. maxing Mirror), consume pending queue and animate immediately!
	var pending_ids := SaveManager.pop_pending_achievement_popups()
	var seen: Dictionary = {}
	for aid in pending_ids:
		seen[aid] = true
		var ach := DataRegistry.get_achievement(aid)
		if not ach.is_empty():
			ach_queue.append(ach)
	for item in newly_unlocked:
		var iid := String(item.get("id", ""))
		if not iid.is_empty() and not seen.has(iid):
			ach_queue.append(item)
	if ach_timer <= 0.0 and not ach_queue.is_empty():
		_play_next_achievement_banner()


func _play_next_achievement_banner() -> void:
	if ach_queue.is_empty() or ach_banner_wrap == null:
		return
	var ach: Dictionary = ach_queue.pop_front()
	var is_major: bool = String(ach.get("id", "")) in ["ach_all_heroes", "ach_all_weapons", "ach_all_mirror_max"]
	var accent := Color("#fde047") if is_major else Color("#c084fc")
	ach_banner_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.065, 0.145, 0.97), accent, 3, 12, 14))
	ach_banner_glow.accent = accent
	ach_banner_glow.phase = 0.0
	ach_banner_elvish.text = "* ACHIEVEMENT UNLOCKED  •  ~ %s ~ *" % String(ach.get("elvish", "ELENATH"))
	ach_banner_elvish.add_theme_color_override("font_color", accent)
	ach_banner_title.text = String(ach.get("name", "Runestone Illuminated"))
	ach_banner_desc.text = String(ach.get("desc", ""))
	ach_banner_reward.text = "UNLOCKED: %s" % String(ach.get("reward_text", "Elvish Runestone Illuminated"))
	ach_max_timer = 4.6 if is_major else 3.8
	ach_timer = ach_max_timer
	ach_banner_wrap.modulate.a = 1.0
	ach_banner_wrap.visible = true
	AudioManager.play_sfx("victory", 0.04, -4.0)
	if hub_ref != null and hub_ref.vfx_layer != null and hub_ref.hero != null:
		hub_ref.vfx_layer.spawn_shockwave(hub_ref.hero.global_position, 185.0, accent, 0.55, 7.0)
		hub_ref.vfx_layer.spawn_burst(hub_ref.hero.global_position, Color("#fde047"), 28, 220.0, 4.5, 0.6)
