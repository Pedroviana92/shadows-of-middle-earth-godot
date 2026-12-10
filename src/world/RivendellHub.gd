extends Node2D
## Children-of-Morta × Hades 2D Rivendell Courtyard Hub!
## Features handcrafted LPC medieval castle flagstones & gothic perimeter stone arches,
## moody twilight CanvasModulate + warm flickering PointLight2D standing braziers,
## golden autumn pixel-art Mallorn trees, sculpted 2D pixel shrines, wobbling Training Dummy,
## and crisp 64x64 multi-directional AnimatedSprite2D Tolkien Heroes!

const LPC := preload("res://src/world/LPCSpriteHelper.gd")
const COURTYARD_HALF := Vector2(680.0, 430.0)

var hero: CharacterBody2D
var vfx_layer: Node2D
var proj_manager: Node2D
var training_dummy: StaticBody2D
var camera: Camera2D
var shake_strength: float = 0.0
var hit_stop_timer: float = 0.0
var _hitstop_frozen: bool = false

var stations: Array[Dictionary] = []
var nearest_station: Dictionary = {}
var braziers: Array[PointLight2D] = []
var trees: Array[Node2D] = []
var beacon_phase: float = 0.0
var onboarding_target_id: String = ""


func _ready() -> void:
	y_sort_enabled = true
	_build_lighting_and_floor()
	_build_courtyard_boundaries()
	_build_mallorn_trees_and_braziers()
	_build_stations()

	vfx_layer = load("res://src/vfx/SpecialVFXLayer.gd").new()
	add_child(vfx_layer)

	training_dummy = load("res://src/world/TrainingDummy.gd").new()
	training_dummy.position = Vector2(235, 95)
	training_dummy.vfx_layer = vfx_layer
	add_child(training_dummy)

	proj_manager = load("res://src/vfx/ProjectileManager.gd").new()
	proj_manager.vfx_layer = vfx_layer
	proj_manager.arena_bounds = Rect2(-COURTYARD_HALF, COURTYARD_HALF * 2.0)
	proj_manager.enemies_provider = func(): return [training_dummy]
	add_child(proj_manager)

	hero = load("res://src/entities/hero/HeroController.gd").new()
	hero.position = Vector2(0, 118)
	hero.is_hub_mode = true
	hero.vfx_layer = vfx_layer
	hero.proj_manager = proj_manager
	hero.enemies_provider = func(): return [training_dummy]
	hero.camera_shake_cb = Callable(self, "add_camera_shake")
	add_child(hero)
	proj_manager.hero_ref = hero

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.zoom = Vector2(1.04, 1.04)
	camera.limit_left = -int(COURTYARD_HALF.x) - 180
	camera.limit_right = int(COURTYARD_HALF.x) + 180
	camera.limit_top = -int(COURTYARD_HALF.y) - 140
	camera.limit_bottom = int(COURTYARD_HALF.y) + 140
	hero.add_child(camera)

	GameEvents.loadout_changed.connect(_on_loadout_changed)
	if not GameEvents.hitstop_requested.is_connected(_on_hitstop_requested):
		GameEvents.hitstop_requested.connect(_on_hitstop_requested)
	refresh_onboarding_target()


func _exit_tree() -> void:
	if GameEvents.hitstop_requested.is_connected(_on_hitstop_requested):
		GameEvents.hitstop_requested.disconnect(_on_hitstop_requested)


func _on_hitstop_requested(duration: float, shake: float = 0.0, _priority: bool = false) -> void:
	if shake > 0.0:
		add_camera_shake(shake * 0.75)
	hit_stop_timer = maxf(hit_stop_timer, clampf(duration, 0.018, 0.075))
	if not _hitstop_frozen:
		_hitstop_frozen = true
		if is_instance_valid(hero):
			hero.set_physics_process(false)
		if is_instance_valid(proj_manager):
			proj_manager.set_physics_process(false)


func _build_lighting_and_floor() -> void:
	# Moody Children-of-Morta twilight ambient so golden torches & shrines carve warm pools of light!
	var ambient := CanvasModulate.new()
	ambient.color = Color("#8f9fb8")
	add_child(ambient)

	var floor_root := Node2D.new()
	floor_root.z_index = -30
	add_child(floor_root)

	# Deep dark slate exterior backdrop
	var bg := ColorRect.new()
	bg.color = Color("#0c111c")
	bg.position = Vector2(-1200, -850)
	bg.size = Vector2(2400, 1700)
	floor_root.add_child(bg)

	# Handcrafted LPC Medieval Castle Ornate Diamond Flagstones + Mossy Cobblestone border!
	var center_tile := LPC.get_tile_atlas("castlefloors.png", Rect2(48, 48, 64, 64))
	var cobble_tile := LPC.get_tile_atlas("castlefloors.png", Rect2(160, 192, 64, 64))
	var tile_sz := 128.0
	for gx in range(-6, 6):
		for gy in range(-4, 4):
			var sp := Sprite2D.new()
			var is_inner := absi(gx) <= 3 and absi(gy) <= 2
			sp.texture = center_tile if is_inner else cobble_tile
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2(2.0, 2.0)
			sp.position = Vector2(float(gx) * tile_sz + 64.0, float(gy) * tile_sz + 64.0)
			sp.modulate = Color("#c8d6e0") if is_inner else Color("#9eb2bd")
			floor_root.add_child(sp)

	# Carved Gothic Elven Stone North Wall running behind the courtyard!
	var wall_atlas := LPC.get_tile_atlas("castlewalls.png", Rect2(32, 208, 64, 96))
	var pillar_atlas := LPC.get_tile_atlas("castlewalls.png", Rect2(0, 16, 32, 160))
	for wx in range(-7, 8):
		if absi(wx) <= 1:
			continue # Leave grand opening for Gates of Rivendell!
		var wsp := Sprite2D.new()
		wsp.texture = wall_atlas
		wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wsp.scale = Vector2(2.0, 1.55)
		wsp.position = Vector2(float(wx) * 108.0, -COURTYARD_HALF.y - 12.0)
		wsp.modulate = Color("#9fb6ad")
		floor_root.add_child(wsp)
	for px in [-520.0, -240.0, 240.0, 520.0]:
		var psp := Sprite2D.new()
		psp.texture = pillar_atlas
		psp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		psp.scale = Vector2(1.7, 1.3)
		psp.position = Vector2(px, -COURTYARD_HALF.y - 24.0)
		psp.modulate = Color("#b5ccc3")
		floor_root.add_child(psp)

	# Floating golden autumn Mallorn leaves GPUParticles2D
	var leaves := GPUParticles2D.new()
	leaves.z_index = 45
	leaves.amount = 42
	leaves.lifetime = 6.5
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(680.0, 420.0, 0.0)
	pmat.direction = Vector3(0.4, 0.8, 0.0)
	pmat.spread = 35.0
	pmat.initial_velocity_min = 14.0
	pmat.initial_velocity_max = 32.0
	pmat.gravity = Vector3(4.0, 8.0, 0.0)
	pmat.scale_min = 2.5
	pmat.scale_max = 5.5
	pmat.color = Color("#fde047", 0.78)
	leaves.process_material = pmat
	add_child(leaves)


func _build_courtyard_boundaries() -> void:
	var wall_body := StaticBody2D.new()
	wall_body.collision_layer = 1
	add_child(wall_body)
	var rects: Array[Rect2] = [
		Rect2(-COURTYARD_HALF.x - 40, -COURTYARD_HALF.y - 40, COURTYARD_HALF.x * 2 + 80, 40),
		Rect2(-COURTYARD_HALF.x - 40, COURTYARD_HALF.y, COURTYARD_HALF.x * 2 + 80, 40),
		Rect2(-COURTYARD_HALF.x - 40, -COURTYARD_HALF.y, 40, COURTYARD_HALF.y * 2),
		Rect2(COURTYARD_HALF.x, -COURTYARD_HALF.y, 40, COURTYARD_HALF.y * 2),
	]
	for r in rects:
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = r.size
		cs.shape = shape
		cs.position = r.get_center()
		wall_body.add_child(cs)


func _build_mallorn_trees_and_braziers() -> void:
	var sway_shader: Shader = load("res://assets/shaders/mallorn_sway.gdshader") if ResourceLoader.exists("res://assets/shaders/mallorn_sway.gdshader") else null
	var tree_positions: Array[Vector2] = [
		Vector2(-585, -245), Vector2(585, -245),
		Vector2(-605, 145), Vector2(605, 145),
		Vector2(-285, -350), Vector2(285, -350),
	]
	for idx in range(tree_positions.size()):
		var holder := Node2D.new()
		holder.position = tree_positions[idx]
		add_child(holder)

		# Pixel-art silver-bark trunk + golden autumn Mallorn canopy!
		var trunk := LPC.make_pixel_sprite("trunk.png", Rect2(0, 0, 64, 96), Vector2(1.75, 1.75), Color("#c2ccd4"))
		trunk.position = Vector2(0, -34)
		holder.add_child(trunk)

		var canopy := LPC.make_pixel_sprite("treetop.png", Rect2(0 if idx % 2 == 0 else 96, 0, 96, 96), Vector2(1.85, 1.85), Color("#ffcb47"))
		canopy.position = Vector2(0, -108)
		if sway_shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = sway_shader
			sm.set_shader_parameter("phase_offset", float(idx) * 1.4)
			canopy.material = sm
		holder.add_child(canopy)
		trees.append(holder)

	var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png")
	var brazier_pts: Array[Vector2] = [
		Vector2(-155, -300), Vector2(155, -300),
		Vector2(-465, -110), Vector2(465, -110),
		Vector2(-425, 250), Vector2(425, 250),
	]
	for pt in brazier_pts:
		var holder := Node2D.new()
		holder.position = pt
		add_child(holder)

		var br_sp := LPC.make_pixel_sprite("castle_lightsources.png", Rect2(118, 10, 20, 96), Vector2(1.65, 1.45), Color.WHITE)
		br_sp.position = Vector2(0, -52)
		holder.add_child(br_sp)

		var pl := PointLight2D.new()
		pl.texture = light_tex
		pl.color = Color("#ffae42")
		pl.energy = 1.65
		pl.texture_scale = 2.9
		pl.position = Vector2(0, -96)
		holder.add_child(pl)
		braziers.append(pl)


func _build_stations() -> void:
	stations = [
		{"id": "heroes", "label": "Fellowship Council", "action": "Choose Your Hero", "pos": Vector2(-365, -25), "color": Color("#fde047"), "icon": "[+]"},
		{"id": "weapons", "label": "Armory of Rivendell", "action": "Choose Your Weapon (14 Arms + 6 Relics)", "pos": Vector2(365, -25), "color": Color("#86efac"), "icon": "/"},
		{"id": "mirror", "label": "Mirror of Galadriel", "action": "Permanent Hero Skills", "pos": Vector2(-285, 240), "color": Color("#7dd3fc"), "icon": "*"},
		{"id": "one_ring", "label": "Pedestal of the One Ring", "action": "Inspect The Ruling Ring", "pos": Vector2(285, 240), "color": Color("#fbbf24"), "icon": "(O)"},
		{"id": "codex", "label": "Elrond's Chronicle", "action": "Bestiary & Story Lore", "pos": Vector2(0, 290), "color": Color("#f472b6"), "icon": ""},
		{"id": "achievements", "label": "Shrine of Completion", "action": "100% Elvish Runestones", "pos": Vector2(-365, -245), "color": Color("#c084fc"), "icon": "*"},
		{"id": "embark", "label": "Gates of Rivendell", "action": "Embark Into Middle-earth", "pos": Vector2(0, -325), "color": Color("#f97316"), "icon": "->"},
	]

	var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png")
	var visual_script: GDScript = load("res://src/world/RivendellStationVisual.gd")
	for st in stations:
		var holder := Node2D.new()
		holder.position = st["pos"]
		add_child(holder)
		st["node"] = holder

		var vis: Node2D = visual_script.new()
		vis.setup(String(st["id"]), st["color"])
		holder.add_child(vis)

		if st["id"] == "mirror":
			var pool := ColorRect.new()
			pool.size = Vector2(96, 62)
			pool.position = Vector2(-48, -27)
			var mat := ShaderMaterial.new()
			mat.shader = load("res://assets/shaders/mirror_water.gdshader")
			pool.material = mat
			holder.add_child(pool)

		var pl := PointLight2D.new()
		pl.texture = light_tex
		pl.color = st["color"]
		pl.energy = 1.55
		pl.texture_scale = 2.6
		holder.add_child(pl)

		var lbl := Label.new()
		lbl.text = "%s %s" % [st["icon"], st["label"]]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-120, -118 if st["id"] == "embark" else -92)
		lbl.custom_minimum_size = Vector2(240, 22)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", st["color"])
		lbl.add_theme_color_override("font_outline_color", Color("#07090f"))
		lbl.add_theme_constant_override("outline_size", 5)
		holder.add_child(lbl)


func refresh_onboarding_target() -> void:
	var ob: Dictionary = SaveManager.current_save.get("onboarding", {})
	var runs := int(SaveManager.current_save.get("stats", {}).get("runs_attempted", 0))
	if not ob.get("completed", false):
		if not ob.get("picked_hero", false):
			onboarding_target_id = "heroes"
		elif not ob.get("picked_weapon", false):
			onboarding_target_id = "weapons"
		else:
			onboarding_target_id = "embark"
	elif runs >= 1 and not ob.get("mirror_guided", false):
		onboarding_target_id = "mirror"
	else:
		onboarding_target_id = ""


func add_camera_shake(amount: float) -> void:
	shake_strength = maxf(shake_strength, amount)


func _on_loadout_changed(hero_id: String, weapon_id: String) -> void:
	if hero != null:
		hero.apply_loadout(hero_id, weapon_id)
	refresh_onboarding_target()


func _process(delta: float) -> void:
	if hit_stop_timer > 0.0:
		hit_stop_timer = maxf(0.0, hit_stop_timer - delta)
		if shake_strength > 0.1 and camera != null:
			camera.offset = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
		if hit_stop_timer <= 0.0 and _hitstop_frozen:
			_hitstop_frozen = false
			if is_instance_valid(hero):
				hero.set_physics_process(true)
			if is_instance_valid(proj_manager):
				proj_manager.set_physics_process(true)
		return
	elif _hitstop_frozen:
		_hitstop_frozen = false
		if is_instance_valid(hero):
			hero.set_physics_process(true)
		if is_instance_valid(proj_manager):
			proj_manager.set_physics_process(true)

	beacon_phase += delta * 4.5

	var t := Time.get_ticks_msec() * 0.006
	for i in range(braziers.size()):
		braziers[i].energy = 1.48 + sin(t + float(i) * 1.7) * 0.24

	if shake_strength > 0.1 and camera != null:
		camera.offset = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
		shake_strength = lerpf(shake_strength, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	elif camera != null:
		camera.offset = Vector2.ZERO

	nearest_station = {}
	var best_dist := 118.0
	for st in stations:
		var d: float = hero.global_position.distance_to(st["pos"])
		if d < best_dist:
			best_dist = d
			nearest_station = st

	if not nearest_station.is_empty() and not hero.input_locked and hero.post_modal_lock_timer <= 0.0 and Input.is_action_just_pressed("interact"):
		GameEvents.station_requested.emit(nearest_station["id"])

	queue_redraw()


func _draw() -> void:
	# Subtle golden Rivendell courtyard center sun-star rune circle
	draw_arc(Vector2(0, 75), 118.0, 0.0, TAU, 48, Color("#d4af37", 0.34), 3.0, true)
	draw_arc(Vector2(0, 75), 104.0, 0.0, TAU, 48, Color("#fde047", 0.16), 1.5, true)

	for st in stations:
		var pos: Vector2 = st["pos"]
		var col: Color = st["color"]
		var is_near: bool = (not nearest_station.is_empty() and String(nearest_station["id"]) == String(st["id"]))
		var is_target: bool = (onboarding_target_id == String(st["id"]))

		if is_target:
			var pulse := 1.0 + sin(beacon_phase) * 0.16
			draw_arc(pos, 64.0 * pulse, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.88), 3.5, true)
			draw_arc(pos, 78.0 * pulse, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.42), 2.0, true)

		if is_near:
			draw_arc(pos, 58.0, 0.0, TAU, 32, Color.WHITE, 2.5, true)
