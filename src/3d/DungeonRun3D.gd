extends Node3D
## Complete Playable 2.5D (HD-2D) 4-Act Dungeon Run Engine for Shadows of Middle-earth!
## Replaces all flat 2D circles/squares with sculpted 3D stone walls, columns, flickering fire braziers,
## oak oil barrels, magma crystals, iron-bound Dwarven chests, Lembas shrines, Mithril veins,
## spinning 3D coins & Mithril shards, 3D Hobbit campfires, Merry & Pippin's wooden cart,
## towering 3D glowing portal archways, and articulated 3D enemies, allies, and 4 Multi-Phase Bosses!

const RunCatalog := preload("res://src/data/RunCatalog.gd")
const Props := preload("res://src/3d/MedievalProps3D.gd")
const HeroScript := preload("res://src/3d/Hero3D.gd")
const VFXScript := preload("res://src/3d/CombatVFX3D.gd")
const EnemyScript := preload("res://src/3d/Enemy3D.gd")
const HobbitAllyScript := preload("res://src/3d/HobbitAlly3D.gd")
const BossScript := preload("res://src/3d/Boss3D.gd")

const FOG_COLS := 16
const FOG_ROWS := 12

var hero: CharacterBody3D
var vfx: Node3D
var projectile_mgr: Node3D # Compatibility alias to vfx
var camera: Camera3D
var arena_root: Node3D
var entities_root: Node3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D

# Run State
var act_index: int = 0
var chamber_in_act: int = 1
var chamber_kind: String = "combat"
var total_chambers_cleared: int = 0
var gold: int = 15
var mithril_earned: int = 0
var kills: int = 0
var run_time: float = 0.0
var is_paused: bool = false
var run_over: bool = false
var new_unlocks: Array[String] = []
var active_boons: Array[Dictionary] = []
var hobbit_blessings: Array[String] = []
var shop_purchases: Array[String] = []
var visited_hobbit_this_act: bool = false
var visited_shop_this_act: bool = false

# 3D Arena Geometry & Interactive Props
var arena_half: Vector2 = Vector2(26.0, 18.0)
var walls: Array[Dictionary] = []
var pillars: Array[Dictionary] = []
var hazards: Array[Dictionary] = []
var barrels: Array[Dictionary] = []
var caches: Array[Dictionary] = []
var braziers: Array[Node3D] = []
var pickups: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var room_pedestal: Dictionary = {}
var fog_grid: PackedByteArray = PackedByteArray()

# Wave & Encounter State
var active_enemies: Array[Node3D] = []
var active_bosses: Array[Node3D] = []
var active_allies: Array[Node3D] = []
var pending_waves: Array = []
var current_wave_idx: int = 0
var total_waves: int = 1
var room_cleared: bool = false
var boon_claimed: bool = false
var hobbit_claimed: bool = false
var current_hobbit: Dictionary = {}
var current_room_title: String = ""
var current_biome: Dictionary = {}
var nearby_prompt: Dictionary = {}
var _hazard_tick: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.008
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_energy = 0.62
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-54.0, -28.0, 0.0)
	add_child(sun_light)

	arena_root = Node3D.new()
	add_child(arena_root)

	entities_root = Node3D.new()
	add_child(entities_root)

	vfx = VFXScript.new()
	add_child(vfx)
	projectile_mgr = vfx

	camera = Camera3D.new()
	camera.fov = 39.0
	camera.position = Vector3(0.0, 18.5, 21.0)
	camera.rotation_degrees = Vector3(-44.0, 0.0, 0.0)
	add_child(camera)
	camera.make_current()

	hero = HeroScript.new()
	hero.is_hub_mode = false
	hero.vfx = vfx
	hero.camera_ref = camera
	hero.enemies_provider = Callable(self, "get_combat_targets")
	hero.hero_died.connect(_on_hero_died)
	hero.ring_toggled.connect(_on_ring_toggled)
	entities_root.add_child(hero)

	var hero_id := String(SaveManager.current_save.get("selected_hero_id", "aragorn"))
	var weapon_id := String(SaveManager.current_save.get("selected_weapon_id", "sword"))
	var run_mods: Dictionary = RunCatalog.create_base_run_mods(hero_id, DataRegistry.get_hero_mirror_totals(hero_id), SaveManager.get_hero_skill_rank(hero_id, "star_arrows"))
	hero.apply_loadout(hero_id, weapon_id, run_mods)
	hero.max_hp = float(int(hero.hero_data["max_hp"]) + int(hero.mods.get("bonus_max_hp", 0)))
	hero.hp = hero.max_hp
	hero.shield = float(hero.mods.get("room_shield", 0))
	hero.death_defiances = int(hero.mods.get("extra_lives", 0))
	gold = int(hero.mods.get("start_gold", 15))

	vfx.hero_ref = hero
	vfx.enemies_provider = Callable(self, "get_combat_targets")
	vfx.allies_provider = Callable(self, "get_alive_allies")

	var stats: Dictionary = SaveManager.current_save.get("stats", {})
	stats["runs_attempted"] = int(stats.get("runs_attempted", 0)) + 1
	SaveManager.current_save["stats"] = stats
	SaveManager.persist()

	start_chamber(0, 1, "combat")


func _process(delta: float) -> void:
	if run_over:
		return
	if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("inspect_build"):
		set_run_paused(not is_paused)
		return
	if is_paused:
		return

	_time += delta
	run_time += delta
	_animate_world_props(delta)
	_update_camera(delta)
	_update_fog_of_war()
	_update_pickups(delta)
	_update_hazards(delta)
	_update_barrels_from_attacks()
	_update_nearby_prompt()

	if Input.is_action_just_pressed("interact") and not nearby_prompt.is_empty():
		trigger_nearby_interaction()

	_cleanup_lists()
	if chamber_kind == "combat" and not room_cleared:
		if active_enemies.is_empty():
			if current_wave_idx < pending_waves.size():
				_spawn_next_wave()
			else:
				_on_combat_room_cleared()

	if chamber_kind == "boss":
		for b in active_bosses:
			if is_instance_valid(b) and b.boss_id == "saruman" and b.shield_immune:
				if active_enemies.is_empty():
					b.shield_immune = false
					GameEvents.toast_requested.emit("! ORTHANC BARRIER SHATTERED — Strike Saruman now!", Color("#fde047"))
					vfx.spawn_shockwave(b.global_position, 5.8, Color("#fde047"), 0.45)


func _update_camera(delta: float) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(camera):
		return
	var shake: Vector3 = vfx.consume_camera_shake_offset(delta) if vfx != null else Vector3.ZERO
	var want: Vector3 = Vector3(
		clampf(hero.global_position.x, -arena_half.x + 8.0, arena_half.x - 8.0),
		18.2,
		clampf(hero.global_position.z + 18.0, -arena_half.y + 12.0, arena_half.y + 18.0)
	) + shake
	camera.position = camera.position.lerp(want, clampf(delta * 8.0, 0.0, 1.0))


func _animate_world_props(delta: float) -> void:
	for i in range(braziers.size()):
		var b := braziers[i]
		if is_instance_valid(b):
			var fl: OmniLight3D = b.get_node_or_null("FlameLight")
			if fl != null:
				fl.light_energy = 2.1 + sin(_time * 10.5 + float(i) * 1.9) * 0.35
	if not room_pedestal.is_empty() and is_instance_valid(room_pedestal.get("node")):
		var pnode: Node3D = room_pedestal["node"]
		var sp := pnode.get_node_or_null("Spinner")
		if sp != null:
			sp.rotation.y += delta * 1.8
			sp.position.y = 1.65 + sin(_time * 3.2) * 0.18
		var orb_r := pnode.get_node_or_null("OrbRing")
		if orb_r != null:
			orb_r.rotation.y -= delta * 2.2
			orb_r.rotation.x += delta * 1.1


func set_run_paused(paused: bool) -> void:
	is_paused = paused
	if is_instance_valid(hero):
		hero.input_locked = paused
	for e in active_enemies:
		if is_instance_valid(e):
			e.set_physics_process(not paused)
	for b in active_bosses:
		if is_instance_valid(b):
			b.set_physics_process(not paused)
	for a in active_allies:
		if is_instance_valid(a):
			a.set_physics_process(not paused)
	if is_instance_valid(vfx):
		vfx.set_physics_process(not paused)
	GameEvents.run_pause_toggled.emit(paused)


func get_combat_targets() -> Array:
	var out: Array = []
	for e in active_enemies:
		if is_instance_valid(e) and e.get("alive"):
			out.append(e)
	for b in active_bosses:
		if is_instance_valid(b) and b.get("alive"):
			out.append(b)
	return out


func get_alive_allies() -> Array:
	var out: Array = []
	for a in active_allies:
		if is_instance_valid(a) and a.get("alive"):
			out.append(a)
	return out


func start_chamber(new_act: int, new_chamber: int, kind: String) -> void:
	act_index = clampi(new_act, 0, RunCatalog.BIOMES.size() - 1)
	chamber_in_act = new_chamber
	chamber_kind = kind
	current_biome = RunCatalog.BIOMES[act_index]
	room_cleared = false
	boon_claimed = false
	hobbit_claimed = false
	room_pedestal = {}
	doors.clear()
	pickups.clear()
	barrels.clear()
	caches.clear()
	hazards.clear()
	walls.clear()
	pillars.clear()
	braziers.clear()
	pending_waves.clear()
	current_wave_idx = 0
	vfx.clear_all()
	vfx.wall_boxes.clear()

	for e in active_enemies:
		if is_instance_valid(e):
			e.queue_free()
	active_enemies.clear()
	for b in active_bosses:
		if is_instance_valid(b):
			b.queue_free()
	active_bosses.clear()
	for a in active_allies:
		if is_instance_valid(a):
			a.queue_free()
	active_allies.clear()
	for child in arena_root.get_children():
		child.queue_free()

	var stats: Dictionary = SaveManager.current_save.get("stats", {})
	if act_index + 1 > int(stats.get("best_act_reached", 1)):
		stats["best_act_reached"] = act_index + 1
		SaveManager.current_save["stats"] = stats
		SaveManager.persist()

	var r_shield: int = int(hero.mods.get("room_shield", 0))
	if r_shield > 0:
		hero.shield = maxf(hero.shield, float(r_shield))
	var r_heal: int = int(hero.mods.get("room_heal", 0))
	if total_chambers_cleared > 0 and r_heal > 0:
		hero.hp = minf(hero.max_hp, hero.hp + float(r_heal))

	arena_half = Vector2(26.0, 18.0) if kind == "combat" else Vector2(21.0, 14.0)
	vfx.arena_half = arena_half
	_apply_biome_lighting()
	_reset_fog_of_war()
	_build_chamber_3d(kind)

	hero.global_position = Vector3(0.0, 0.0, arena_half.y - 3.6)
	hero.velocity = Vector3.ZERO

	if kind == "combat":
		AudioManager.set_theme(String(current_biome.get("music", "amon_hen")))
		var rnames: Array = current_biome.get("room_names", ["Dark Halls"])
		current_room_title = String(rnames[(chamber_in_act - 1) % rnames.size()])
		var act_waves: Array = current_biome.get("waves", [])
		var wave_set: Array = act_waves[(chamber_in_act - 1) % act_waves.size()]
		pending_waves = wave_set.duplicate(true)
		total_waves = pending_waves.size()
		_spawn_next_wave()
		if chamber_in_act == 2:
			_spawn_miniboss()
		GameEvents.chamber_banner_requested.emit("ACT %d • CHAMBER %d/4" % [act_index + 1, chamber_in_act], current_room_title, current_biome.get("brazier", Color("#fbbf24")))
	elif kind == "hobbit":
		AudioManager.set_theme("hobbit")
		visited_hobbit_this_act = true
		room_cleared = true
		current_hobbit = RunCatalog.HOBBIT_ENCOUNTERS[randi() % RunCatalog.HOBBIT_ENCOUNTERS.size()]
		current_room_title = "Fellowship Camp — %s" % String(current_hobbit["name"])
		var pnode := Props.build_room_pedestal("hobbit", current_hobbit["color"])
		pnode.position = Vector3(0.0, 0.0, -1.5)
		arena_root.add_child(pnode)
		room_pedestal = {"kind": "hobbit", "pos": Vector3(0.0, 0.0, -1.5), "node": pnode, "label": "Talk to %s" % String(current_hobbit["name"]), "color": current_hobbit["color"]}
		_spawn_exit_doors()
		GameEvents.chamber_banner_requested.emit("SHADE OF THE SHIRE", current_room_title, Color("#86efac"))
	elif kind == "shop":
		AudioManager.set_theme("hobbit")
		visited_shop_this_act = true
		room_cleared = true
		current_room_title = "Merry & Pippin's Second Breakfast Cart"
		var pnode := Props.build_room_pedestal("shop", Color("#f7a959"))
		pnode.position = Vector3(0.0, 0.0, -1.5)
		arena_root.add_child(pnode)
		room_pedestal = {"kind": "shop", "pos": Vector3(0.0, 0.0, -1.5), "node": pnode, "label": "Browse Merry & Pippin's Cart", "color": Color("#f7a959")}
		_spawn_exit_doors()
		GameEvents.chamber_banner_requested.emit("SECOND BREAKFAST CART", "Act %d Supply Prices" % [act_index + 1], Color("#f7a959"))
	elif kind == "boss":
		AudioManager.set_theme("boss")
		current_room_title = String(current_biome.get("boss_room_name", "Boss Arena"))
		_spawn_act_boss(String(current_biome["boss_id"]))


func _apply_biome_lighting() -> void:
	var floor_b: Color = current_biome.get("floor_b", Color("#1b2720"))
	var amb: Color = current_biome.get("ambient", Color("#a9c4b4"))
	var env := world_env.environment
	env.background_color = floor_b.darkened(0.65)
	env.ambient_light_color = amb
	env.fog_light_color = floor_b.darkened(0.45)
	sun_light.light_color = current_biome.get("brazier", Color("#ffaa44")).lerp(Color.WHITE, 0.55)


func _build_chamber_3d(kind: String) -> void:
	var hw := arena_half.x
	var hh := arena_half.y
	var floor_a: Color = current_biome.get("floor_a", Color("#233228"))
	var wall_top: Color = current_biome.get("wall_top", Color("#384d3f"))
	var trim: Color = current_biome.get("trim", Color("#6d9174"))
	var braz_col: Color = current_biome.get("brazier", Color("#ffaa44"))

	# Carved 3D Flagstone Biome Floor (normal-mapped stone tiles tinted to the biome!)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(hw * 2.0 + 2.0, hh * 2.0 + 2.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = floor_a.lightened(0.08)
	if ResourceLoader.exists("res://assets/sprites/tiles/rivendell_floor.png"):
		floor_mat.albedo_texture = load("res://assets/sprites/tiles/rivendell_floor.png")
	if ResourceLoader.exists("res://assets/sprites/tiles/rivendell_floor_n.png"):
		floor_mat.normal_enabled = true
		floor_mat.normal_texture = load("res://assets/sprites/tiles/rivendell_floor_n.png")
		floor_mat.normal_scale = 0.85
	floor_mat.uv1_scale = Vector3(14.0, 10.0, 1.0)
	floor_mat.roughness = 0.78
	Props.add_mesh(arena_root, floor_mesh, floor_mat, Vector3.ZERO, Vector3.ZERO, false)

	# Outer 3D Fortress Stone Walls
	var m_wall := Props.mat(wall_top, 0.78, 0.12)
	var m_trim := Props.mat(trim, 0.55, 0.25)
	for spec in [
		[Vector3(0.0, 1.8, -hh - 0.8), Vector3(hw * 2.0 + 3.2, 3.6, 1.6)],
		[Vector3(0.0, 0.35, hh + 0.8), Vector3(hw * 2.0 + 3.2, 0.7, 1.4)],
		[Vector3(-hw - 0.8, 1.8, 0.0), Vector3(1.6, 3.6, hh * 2.0 + 3.2)],
		[Vector3(hw + 0.8, 1.8, 0.0), Vector3(1.6, 3.6, hh * 2.0 + 3.2)],
	]:
		_add_wall_3d(spec[0], spec[1], m_wall, m_trim, false)

	var braz_pts: Array[Vector3] = []
	if kind == "combat":
		if chamber_in_act == 1:
			walls = [
				{"pos": Vector3(-11.5, 1.6, 5.8), "size": Vector3(11.5, 3.2, 1.8)},
				{"pos": Vector3(11.5, 1.6, 5.8), "size": Vector3(11.5, 3.2, 1.8)},
				{"pos": Vector3(-12.0, 1.6, -5.8), "size": Vector3(11.5, 3.2, 1.8)},
				{"pos": Vector3(12.0, 1.6, -5.8), "size": Vector3(11.5, 3.2, 1.8)},
			]
			pillars = [{"pos": Vector3(-6.2, 0.0, 0.0), "r": 1.05}, {"pos": Vector3(6.2, 0.0, 0.0), "r": 1.05}]
		elif chamber_in_act == 2:
			walls = [
				{"pos": Vector3(-12.8, 1.6, 0.0), "size": Vector3(1.9, 3.2, 10.5)},
				{"pos": Vector3(12.8, 1.6, 0.0), "size": Vector3(1.9, 3.2, 10.5)},
				{"pos": Vector3(0.0, 1.6, -7.2), "size": Vector3(10.0, 3.2, 1.8)},
			]
			pillars = [{"pos": Vector3(0.0, 0.0, 1.2), "r": 1.25}, {"pos": Vector3(-19.5, 0.0, -7.5), "r": 1.0}, {"pos": Vector3(19.5, 0.0, 7.5), "r": 1.0}]
		else:
			walls = [
				{"pos": Vector3(-9.5, 1.6, -2.5), "size": Vector3(9.0, 3.2, 1.8)},
				{"pos": Vector3(9.5, 1.6, 2.5), "size": Vector3(9.0, 3.2, 1.8)},
			]
			pillars = [{"pos": Vector3(-15.5, 0.0, -9.0), "r": 1.1}, {"pos": Vector3(15.5, 0.0, -9.0), "r": 1.1}, {"pos": Vector3(-15.5, 0.0, 9.0), "r": 1.1}, {"pos": Vector3(15.5, 0.0, 9.0), "r": 1.1}]

		var haz_t := "spike_grate" if act_index == 0 else ("frost_mist" if act_index == 1 else ("lava_pool" if act_index == 2 else "morgul_curse"))
		for hp_pos in [Vector3(-9.0, 0.0, -0.5), Vector3(9.0, 0.0, 0.5)]:
			var hnode := Props.build_hazard(haz_t, 2.3)
			hnode.position = hp_pos
			arena_root.add_child(hnode)
			hazards.append({"pos": hp_pos, "r": 2.3, "type": haz_t, "dps": 14.0 + float(act_index) * 4.0})

		var b_type := "oil_barrel" if act_index <= 1 else ("powder_keg" if act_index == 2 else "magma_crystal")
		for bp in [Vector3(-5.0, 0.0, 3.8), Vector3(5.0, 0.0, 3.8), Vector3(-18.0, 0.0, -3.5), Vector3(18.0, 0.0, -3.5)]:
			var bn := Props.build_barrel(b_type)
			bn.position = bp
			arena_root.add_child(bn)
			barrels.append({"pos": bp, "node": bn, "alive": true, "type": b_type})

		for cspec in [
			[Vector3(-22.0, 0.0, -13.2), "gold_chest", "Open Dwarven Chest"],
			[Vector3(22.0, 0.0, -13.2), "lembas_cache", "Claim Lembas Cache"],
			[Vector3(22.0, 0.0, 12.8), "mithril_cache", "Mine Mithril Vein"],
		]:
			var cn := Props.build_cache(String(cspec[1]))
			cn.position = cspec[0]
			arena_root.add_child(cn)
			caches.append({"pos": cspec[0], "node": cn, "type": String(cspec[1]), "opened": false, "label": String(cspec[2])})

		braz_pts = [Vector3(-17.5, 0.0, -12.0), Vector3(17.5, 0.0, -12.0), Vector3(-17.5, 0.0, 12.0), Vector3(17.5, 0.0, 12.0), Vector3(-5.5, 0.0, -13.0), Vector3(5.5, 0.0, -13.0)]
	elif kind == "boss":
		pillars = [
			{"pos": Vector3(-11.5, 0.0, -5.5), "r": 1.15}, {"pos": Vector3(11.5, 0.0, -5.5), "r": 1.15},
			{"pos": Vector3(-11.5, 0.0, 5.5), "r": 1.15}, {"pos": Vector3(11.5, 0.0, 5.5), "r": 1.15},
		]
		var b_t := "oil_barrel" if act_index < 2 else "magma_crystal"
		for bp in [Vector3(-15.5, 0.0, 0.0), Vector3(15.5, 0.0, 0.0)]:
			var bn := Props.build_barrel(b_t)
			bn.position = bp
			arena_root.add_child(bn)
			barrels.append({"pos": bp, "node": bn, "alive": true, "type": b_t})
		var cn := Props.build_cache("lembas_cache")
		cn.position = Vector3(-17.5, 0.0, 8.2)
		arena_root.add_child(cn)
		caches.append({"pos": Vector3(-17.5, 0.0, 8.2), "node": cn, "type": "lembas_cache", "opened": false, "label": "Claim Lembas Cache"})
		braz_pts = [Vector3(-16.5, 0.0, -9.0), Vector3(16.5, 0.0, -9.0), Vector3(-16.5, 0.0, 9.0), Vector3(16.5, 0.0, 9.0)]
	else:
		braz_pts = [Vector3(-7.0, 0.0, -4.5), Vector3(7.0, 0.0, -4.5), Vector3(-7.0, 0.0, 4.5), Vector3(7.0, 0.0, 4.5)]

	for w in walls:
		_add_wall_3d(w["pos"], w["size"], m_wall, m_trim, true)
	for p in pillars:
		_add_pillar_3d(p["pos"], float(p["r"]), m_wall, m_trim)
	for bp in braz_pts:
		var br := Props.build_brazier(braz_col, 17.0, 2.3)
		br.position = bp
		arena_root.add_child(br)
		braziers.append(br)


func _add_wall_3d(center: Vector3, sz: Vector3, m_wall: Material, m_trim: Material, track_proj: bool) -> void:
	var sb := StaticBody3D.new()
	sb.position = center
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	col.shape = box
	sb.add_child(col)
	arena_root.add_child(sb)
	Props.add_mesh(arena_root, Props.box(sz), m_wall, center)
	Props.add_mesh(arena_root, Props.box(Vector3(sz.x + 0.14, 0.24, sz.z + 0.14)), m_trim, center + Vector3(0.0, sz.y * 0.5 + 0.08, 0.0))
	if track_proj:
		vfx.wall_boxes.append(AABB(center - sz * 0.5, sz))


func _add_pillar_3d(pos: Vector3, rad: float, m_wall: Material, m_trim: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = Vector3(pos.x, 2.1, pos.z)
	var col := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = rad
	c.height = 4.2
	col.shape = c
	sb.add_child(col)
	arena_root.add_child(sb)
	Props.add_mesh(arena_root, Props.cyl(rad * 0.88, rad, 4.2, 12), m_wall, Vector3(pos.x, 2.1, pos.z))
	Props.add_mesh(arena_root, Props.cyl(rad * 1.08, rad * 1.08, 0.34, 12), m_trim, Vector3(pos.x, 4.25, pos.z))
	Props.add_mesh(arena_root, Props.cyl(rad * 1.12, rad * 1.12, 0.32, 12), m_trim, Vector3(pos.x, 0.16, pos.z))


func _spawn_next_wave() -> void:
	if current_wave_idx >= pending_waves.size():
		return
	var wave_ids: Array = pending_waves[current_wave_idx]
	current_wave_idx += 1
	var act_scale := 1.0 + float(act_index) * 0.14
	for eid in wave_ids:
		_spawn_enemy(String(eid), _pick_safe_spawn_pos(), act_scale, false)
	if current_wave_idx > 1:
		GameEvents.toast_requested.emit("[+] Wave %d / %d incoming!" % [current_wave_idx, total_waves], current_biome.get("brazier", Color("#fbbf24")))


func _spawn_enemy(eid: String, pos: Vector3, act_scale: float, hunt_allies: bool) -> Node3D:
	var def: Dictionary = RunCatalog.ENEMY_TYPES.get(eid, RunCatalog.ENEMY_TYPES["orc"])
	var unit := EnemyScript.new()
	unit.setup_from_def(def, act_scale, false)
	unit.position = pos
	unit.hero_ref = hero
	unit.allies_ref = active_allies
	unit.hunt_allies = hunt_allies
	unit.vfx = vfx
	unit.died.connect(_on_enemy_died)
	entities_root.add_child(unit)
	active_enemies.append(unit)
	SaveManager.record_encounter("enemies", eid)
	return unit


func _spawn_miniboss() -> void:
	var mb_def: Dictionary = RunCatalog.pick_miniboss_for_act(act_index)
	var unit := EnemyScript.new()
	unit.setup_from_def(mb_def, 1.0, true)
	unit.position = Vector3(0.0, 0.0, -9.5)
	unit.hero_ref = hero
	unit.allies_ref = active_allies
	unit.vfx = vfx
	unit.died.connect(_on_enemy_died)
	entities_root.add_child(unit)
	active_enemies.append(unit)
	SaveManager.record_encounter("mini_bosses", String(mb_def["id"]))
	GameEvents.toast_requested.emit("[K] ELITE MINI-BOSS: %s!" % String(mb_def["name"]), Color("#fbbf24"))


func _spawn_act_boss(boss_id: String) -> void:
	SaveManager.record_encounter("bosses", boss_id)
	var def: Dictionary = RunCatalog.BOSS_DEFINITIONS.get(boss_id, RunCatalog.BOSS_DEFINITIONS["boromir"])
	var boss := BossScript.new()
	boss.setup_boss(boss_id, false)
	boss.position = Vector3(0.0, 0.0, -6.5)
	boss.hero_ref = hero
	boss.allies_ref = active_allies
	boss.vfx = vfx
	boss.arena_half = arena_half
	boss.boss_defeated.connect(_on_boss_defeated)
	boss.clone_requested.connect(_on_boss_clone_requested)
	boss.minions_requested.connect(_on_boss_minions_requested)
	entities_root.add_child(boss)
	active_bosses.append(boss)

	if boss_id == "boromir":
		for pair in [["frodo", Vector3(-6.2, 0.0, 7.2)], ["sam", Vector3(6.2, 0.0, 7.2)]]:
			var ally := HobbitAllyScript.new()
			ally.setup_hobbit(String(pair[0]), pair[1])
			ally.enemies_provider = Callable(self, "get_combat_targets")
			ally.vfx = vfx
			ally.arena_half = arena_half
			ally.ally_fell.connect(_on_hobbit_ally_fell)
			entities_root.add_child(ally)
			active_allies.append(ally)
		_spawn_enemy("orc", Vector3(-9.5, 0.0, -4.0), 1.0, true)
		_spawn_enemy("orc", Vector3(9.5, 0.0, -4.0), 1.0, true)

	AudioManager.play_sfx("boss_roar", 0.04, -3.0)
	GameEvents.chamber_banner_requested.emit(String(def["name"]), String(def["subtitle"]), def["glow"])
	GameEvents.toast_requested.emit(String(def["quote"]), def["glow"])


func _on_boss_clone_requested(_parent: Node3D, clone_pos: Vector3, clone_hp: float) -> void:
	if active_bosses.size() >= 3:
		return
	var clone := BossScript.new()
	clone.setup_boss("nazgul", true, clone_hp)
	clone.position = clone_pos
	clone.hero_ref = hero
	clone.allies_ref = active_allies
	clone.vfx = vfx
	clone.arena_half = arena_half
	clone.boss_defeated.connect(_on_boss_defeated)
	entities_root.add_child(clone)
	active_bosses.append(clone)


func _on_boss_minions_requested(enemy_types: Array, hunt_allies: bool) -> void:
	if active_enemies.size() >= 8:
		return
	for eid in enemy_types:
		_spawn_enemy(String(eid), _pick_safe_spawn_pos(), 1.0 + float(act_index) * 0.12, hunt_allies)


func _on_enemy_died(unit: Node3D, g_drop: int, m_drop: int, is_mini: bool) -> void:
	kills += 1
	var kill_heal: int = int(hero.mods.get("kill_heal", 0))
	if kill_heal > 0 and hero.hp > 0:
		hero.hp = minf(hero.max_hp, hero.hp + float(kill_heal))
	_spawn_pickup(unit.global_position, "gold", g_drop)
	if m_drop > 0:
		_spawn_pickup(unit.global_position + Vector3(0.7, 0.0, -0.4), "mithril", m_drop)
	if is_mini:
		GameEvents.toast_requested.emit("[K] Mini-Boss Vanquished! +%dg & +%d Mithril!" % [g_drop, m_drop], Color("#fbbf24"))


func _on_boss_defeated(boss_id: String, boss_node: Node3D) -> void:
	if boss_node.is_clone:
		GameEvents.toast_requested.emit("~ That Ringwraith was a phantom illusion! Keep hunting the true Nazgûl!", Color("#5eead4"))
		return

	for b in active_bosses:
		if is_instance_valid(b) and b != boss_node:
			b.alive = false
			b.queue_free()
	active_bosses.clear()
	for e in active_enemies:
		if is_instance_valid(e):
			e.alive = false
			e.queue_free()
	active_enemies.clear()

	var def: Dictionary = RunCatalog.BOSS_DEFINITIONS.get(boss_id, {})
	var m_gain: int = int(def.get("mithril", 20))
	var g_gain: int = int(def.get("gold", 50))
	mithril_earned += m_gain
	gold += g_gain
	total_chambers_cleared += 1
	room_cleared = true
	AudioManager.play_sfx("victory", 0.04, -3.0)

	var def_map: Dictionary = SaveManager.current_save.get("defeated_bosses", {})
	def_map[boss_id] = true
	SaveManager.current_save["defeated_bosses"] = def_map

	var unlocked_heroes: Array = SaveManager.current_save.get("unlocked_heroes", [])
	for hid in def.get("unlock_heroes", []):
		if not (String(hid) in unlocked_heroes):
			unlocked_heroes.append(String(hid))
			new_unlocks.append("Hero Unlocked: %s" % String(DataRegistry.get_hero(String(hid))["name"]))
	SaveManager.current_save["unlocked_heroes"] = unlocked_heroes

	var unlocked_weapons: Array = SaveManager.current_save.get("unlocked_weapons", [])
	for wid in def.get("unlock_weapons", []):
		if not (String(wid) in unlocked_weapons):
			unlocked_weapons.append(String(wid))
			new_unlocks.append("Weapon Unlocked: %s" % String(DataRegistry.get_weapon(String(wid))["name"]))
	SaveManager.current_save["unlocked_weapons"] = unlocked_weapons

	if bool(def.get("unlock_one_ring", false)) and not bool(SaveManager.current_save.get("one_ring_unlocked", false)):
		SaveManager.current_save["one_ring_unlocked"] = true
		new_unlocks.append("Relic Unlocked: THE ONE RING!")
	SaveManager.persist()

	if boss_id == "sauron":
		_finish_run(true, "You shattered Sauron's dominion at Mount Doom and saved Middle-earth!")
	else:
		var giver: Dictionary = RunCatalog.BOON_GIVERS[randi() % RunCatalog.BOON_GIVERS.size()]
		var pnode := Props.build_room_pedestal("boon", giver["color"])
		pnode.position = Vector3(0.0, 0.0, -1.5)
		arena_root.add_child(pnode)
		room_pedestal = {"kind": "boon", "pos": Vector3(0.0, 0.0, -1.5), "node": pnode, "giver": giver, "label": "Claim %s's Victory Boon" % String(giver["name"]), "color": giver["color"]}
		_spawn_exit_doors()
		GameEvents.toast_requested.emit("* %s VANQUISHED! +%d Mithril & +%dg!" % [String(def.get("name", "Boss")), m_gain, g_gain], Color("#fbbf24"))


func _on_hobbit_ally_fell(_id: String, ally_name: String) -> void:
	if not run_over:
		_finish_run(false, "%s fell at Amon Hen before the Fellowship could escape!" % ally_name)


func _on_hero_died() -> void:
	if not run_over:
		_finish_run(false, "You fell in %s (%s). Carry your Mithril back to the Mirror of Galadriel!" % [String(current_biome.get("short_name", "Middle-earth")), current_room_title])


func _on_ring_toggled(active: bool) -> void:
	GameEvents.toast_requested.emit("(O) THE ONE RING ACTIVE — Unseen Power!" if active else "(O) The One Ring fades back to shadow.", Color("#fbbf24"))


func _on_combat_room_cleared() -> void:
	room_cleared = true
	total_chambers_cleared += 1
	var room_m := 4 + act_index * 2
	mithril_earned += room_m
	gold += 14 + act_index * 6
	AudioManager.play_sfx("door_open", 0.04, -5.0)
	var giver: Dictionary = RunCatalog.BOON_GIVERS[randi() % RunCatalog.BOON_GIVERS.size()]
	var pnode := Props.build_room_pedestal("boon", giver["color"])
	pnode.position = Vector3(0.0, 0.0, -1.5)
	arena_root.add_child(pnode)
	room_pedestal = {"kind": "boon", "pos": Vector3(0.0, 0.0, -1.5), "node": pnode, "giver": giver, "label": "Accept %s's Boon" % String(giver["name"]), "color": giver["color"]}
	_spawn_exit_doors()
	GameEvents.toast_requested.emit("* Chamber Cleared! +%d Mithril — Claim your Valar Boon or enter the next portal!" % room_m, Color("#fde047"))


func _spawn_exit_doors() -> void:
	for d in doors:
		if is_instance_valid(d.get("node")):
			d["node"].queue_free()
	doors.clear()
	var z_pos := -arena_half.y + 1.4
	var specs: Array[Dictionary] = []
	if chamber_kind == "boss":
		var next_b: Dictionary = RunCatalog.BIOMES[mini(act_index + 1, RunCatalog.BIOMES.size() - 1)]
		specs.append({"pos": Vector3(0.0, 0.0, z_pos), "label": "Advance to Act %d: %s" % [act_index + 2, String(next_b["short_name"])], "target_act": act_index + 1, "target_chamber": 1, "target_kind": "combat", "color": Color("#fbbf24")})
	elif chamber_kind == "combat":
		if chamber_in_act == 1:
			if not visited_hobbit_this_act:
				specs.append({"pos": Vector3(-6.5, 0.0, z_pos), "label": "Hobbit Camp (Free Aid & Healing)", "target_act": act_index, "target_chamber": 1, "target_kind": "hobbit", "color": Color("#86efac")})
			specs.append({"pos": Vector3(6.5 if not visited_hobbit_this_act else 0.0, 0.0, z_pos), "label": "Chamber 2 (Combat + Mini-Boss)", "target_act": act_index, "target_chamber": 2, "target_kind": "combat", "color": Color("#7dd3fc")})
		elif chamber_in_act == 2:
			if not visited_shop_this_act:
				specs.append({"pos": Vector3(-6.5, 0.0, z_pos), "label": "Merry & Pippin Supply Cart (Shop)", "target_act": act_index, "target_chamber": 2, "target_kind": "shop", "color": Color("#f7a959")})
			specs.append({"pos": Vector3(6.5 if not visited_shop_this_act else 0.0, 0.0, z_pos), "label": "Chamber 3 (Elite Waves)", "target_act": act_index, "target_chamber": 3, "target_kind": "combat", "color": Color("#fb923c")})
		else:
			var bdef: Dictionary = RunCatalog.BOSS_DEFINITIONS.get(String(current_biome["boss_id"]), {})
			specs.append({"pos": Vector3(0.0, 0.0, z_pos), "label": "BOSS GATE: %s" % String(bdef.get("name", "Boss")), "target_act": act_index, "target_chamber": 4, "target_kind": "boss", "color": Color("#ef4444")})
	elif chamber_kind == "hobbit":
		specs.append({"pos": Vector3(0.0, 0.0, z_pos), "label": "Continue to Chamber 2 (Combat + Mini-Boss)", "target_act": act_index, "target_chamber": 2, "target_kind": "combat", "color": Color("#7dd3fc")})
	elif chamber_kind == "shop":
		specs.append({"pos": Vector3(0.0, 0.0, z_pos), "label": "Continue to Chamber 3 (Elite Waves)", "target_act": act_index, "target_chamber": 3, "target_kind": "combat", "color": Color("#fb923c")})

	for sp in specs:
		var dn := Props.build_portal_door(sp["color"])
		dn.position = sp["pos"]
		arena_root.add_child(dn)
		sp["node"] = dn
		doors.append(sp)


func _spawn_pickup(pos: Vector3, kind: String, amount: int) -> void:
	var pn := Props.build_pickup(kind)
	pn.position = Vector3(pos.x, 0.0, pos.z)
	arena_root.add_child(pn)
	pickups.append({"node": pn, "kind": kind, "amount": amount})


func _update_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var pn: Node3D = pk["node"]
		if not is_instance_valid(pn):
			pickups.remove_at(i)
			continue
		pn.rotation.y += delta * 3.8
		var d := Vector2(pn.global_position.x - hero.global_position.x, pn.global_position.z - hero.global_position.z).length()
		if d < 6.8:
			pn.global_position = pn.global_position.move_toward(Vector3(hero.global_position.x, 0.0, hero.global_position.z), 14.5 * delta)
		if d < 1.1:
			if String(pk["kind"]) == "gold":
				gold += int(pk["amount"])
			else:
				mithril_earned += int(pk["amount"])
			AudioManager.play_sfx("pickup", 0.1, -9.0)
			pn.queue_free()
			pickups.remove_at(i)


func _update_hazards(delta: float) -> void:
	_hazard_tick += delta
	if _hazard_tick < 0.45:
		return
	_hazard_tick = 0.0
	for h in hazards:
		var hp_pos: Vector3 = h["pos"]
		var d := Vector2(hero.global_position.x - hp_pos.x, hero.global_position.z - hp_pos.z).length()
		if d < float(h["r"]) and hero.dash_timer <= 0.0:
			hero.take_damage(float(h["dps"]) * 0.45, hp_pos)


func _update_barrels_from_attacks() -> void:
	for b in barrels:
		if not bool(b["alive"]):
			continue
		var bpos: Vector3 = b["pos"]
		var hit_it := false
		if hero.attack_anim > 0.08 and Vector2(hero.global_position.x - bpos.x, hero.global_position.z - bpos.z).length() < 3.6:
			hit_it = true
		if not hit_it and vfx != null:
			for p in vfx.projectiles:
				var pn: Node3D = p["node"]
				if is_instance_valid(pn) and Vector2(pn.global_position.x - bpos.x, pn.global_position.z - bpos.z).length() < 1.15:
					hit_it = true
					break
		if hit_it:
			b["alive"] = false
			if is_instance_valid(b["node"]):
				b["node"].queue_free()
			_detonate_barrel(bpos, String(b["type"]))


func _detonate_barrel(pos: Vector3, _btype: String) -> void:
	AudioManager.play_sfx("barrel_boom", 0.08, -4.0)
	vfx.trigger_hit_stop(0.055)
	vfx.add_camera_shake(0.65)
	vfx.spawn_dome(pos, 4.8, Color("#ff6a1a"), 0.48)
	vfx.spawn_impact_burst(pos + Vector3(0.0, 0.8, 0.0), Color("#ff7024"), 22, 12.5)
	for t in get_combat_targets():
		if is_instance_valid(t) and Vector2(t.global_position.x - pos.x, t.global_position.z - pos.z).length() <= 5.2:
			var push: Vector3 = (t.global_position - pos).normalized() * 14.0
			t.take_hit(98.0 + float(act_index) * 28.0, true, Color("#ff7024"), "barrel", push)
			if t.has_method("apply_burn"):
				t.apply_burn(22.0, 3.0)


func _update_nearby_prompt() -> void:
	nearby_prompt = {}
	var best_d := 3.6
	if not room_pedestal.is_empty():
		var pp: Vector3 = room_pedestal["pos"]
		var pd := Vector2(hero.global_position.x - pp.x, hero.global_position.z - pp.z).length()
		if pd < best_d:
			best_d = pd
			nearby_prompt = {"type": "pedestal", "label": String(room_pedestal["label"]), "data": room_pedestal}
	for c in caches:
		if not bool(c["opened"]):
			var cp: Vector3 = c["pos"]
			var cd := Vector2(hero.global_position.x - cp.x, hero.global_position.z - cp.z).length()
			if cd < best_d:
				best_d = cd
				nearby_prompt = {"type": "cache", "label": String(c["label"]), "data": c}
	for d in doors:
		var dp: Vector3 = d["pos"]
		var dd := Vector2(hero.global_position.x - dp.x, hero.global_position.z - dp.z).length()
		if dd < best_d + 0.8:
			best_d = dd
			nearby_prompt = {"type": "door", "label": String(d["label"]), "data": d}


func trigger_nearby_interaction() -> void:
	if nearby_prompt.is_empty():
		return
	var ptype := String(nearby_prompt["type"])
	var data: Dictionary = nearby_prompt["data"]
	if ptype == "pedestal":
		var kind := String(data["kind"])
		if kind == "boon" and not boon_claimed:
			open_boon_draft(data.get("giver", {}))
		elif kind == "hobbit" and not hobbit_claimed:
			set_run_paused(true)
			GameEvents.hobbit_camp_requested.emit(current_hobbit)
		elif kind == "shop":
			set_run_paused(true)
			GameEvents.shire_shop_requested.emit(act_index)
	elif ptype == "cache":
		data["opened"] = true
		if is_instance_valid(data.get("node")):
			var lid: Node3D = data["node"].get_node_or_null("ChestLid")
			if lid != null:
				lid.rotation_degrees.x = -65.0
				lid.position.y += 0.12
			else:
				data["node"].queue_free()
		var ctype := String(data["type"])
		if ctype == "gold_chest":
			var amt := 28 + act_index * 12
			gold += amt
			AudioManager.play_sfx("pickup", 0.06, -5.0)
			GameEvents.toast_requested.emit("G: Dwarven Chest opened: +%d Gold!" % amt, Color("#fbbf24"))
		elif ctype == "lembas_cache":
			hero.hp = minf(hero.max_hp, hero.hp + 36.0)
			AudioManager.play_sfx("heal", 0.05, -5.0)
			GameEvents.toast_requested.emit("+ Lembas Cache: Restored +36 HP!", Color("#4ade80"))
		elif ctype == "mithril_cache":
			var m_amt := 7 + act_index * 2
			mithril_earned += m_amt
			AudioManager.play_sfx("boon", 0.06, -5.0)
			GameEvents.toast_requested.emit("M: Mithril Vein mined: +%d Mithril!" % m_amt, Color("#7dd3fc"))
	elif ptype == "door":
		AudioManager.play_sfx("door_open", 0.05, -5.0)
		var next_act := int(data["target_act"])
		if next_act != act_index:
			visited_hobbit_this_act = false
			visited_shop_this_act = false
		start_chamber(next_act, int(data["target_chamber"]), String(data["target_kind"]))


func open_boon_draft(giver_override: Dictionary = {}) -> void:
	var w_group := String(hero.weapon_data.get("group", "swords"))
	var giver_id := String(giver_override.get("id", ""))
	var draft := RunCatalog.generate_boon_draft(w_group, active_boons, float(hero.mods.get("rarity_bonus", 0.0)), giver_id)
	set_run_paused(true)
	GameEvents.boon_draft_requested.emit(draft["giver"], draft["choices"])


func apply_selected_boon(choice: Dictionary) -> void:
	RunCatalog.apply_boon_choice(choice, hero, active_boons)
	boon_claimed = true
	if not room_pedestal.is_empty() and is_instance_valid(room_pedestal.get("node")):
		room_pedestal["node"].queue_free()
	room_pedestal = {}
	AudioManager.play_sfx("boon", 0.04, -4.0)
	GameEvents.toast_requested.emit("* Blessing Acquired: %s!" % String(choice["name"]), choice.get("rarity", {}).get("color", Color("#fbbf24")))
	set_run_paused(false)


func apply_hobbit_offer(offer: Dictionary) -> void:
	match String(offer["id"]):
		"phial_galadriel":
			hero.hp = minf(hero.max_hp, hero.hp + 45.0)
			hero.mods["cast_dmg_mult"] = float(hero.mods["cast_dmg_mult"]) + 0.40
		"sting_warning":
			hero.mods["crit_chance"] = float(hero.mods["crit_chance"]) + 0.15
			hero.mods["attack_speed_mult"] = float(hero.mods["attack_speed_mult"]) + 0.20
		"elven_cloak":
			hero.mods["damage_reduction"] = minf(0.62, float(hero.mods["damage_reduction"]) + 0.12)
			hero.shield += 25.0
		"lembas_feast":
			hero.max_hp += 25.0
			hero.hp = minf(hero.max_hp, hero.hp + round(hero.max_hp * 0.75))
		"sam_loyalty":
			hero.death_defiances += 1
			hero.hp = minf(hero.max_hp, hero.hp + 30.0)
		"shire_salt":
			hero.mods["attack_dmg_mult"] = float(hero.mods["attack_dmg_mult"]) + 0.20
			hero.mods["special_dmg_mult"] = float(hero.mods["special_dmg_mult"]) + 0.20
			gold += 25
		"mithril_shirt":
			hero.mods["room_shield"] = int(hero.mods["room_shield"]) + 30
			hero.shield += 45.0
			hero.mods["damage_reduction"] = minf(0.62, float(hero.mods["damage_reduction"]) + 0.10)
		"erebor_purse":
			gold += 65
			mithril_earned += 16
		"old_toby":
			hero.hp = minf(hero.max_hp, hero.hp + 40.0)
			hero.mods["move_speed_mult"] = float(hero.mods["move_speed_mult"]) + 0.18
			hero.mods["dash_cd_mult"] = maxf(0.45, float(hero.mods["dash_cd_mult"]) * 0.82)
	hobbit_blessings.append(String(offer["name"]))
	hobbit_claimed = true
	room_pedestal = {}
	AudioManager.play_sfx("heal", 0.05, -4.0)
	GameEvents.toast_requested.emit("+ Received %s!" % String(offer["name"]), Color("#86efac"))
	set_run_paused(false)


func buy_shop_item(item: Dictionary) -> bool:
	var cost := RunCatalog.get_shop_item_cost(item, act_index)
	if gold < cost:
		return false
	gold -= cost
	match String(item["id"]):
		"shop_lembas":
			hero.hp = minf(hero.max_hp, hero.hp + 50.0)
		"shop_pipeweed":
			hero.mods["attack_speed_mult"] = float(hero.mods["attack_speed_mult"]) + 0.12
			hero.mods["move_speed_mult"] = float(hero.mods["move_speed_mult"]) + 0.10
			hero.shield += 25.0
		"shop_mithril":
			mithril_earned += 18
		"shop_miruvor":
			hero.max_hp += 20.0
			hero.hp += 20.0
			hero.mods["attack_dmg_mult"] = float(hero.mods["attack_dmg_mult"]) + 0.12
			hero.mods["special_dmg_mult"] = float(hero.mods["special_dmg_mult"]) + 0.12
		"shop_barrow_whetstone":
			hero.mods["crit_chance"] = float(hero.mods["crit_chance"]) + 0.10
			hero.mods["boss_dmg_mult"] = float(hero.mods["boss_dmg_mult"]) + 0.20
	shop_purchases.append("%s (%dg)" % [String(item["name"]), cost])
	AudioManager.play_sfx("pickup", 0.05, -4.0)
	GameEvents.toast_requested.emit("Purchased %s!" % String(item["name"]), Color("#fbbf24"))
	return true


func retreat_to_rivendell() -> void:
	if not run_over:
		_finish_run(false, "You retreated safely to Rivendell with your gathered Mithril.")


func _finish_run(victory: bool, reason: String) -> void:
	run_over = true
	set_run_paused(true)
	AudioManager.play_sfx("victory" if victory else "defeat", 0.03, -3.0)
	SaveManager.current_save["mithril"] = int(SaveManager.current_save.get("mithril", 0)) + mithril_earned
	var stats: Dictionary = SaveManager.current_save.get("stats", {})
	stats["total_kills"] = int(stats.get("total_kills", 0)) + kills
	if victory:
		stats["runs_cleared"] = int(stats.get("runs_cleared", 0)) + 1
	SaveManager.current_save["stats"] = stats
	var onb: Dictionary = SaveManager.current_save.get("onboarding", {})
	onb["completed"] = true
	SaveManager.current_save["onboarding"] = onb
	SaveManager.persist()
	GameEvents.run_finished.emit({
		"victory": victory, "reason": reason, "act_reached": act_index + 1,
		"biome_name": String(current_biome.get("short_name", "Middle-earth")),
		"chambers_cleared": total_chambers_cleared, "kills": kills, "gold": gold,
		"mithril_earned": mithril_earned, "total_mithril": int(SaveManager.current_save.get("mithril", 0)),
		"run_time": run_time, "new_unlocks": new_unlocks,
		"mirror_tip": not bool(onb.get("mirror_guided", false)) and int(SaveManager.current_save.get("mithril", 0)) >= 20,
	})


func _reset_fog_of_war() -> void:
	fog_grid.resize(FOG_COLS * FOG_ROWS)
	for i in range(fog_grid.size()):
		fog_grid[i] = 0


func _update_fog_of_war() -> void:
	if not is_instance_valid(hero):
		return
	var nx := clampf((hero.global_position.x + arena_half.x) / (arena_half.x * 2.0), 0.0, 0.999)
	var ny := clampf((hero.global_position.z + arena_half.y) / (arena_half.y * 2.0), 0.0, 0.999)
	var cx := int(nx * float(FOG_COLS))
	var cy := int(ny * float(FOG_ROWS))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var tx := cx + dx
			var ty := cy + dy
			if tx >= 0 and tx < FOG_COLS and ty >= 0 and ty < FOG_ROWS:
				fog_grid[ty * FOG_COLS + tx] = 1


func _pick_safe_spawn_pos() -> Vector3:
	for _try in range(18):
		var px := randf_range(-arena_half.x + 3.0, arena_half.x - 3.0)
		var pz := randf_range(-arena_half.y + 3.0, arena_half.y - 6.5)
		var cand := Vector3(px, 0.0, pz)
		if is_instance_valid(hero) and Vector2(cand.x - hero.global_position.x, cand.z - hero.global_position.z).length() < 7.0:
			continue
		var blocked := false
		for w in walls:
			var wp: Vector3 = w["pos"]
			var ws: Vector3 = w["size"]
			if absf(cand.x - wp.x) < ws.x * 0.5 + 1.1 and absf(cand.z - wp.z) < ws.z * 0.5 + 1.1:
				blocked = true
				break
		if not blocked:
			return cand
	return Vector3(0.0, 0.0, -7.5)


func _cleanup_lists() -> void:
	for i in range(active_enemies.size() - 1, -1, -1):
		if not is_instance_valid(active_enemies[i]) or not active_enemies[i].get("alive"):
			active_enemies.remove_at(i)
	for i in range(active_bosses.size() - 1, -1, -1):
		if not is_instance_valid(active_bosses[i]) or not active_bosses[i].get("alive"):
			active_bosses.remove_at(i)
	for i in range(active_allies.size() - 1, -1, -1):
		if not is_instance_valid(active_allies[i]) or not active_allies[i].get("alive"):
			active_allies.remove_at(i)
