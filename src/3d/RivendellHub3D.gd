extends Node3D
## 2.5D (HD-2D) Rivendell Courtyard Hub — Normal-mapped painted flagstones in 3D,
## warm golden DirectionalLight3D shadows, swaying golden 3D Mallorn trees, flickering iron braziers,
## all 6 Sculpted 3D Shrines (with spinning 3D One Ring & glowing Mirror basin),
## wobbling 3D Training Dummy, and articulated 3D Hero!

const Props := preload("res://src/3d/MedievalProps3D.gd")
const HeroScript := preload("res://src/3d/Hero3D.gd")
const VFXScript := preload("res://src/3d/CombatVFX3D.gd")
const DummyScript := preload("res://src/3d/TrainingDummy3D.gd")

const COURTYARD_HALF := Vector2(18.5, 13.0)

var hero: CharacterBody3D
var vfx: Node3D
var proj_manager: Node3D # Alias to vfx for clean compatibility
var training_dummy: StaticBody3D
var camera: Camera3D

var stations: Array[Dictionary] = []
var nearest_station: Dictionary = {}
var braziers: Array[Node3D] = []
var trees: Array[Node3D] = []
var spinners: Array[Node3D] = []
var onboarding_target_id: String = ""
var _time: float = 0.0


func _ready() -> void:
	_build_environment_and_floor()
	_build_courtyard_boundaries()
	_build_trees_and_braziers()
	_build_stations()

	vfx = VFXScript.new()
	vfx.arena_half = COURTYARD_HALF
	add_child(vfx)
	proj_manager = vfx

	training_dummy = DummyScript.new()
	training_dummy.position = Vector3(6.2, 0.0, 0.8)
	training_dummy.vfx = vfx
	add_child(training_dummy)

	camera = Camera3D.new()
	camera.fov = 38.0
	camera.position = Vector3(0.0, 17.5, 19.5)
	camera.rotation_degrees = Vector3(-44.0, 0.0, 0.0)
	add_child(camera)
	camera.make_current()

	hero = HeroScript.new()
	hero.is_hub_mode = true
	hero.position = Vector3(0.0, 0.0, 2.2)
	hero.vfx = vfx
	hero.camera_ref = camera
	hero.enemies_provider = Callable(self, "_get_hub_targets")
	add_child(hero)

	vfx.hero_ref = hero
	vfx.enemies_provider = Callable(self, "_get_hub_targets")

	GameEvents.loadout_changed.connect(_on_loadout_changed)
	refresh_onboarding_target()


func _get_hub_targets() -> Array:
	return [training_dummy] if is_instance_valid(training_dummy) else []


func _build_environment_and_floor() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#090f1d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#4e6688")
	env.ambient_light_energy = 0.46
	env.fog_enabled = true
	env.fog_light_color = Color("#0f192b")
	env.fog_density = 0.008
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffdca8")
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	add_child(sun)

	# Tiled Painted Rivendell Stone Flagstone Floor with real Normal Map!
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(COURTYARD_HALF.x * 2.0 + 4.0, COURTYARD_HALF.y * 2.0 + 4.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#6a7a8c")
	if ResourceLoader.exists("res://assets/sprites/tiles/rivendell_floor.png"):
		floor_mat.albedo_texture = load("res://assets/sprites/tiles/rivendell_floor.png")
	if ResourceLoader.exists("res://assets/sprites/tiles/rivendell_floor_n.png"):
		floor_mat.normal_enabled = true
		floor_mat.normal_texture = load("res://assets/sprites/tiles/rivendell_floor_n.png")
		floor_mat.normal_scale = 0.9
	floor_mat.uv1_scale = Vector3(11.0, 8.0, 1.0)
	floor_mat.roughness = 0.68
	floor_mat.metallic = 0.12
	Props.add_mesh(self, floor_mesh, floor_mat, Vector3.ZERO, Vector3.ZERO, false)

	# Central Golden Rivendell Courtyard Sun-Star Medallion
	var med := TorusMesh.new()
	med.inner_radius = 4.2
	med.outer_radius = 4.45
	Props.add_mesh(self, med, Props.mat(Color("#d4af37"), 0.35, 0.75, Color("#fbbf24"), 0.25), Vector3(0.0, 0.02, 0.5), Vector3.ZERO, false)


func _build_courtyard_boundaries() -> void:
	var hw := COURTYARD_HALF.x
	var hh := COURTYARD_HALF.y
	var m_wall := Props.mat(Color("#475569"), 0.68, 0.15)
	var m_trim := Props.mat(Color("#cbd5e1"), 0.45, 0.2)

	for spec in [
		[Vector3(0.0, 0.75, -hh - 0.6), Vector3(hw * 2.0 + 2.0, 1.5, 1.2)],
		[Vector3(0.0, 0.75, hh + 0.6), Vector3(hw * 2.0 + 2.0, 1.5, 1.2)],
		[Vector3(-hw - 0.6, 0.75, 0.0), Vector3(1.2, 1.5, hh * 2.0 + 2.0)],
		[Vector3(hw + 0.6, 0.75, 0.0), Vector3(1.2, 1.5, hh * 2.0 + 2.0)],
	]:
		var sb := StaticBody3D.new()
		sb.position = spec[0]
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[1]
		col.shape = box
		sb.add_child(col)
		add_child(sb)
		Props.add_mesh(self, Props.box(spec[1]), m_wall, spec[0])
		Props.add_mesh(self, Props.box(Vector3((spec[1] as Vector3).x + 0.1, 0.22, (spec[1] as Vector3).z + 0.1)), m_trim, (spec[0] as Vector3) + Vector3(0.0, 0.8, 0.0))


func _build_trees_and_braziers() -> void:
	var tree_pts: Array[Vector3] = [
		Vector3(-15.5, 0.0, -9.5), Vector3(15.5, 0.0, -9.5),
		Vector3(-16.0, 0.0, 0.5), Vector3(16.0, 0.0, 0.5),
		Vector3(-14.5, 0.0, 10.2), Vector3(14.5, 0.0, 10.2),
	]
	for i in range(tree_pts.size()):
		var t := Props.build_mallorn_tree(i)
		t.position = tree_pts[i]
		add_child(t)
		trees.append(t)

	var braz_pts: Array[Vector3] = [
		Vector3(-4.6, 0.0, -9.2), Vector3(4.6, 0.0, -9.2),
		Vector3(-12.8, 0.0, -3.5), Vector3(12.8, 0.0, -3.5),
		Vector3(-11.8, 0.0, 7.6), Vector3(11.8, 0.0, 7.6),
	]
	for bp in braz_pts:
		var b := Props.build_brazier(Color("#ffaa44"), 15.0, 2.2)
		b.position = bp
		add_child(b)
		braziers.append(b)


func _build_stations() -> void:
	stations = [
		{"id": "heroes", "label": "Fellowship Council", "action": "Choose Your Hero", "pos": Vector3(-10.2, 0.0, -1.2), "color": Color("#fde047"), "icon": "[+]"},
		{"id": "weapons", "label": "Armory of Rivendell", "action": "Choose Your Weapon (14 Arms)", "pos": Vector3(10.2, 0.0, -1.2), "color": Color("#86efac"), "icon": "/"},
		{"id": "mirror", "label": "Mirror of Galadriel", "action": "Permanent Hero Skills", "pos": Vector3(-7.8, 0.0, 6.8), "color": Color("#7dd3fc"), "icon": "*"},
		{"id": "one_ring", "label": "Pedestal of the One Ring", "action": "Inspect The Ruling Ring", "pos": Vector3(7.8, 0.0, 6.8), "color": Color("#fbbf24"), "icon": "(O)"},
		{"id": "codex", "label": "Elrond's Chronicle", "action": "Bestiary & Story Lore", "pos": Vector3(0.0, 0.0, 8.2), "color": Color("#f472b6"), "icon": ""},
		{"id": "embark", "label": "Gates of Rivendell", "action": "Embark Into Middle-earth", "pos": Vector3(0.0, 0.0, -9.6), "color": Color("#f97316"), "icon": "->"},
	]

	for st in stations:
		var shrine := Props.build_rivendell_shrine(String(st["id"]), st["color"])
		shrine.position = st["pos"]
		add_child(shrine)
		st["node"] = shrine

		var sp := shrine.get_node_or_null("Spinner")
		if sp != null:
			spinners.append(sp)

		var lbl := Label3D.new()
		lbl.text = String(st["label"])
		lbl.font_size = 28
		lbl.pixel_size = 0.015
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = st["color"]
		lbl.outline_modulate = Color("#07090f")
		lbl.outline_size = 8
		lbl.position = Vector3(0.0, 4.9 if String(st["id"]) == "embark" else 3.25, 0.0)
		shrine.add_child(lbl)


func refresh_onboarding_target() -> void:
	var ob: Dictionary = SaveManager.current_save.get("onboarding", {})
	if ob.get("completed", false):
		onboarding_target_id = ""
	elif not ob.get("picked_hero", false):
		onboarding_target_id = "heroes"
	elif not ob.get("picked_weapon", false):
		onboarding_target_id = "weapons"
	else:
		onboarding_target_id = "embark"


func _on_loadout_changed(hero_id: String, weapon_id: String) -> void:
	if is_instance_valid(hero):
		hero.apply_loadout(hero_id, weapon_id)
	refresh_onboarding_target()


func _process(delta: float) -> void:
	_time += delta

	# Animate spinning relics (One Ring, Council Crossed Swords, Mirror water shimmer)
	for sp in spinners:
		if is_instance_valid(sp):
			sp.rotation.y += delta * 1.45

	# Gentle Mallorn tree wind sway
	for i in range(trees.size()):
		if is_instance_valid(trees[i]):
			trees[i].rotation.z = sin(_time * 1.3 + float(i) * 1.1) * 0.032

	# Flickering Medieval Braziers
	for i in range(braziers.size()):
		var b := braziers[i]
		if is_instance_valid(b):
			var fl: OmniLight3D = b.get_node_or_null("FlameLight")
			if fl != null:
				fl.light_energy = 2.0 + sin(_time * 9.5 + float(i) * 1.7) * 0.35

	# Smooth 2.5D Isometric Camera Follow + Trauma Shake!
	if is_instance_valid(hero) and is_instance_valid(camera):
		var shake: Vector3 = vfx.consume_camera_shake_offset(delta) if vfx != null else Vector3.ZERO
		var want_pos: Vector3 = Vector3(
			clampf(hero.global_position.x * 0.65, -7.5, 7.5),
			16.8,
			clampf(hero.global_position.z * 0.72 + 16.5, 8.5, 24.5)
		) + shake
		camera.position = camera.position.lerp(want_pos, clampf(delta * 7.5, 0.0, 1.0))

		# Find nearest station
		nearest_station = {}
		var best_d := 4.0
		for st in stations:
			var sp_pos: Vector3 = st["pos"]
			var d := Vector2(hero.global_position.x - sp_pos.x, hero.global_position.z - sp_pos.z).length()
			if d < best_d:
				best_d = d
				nearest_station = st

		if Input.is_action_just_pressed("interact") and not nearest_station.is_empty() and not hero.input_locked:
			GameEvents.station_requested.emit(String(nearest_station["id"]))
