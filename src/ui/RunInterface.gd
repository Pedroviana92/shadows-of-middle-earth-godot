extends CanvasLayer
## Complete In-Run HUD & Modals for Shadows of Middle-earth (Godot 4.7 Edition):
## - Live HP / Shield / Death Defiances / Cooldowns / Gold / Mithril / Boon Pills
## - Boss / Multi-Nazgûl Bars + Frodo & Sam Ally HP Bars + Live Fog-of-War Minimap
## - Valar Boon Draft Modal (Rarity-scaled Current -> Next stats + Movesets + Special Evolutions)
## - Hobbit Camp Modal + Act-Scaled Merry & Pippin Shire Supply Cart Modal
## - Pause & Build Inspector (Esc / Tab / C) + Run Victory / Defeat Summary Modal

const RunCatalog := preload("res://src/data/RunCatalog.gd")

var run_ref: Node = null
var hud_root: Control
var flash_rect: ColorRect
var flash_alpha: float = 0.0
var modal_backdrop: ColorRect
var modal_holder: CenterContainer
var current_modal_kind: String = ""

# HUD widgets
var controls_lbl: Label
var room_lbl: Label
var resources_lbl: Label
var hero_name_lbl: Label
var hero_portrait: TextureRect
var _last_portrait_hero: String = ""
var hp_bar: ProgressBar
var hp_lbl: Label
var shield_lbl: Label
var lives_lbl: Label
var slot_atk_lbl: Label
var slot_spec_lbl: Label
var slot_cast_lbl: Label
var slot_dash_lbl: Label
var slot_ring_panel: PanelContainer
var slot_ring_lbl: Label
var boons_row: HFlowContainer
var boss_box: VBoxContainer
var allies_box: VBoxContainer
var interact_btn: Button
var banner_panel: PanelContainer
var banner_title: Label
var banner_sub: Label
var banner_timer: float = 0.0
var cel_panel: PanelContainer
var cel_crest: Label
var cel_eyebrow: Label
var cel_title: Label
var cel_sub: Label
var cel_rewards: HBoxContainer
var cel_timer: float = 0.0
var cel_max_timer: float = 1.6
var item_popup_wrap: Control
var item_popup_glow: Control
var item_popup_panel: PanelContainer
var item_popup_badge: Label
var item_popup_title: Label
var item_popup_effect: Label
var item_popup_timer: float = 0.0
var item_popup_max: float = 1.85
var death_overlay: Control
var death_timer: float = 0.0
var death_max_timer: float = 3.4
var death_active: bool = false
var death_finish_cb: Callable
var toast_lbl: Label
var toast_timer: float = 0.0
var minimap_ctrl: Control


class ItemRaysGlow extends Control:
	var accent: Color = Color("#fde047")
	var phase: float = 0.0

	func _draw() -> void:
		var c := size * 0.5
		var r_outer := minf(size.x, size.y) * 0.48
		draw_circle(c, r_outer * 0.72, Color(accent.r, accent.g, accent.b, 0.16))
		for i in range(12):
			var a := phase * 0.85 + float(i) * TAU / 12.0
			var w := 0.11
			var p1 := c + Vector2.from_angle(a - w) * (r_outer * 0.25)
			var p2 := c + Vector2.from_angle(a) * r_outer
			var p3 := c + Vector2.from_angle(a + w) * (r_outer * 0.25)
			draw_colored_polygon(PackedVector2Array([p1, p2, p3]), Color(accent.r, accent.g, accent.b, 0.20))
		var ring_r := lerpf(40.0, r_outer * 0.92, clampf(phase * 1.4, 0.0, 1.0))
		var ring_a := clampf(1.0 - phase * 1.1, 0.0, 0.85)
		if ring_a > 0.02:
			draw_arc(c, ring_r, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, ring_a), 3.5, true)


class EyeOfSauronCanvas extends Control:
	var elapsed: float = 0.0
	var embers: Array[Dictionary] = []

	func _init() -> void:
		for i in range(44):
			embers.append({
				"x": randf(), "y": randf(),
				"spd": randf_range(0.06, 0.19),
				"rad": randf_range(1.6, 4.2),
				"phase": randf_range(0.0, TAU),
			})

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var fade_in := clampf(elapsed / 0.55, 0.0, 1.0)
		var open_t := clampf((elapsed - 0.12) / 0.75, 0.0, 1.0)
		var pulse := 1.0 + sin(elapsed * 5.2) * 0.05

		# Deep volcanic Mordor backdrop + crimson vignette
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.008, 0.008, 0.94 * fade_in))
		var cx := w * 0.5
		var cy := h * 0.37

		# Radiating molten Mordor heat aura
		for ri in range(6):
			var frac := float(ri + 1) / 6.0
			var rad := (290.0 - frac * 170.0) * pulse
			draw_circle(Vector2(cx, cy), rad, Color(0.95, 0.22 + frac * 0.15, 0.04, (0.07 + frac * 0.04) * fade_in))

		# Towering Barad-dur Twin Obsidian Horns framing the Eye!
		var horn_col := Color(0.05, 0.02, 0.025, 0.96 * fade_in)
		var horn_rim := Color(0.88, 0.28, 0.07, 0.65 * fade_in)
		var left_horn := PackedVector2Array([
			Vector2(cx - 210.0, h), Vector2(cx - 148.0, cy + 125.0),
			Vector2(cx - 172.0, cy - 68.0), Vector2(cx - 122.0, cy - 115.0),
			Vector2(cx - 112.0, cy + 52.0), Vector2(cx - 65.0, cy + 150.0), Vector2(cx - 55.0, h),
		])
		var right_horn := PackedVector2Array([
			Vector2(cx + 210.0, h), Vector2(cx + 148.0, cy + 125.0),
			Vector2(cx + 172.0, cy - 68.0), Vector2(cx + 122.0, cy - 115.0),
			Vector2(cx + 112.0, cy + 52.0), Vector2(cx + 65.0, cy + 150.0), Vector2(cx + 55.0, h),
		])
		draw_colored_polygon(left_horn, horn_col)
		draw_colored_polygon(right_horn, horn_col)
		draw_polyline(left_horn, horn_rim, 2.5, true)
		draw_polyline(right_horn, horn_rim, 2.5, true)
		# Dark tower bridge directly below the Eye
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 125.0, cy + 92.0), Vector2(cx + 125.0, cy + 92.0),
			Vector2(cx + 175.0, h), Vector2(cx - 175.0, h),
		]), Color(0.04, 0.015, 0.02, 0.92 * fade_in))

		# Rotating Fiery One Ring Halo encircling the Eye
		var ring_r := 152.0 * pulse
		draw_arc(Vector2(cx, cy), ring_r, 0.0, TAU, 48, Color(1.0, 0.76, 0.22, 0.42 * fade_in), 4.0, true)
		for gi in range(18):
			var ga := elapsed * 0.45 + float(gi) * TAU / 18.0
			var gp := Vector2(cx, cy) + Vector2.from_angle(ga) * ring_r
			draw_circle(gp, 2.6, Color(1.0, 0.90, 0.45, 0.70 * fade_in))

		# Writhing Flame Crown spikes around the Eye almond silhouette
		var eye_w := 148.0 * pulse
		var eye_h := lerpf(4.0, 74.0, open_t) * pulse
		for fi in range(28):
			var fa := float(fi) * TAU / 28.0
			var wave := sin(elapsed * 7.5 + float(fi) * 1.4) * 14.0
			var base_p := Vector2(cx + cos(fa) * eye_w * 0.85, cy + sin(fa) * eye_h * 0.95)
			var tip_p := Vector2(cx + cos(fa) * (eye_w + 34.0 + wave), cy + sin(fa) * (eye_h + 28.0 + wave))
			var side_v := Vector2(-sin(fa), cos(fa)) * 11.0
			draw_colored_polygon(PackedVector2Array([base_p - side_v, tip_p, base_p + side_v]), Color(1.0, 0.36, 0.05, 0.55 * fade_in))

		# Almond Eye Sclera / Fiery Molten Iris (curved upper & lower lids)
		var eye_pts := PackedVector2Array()
		var segs := 28
		for i in range(segs + 1):
			var t := -1.0 + 2.0 * float(i) / float(segs)
			var x := cx + t * eye_w
			var y := cy - (1.0 - t * t) * eye_h
			eye_pts.append(Vector2(x, y))
		for i in range(segs, -1, -1):
			var t := -1.0 + 2.0 * float(i) / float(segs)
			var x := cx + t * eye_w
			var y := cy + (1.0 - t * t) * eye_h
			eye_pts.append(Vector2(x, y))
		draw_colored_polygon(eye_pts, Color(0.95, 0.24, 0.04, 0.98 * fade_in))

		# Bright Molten Gold Inner Iris Ring
		var inner_pts := PackedVector2Array()
		for i in range(segs + 1):
			var t := -1.0 + 2.0 * float(i) / float(segs)
			inner_pts.append(Vector2(cx + t * eye_w * 0.72, cy - (1.0 - t * t) * eye_h * 0.76))
		for i in range(segs, -1, -1):
			var t := -1.0 + 2.0 * float(i) / float(segs)
			inner_pts.append(Vector2(cx + t * eye_w * 0.72, cy + (1.0 - t * t) * eye_h * 0.76))
		draw_colored_polygon(inner_pts, Color(1.0, 0.68, 0.12, 0.96 * fade_in))

		# Blazing White-Yellow Core behind Pupil
		var core_r := minf(eye_h * 0.85, 52.0) * pulse
		draw_circle(Vector2(cx, cy), core_r, Color(1.0, 0.92, 0.38, 0.92 * fade_in))

		# Razor-Sharp Lidless Black Slit Pupil (subtly scanning left/right!)
		var look_x := sin(elapsed * 1.9) * 10.0
		var slit_w := lerpf(3.0, 14.0, open_t) * (1.0 + sin(elapsed * 4.5) * 0.12)
		var slit_h := maxf(4.0, eye_h * 0.94)
		var slit_pts := PackedVector2Array([
			Vector2(cx + look_x, cy - slit_h),
			Vector2(cx + look_x + slit_w, cy - slit_h * 0.35),
			Vector2(cx + look_x + slit_w * 0.85, cy + slit_h * 0.35),
			Vector2(cx + look_x, cy + slit_h),
			Vector2(cx + look_x - slit_w * 0.85, cy + slit_h * 0.35),
			Vector2(cx + look_x - slit_w, cy - slit_h * 0.35),
		])
		draw_colored_polygon(slit_pts, Color(0.02, 0.005, 0.008, 1.0 * fade_in))
		draw_polyline(slit_pts, Color(1.0, 0.55, 0.10, 0.85 * fade_in), 2.2, true)
		draw_polyline(eye_pts, Color(1.0, 0.82, 0.25, 0.92 * fade_in), 3.0, true)

		# Rising Volcanic Ash & Fiery Embers
		for em in embers:
			var ex := (float(em["x"]) + sin(elapsed * 1.6 + float(em["phase"])) * 0.025) * w
			var ey := fposmod(float(em["y"]) - elapsed * float(em["spd"]), 1.0) * h
			draw_circle(Vector2(ex, ey), float(em["rad"]), Color(1.0, 0.55, 0.14, 0.65 * fade_in))


class MinimapView extends Control:
	var run_node: Node = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.08, 0.86))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#94a3b8", 0.45), false, 1.5)
		if run_node == null or not is_instance_valid(run_node):
			return
		var cols: int = 16
		var rows: int = 12
		var fog: PackedByteArray = run_node.fog_grid
		var cw := size.x / float(cols)
		var ch := size.y / float(rows)
		for y in range(rows):
			for x in range(cols):
				var idx := y * cols + x
				if idx < fog.size() and fog[idx] == 1:
					draw_rect(Rect2(float(x) * cw, float(y) * ch, cw, ch), Color("#334155", 0.72))

		var hw: float = maxf(1.0, run_node.arena_half.x)
		var hh: float = maxf(1.0, run_node.arena_half.y)
		for d in run_node.doors:
			draw_circle(_map_pt(d["pos"], hw, hh), 4.0, Color("#cbd5e1"))
		for c in run_node.caches:
			if not bool(c["opened"]):
				var cp: Vector2 = c["pos"]
				var nx := clampf((cp.x + hw) / (hw * 2.0), 0.0, 0.999)
				var ny := clampf((cp.y + hh) / (hh * 2.0), 0.0, 0.999)
				var fidx := int(ny * float(rows)) * cols + int(nx * float(cols))
				# Only show curious discovery markers after exploring that fog sector!
				if fidx >= 0 and fidx < fog.size() and fog[fidx] == 1:
					draw_circle(_map_pt(cp, hw, hh), 3.0, Color("#fde047"))
		for e in run_node.active_enemies:
			if is_instance_valid(e) and e.get("alive"):
				draw_circle(_map_pt(e.global_position, hw, hh), 3.0 if e.get("is_miniboss") else 2.2, Color("#fbbf24") if e.get("is_miniboss") else Color("#ef4444"))
		for b in run_node.active_bosses:
			if is_instance_valid(b) and b.get("alive"):
				draw_circle(_map_pt(b.global_position, hw, hh), 4.5, Color("#ff491c"))
		if is_instance_valid(run_node.hero):
			draw_circle(_map_pt(run_node.hero.global_position, hw, hh), 3.6, Color("#4ade80"))

	func _map_pt(world_pos: Variant, hw: float, hh: float) -> Vector2:
		var wx: float = world_pos.x
		var wz: float = world_pos.z if world_pos is Vector3 else world_pos.y
		var nx := clampf((wx + hw) / (hw * 2.0), 0.04, 0.96)
		var ny := clampf((wz + hh) / (hh * 2.0), 0.04, 0.96)
		return Vector2(nx * size.x, ny * size.y)


func _ready() -> void:
	layer = 12
	_build_hud()
	_build_modal_layer()

	GameEvents.chamber_banner_requested.connect(_on_banner)
	GameEvents.celebration_requested.connect(_on_celebration)
	GameEvents.item_acquired.connect(_on_item_acquired)
	GameEvents.death_cinematic_requested.connect(_on_death_cinematic_requested)
	GameEvents.toast_requested.connect(_on_toast)
	GameEvents.boon_draft_requested.connect(open_boon_modal)
	GameEvents.cast_power_offered.connect(open_power_swap_modal)
	GameEvents.hobbit_camp_requested.connect(open_hobbit_modal)
	GameEvents.shire_shop_requested.connect(open_shop_modal)
	GameEvents.run_pause_toggled.connect(_on_pause_toggled)
	GameEvents.run_finished.connect(open_summary_modal)
	GameEvents.input_scheme_changed.connect(func(_s): _refresh_controls_text())
	GameEvents.ui_cancel_requested.connect(_on_ui_cancel_requested)


func _process(delta: float) -> void:
	if not visible or run_ref == null or not is_instance_valid(run_ref):
		return
	_refresh_live_hud()
	if banner_timer > 0.0:
		banner_timer -= delta
		banner_panel.modulate.a = clampf(banner_timer, 0.0, 1.0)
		if banner_timer <= 0.0:
			banner_panel.visible = false
	if cel_timer > 0.0 and cel_panel != null:
		cel_timer -= delta
		var elapsed := cel_max_timer - cel_timer
		var pop := clampf(elapsed / 0.18, 0.0, 1.0)
		var sc := lerpf(0.84, 1.0, pop)
		cel_panel.scale = Vector2(sc, sc)
		cel_panel.modulate.a = clampf(minf(pop, cel_timer / 0.35), 0.0, 1.0)
		if cel_timer <= 0.0:
			cel_panel.visible = false
	if item_popup_timer > 0.0 and item_popup_wrap != null:
		item_popup_timer -= delta
		var i_el := item_popup_max - item_popup_timer
		var i_in := clampf(i_el / 0.16, 0.0, 1.0)
		var i_out := clampf(item_popup_timer / 0.32, 0.0, 1.0)
		var overshoot := 1.0 + sin(i_in * PI) * 0.09
		var sc_i := lerpf(0.76, 1.0, i_in) * overshoot
		if item_popup_panel != null:
			item_popup_panel.scale = Vector2(sc_i, sc_i)
		if item_popup_glow != null:
			item_popup_glow.phase = i_el
			item_popup_glow.queue_redraw()
		item_popup_wrap.modulate.a = minf(i_in, i_out)
		if item_popup_timer <= 0.0:
			item_popup_wrap.visible = false
	if death_active and death_overlay != null:
		death_timer += delta
		var eye_c := death_overlay.get_node_or_null("EyeCanvas")
		if eye_c != null:
			eye_c.elapsed = death_timer
			eye_c.queue_redraw()
		var skip_lbl := death_overlay.get_node_or_null("SkipPrompt")
		if skip_lbl != null:
			skip_lbl.visible = death_timer >= 1.1
		if death_timer >= 1.1 and (InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_A) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_B)):
			_finish_death_cinematic()
			return
		if death_timer >= death_max_timer:
			_finish_death_cinematic()
	if toast_timer > 0.0:
		toast_timer -= delta
		toast_lbl.modulate.a = clampf(toast_timer, 0.0, 1.0)
		if toast_timer <= 0.0:
			toast_lbl.visible = false
	if minimap_ctrl != null:
		minimap_ctrl.run_node = run_ref
		minimap_ctrl.queue_redraw()
	if flash_alpha > 0.0 and flash_rect != null:
		flash_alpha = maxf(0.0, flash_alpha - delta * 2.8)
		flash_rect.color.a = flash_alpha * 0.36
		flash_rect.visible = flash_alpha > 0.01


func _on_ui_cancel_requested() -> void:
	if not modal_backdrop.visible:
		return
	if current_modal_kind == "pause" and run_ref != null and not run_ref.run_over:
		_clear_modal()
		run_ref.set_run_paused(false)
	elif current_modal_kind == "shop" and run_ref != null and not run_ref.run_over:
		_clear_modal()
		run_ref.set_run_paused(false)
	elif current_modal_kind == "power_swap" and run_ref != null and not run_ref.run_over:
		_clear_modal()
		run_ref.resolve_cast_power_choice(false, {})


func _input(event: InputEvent) -> void:
	if death_active and death_timer >= 1.0:
		if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("dash"):
			_finish_death_cinematic()
			get_viewport().set_input_as_handled()
			return
	if not modal_backdrop.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or (current_modal_kind == "pause" and event.is_action_pressed("inspect_build")):
		_on_ui_cancel_requested()
		get_viewport().set_input_as_handled()


func trigger_damage_flash(color: Color, intensity: float = 0.55) -> void:
	if flash_rect == null:
		return
	flash_rect.color = Color(color.r, color.g, color.b, intensity * 0.36)
	flash_alpha = clampf(intensity, 0.2, 1.0)
	flash_rect.visible = true


func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.95, 0.15, 0.15, 0.0)
	flash_rect.visible = false
	hud_root.add_child(flash_rect)

	# TOP-LEFT: Compact Hero Medallion + Vitals Strip + Slim Vertical Left-Edge Skill Column!
	var tl_vbox := VBoxContainer.new()
	tl_vbox.position = Vector2(12.0, 12.0)
	tl_vbox.add_theme_constant_override("separation", 6)
	tl_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(tl_vbox)

	var vitals_panel := PanelContainer.new()
	vitals_panel.custom_minimum_size = Vector2(252.0, 56.0)
	vitals_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.055, 0.065, 0.10, 0.88), UITheme.COL_GOLD, 1, 8, 6))
	tl_vbox.add_child(vitals_panel)

	var vh := HBoxContainer.new()
	vh.add_theme_constant_override("separation", 8)
	vitals_panel.add_child(vh)

	var med_frame := PanelContainer.new()
	med_frame.custom_minimum_size = Vector2(44.0, 44.0)
	med_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	med_frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.09, 0.10, 0.15, 0.96), Color("#f4d06f"), 1, 8, 2))
	vh.add_child(med_frame)

	hero_portrait = TextureRect.new()
	hero_portrait.custom_minimum_size = Vector2(38.0, 38.0)
	hero_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	med_frame.add_child(hero_portrait)

	var vv := VBoxContainer.new()
	vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vv.add_theme_constant_override("separation", 3)
	vh.add_child(vv)

	var top_vitals := HBoxContainer.new()
	top_vitals.add_theme_constant_override("separation", 6)
	vv.add_child(top_vitals)
	hero_name_lbl = UITheme.make_label("Aragorn • Longsword", 11.5, UITheme.COL_GOLD_BRIGHT)
	hero_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_vitals.add_child(hero_name_lbl)
	lives_lbl = UITheme.make_label("", 11, Color("#fbbf24"))
	top_vitals.add_child(lives_lbl)

	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(182.0, 16.0)
	vv.add_child(hp_wrap)
	hp_bar = ProgressBar.new()
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_bar.show_percentage = false
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color("#dc2626")
	sb_fill.set_corner_radius_all(3)
	hp_bar.add_theme_stylebox_override("fill", sb_fill)
	hp_wrap.add_child(hp_bar)
	var hp_overlay := HBoxContainer.new()
	hp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_overlay.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_overlay.add_theme_constant_override("separation", 6)
	hp_wrap.add_child(hp_overlay)
	hp_lbl = UITheme.make_label("115 / 115", 10.5, Color.WHITE)
	hp_overlay.add_child(hp_lbl)
	shield_lbl = UITheme.make_label("", 10.5, Color("#bae6fd"))
	hp_overlay.add_child(shield_lbl)

	# Slim Vertical Skill Column along Left Edge (compact, zero screen clutter!)
	var ab_col := VBoxContainer.new()
	ab_col.add_theme_constant_override("separation", 5)
	ab_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_vbox.add_child(ab_col)

	slot_atk_lbl = _add_ability_slot(ab_col, "LMB", "Attack", Color("#c9a14a"))
	slot_spec_lbl = _add_ability_slot(ab_col, "RMB", "Special\nREADY", Color("#fde047"))
	slot_cast_lbl = _add_ability_slot(ab_col, "Q", "Power\nEmpty", Color("#7dd3fc"))
	slot_dash_lbl = _add_ability_slot(ab_col, "SPC", "Dash\nREADY", Color("#86efac"))

	slot_ring_panel = PanelContainer.new()
	slot_ring_panel.visible = false
	slot_ring_panel.custom_minimum_size = Vector2(92.0, 38.0)
	slot_ring_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	slot_ring_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.14, 0.10, 0.04, 0.90), Color("#fbbf24"), 1, 6, 4))
	ab_col.add_child(slot_ring_panel)
	slot_ring_lbl = UITheme.make_label("[R] Ring\nREADY", 9.5, Color("#fde047"))
	slot_ring_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_ring_panel.add_child(slot_ring_lbl)

	# Tiny Controls Micro-Hint below Vertical Skills
	controls_lbl = UITheme.make_label("", 9.5, Color("#94a3b8", 0.85))
	tl_vbox.add_child(controls_lbl)
	_refresh_controls_text()

	# TOP-RIGHT: Act / Chamber + Gold / Mithril + Quick Buttons + Live Minimap
	var tr_vbox := VBoxContainer.new()
	tr_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_vbox.offset_left = -350.0
	tr_vbox.offset_right = -16.0
	tr_vbox.offset_top = 14.0
	tr_vbox.offset_bottom = 260.0
	tr_vbox.add_theme_constant_override("separation", 6)
	tr_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(tr_vbox)

	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.08, 0.13, 0.88), UITheme.COL_GOLD, 1, 8))
	tr_vbox.add_child(status_panel)
	var sp_v := VBoxContainer.new()
	sp_v.add_theme_constant_override("separation", 4)
	status_panel.add_child(sp_v)
	room_lbl = UITheme.make_label("Act I • Chamber 1/4", 13, UITheme.COL_GOLD_BRIGHT)
	room_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sp_v.add_child(room_lbl)
	resources_lbl = UITheme.make_label("G: 15g   M: 0 Mithril", 13, UITheme.COL_MITHRIL)
	resources_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sp_v.add_child(resources_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 6)
	tr_vbox.add_child(btn_row)

	var build_btn := UITheme.make_button(" Build (Tab)", false, Color("#60a5fa"))
	build_btn.custom_minimum_size = Vector2(118.0, 30.0)
	build_btn.pressed.connect(func():
		if run_ref != null and not run_ref.run_over:
			run_ref.set_run_paused(not run_ref.is_paused)
	)
	btn_row.add_child(build_btn)

	var mute_btn := UITheme.make_button("SFX:ON", false, Color("#94a3b8"))
	mute_btn.custom_minimum_size = Vector2(40.0, 30.0)
	mute_btn.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		mute_btn.text = "SFX:OFF" if m else "SFX:ON"
	)
	btn_row.add_child(mute_btn)

	var pause_btn := UITheme.make_button("= Pause", false, UITheme.COL_GOLD)
	pause_btn.custom_minimum_size = Vector2(86.0, 30.0)
	pause_btn.pressed.connect(func():
		if run_ref != null and not run_ref.run_over:
			run_ref.set_run_paused(not run_ref.is_paused)
	)
	btn_row.add_child(pause_btn)

	var mm_wrap := HBoxContainer.new()
	mm_wrap.alignment = BoxContainer.ALIGNMENT_END
	mm_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vbox.add_child(mm_wrap)
	minimap_ctrl = MinimapView.new()
	minimap_ctrl.custom_minimum_size = Vector2(164.0, 114.0)
	minimap_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_wrap.add_child(minimap_ctrl)

	# TOP-CENTER: Boss Bar(s) + Frodo & Sam Ally Bars + Chamber Banner
	var tc_vbox := VBoxContainer.new()
	tc_vbox.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc_vbox.offset_left = -280.0
	tc_vbox.offset_right = 280.0
	tc_vbox.offset_top = 14.0
	tc_vbox.offset_bottom = 240.0
	tc_vbox.add_theme_constant_override("separation", 6)
	tc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(tc_vbox)

	boss_box = VBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 4)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_vbox.add_child(boss_box)

	allies_box = VBoxContainer.new()
	allies_box.add_theme_constant_override("separation", 4)
	allies_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_vbox.add_child(allies_box)

	banner_panel = PanelContainer.new()
	banner_panel.visible = false
	banner_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.04, 0.06, 0.10, 0.90), UITheme.COL_GOLD, 2, 10))
	tc_vbox.add_child(banner_panel)
	var b_v := VBoxContainer.new()
	banner_panel.add_child(b_v)
	banner_title = UITheme.make_label("", 19, UITheme.COL_GOLD_BRIGHT)
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_v.add_child(banner_title)
	banner_sub = UITheme.make_label("", 13, UITheme.COL_TEXT)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_v.add_child(banner_sub)

	# CENTERED JOYFUL CELEBRATION BANNER (Room Cleared & Boss Defeated — mirrors first game #celebration-banner!)
	var cel_wrap := CenterContainer.new()
	cel_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cel_wrap.offset_left = -310.0
	cel_wrap.offset_right = 310.0
	cel_wrap.offset_top = 92.0
	cel_wrap.offset_bottom = 270.0
	cel_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(cel_wrap)

	cel_panel = PanelContainer.new()
	cel_panel.visible = false
	cel_panel.custom_minimum_size = Vector2(540.0, 0.0)
	cel_panel.pivot_offset = Vector2(270.0, 68.0)
	cel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cel_wrap.add_child(cel_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 5)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cel_panel.add_child(cv)
	cel_crest = UITheme.make_label("*", 20, UITheme.COL_GOLD_BRIGHT)
	cel_crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(cel_crest)
	cel_eyebrow = UITheme.make_label("", 11, UITheme.COL_GOLD)
	cel_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(cel_eyebrow)
	cel_title = UITheme.make_label("CHAMBER CLEARED!", 26, Color("#fef08a"))
	cel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(cel_title)
	cel_sub = UITheme.make_label("", 13, UITheme.COL_TEXT)
	cel_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(cel_sub)
	cel_rewards = HBoxContainer.new()
	cel_rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	cel_rewards.add_theme_constant_override("separation", 8)
	cv.add_child(cel_rewards)

	# MID-SCREEN ANIMATED ITEM ACQUISITION POPUP (<= 2.0s, floats cleanly above center & never blocks clicks!)
	item_popup_wrap = Control.new()
	item_popup_wrap.set_anchors_preset(Control.PRESET_CENTER)
	item_popup_wrap.offset_left = -240.0
	item_popup_wrap.offset_right = 240.0
	item_popup_wrap.offset_top = -178.0
	item_popup_wrap.offset_bottom = -8.0
	item_popup_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_popup_wrap.visible = false
	hud_root.add_child(item_popup_wrap)

	item_popup_glow = ItemRaysGlow.new()
	item_popup_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	item_popup_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_popup_wrap.add_child(item_popup_glow)

	var ip_center := CenterContainer.new()
	ip_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_popup_wrap.add_child(ip_center)

	item_popup_panel = PanelContainer.new()
	item_popup_panel.custom_minimum_size = Vector2(390.0, 92.0)
	item_popup_panel.pivot_offset = Vector2(195.0, 46.0)
	item_popup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ip_center.add_child(item_popup_panel)

	var ip_v := VBoxContainer.new()
	ip_v.alignment = BoxContainer.ALIGNMENT_CENTER
	ip_v.add_theme_constant_override("separation", 3)
	ip_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_popup_panel.add_child(ip_v)

	item_popup_badge = UITheme.make_label("ITEM ACQUIRED", 10.5, UITheme.COL_GOLD_BRIGHT)
	item_popup_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_v.add_child(item_popup_badge)

	item_popup_title = UITheme.make_tolkien_label("Treasure Found", 19, Color("#fef08a"), true)
	item_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_popup_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ip_v.add_child(item_popup_title)

	item_popup_effect = UITheme.make_label("+25 Gold", 12.5, Color("#f1f5f9"))
	item_popup_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_popup_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ip_v.add_child(item_popup_effect)

	# BOTTOM-LEFT: Minimal Boon Pills Strip (hover/click opens Build Inspector, zero clutter!)
	boons_row = HFlowContainer.new()
	boons_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	boons_row.offset_left = 12.0
	boons_row.offset_right = 460.0
	boons_row.offset_top = -38.0
	boons_row.offset_bottom = -8.0
	boons_row.add_theme_constant_override("h_separation", 4)
	boons_row.add_theme_constant_override("v_separation", 4)
	hud_root.add_child(boons_row)

	# BOTTOM-CENTER: Contextual Interact Button + Toast
	var bc_vbox := VBoxContainer.new()
	bc_vbox.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc_vbox.offset_left = -240.0
	bc_vbox.offset_right = 240.0
	bc_vbox.offset_top = -124.0
	bc_vbox.offset_bottom = -18.0
	bc_vbox.alignment = BoxContainer.ALIGNMENT_END
	bc_vbox.add_theme_constant_override("separation", 8)
	bc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(bc_vbox)

	toast_lbl = UITheme.make_label("", 14, UITheme.COL_GOLD_BRIGHT)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.visible = false
	bc_vbox.add_child(toast_lbl)

	interact_btn = UITheme.make_button("[E] Interact", true, UITheme.COL_GOLD)
	interact_btn.visible = false
	interact_btn.custom_minimum_size = Vector2(320.0, 42.0)
	interact_btn.pressed.connect(func():
		if run_ref != null:
			run_ref.trigger_nearby_interaction()
	)
	bc_vbox.add_child(interact_btn)


func _add_ability_slot(parent: BoxContainer, key_str: String, body_str: String, accent: Color) -> Label:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(92.0, 38.0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.08, 0.13, 0.86), Color(accent.r, accent.g, accent.b, 0.65), 1, 6, 4))
	parent.add_child(p)
	var lbl := UITheme.make_label("[%s] %s" % [key_str, body_str], 9.5, Color("#f1f5f9"))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(lbl)
	return lbl


func _build_modal_layer() -> void:
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.02, 0.03, 0.06, 0.80)
	modal_backdrop.visible = false
	add_child(modal_backdrop)

	modal_holder = CenterContainer.new()
	modal_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.add_child(modal_holder)

	# DRAMATIC EYE OF SAURON DEFEAT CINEMATIC OVERLAY (plays before Return to Rivendell Summary!)
	death_overlay = Control.new()
	death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_overlay.visible = false
	add_child(death_overlay)

	var eye_canvas := EyeOfSauronCanvas.new()
	eye_canvas.name = "EyeCanvas"
	eye_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	eye_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_overlay.add_child(eye_canvas)

	var d_text_box := VBoxContainer.new()
	d_text_box.name = "DeathTextBox"
	d_text_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	d_text_box.offset_left = -460.0
	d_text_box.offset_right = 460.0
	d_text_box.offset_top = -235.0
	d_text_box.offset_bottom = -34.0
	d_text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	d_text_box.add_theme_constant_override("separation", 8)
	d_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_overlay.add_child(d_text_box)

	var d_eyebrow := UITheme.make_label("THE SHADOW CONSUMES MIDDLE-EARTH", 12.5, Color("#f97316"))
	d_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_text_box.add_child(d_eyebrow)

	var d_title := UITheme.make_tolkien_label("THE EYE OF SAURON PREVAILS", 34, Color("#fef08a"), true)
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_title.add_theme_color_override("font_outline_color", Color("#2a0404"))
	d_title.add_theme_constant_override("outline_size", 6)
	d_text_box.add_child(d_title)

	var d_sub := UITheme.make_tolkien_label("Sauron has triumphed — the Dark Lord draws ever closer to claiming the One Ring.", 16, Color("#fca5a5"), false)
	d_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_text_box.add_child(d_sub)

	var d_reason := UITheme.make_label("", 12.5, Color("#cbd5e1"))
	d_reason.name = "ReasonLbl"
	d_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_text_box.add_child(d_reason)

	var skip_lbl := UITheme.make_label("Click or press Confirm to continue to Rivendell Summary...", 11.5, Color("#fde047", 0.85))
	skip_lbl.name = "SkipPrompt"
	skip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skip_lbl.offset_left = -260.0
	skip_lbl.offset_right = 260.0
	skip_lbl.offset_top = -34.0
	skip_lbl.offset_bottom = -10.0
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_lbl.visible = false
	death_overlay.add_child(skip_lbl)


func _refresh_controls_text() -> void:
	var s := InputDeviceManager.get_scheme()
	controls_lbl.text = "%s Move • %s Use" % [s["move"], s["interact"]]


func _refresh_live_hud() -> void:
	var hero: Node = run_ref.hero
	if not is_instance_valid(hero):
		return
	var biome_short := String(run_ref.current_biome.get("short_name", "Moria"))
	var wave_str := " • Wave %d/%d" % [run_ref.current_wave_idx, run_ref.total_waves] if run_ref.chamber_kind == "combat" and not run_ref.room_cleared else ""
	room_lbl.text = "Act %d: %s • Chamber %d/4%s" % [run_ref.act_index + 1, biome_short, run_ref.chamber_in_act, wave_str]
	resources_lbl.text = "G: %dg   M: %d Mithril   K: %d" % [run_ref.gold, run_ref.mithril_earned, run_ref.kills]

	var hid := String(hero.hero_data.get("id", "aragorn"))
	if _last_portrait_hero != hid and hero_portrait != null:
		_last_portrait_hero = hid
		var sp_path := String(hero.hero_data.get("sprite", ""))
		if ResourceLoader.exists(sp_path):
			hero_portrait.texture = load(sp_path)

	hero_name_lbl.text = "%s • %s" % [String(hero.hero_data["name"]), String(hero.weapon_data["short_name"])]
	lives_lbl.text = "*".repeat(maxi(0, hero.death_defiances))
	hp_bar.max_value = maxf(1.0, float(hero.max_hp))
	hp_bar.value = float(hero.hp)
	hp_lbl.text = "%d / %d" % [int(hero.hp), int(hero.max_hp)]
	shield_lbl.text = ("[#] +%d" % int(hero.shield)) if hero.shield > 0 else ""

	var sc := InputDeviceManager.get_scheme()
	var sp_txt := "READY" if hero.special_cd <= 0.0 else "%.1fs" % hero.special_cd
	var da_txt := "READY" if hero.dash_cd <= 0.0 else "%.1fs" % hero.dash_cd
	var chg_tag := ("\nChg %d/%d" % [int(hero.weapon_charges), int(hero.max_weapon_charges)]) if int(hero.max_weapon_charges) > 0 else ""
	slot_atk_lbl.text = "[%s] Attack%s" % [String(sc.get("attack_short", "LMB")), chg_tag]
	slot_spec_lbl.text = "[%s] Spec\n%s" % [String(sc.get("special_short", "RMB")), sp_txt]
	slot_spec_lbl.add_theme_color_override("font_color", Color("#fde047") if hero.special_cd <= 0.0 else Color("#94a3b8"))
	var eq_pow: Dictionary = hero.equipped_cast_power
	var c_key := String(sc.get("cast_short", "Q"))
	if eq_pow.is_empty():
		slot_cast_lbl.text = "[%s] Power\nFind in Room" % c_key
		slot_cast_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	else:
		var p_short := String(eq_pow.get("short_name", "Power"))
		var p_cd := "READY" if hero.cast_cd <= 0.0 else "%.1fs" % hero.cast_cd
		var p_col: Color = eq_pow.get("color", Color("#7dd3fc"))
		slot_cast_lbl.text = "[%s] %s\n%s" % [c_key, p_short, p_cd]
		slot_cast_lbl.add_theme_color_override("font_color", p_col if hero.cast_cd <= 0.0 else Color("#94a3b8"))
	slot_dash_lbl.text = "[%s] Dash\n%s" % [String(sc.get("dash_short", "SPC")), da_txt]
	slot_dash_lbl.add_theme_color_override("font_color", Color("#86efac") if hero.dash_cd <= 0.0 else Color("#94a3b8"))
	var ring_on := bool(SaveManager.current_save.get("one_ring_unlocked", false)) and bool(SaveManager.current_save.get("equip_one_ring", false))
	slot_ring_panel.visible = ring_on
	if ring_on:
		slot_ring_lbl.text = "[%s] Ring\n%s" % [String(sc.get("ring_short", "R")), "ACTIVE" if hero.ring_active else ("READY" if hero.ring_cd <= 0.0 else "%.0fs" % hero.ring_cd)]

	# Rebuild Boon Pills cleanly only when count changes
	if boons_row.get_child_count() != run_ref.active_boons.size():
		for c in boons_row.get_children():
			c.queue_free()
		for ab in run_ref.active_boons:
			var rcol: Color = ab.get("rarity", {}).get("color", Color("#fbbf24"))
			var pill := UITheme.make_button("%s Lv.%d" % [String(ab["name"]), int(ab.get("rank", 1))], false, rcol)
			pill.custom_minimum_size = Vector2(0.0, 22.0)
			pill.add_theme_font_size_override("font_size", 11)
			pill.pressed.connect(func():
				if run_ref != null and not run_ref.run_over:
					run_ref.set_run_paused(true)
			)
			boons_row.add_child(pill)

	# Boss HP Bars (supports 1..3 Nazgûl bars!)
	for c in boss_box.get_children():
		c.queue_free()
	for i in range(run_ref.active_bosses.size()):
		var b: Node = run_ref.active_bosses[i]
		if not is_instance_valid(b) or not b.get("alive"):
			continue
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.03, 0.05, 0.90), b.glow_color, 1, 6))
		boss_box.add_child(p)
		var v := VBoxContainer.new()
		p.add_child(v)
		var shield_tag := "  [[#] BARRIER ACTIVE — SLAY URUKS!]" if b.shield_immune else ""
		var nm := UITheme.make_label("%s%s   %d / %d" % [b.display_name, shield_tag, int(ceil(b.hp)), int(b.max_hp)], 13, b.glow_color)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nm)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(460.0, 14.0)
		bar.max_value = maxf(1.0, b.max_hp)
		bar.value = maxf(0.0, b.hp)
		bar.show_percentage = false
		var fbox := StyleBoxFlat.new()
		fbox.bg_color = b.glow_color
		bar.add_theme_stylebox_override("fill", fbox)
		v.add_child(bar)

	# Frodo & Sam Protected Allies Bars (Amon Hen Corrupted Boromir fight!)
	for c in allies_box.get_children():
		c.queue_free()
	if not run_ref.active_allies.is_empty():
		var arow := HBoxContainer.new()
		arow.alignment = BoxContainer.ALIGNMENT_CENTER
		arow.add_theme_constant_override("separation", 12)
		allies_box.add_child(arow)
		for a in run_ref.active_allies:
			if not is_instance_valid(a):
				continue
			var ap := PanelContainer.new()
			ap.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.04, 0.10, 0.08, 0.88), Color("#4ade80"), 1, 6))
			arow.add_child(ap)
			var av := VBoxContainer.new()
			ap.add_child(av)
			av.add_child(UITheme.make_label("[#] Protect %s: %d / %d" % [a.display_name, int(ceil(a.hp)), int(a.max_hp)], 12, Color("#86efac")))
			var abar := ProgressBar.new()
			abar.custom_minimum_size = Vector2(180.0, 10.0)
			abar.max_value = maxf(1.0, a.max_hp)
			abar.value = maxf(0.0, a.hp)
			abar.show_percentage = false
			var af := StyleBoxFlat.new()
			af.bg_color = Color("#4ade80") if a.hp > a.max_hp * 0.35 else Color("#ef4444")
			abar.add_theme_stylebox_override("fill", af)
			av.add_child(abar)

	# Contextual Interact Prompt
	if not run_ref.nearby_prompt.is_empty() and not modal_backdrop.visible:
		var s := InputDeviceManager.get_scheme()
		interact_btn.text = "[%s] %s" % [s["interact"], String(run_ref.nearby_prompt["label"])]
		interact_btn.visible = true
	else:
		interact_btn.visible = false


func _on_banner(title: String, subtitle: String, color: Color) -> void:
	banner_title.text = title
	banner_title.add_theme_color_override("font_color", color)
	banner_sub.text = subtitle
	banner_panel.visible = true
	banner_panel.modulate.a = 1.0
	banner_timer = 3.2


func _on_celebration(data: Dictionary) -> void:
	if cel_panel == null:
		return
	var col: Color = data.get("color", Color("#fbbf24"))
	var is_boss: bool = String(data.get("type", "")) == "boss_victory"
	cel_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.11, 0.06, 0.04, 0.95) if is_boss else Color(0.05, 0.09, 0.14, 0.95),
		col, 2, 12, 14
	))
	cel_crest.text = String(data.get("crest", "*"))
	cel_crest.add_theme_color_override("font_color", col)
	cel_eyebrow.text = String(data.get("eyebrow", ""))
	cel_eyebrow.add_theme_color_override("font_color", col)
	cel_title.text = String(data.get("title", "CHAMBER CLEARED!"))
	cel_sub.text = String(data.get("subtitle", ""))
	for c in cel_rewards.get_children():
		c.queue_free()
	for r_txt in data.get("rewards", []):
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.10, 0.12, 0.18, 0.95), col, 1, 6, 5))
		chip.add_child(UITheme.make_label(String(r_txt), 12, Color("#fef08a")))
		cel_rewards.add_child(chip)
	cel_max_timer = float(data.get("duration", 1.65))
	cel_timer = cel_max_timer
	cel_panel.visible = true
	cel_panel.modulate.a = 1.0


func _on_item_acquired(data: Dictionary) -> void:
	if item_popup_wrap == null or item_popup_panel == null:
		return
	var col: Color = data.get("color", Color("#fde047"))
	var icon_s: String = String(data.get("icon", "*"))
	var badge_s: String = String(data.get("badge", "ITEM ACQUIRED"))
	item_popup_badge.text = "%s  %s  %s" % [icon_s, badge_s, icon_s]
	item_popup_badge.add_theme_color_override("font_color", col)
	item_popup_title.text = String(data.get("name", "Item Obtained"))
	item_popup_effect.text = String(data.get("effect", ""))
	item_popup_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.055, 0.065, 0.11, 0.96), col, 2, 12, 12))
	if item_popup_glow != null:
		item_popup_glow.accent = col
		item_popup_glow.phase = 0.0
	item_popup_max = clampf(float(data.get("duration", 1.85)), 1.0, 2.0)
	item_popup_timer = item_popup_max
	item_popup_wrap.modulate.a = 1.0
	item_popup_wrap.visible = true


func _on_death_cinematic_requested(reason: String, finish_cb: Callable) -> void:
	if death_overlay == null:
		if finish_cb.is_valid():
			finish_cb.call()
		return
	_clear_modal()
	death_active = true
	death_timer = 0.0
	death_max_timer = 3.4
	death_finish_cb = finish_cb
	var reason_lbl := death_overlay.get_node_or_null("DeathTextBox/ReasonLbl")
	if reason_lbl != null:
		reason_lbl.text = reason
	if hud_root != null:
		hud_root.visible = false
	death_overlay.visible = true


func _finish_death_cinematic() -> void:
	if not death_active:
		return
	death_active = false
	if death_overlay != null:
		death_overlay.visible = false
	if hud_root != null:
		hud_root.visible = true
	var cb := death_finish_cb
	death_finish_cb = Callable()
	if cb.is_valid():
		cb.call()


func _on_toast(msg: String, accent: Color) -> void:
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", accent)
	toast_lbl.visible = true
	toast_lbl.modulate.a = 1.0
	toast_timer = 3.2


func _clear_modal() -> void:
	var was_open: bool = modal_backdrop.visible
	for c in modal_holder.get_children():
		c.queue_free()
	modal_backdrop.visible = false
	UITheme.clear_active_modal_root(modal_backdrop)
	current_modal_kind = ""
	if was_open and run_ref != null and is_instance_valid(run_ref.hero):
		run_ref.hero.absorb_post_modal_input(0.24)


func _make_modal_frame(modal_kind: String, title: String, subtitle: String, accent: Color, min_w: float = 840.0) -> VBoxContainer:
	_clear_modal()
	current_modal_kind = modal_kind
	modal_backdrop.visible = true
	UITheme.set_active_modal_root(modal_backdrop)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(min_w, 0.0)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.08, 0.14, 0.97), accent, 2, 12))
	modal_holder.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(min_w - 28.0, 0.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(v)

	var hdr := UITheme.make_label(title, 22, accent)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hdr)
	if not subtitle.is_empty():
		var sub := UITheme.make_label(subtitle, 13, UITheme.COL_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
	return v


func _make_vitals_strip() -> Label:
	if run_ref == null or not is_instance_valid(run_ref.hero):
		return UITheme.make_label("", 12, UITheme.COL_TEXT)
	var h: Node = run_ref.hero
	var lbl := UITheme.make_label("HP: %d/%d   [#] Shield: %d   * Lives: %d   G: Gold: %dg   M: Mithril: %d" % [
		int(h.hp), int(h.max_hp), int(h.shield), int(h.death_defiances), run_ref.gold, run_ref.mithril_earned
	], 13, UITheme.COL_GOLD_BRIGHT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lbl


# ==============================================================================
# 1. VALAR BOON DRAFT MODAL — ILLUMINATED LOTR PARCHMENT SCROLLS + TOLKIEN FONT
# ==============================================================================
func open_boon_modal(giver: Dictionary, choices: Array) -> void:
	var gcol: Color = giver.get("color", UITheme.COL_GOLD)
	_clear_modal()
	current_modal_kind = "boon"
	modal_backdrop.visible = true
	UITheme.set_active_modal_root(modal_backdrop)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1030.0, 0.0)
	frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.055, 0.09, 0.96), gcol, 2, 12, 16))
	modal_holder.add_child(frame)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	frame.add_child(root)

	var hero_tag := ""
	var spec_name := "SIGNATURE SPECIAL"
	if run_ref != null and is_instance_valid(run_ref.hero):
		hero_tag = " • TAILORED FOR %s (%s)" % [String(run_ref.hero.hero_data["name"]).to_upper(), String(run_ref.hero.weapon_data["short_name"]).to_upper()]
		spec_name = String(run_ref.hero.special_data.get("name", "SIGNATURE SPECIAL")).to_upper()

	var eb := UITheme.make_label("%s%s" % [String(giver.get("title", "BLESSING OF THE VALAR")).to_upper(), hero_tag], 11, gcol)
	eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(eb)

	var hdr := UITheme.make_tolkien_label("%s  %s" % [String(giver.get("icon", "*")), String(giver.get("name", "Blessing of the Valar"))], 24, UITheme.COL_GOLD_BRIGHT, true)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hdr)

	root.add_child(_make_vitals_strip())

	if run_ref != null:
		var umode_b: String = run_ref.get_upgrade_mode()
		if umode_b == "mythic_hero":
			var mb := UITheme.make_label("* MYTHIC HERO — Innate Perfection: Only Middle-earth [Q] Cast Power Upgrades Apply!", 12, Color("#62f2b0"))
			mb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			root.add_child(mb)
		elif umode_b == "unique_weapon":
			var ub := UITheme.make_label("* UNIQUE RELIC WEAPON — Weapon Cannot Be Upgraded: Only Non-Weapon Blessings Offered!", 12, Color("#fde047"))
			ub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			root.add_child(ub)

	var scrolls_row := HBoxContainer.new()
	scrolls_row.add_theme_constant_override("separation", 16)
	scrolls_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(scrolls_row)

	for ch in choices:
		var rarity: Dictionary = ch.get("rarity", {})
		var rcol: Color = rarity.get("color", Color("#b45309"))
		var kind_s: String = String(ch.get("kind", "boon"))
		var is_upg: bool = bool(ch.get("is_upgrade", false))

		var banner_bg := Color("#6b4423")
		var banner_txt := "* NEW SKILL (Lv.1 / %d)" % int(ch.get("max_rank", 3))
		if kind_s == "cast_power":
			banner_bg = Color("#1d4ed8")
			banner_txt = "[Q] CAST POWER • %s" % ("UPGRADE Lv.%d -> Lv.%d" % [int(ch["current_rank"]), int(ch["next_rank"])] if is_upg else "NEW MIDDLE-EARTH POWER")
		elif kind_s == "special_evolution":
			banner_bg = Color("#9d174d")
			banner_txt = "* SPECIAL EVOLUTION • EVOLVES %s" % spec_name
		elif kind_s == "weapon_moveset":
			banner_bg = Color("#92400e")
			banner_txt = "[+] WEAPON MOVESET TRANSFORMATION"
		elif is_upg:
			banner_bg = Color("#15803d")
			banner_txt = "^ UPGRADE SKILL: Lv.%d -> Lv.%d" % [int(ch["current_rank"]), int(ch["next_rank"])]

		var scroll_pack := UITheme.make_parchment_scroll(rcol, 314.0, 345.0)
		scrolls_row.add_child(scroll_pack["root"])
		var cv: VBoxContainer = scroll_pack["body"]

		# Top Wax-Seal Type Banner Ribbon (matches first game's skill-banner hierarchy!)
		var ban_p := PanelContainer.new()
		ban_p.add_theme_stylebox_override("panel", UITheme.make_panel_style(banner_bg, Color("#d4af37"), 1, 4, 5))
		cv.add_child(ban_p)
		var ban_l := UITheme.make_label(banner_txt, 10, Color("#fefce8"))
		ban_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ban_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ban_p.add_child(ban_l)

		# Rarity Wax Seal + Slot Row
		var rar_lbl := UITheme.make_tolkien_label("%s  •  %s" % [String(rarity.get("name", "Common")).to_upper(), String(ch.get("slot", "Blessing"))], 10.5, Color("#7c2d12") if kind_s == "special_evolution" else Color("#5c3a14"), false)
		rar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(rar_lbl)

		# Tolkien Uncial Scroll Title
		var name_lbl := UITheme.make_tolkien_label(String(ch["name"]), 17, UITheme.COL_INK, true)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(name_lbl)

		# Antique Ink Divider
		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(0.0, 1.5)
		sep.color = Color("#9a723b", 0.65)
		cv.add_child(sep)

		var desc := UITheme.make_label(String(ch.get("desc", "")), 11.5, UITheme.COL_INK_MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(desc)

		# Exact Current -> Next Stat Breakdown Box (sepia inset box)
		var stat_rows: Array = ch.get("stat_rows", [])
		if not stat_rows.is_empty():
			var sbox := PanelContainer.new()
			sbox.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#e5d2a4"), Color("#a67c3d"), 1, 5, 6))
			cv.add_child(sbox)
			var sv := VBoxContainer.new()
			sv.add_theme_constant_override("separation", 3)
			sbox.add_child(sv)
			for row in stat_rows:
				var curr_s := String(row["curr"])
				var row_txt := "• %s: %s -> %s (%s)" % [String(row["label"]), curr_s, String(row["next"]), String(row["delta"])] if curr_s != "None" else "• %s: %s (%s)" % [String(row["label"]), String(row["next"]), String(row["delta"])]
				var r_lbl := UITheme.make_label(row_txt, 11, Color("#14532d"))
				r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				sv.add_child(r_lbl)

		if not String(ch.get("replaces", "")).is_empty():
			var rep := UITheme.make_label("(!) Replaces active: %s" % String(ch["replaces"]), 10.5, Color("#9a3412"))
			rep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(rep)

		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(spacer)

		var pick_btn := UITheme.make_button("Inscribe Blessing" if kind_s != "cast_power" else "Claim Middle-earth Power", true, rcol)
		UITheme.apply_display_font(pick_btn, false)
		pick_btn.custom_minimum_size = Vector2(0.0, 36.0)
		var captured_choice: Dictionary = ch
		pick_btn.pressed.connect(func():
			_clear_modal()
			if run_ref != null:
				run_ref.apply_selected_boon(captured_choice)
		)
		cv.add_child(pick_btn)

	# Bottom Active Exclusive Slots Summary (matches first game!)
	if run_ref != null and is_instance_valid(run_ref.hero):
		var wm := String(run_ref.hero.mods.get("weapon_moveset", ""))
		var sm := String(run_ref.hero.mods.get("special_moveset", ""))
		var cp := String(run_ref.hero.equipped_cast_power.get("name", ""))
		var slot_bar := UITheme.make_label("ACTIVE SLOTS  |  Moveset: %s   •   Special Evo: %s   •   Cast Power (Q): %s" % [
			wm.to_upper() if not wm.is_empty() else "Base",
			sm.to_upper() if not sm.is_empty() else "Base",
			cp if not cp.is_empty() else "Empty",
		], 11.5, UITheme.COL_MUTED)
		slot_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(slot_bar)
	UITheme.focus_first_button(scrolls_row)


# ==============================================================================
# 1B. MIDDLE-EARTH CAST POWER DISCOVERY — KEEP OR REPLACE SCROLL MODAL
# ==============================================================================
func open_power_swap_modal(new_power: Dictionary, current_power: Dictionary, source_label: String) -> void:
	var pcol: Color = new_power.get("color", Color("#7dd3fc"))
	_clear_modal()
	current_modal_kind = "power_swap"
	modal_backdrop.visible = true
	UITheme.set_active_modal_root(modal_backdrop)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(820.0, 0.0)
	frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.06, 0.11, 0.97), pcol, 2, 12, 18))
	modal_holder.add_child(frame)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	frame.add_child(root)

	var eb := UITheme.make_label("%s  •  MIDDLE-EARTH CAST POWER (PRESS Q TO UNLEASH)" % source_label, 11, pcol)
	eb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(eb)

	var same_id: bool = (not current_power.is_empty()) and String(current_power.get("id", "")) == String(new_power.get("id", ""))
	var ttl_str := "Empower Your Relic Power!" if same_id else ("A Middle-earth Power Awaits!" if current_power.is_empty() else "Keep Current Power or Equip New Power?")
	var ttl := UITheme.make_tolkien_label(ttl_str, 23, UITheme.COL_GOLD_BRIGHT, true)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(ttl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	root.add_child(row)

	# LEFT SCROLL: Current Equipped Power
	var cur_scroll := UITheme.make_parchment_scroll(Color("#94a3b8"), 355.0, 200.0)
	row.add_child(cur_scroll["root"])
	var lv: VBoxContainer = cur_scroll["body"]
	var l_ban := PanelContainer.new()
	l_ban.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#334155"), Color("#94a3b8"), 1, 4, 5))
	lv.add_child(l_ban)
	var l_bl := UITheme.make_label("CURRENTLY EQUIPPED [Q]", 10.5, Color("#f8fafc"))
	l_bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_ban.add_child(l_bl)
	if current_power.is_empty():
		var empty_t := UITheme.make_tolkien_label("Empty Power Slot", 17, UITheme.COL_INK_MUTED, true)
		empty_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(empty_t)
		var empty_d := UITheme.make_label("You have not claimed a Middle-earth Cast Power yet. Equip the newly discovered power on the right to unleash it with [Q]!", 12, UITheme.COL_INK_MUTED)
		empty_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(empty_d)
	else:
		var c_nm := UITheme.make_tolkien_label("%s %s (Lv.%d)" % [String(current_power.get("icon", "[Q]")), String(current_power["name"]), int(current_power.get("rank", 1))], 16, UITheme.COL_INK, true)
		c_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(c_nm)
		var c_ep := UITheme.make_label("%s  •  Cooldown: %.1fs" % [String(current_power.get("epithet", "")), float(current_power.get("cd", 12.0))], 10.5, Color("#5c3a14"))
		c_ep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_ep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(c_ep)
		var c_d := UITheme.make_label(String(current_power.get("desc", "")), 11.5, UITheme.COL_INK_MUTED)
		c_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(c_d)

	# RIGHT SCROLL: Newly Found Middle-earth Power
	var new_scroll := UITheme.make_parchment_scroll(pcol, 355.0, 200.0)
	row.add_child(new_scroll["root"])
	var rv: VBoxContainer = new_scroll["body"]
	var r_ban := PanelContainer.new()
	r_ban.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color("#1d4ed8") if not same_id else Color("#15803d"), Color("#fde047"), 1, 4, 5))
	rv.add_child(r_ban)
	var r_bl := UITheme.make_label("UPGRADE TO Lv.%d (+28%% POWER)" % mini(3, int(current_power.get("rank", 1)) + 1) if same_id else "NEWLY DISCOVERED POWER [Q]", 10.5, Color("#fefce8"))
	r_bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_ban.add_child(r_bl)
	var n_nm := UITheme.make_tolkien_label("%s %s" % [String(new_power.get("icon", "[Q]")), String(new_power["name"])], 16, UITheme.COL_INK, true)
	n_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n_nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(n_nm)
	var n_ep := UITheme.make_label("%s  •  Cooldown: %.1fs" % [String(new_power.get("epithet", "")), float(new_power.get("cd", 12.0))], 10.5, Color("#1e3a8a"))
	n_ep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n_ep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(n_ep)
	var n_d := UITheme.make_label(String(new_power.get("desc", "")), 11.5, UITheme.COL_INK)
	n_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(n_d)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	root.add_child(btn_row)

	var keep_btn := UITheme.make_button("Keep Current Power" if not current_power.is_empty() else "Leave Behind", false, Color("#94a3b8"))
	keep_btn.custom_minimum_size = Vector2(220.0, 42.0)
	keep_btn.pressed.connect(func():
		_clear_modal()
		if run_ref != null:
			run_ref.resolve_cast_power_choice(false, {})
	)
	btn_row.add_child(keep_btn)

	var equip_lbl := "Empower to Lv.%d" % mini(3, int(current_power.get("rank", 1)) + 1) if same_id else ("Equip %s [Q]" % String(new_power["short_name"]))
	var equip_btn := UITheme.make_button(equip_lbl, true, pcol)
	UITheme.apply_display_font(equip_btn, false)
	equip_btn.custom_minimum_size = Vector2(260.0, 42.0)
	var cap_pow: Dictionary = new_power.duplicate(true)
	equip_btn.pressed.connect(func():
		_clear_modal()
		if run_ref != null:
			run_ref.resolve_cast_power_choice(true, cap_pow)
	)
	btn_row.add_child(equip_btn)
	equip_btn.call_deferred("grab_focus")


# ==============================================================================
# 2. HOBBIT CAMP AID MODAL
# ==============================================================================
func open_hobbit_modal(hobbit: Dictionary) -> void:
	var hcol: Color = hobbit.get("color", Color("#86efac"))
	var root := _make_modal_frame(
		"hobbit",
		"+ %s — %s" % [String(hobbit["name"]), String(hobbit["title"])],
		String(hobbit["quote"]),
		hcol,
		880.0
	)
	root.add_child(_make_vitals_strip())

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(cards)

	var umode_h: String = run_ref.get_upgrade_mode() if run_ref != null else "normal"
	for offer in hobbit.get("offers", []):
		var allowed_h: bool = RunCatalog.is_hobbit_offer_allowed(String(offer["id"]), umode_h)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(265.0, 240.0)
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.13, 0.11, 0.96) if allowed_h else Color(0.06, 0.06, 0.09, 0.85), hcol if allowed_h else Color("#64748b"), 2, 10))
		cards.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)
		cv.add_child(UITheme.make_label(String(offer["tag"]), 11, hcol if allowed_h else Color("#94a3b8")))
		cv.add_child(UITheme.make_label(String(offer["name"]), 16, UITheme.COL_GOLD_BRIGHT if allowed_h else Color("#94a3b8")))
		var d := UITheme.make_label(String(offer["desc"]), 12, UITheme.COL_TEXT if allowed_h else Color("#64748b"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(d)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(sp)
		var btn_label := "Accept Free Aid" if allowed_h else ("Cast/Heal Only" if umode_h == "mythic_hero" else "Weapon Locked")
		var btn := UITheme.make_button(btn_label, allowed_h, hcol if allowed_h else Color("#64748b"))
		btn.modulate = Color.WHITE if allowed_h else Color(0.65, 0.68, 0.75, 0.80)
		var captured_offer: Dictionary = offer
		btn.pressed.connect(func():
			if not allowed_h:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				_on_toast("Restricted: %s!" % ("Mythic Heroes only accept Cast & Restoration aid" if umode_h == "mythic_hero" else "Unique Relic Weapons cannot be upgraded"), Color("#f87171"))
				return
			_clear_modal()
			if run_ref != null:
				run_ref.apply_hobbit_offer(captured_offer)
		)
		cv.add_child(btn)
	UITheme.focus_first_button(cards)


# ==============================================================================
# 3. ACT-SCALED MERRY & PIPPIN SHIRE SHOP MODAL
# ==============================================================================
func open_shop_modal(act_idx: int) -> void:
	var root := _make_modal_frame(
		"shop",
		" Merry & Pippin — Second Breakfast Supply Cart",
		"Act %d Prices (×%.2f) • “Choose wisely — we don't give discounts in Mordor!”" % [act_idx + 1, RunCatalog.SHOP_ACT_PRICE_MULTS[clampi(act_idx, 0, 3)]],
		Color("#f7a959"),
		860.0
	)
	var vitals_lbl := _make_vitals_strip()
	root.add_child(vitals_lbl)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	root.add_child(list)

	var umode_s: String = run_ref.get_upgrade_mode() if run_ref != null else "normal"
	for item in RunCatalog.SHIRE_SHOP_ITEMS:
		var allowed_s: bool = RunCatalog.is_shop_item_allowed(String(item["id"]), umode_s)
		var cost := RunCatalog.get_shop_item_cost(item, act_idx)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.11, 0.16, 0.95) if allowed_s else Color(0.05, 0.06, 0.09, 0.82), Color("#f7a959", 0.55) if allowed_s else Color("#475569", 0.5), 1, 8))
		list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(info)
		info.add_child(UITheme.make_label("%s   [%s]" % [String(item["name"]), String(item["tag"])], 14, UITheme.COL_GOLD_BRIGHT if allowed_s else Color("#94a3b8")))
		var d := UITheme.make_label(String(item["desc"]), 12, UITheme.COL_TEXT if allowed_s else Color("#64748b"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(d)

		var can_buy: bool = allowed_s and run_ref != null and int(run_ref.gold) >= cost
		var b_lbl := ("Buy — %dg" % cost) if can_buy else (("Locked (%s)" % ("Mythic" if umode_s == "mythic_hero" else "Unique")) if not allowed_s else ("Need %dg more" % [cost - (run_ref.gold if run_ref != null else 0)]))
		var buy_btn := UITheme.make_button(b_lbl, can_buy, UITheme.COL_GOLD if can_buy else Color("#64748b"))
		buy_btn.custom_minimum_size = Vector2(155.0, 38.0)
		buy_btn.modulate = Color.WHITE if can_buy else Color(0.68, 0.72, 0.80, 0.85)
		var captured_item: Dictionary = item
		buy_btn.pressed.connect(func():
			if not allowed_s:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				_on_toast("Restricted: %s!" % ("Mythic Heroes only buy Lembas & Mithril" if umode_s == "mythic_hero" else "Unique Relic Weapons cannot buy weapon upgrades"), Color("#f87171"))
				return
			if not can_buy:
				AudioManager.play_sfx("hit", 0.05, -10.0)
				_on_toast("Not enough Gold! Need %dg more." % [cost - (run_ref.gold if run_ref != null else 0)], Color("#f87171"))
				return
			if run_ref != null and run_ref.buy_shop_item(captured_item):
				open_shop_modal(act_idx) # Refresh prices, affordability & live HP/Gold!
		)
		h.add_child(buy_btn)

	var close_btn := UITheme.make_button("Leave Supply Cart", false, Color("#94a3b8"))
	close_btn.custom_minimum_size = Vector2(220.0, 38.0)
	close_btn.pressed.connect(func():
		_clear_modal()
		if run_ref != null:
			run_ref.set_run_paused(false)
	)
	var foot := CenterContainer.new()
	foot.add_child(close_btn)
	root.add_child(foot)
	UITheme.focus_first_button(root)


# ==============================================================================
# 4. PAUSE & BUILD INSPECTOR (Esc / Tab / C)
# ==============================================================================
func _on_pause_toggled(paused: bool) -> void:
	if not paused:
		if current_modal_kind == "pause":
			_clear_modal()
		return
	if current_modal_kind in ["boon", "hobbit", "shop", "summary", "power_swap"]:
		return
	open_pause_build_modal()


func open_pause_build_modal() -> void:
	if run_ref == null or not is_instance_valid(run_ref.hero):
		return
	var h: Node = run_ref.hero
	var m: Dictionary = h.mods
	var root := _make_modal_frame(
		"pause",
		" FELLOWSHIP PAUSE & BUILD INSPECTOR",
		"%s • %s • Act %d: %s — Hover any Boon to inspect details" % [String(h.hero_data["name"]), String(h.weapon_data["name"]), run_ref.act_index + 1, String(run_ref.current_biome.get("short_name", ""))],
		UITheme.COL_GOLD,
		980.0
	)
	root.add_child(_make_vitals_strip())

	# Two-Column Zero-Scroll Build Inspector (Left: Stats + Signature Special | Right: Hoverable Boon Pills + Detail Box!)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 14)
	root.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(465.0, 0.0)
	left.add_theme_constant_override("separation", 8)
	split.add_child(left)

	var crit_pct := int(round((float(h.hero_data["crit_chance"]) + float(h.weapon_data["crit_chance"]) + float(m.get("crit_chance", 0.0))) * 100.0))
	var dr_pct := int(round(minf(0.68, float(h.hero_data["armor"]) + float(m.get("damage_reduction", 0.0))) * 100.0))
	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.11, 0.18, 0.94), Color("#60a5fa", 0.55), 1, 8))
	left.add_child(stats_box)
	var aff_lbl := String(h.affinity_data.get("label", "Standard Fit"))
	var slbl := UITheme.make_label(
		"Weapon Affinity: %s\nAttack DMG: ×%.2f   |   Attack SPD: ×%.2f\nSpecial DMG: ×%.2f   |   Cast DMG: ×%.2f\nCrit Chance: %d%%   |   Damage Red: %d%%\nBoss DMG: ×%.2f   |   Move SPD: ×%.2f" % [
			aff_lbl,
			float(m.get("attack_dmg_mult", 1.0)) * float(h.affinity_data.get("dmg_mult", 1.0)),
			float(m.get("attack_speed_mult", 1.0)) * float(h.affinity_data.get("spd_mult", 1.0)),
			float(m.get("special_dmg_mult", 1.0)), float(m.get("cast_dmg_mult", 1.0)),
			crit_pct, dr_pct, float(m.get("boss_dmg_mult", 1.0)), float(m.get("move_speed_mult", 1.0))
		], 12, UITheme.COL_TEXT
	)
	stats_box.add_child(slbl)

	var sp_data := DataRegistry.get_hero_weapon_special(String(h.hero_data["id"]), String(h.weapon_data["id"]))
	var evo_key := String(m.get("special_moveset", ""))
	var wmove_key := String(m.get("weapon_moveset", ""))
	var sp_panel := PanelContainer.new()
	sp_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.11, 0.09, 0.05, 0.94), UITheme.COL_GOLD, 1, 8))
	left.add_child(sp_panel)
	var sp_v := VBoxContainer.new()
	sp_panel.add_child(sp_v)
	sp_v.add_child(UITheme.make_label("* Signature Special: %s [%s]" % [String(sp_data["name"]), String(sp_data["style_tag"])], 13, UITheme.COL_GOLD_BRIGHT))
	var pow_txt := "None equipped yet (search rooms or slay Mini-Bosses)" if h.equipped_cast_power.is_empty() else "%s (Lv.%d, %.1fs CD) — %s" % [String(h.equipped_cast_power["name"]), int(h.equipped_cast_power.get("rank", 1)), float(h.equipped_cast_power.get("cd", 12.0)), String(h.equipped_cast_power.get("summary", ""))]
	var sp_desc := UITheme.make_label(String(sp_data["desc"]) + ("\n* Special Evolution: %s" % evo_key.to_upper() if not evo_key.is_empty() else "") + ("\n[+] Weapon Moveset: %s" % wmove_key.to_upper() if not wmove_key.is_empty() else "") + ("\n[Q] Cast Power: %s" % pow_txt), 11.5, UITheme.COL_TEXT)
	sp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp_v.add_child(sp_desc)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	split.add_child(right)

	right.add_child(UITheme.make_label("Accumulated Run Blessings (%d)" % run_ref.active_boons.size(), 13, Color("#7dd3fc")))
	var hover_box := PanelContainer.new()
	hover_box.custom_minimum_size = Vector2(0.0, 96.0)
	hover_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.08, 0.14, 0.96), Color("#7dd3fc", 0.55), 1, 8))
	var hover_lbl := UITheme.make_label("Hover any Boon pill above to inspect its full rarity, rank, and effect.", 12, UITheme.COL_MUTED)
	hover_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hover_box.add_child(hover_lbl)

	if run_ref.active_boons.is_empty():
		right.add_child(UITheme.make_label("No Valar Blessings claimed yet — clear chambers to draft powerful skills & evolutions!", 12, UITheme.COL_MUTED))
	else:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		right.add_child(flow)
		for ab in run_ref.active_boons:
			var ab_cap: Dictionary = ab
			var rcol: Color = ab.get("rarity", {}).get("color", Color("#cbd5e1"))
			var bbtn := UITheme.make_button("%s Lv.%d" % [String(ab["name"]), int(ab.get("rank", 1))], false, rcol)
			bbtn.add_theme_font_size_override("font_size", 11.5)
			bbtn.mouse_entered.connect(func():
				hover_lbl.text = "[%s] %s  (Lv.%d / %d)\n%s" % [
					String(ab_cap.get("rarity", {}).get("name", "Common")).to_upper(),
					String(ab_cap["name"]), int(ab_cap.get("rank", 1)), int(ab_cap.get("max_rank", 3)),
					String(ab_cap.get("desc", ""))
				]
				hover_lbl.add_theme_color_override("font_color", rcol)
			)
			bbtn.focus_entered.connect(func():
				hover_lbl.text = "[%s] %s  (Lv.%d / %d)\n%s" % [
					String(ab_cap.get("rarity", {}).get("name", "Common")).to_upper(),
					String(ab_cap["name"]), int(ab_cap.get("rank", 1)), int(ab_cap.get("max_rank", 3)),
					String(ab_cap.get("desc", ""))
				]
				hover_lbl.add_theme_color_override("font_color", rcol)
			)
			flow.add_child(bbtn)
		var first_ab: Dictionary = run_ref.active_boons[0]
		hover_lbl.text = "[%s] %s  (Lv.%d / %d)\n%s" % [
			String(first_ab.get("rarity", {}).get("name", "Common")).to_upper(),
			String(first_ab["name"]), int(first_ab.get("rank", 1)), int(first_ab.get("max_rank", 3)),
			String(first_ab.get("desc", ""))
		]
		hover_lbl.add_theme_color_override("font_color", first_ab.get("rarity", {}).get("color", Color("#fde047")))
	right.add_child(hover_box)

	if not run_ref.hobbit_blessings.is_empty() or not run_ref.shop_purchases.is_empty():
		var extras := "+ Hobbit Aid: %s   |   Cart Supplies: %s" % [
			", ".join(run_ref.hobbit_blessings) if not run_ref.hobbit_blessings.is_empty() else "None",
			", ".join(run_ref.shop_purchases) if not run_ref.shop_purchases.is_empty() else "None",
		]
		var elbl := UITheme.make_label(extras, 11.5, Color("#86efac"))
		elbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(elbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	root.add_child(btns)

	var resume_btn := UITheme.make_button("> Resume Run", true, Color("#4ade80"))
	resume_btn.custom_minimum_size = Vector2(200.0, 40.0)
	resume_btn.pressed.connect(func():
		_clear_modal()
		if run_ref != null:
			run_ref.set_run_paused(false)
	)
	btns.add_child(resume_btn)

	var retreat_btn := UITheme.make_button(" Retreat to Rivendell (Keep Mithril)", false, Color("#f87171"))
	retreat_btn.custom_minimum_size = Vector2(290.0, 40.0)
	retreat_btn.pressed.connect(func():
		if run_ref != null:
			run_ref.retreat_to_rivendell()
	)
	btns.add_child(retreat_btn)
	resume_btn.call_deferred("grab_focus")


# ==============================================================================
# 5. RUN VICTORY / DEFEAT SUMMARY MODAL
# ==============================================================================
func open_summary_modal(summary: Dictionary) -> void:
	var win := bool(summary.get("victory", false))
	var accent := Color("#fbbf24") if win else Color("#f87171")
	var root := _make_modal_frame(
		"summary",
		"[K] VICTORY — MIDDLE-EARTH IS SAVED!" if win else "[+] THE FELLOWSHIP FALLS — RETURN TO RIVENDELL",
		String(summary.get("reason", "")),
		accent,
		760.0
	)

	var stats_lbl := UITheme.make_label(
		"Realm Reached: Act %d (%s)   •   Chambers Cleared: %d   •   Foes Vanquished: %d\nM: Mithril Banked This Run: +%d   •   Total Chronicle Mithril: %d" % [
			int(summary.get("act_reached", 1)), String(summary.get("biome_name", "")),
			int(summary.get("chambers_cleared", 0)), int(summary.get("kills", 0)),
			int(summary.get("mithril_earned", 0)), int(summary.get("total_mithril", 0)),
		], 14, UITheme.COL_TEXT
	)
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(stats_lbl)

	var unlocks: Array = summary.get("new_unlocks", [])
	if not unlocks.is_empty():
		var up := PanelContainer.new()
		up.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.08, 0.14, 0.09, 0.94), Color("#4ade80"), 1, 8))
		root.add_child(up)
		var uv := VBoxContainer.new()
		up.add_child(uv)
		uv.add_child(UITheme.make_label("* NEW CHRONICLE UNLOCKS *", 14, Color("#86efac")))
		for u in unlocks:
			uv.add_child(UITheme.make_label("* %s" % String(u), 13, UITheme.COL_GOLD_BRIGHT))

	if bool(summary.get("mirror_tip", false)):
		var tip := UITheme.make_label("TIP: TIP: Visit the shimmering Mirror of Galadriel in Rivendell to spend your Mithril on permanent Hero Upgrades!", 13, UITheme.COL_MITHRIL)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		root.add_child(tip)

	var ret_btn := UITheme.make_button(" Return to Rivendell Courtyard", true, UITheme.COL_GOLD)
	ret_btn.custom_minimum_size = Vector2(300.0, 46.0)
	ret_btn.pressed.connect(func():
		_clear_modal()
		GameEvents.return_to_hub_requested.emit()
	)
	var foot := CenterContainer.new()
	foot.add_child(ret_btn)
	ret_btn.call_deferred("grab_focus")
	root.add_child(foot)
