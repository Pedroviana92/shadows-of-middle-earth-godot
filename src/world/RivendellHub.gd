extends Node2D
## Rivendell Playable Courtyard Hub — Normal-mapped painted flagstones, flickering 2D PointLight2D braziers,
## swaying painted Mallorn trees, shimmering Mirror of Galadriel water shader, Orc Training Dummy,
## and all 6 Interactive Fellowship Stations!

const COURTYARD_HALF := Vector2(680.0, 430.0)

var hero: CharacterBody2D
var vfx_layer: Node2D
var proj_manager: Node2D
var training_dummy: StaticBody2D
var camera: Camera2D
var shake_strength: float = 0.0

var stations: Array[Dictionary] = []
var nearest_station: Dictionary = {}
var braziers: Array[PointLight2D] = []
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
	camera.limit_left = -int(COURTYARD_HALF.x) - 180
	camera.limit_right = int(COURTYARD_HALF.x) + 180
	camera.limit_top = -int(COURTYARD_HALF.y) - 140
	camera.limit_bottom = int(COURTYARD_HALF.y) + 140
	hero.add_child(camera)

	GameEvents.loadout_changed.connect(_on_loadout_changed)
	refresh_onboarding_target()


func _build_lighting_and_floor() -> void:
	# Warm twilight Rivendell ambient so normal-mapped flagstones, painted heroes & shrines look vivid and clear!
	var ambient := CanvasModulate.new()
	ambient.color = Color("#bccde0")
	add_child(ambient)

	# Painted Normal-Mapped Rivendell Flagstone Courtyard Floor (repeating 512x512 tiles)
	var floor_root := Node2D.new()
	floor_root.z_index = -30
	add_child(floor_root)

	var floor_tex := DataRegistry.make_lit_canvas_texture(
		"res://assets/sprites/tiles/rivendell_floor.png",
		"res://assets/sprites/tiles/rivendell_floor_n.png"
	)
	for gx in range(-2, 3):
		for gy in range(-1, 2):
			var tile := Sprite2D.new()
			tile.texture = floor_tex
			tile.position = Vector2(gx * 340.0, gy * 340.0)
			tile.scale = Vector2(0.67, 0.67)
			tile.modulate = Color("#c8d6e5")
			floor_root.add_child(tile)

	# Floating golden autumn Mallorn leaves GPUParticles2D
	var leaves := GPUParticles2D.new()
	leaves.z_index = 45
	leaves.amount = 38
	leaves.lifetime = 6.5
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(680.0, 420.0, 0.0)
	pmat.direction = Vector3(0.4, 0.8, 0.0)
	pmat.spread = 35.0
	pmat.initial_velocity_min = 12.0
	pmat.initial_velocity_max = 28.0
	pmat.gravity = Vector3(4.0, 8.0, 0.0)
	pmat.scale_min = 2.5
	pmat.scale_max = 5.0
	pmat.color = Color("#fde047", 0.72)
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
	var tree_tex := DataRegistry.make_lit_canvas_texture(
		"res://assets/sprites/props/mallorn_tree.png",
		"res://assets/sprites/props/mallorn_tree_n.png"
	)
	var sway_shader: Shader = load("res://assets/shaders/mallorn_sway.gdshader")
	var tree_positions: Array[Vector2] = [
		Vector2(-575, -245), Vector2(575, -245),
		Vector2(-600, 145), Vector2(600, 145),
		Vector2(-240, -355), Vector2(240, -355),
	]
	for idx in range(tree_positions.size()):
		var t_sp := Sprite2D.new()
		t_sp.texture = tree_tex
		t_sp.position = tree_positions[idx] + Vector2(0, -76)
		t_sp.scale = Vector2(0.56, 0.56)
		var sm := ShaderMaterial.new()
		sm.shader = sway_shader
		sm.set_shader_parameter("phase_offset", float(idx) * 1.4)
		t_sp.material = sm
		add_child(t_sp)

	var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png")
	var brazier_pts: Array[Vector2] = [
		Vector2(-155, -310), Vector2(155, -310),
		Vector2(-460, -110), Vector2(460, -110),
		Vector2(-415, 250), Vector2(415, 250),
	]
	for pt in brazier_pts:
		var pl := PointLight2D.new()
		pl.texture = light_tex
		pl.color = Color("#ffae42")
		pl.energy = 1.45
		pl.texture_scale = 2.6
		pl.position = pt
		add_child(pl)
		braziers.append(pl)


func _build_stations() -> void:
	stations = [
		{"id": "heroes", "label": "Fellowship Council", "action": "Choose Your Hero", "pos": Vector2(-365, -25), "color": Color("#fde047"), "icon": "[+]"},
		{"id": "weapons", "label": "Armory of Rivendell", "action": "Choose Your Weapon (14 Arms)", "pos": Vector2(365, -25), "color": Color("#86efac"), "icon": "/"},
		{"id": "mirror", "label": "Mirror of Galadriel", "action": "Permanent Hero Skills", "pos": Vector2(-285, 240), "color": Color("#7dd3fc"), "icon": "*"},
		{"id": "one_ring", "label": "Pedestal of the One Ring", "action": "Inspect The Ruling Ring", "pos": Vector2(285, 240), "color": Color("#fbbf24"), "icon": "(O)"},
		{"id": "codex", "label": "Elrond's Chronicle", "action": "Bestiary & Story Lore", "pos": Vector2(0, 290), "color": Color("#f472b6"), "icon": ""},
		{"id": "embark", "label": "Gates of Rivendell", "action": "Embark Into Middle-earth", "pos": Vector2(0, -325), "color": Color("#f97316"), "icon": "->"},
	]

	var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png")
	var visual_script: GDScript = load("res://src/world/RivendellStationVisual.gd")
	for st in stations:
		var holder := Node2D.new()
		holder.position = st["pos"]
		add_child(holder)
		st["node"] = holder

		# Sculpted Architectural Shrine Visual (Council Pavilion, Armory Rack, Mirror Fountain, One Ring Plinth, Elrond Lectern, Northern Gates!)
		var vis: Node2D = visual_script.new()
		vis.setup(String(st["id"]), st["color"])
		holder.add_child(vis)

		# Shimmering Mirror of Galadriel Water Basin Shader nestled cleanly inside the stone fountain rim!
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
		pl.energy = 1.35
		pl.texture_scale = 2.2
		holder.add_child(pl)

		var lbl := Label.new()
		lbl.text = "%s %s" % [st["icon"], st["label"]]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-115, -108 if st["id"] == "embark" else -86)
		lbl.custom_minimum_size = Vector2(230, 22)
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
	beacon_phase += delta * 4.5

	# Flickering torchlight on braziers
	var t := Time.get_ticks_msec() * 0.006
	for i in range(braziers.size()):
		braziers[i].energy = 1.35 + sin(t + float(i) * 1.9) * 0.16 + sin(t * 2.7 + float(i)) * 0.08

	# Camera trauma shake decay
	if shake_strength > 0.05:
		camera.offset = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
		shake_strength = maxf(0.0, shake_strength - delta * 42.0)
	else:
		camera.offset = Vector2.ZERO

	# Nearest interactable station detection
	nearest_station = {}
	var best_d := 125.0
	for st in stations:
		var d := hero.global_position.distance_to(st["pos"])
		if d < best_d:
			best_d = d
			nearest_station = st

	if not hero.input_locked and Input.is_action_just_pressed("interact") and not nearest_station.is_empty():
		GameEvents.station_requested.emit(String(nearest_station["id"]))

	queue_redraw()


func _draw() -> void:
	# Ornate Golden Courtyard Parapet Border
	var border := Rect2(-COURTYARD_HALF, COURTYARD_HALF * 2.0)
	draw_rect(border, Color("#c9a14a", 0.55), false, 6.0)
	draw_rect(border.grow(-10.0), Color("#7dd3fc", 0.22), false, 2.0)

	# Glowing Ground Runes & Pulsing Onboarding Quest Beacon on Stations
	for st in stations:
		var pos: Vector2 = st["pos"]
		var col: Color = st["color"]
		var is_near: bool = (not nearest_station.is_empty() and String(nearest_station["id"]) == String(st["id"]))
		var is_guided: bool = (String(st["id"]) == onboarding_target_id)
		var pulse := 0.72 + 0.28 * sin(beacon_phase)

		draw_set_transform(pos, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, 60.0 if is_near else 48.0, Color(col.r, col.g, col.b, 0.22 if is_near else 0.12))
		draw_arc(Vector2.ZERO, 60.0 if is_near else 48.0, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.95 if is_near else 0.55), 3.6 if is_near else 2.2, true)
		if is_guided:
			var ring_r := 56.0 + fmod(beacon_phase * 14.0, 38.0)
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(0.99, 0.88, 0.28, pulse), 4.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
