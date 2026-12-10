extends Node2D
## Complete Playable 4-Act Dungeon Run Engine for Shadows of Middle-earth (Godot 4.7 Edition).
## Manages Biome Arenas, Multi-Chamber Walls, Hazards, Destructible Barrels, Caches, Fog-of-War,
## Escalating Waves, Mini-Bosses, 4 Multi-Phase Bosses (with Frodo & Sam allies in Act I),
## Hobbit Camps, Act-Scaled Merry & Pippin Shop, Gold/Mithril Pickups, and Run Progression.

const RunCatalog := preload("res://src/data/RunCatalog.gd")
const LPC := preload("res://src/world/LPCSpriteHelper.gd")
const EnemyScript := preload("res://src/entities/enemies/EnemyUnit.gd")
const HobbitAllyScript := preload("res://src/entities/enemies/HobbitAlly.gd")
const BossScript := preload("res://src/entities/bosses/BossUnit.gd")
const HeroScript := preload("res://src/entities/hero/HeroController.gd")
const ProjectileScript := preload("res://src/vfx/ProjectileManager.gd")
const VFXScript := preload("res://src/vfx/SpecialVFXLayer.gd")

signal screen_flash_requested(color: Color, intensity: float)

const FOG_COLS := 16
const FOG_ROWS := 12

var hero: CharacterBody2D
var projectile_mgr: Node2D
var vfx_layer: Node2D
var camera: Camera2D
var arena_root: Node2D
var entities_root: Node2D
var canvas_mod: CanvasModulate
var floor_layer: Node2D
var brazier_lights: Array[PointLight2D] = []
var hit_stop_timer: float = 0.0
var hit_stop_cooldown: float = 0.0
var _hitstop_frozen: bool = false
var camera_trauma: float = 0.0
var celebration_timer: float = 0.0
var celebration_firework_tick: float = 0.0
var celebration_color: Color = Color("#fde047")
var pending_auto_boon_timer: float = 0.0
var pending_auto_boon_giver: Dictionary = {}
var active_power_effects: Array[Dictionary] = []
var pending_power_offer: Dictionary = {}

# Run State
var act_index: int = 0
var chamber_in_act: int = 1 # 1..3 combat, 4 boss
var chamber_kind: String = "combat" # combat, hobbit, shop, boss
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

# Arena Geometry & Interactive Props
var arena_half: Vector2 = Vector2(960.0, 660.0)
var walls: Array[Dictionary] = []
var pillars: Array[Dictionary] = []
var hazards: Array[Dictionary] = []
var barrels: Array[Dictionary] = []
var caches: Array[Dictionary] = []
var braziers: Array[Vector2] = []
var pickups: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var room_pedestal: Dictionary = {} # Boon orb / Hobbit NPC / Shop Cart
var fog_grid: PackedByteArray = PackedByteArray()

# Wave & Encounter State
var active_enemies: Array[Node2D] = []
var active_bosses: Array[Node2D] = []
var active_allies: Array[Node2D] = []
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
var post_unpause_grace: float = 0.0


func _ready() -> void:
	z_index = 0
	canvas_mod = CanvasModulate.new()
	canvas_mod.color = Color("#b8c8ba")
	add_child(canvas_mod)

	floor_layer = Node2D.new()
	floor_layer.z_index = -20
	add_child(floor_layer)

	arena_root = Node2D.new()
	arena_root.y_sort_enabled = true
	arena_root.z_index = 2
	add_child(arena_root)

	entities_root = Node2D.new()
	entities_root.y_sort_enabled = true
	entities_root.z_index = 5
	add_child(entities_root)

	projectile_mgr = ProjectileScript.new()
	projectile_mgr.z_index = 25
	add_child(projectile_mgr)

	vfx_layer = VFXScript.new()
	vfx_layer.z_index = 40
	add_child(vfx_layer)

	# Initialize Hero with Mirror of Galadriel bonuses!
	hero = HeroScript.new()
	hero.is_hub_mode = false
	hero.vfx_layer = vfx_layer
	hero.proj_manager = projectile_mgr
	hero.enemies_provider = Callable(self, "get_combat_targets")
	hero.camera_shake_cb = Callable(self, "add_camera_shake")
	hero.hero_died.connect(_on_hero_died)
	hero.hero_damaged.connect(_on_hero_damaged)
	hero.ring_toggled.connect(_on_ring_toggled)
	hero.cast_power_triggered.connect(_execute_cast_power)
	entities_root.add_child(hero)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.zoom = Vector2(1.04, 1.04)
	hero.add_child(camera)
	camera.make_current()

	var hero_id := String(SaveManager.current_save.get("selected_hero_id", "aragorn"))
	var weapon_id := String(SaveManager.current_save.get("selected_weapon_id", "sword"))
	var is_mythic_h: bool = DataRegistry.is_hero_mythic(hero_id)
	if is_mythic_h:
		weapon_id = String(DataRegistry.get_hero(hero_id).get("embedded_weapon_id", weapon_id))
	var mirror_totals: Dictionary = {} if is_mythic_h else DataRegistry.get_hero_mirror_totals(hero_id)
	var run_mods: Dictionary = RunCatalog.create_base_run_mods(hero_id, mirror_totals, 0 if is_mythic_h else SaveManager.get_hero_skill_rank(hero_id, "star_arrows"))
	hero.apply_loadout(hero_id, weapon_id, run_mods)
	if not is_mythic_h:
		hero.max_hp = float(int(hero.hero_data["max_hp"]) + int(hero.mods.get("bonus_max_hp", 0)))
		hero.hp = hero.max_hp
		hero.shield = float(hero.mods.get("room_shield", 0))
		hero.death_defiances = int(hero.mods.get("extra_lives", 0))
	gold = int(hero.mods.get("start_gold", 15))

	projectile_mgr.hero_ref = hero
	projectile_mgr.vfx_layer = vfx_layer
	projectile_mgr.enemies_provider = Callable(self, "get_combat_targets")
	projectile_mgr.allies_provider = Callable(self, "get_alive_allies")

	# Record run attempt in save stats
	var stats: Dictionary = SaveManager.current_save.get("stats", {})
	stats["runs_attempted"] = int(stats.get("runs_attempted", 0)) + 1
	SaveManager.current_save["stats"] = stats
	SaveManager.persist()

	if not GameEvents.hitstop_requested.is_connected(_on_hitstop_requested):
		GameEvents.hitstop_requested.connect(_on_hitstop_requested)

	start_chamber(0, 1, "combat")


func _exit_tree() -> void:
	if GameEvents.hitstop_requested.is_connected(_on_hitstop_requested):
		GameEvents.hitstop_requested.disconnect(_on_hitstop_requested)


func _on_hitstop_requested(duration: float, shake: float = 0.0, priority: bool = false) -> void:
	if is_paused or run_over:
		return
	if shake > 0.0:
		add_camera_shake(shake)
	trigger_hit_stop(duration, priority)


func _process(delta: float) -> void:
	if run_over:
		return
	if post_unpause_grace > 0.0:
		post_unpause_grace = maxf(0.0, post_unpause_grace - delta)
	if post_unpause_grace <= 0.0 and (Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("inspect_build")):
		if not is_paused:
			set_run_paused(true)
			return
		elif UITheme.get_active_modal_root() == null:
			set_run_paused(false)
			return
	if is_paused:
		return

	if hit_stop_cooldown > 0.0:
		hit_stop_cooldown = maxf(0.0, hit_stop_cooldown - delta)

	if hit_stop_timer > 0.0:
		hit_stop_timer = maxf(0.0, hit_stop_timer - delta)
		if not _hitstop_frozen:
			_set_combat_frozen(true)
		# Keep camera punch & impact vibration alive at full 60fps during hitstop!
		if camera_trauma > 0.01 and is_instance_valid(camera):
			var mag_hs := camera_trauma * camera_trauma * 18.0
			camera.offset = Vector2(randf_range(-mag_hs, mag_hs), randf_range(-mag_hs, mag_hs))
			camera_trauma = maxf(0.0, camera_trauma - delta * 2.2)
		if hit_stop_timer <= 0.0:
			_set_combat_frozen(false)
		return
	elif _hitstop_frozen:
		_set_combat_frozen(false)

	_time += delta
	run_time += delta
	# Joyful Room-Clear & Boss-Victory Fireworks + Auto-Open Boon Draft!
	if celebration_timer > 0.0:
		celebration_timer = maxf(0.0, celebration_timer - delta)
		celebration_firework_tick -= delta
		if celebration_firework_tick <= 0.0 and is_instance_valid(hero) and vfx_layer != null:
			celebration_firework_tick = 0.28
			var off := Vector2(randf_range(-240.0, 240.0), randf_range(-160.0, 120.0))
			var burst_col := celebration_color if randf() < 0.55 else Color("#fde047")
			vfx_layer.spawn_burst(hero.global_position + off, burst_col, 16, 210.0, 4.5, 0.55)
			vfx_layer.spawn_shockwave(hero.global_position + off, 95.0, burst_col, 0.42, 4.0)
	if pending_auto_boon_timer > 0.0:
		pending_auto_boon_timer -= delta
		if pending_auto_boon_timer <= 0.0 and not boon_claimed and not run_over:
			var g := pending_auto_boon_giver
			pending_auto_boon_giver = {}
			open_boon_draft(g)
	for i in range(brazier_lights.size()):
		if is_instance_valid(brazier_lights[i]):
			brazier_lights[i].energy = 1.45 + sin(_time * 9.5 + float(i) * 1.9) * 0.25
	if camera_trauma > 0.01 and is_instance_valid(camera):
		var mag := camera_trauma * camera_trauma * 18.0
		camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		camera_trauma = maxf(0.0, camera_trauma - delta * 2.8)
	elif is_instance_valid(camera):
		camera.offset = Vector2.ZERO
	_update_fog_of_war()
	_update_pickups(delta)
	_update_hazards(delta)
	_update_barrels_from_attacks()
	_update_power_effects(delta)
	_update_nearby_prompt()

	if post_unpause_grace <= 0.0 and Input.is_action_just_pressed("interact") and not nearby_prompt.is_empty():
		trigger_nearby_interaction()

	# Clean dead entries & check wave / room clear
	_cleanup_lists()
	if chamber_kind == "combat" and not room_cleared:
		if active_enemies.is_empty():
			if current_wave_idx < pending_waves.size():
				_spawn_next_wave()
			else:
				_on_combat_room_cleared()

	# Check Saruman's Orthanc immune barrier drop when his Uruks fall
	if chamber_kind == "boss":
		for b in active_bosses:
			if is_instance_valid(b) and b.boss_id == "saruman" and b.shield_immune:
				if active_enemies.is_empty():
					b.shield_immune = false
					GameEvents.toast_requested.emit("! ORTHANC BARRIER SHATTERED — Strike Saruman now!", Color("#fde047"))
					vfx_layer.spawn_ring(b.global_position, 175.0, Color("#fde047"), 6.0, 0.45)

	queue_redraw()


func _set_combat_frozen(frozen: bool) -> void:
	_hitstop_frozen = frozen
	var active := (not frozen) and (not is_paused)
	if is_instance_valid(hero):
		hero.set_physics_process(active)
	for e in active_enemies:
		if is_instance_valid(e):
			e.set_physics_process(active)
	for b in active_bosses:
		if is_instance_valid(b):
			b.set_physics_process(active)
	for a in active_allies:
		if is_instance_valid(a):
			a.set_physics_process(active)
	if is_instance_valid(projectile_mgr):
		projectile_mgr.set_physics_process(active)


func set_run_paused(paused: bool) -> void:
	is_paused = paused
	if not paused:
		hit_stop_timer = 0.0
		_hitstop_frozen = false
		post_unpause_grace = 0.26
	if is_instance_valid(hero):
		if paused:
			hero.velocity = Vector2.ZERO
			hero.is_charging = false
		else:
			hero.absorb_post_modal_input(0.24)
		hero.input_locked = paused
		hero.set_physics_process(not paused)
	for e in active_enemies:
		if is_instance_valid(e):
			e.set_physics_process(not paused)
	for b in active_bosses:
		if is_instance_valid(b):
			b.set_physics_process(not paused)
	for a in active_allies:
		if is_instance_valid(a):
			a.set_physics_process(not paused)
	if is_instance_valid(projectile_mgr):
		projectile_mgr.set_process(not paused)
		projectile_mgr.set_physics_process(not paused)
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
	projectile_mgr.clear_all()

	# Clear old entities & arena colliders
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
	for child in floor_layer.get_children():
		child.queue_free()
	brazier_lights.clear()
	hit_stop_timer = 0.0
	camera_trauma = 0.0
	celebration_timer = 0.0
	pending_auto_boon_timer = 0.0
	pending_auto_boon_giver = {}
	_clear_power_effects()

	# Record best act reached
	var stats: Dictionary = SaveManager.current_save.get("stats", {})
	if act_index + 1 > int(stats.get("best_act_reached", 1)):
		stats["best_act_reached"] = act_index + 1
		SaveManager.current_save["stats"] = stats
		SaveManager.persist()

	# Apply start-of-chamber Mirror/Boon Shield & Heal
	var r_shield: int = int(hero.mods.get("room_shield", 0))
	if r_shield > 0:
		hero.shield = maxi(hero.shield, r_shield)
	var r_heal: int = int(hero.mods.get("room_heal", 0))
	if total_chambers_cleared > 0 and r_heal > 0:
		hero.hp = mini(hero.max_hp, hero.hp + r_heal)

	# Set Arena Dimensions & Moody Children-of-Morta Lighting
	arena_half = Vector2(960.0, 660.0) if kind == "combat" else Vector2(780.0, 480.0)
	projectile_mgr.arena_bounds = Rect2(-arena_half, arena_half * 2.0)
	var amb: Color = current_biome.get("ambient", Color("#a9c4b4"))
	canvas_mod.color = amb.darkened(0.12)
	_reset_fog_of_war()
	_build_chamber_geometry(kind)

	# Place hero at Southern Entry
	hero.global_position = Vector2(0.0, arena_half.y - 125.0)
	hero.velocity = Vector2.ZERO

	# Setup Encounter Content & Music
	if kind == "combat":
		AudioManager.set_theme(String(current_biome.get("music", "amon_hen")))
		var rnames: Array = current_biome.get("room_names", ["Dark Halls"])
		current_room_title = String(rnames[(chamber_in_act - 1) % rnames.size()])
		var act_waves: Array = current_biome.get("waves", [])
		var wave_set: Array = act_waves[(chamber_in_act - 1) % act_waves.size()]
		pending_waves = wave_set.duplicate(true)
		total_waves = pending_waves.size()
		_spawn_next_wave()
		# Guarantee a Mini-Boss in Chamber 2 or 3 for exciting progression!
		if chamber_in_act == 2:
			_spawn_miniboss()
		GameEvents.chamber_banner_requested.emit(
			"ACT %d • CHAMBER %d/4" % [act_index + 1, chamber_in_act],
			current_room_title,
			current_biome.get("brazier", Color("#fbbf24"))
		)
	elif kind == "hobbit":
		AudioManager.set_theme("hobbit")
		visited_hobbit_this_act = true
		room_cleared = true
		# Guarantee Frodo appears when this is the pre-boss sanctuary respite!
		if chamber_in_act >= 3:
			current_hobbit = RunCatalog.HOBBIT_ENCOUNTERS[0] # Frodo Baggins
		else:
			current_hobbit = RunCatalog.HOBBIT_ENCOUNTERS[randi() % RunCatalog.HOBBIT_ENCOUNTERS.size()]
		current_room_title = "Fellowship Camp — %s" % String(current_hobbit["name"])
		room_pedestal = {"kind": "hobbit", "pos": Vector2(0.0, -40.0), "label": "Talk to %s" % String(current_hobbit["name"]), "color": current_hobbit["color"]}
		_spawn_pedestal_visuals("hobbit", Vector2(0.0, -40.0), current_hobbit["color"])
		_spawn_exit_doors()
		GameEvents.chamber_banner_requested.emit("SHADE OF THE SHIRE", current_room_title, Color("#86efac"))
	elif kind == "shop":
		AudioManager.set_theme("hobbit")
		visited_shop_this_act = true
		room_cleared = true
		current_room_title = "Merry & Pippin's Second Breakfast Cart"
		room_pedestal = {"kind": "shop", "pos": Vector2(0.0, -40.0), "label": "Browse Merry & Pippin's Cart", "color": Color("#f7a959")}
		_spawn_pedestal_visuals("shop", Vector2(0.0, -40.0), Color("#f7a959"))
		_spawn_exit_doors()
		GameEvents.chamber_banner_requested.emit("SECOND BREAKFAST CART", "Act %d Supply Prices" % [act_index + 1], Color("#f7a959"))
	elif kind == "boss":
		AudioManager.set_theme("boss")
		current_room_title = String(current_biome.get("boss_room_name", "Boss Arena"))
		_spawn_act_boss(String(current_biome["boss_id"]))


func _build_chamber_geometry(kind: String) -> void:
	# Outer solid boundary walls
	var t := 56.0
	var hw := arena_half.x
	var hh := arena_half.y
	_add_solid_rect(Vector2(0.0, -hh - t * 0.5), Vector2(hw * 2.0 + t * 2.0, t))
	_add_solid_rect(Vector2(0.0, hh + t * 0.5), Vector2(hw * 2.0 + t * 2.0, t))
	_add_solid_rect(Vector2(-hw - t * 0.5, 0.0), Vector2(t, hh * 2.0 + t * 2.0))
	_add_solid_rect(Vector2(hw + t * 0.5, 0.0), Vector2(t, hh * 2.0 + t * 2.0))

	if kind == "combat":
		# Distinct multi-chamber interior walls & pillars per chamber_in_act!
		if chamber_in_act == 1:
			walls = [
				{"pos": Vector2(-410.0, 210.0), "size": Vector2(420.0, 62.0)},
				{"pos": Vector2(410.0, 210.0), "size": Vector2(420.0, 62.0)},
				{"pos": Vector2(-440.0, -210.0), "size": Vector2(420.0, 62.0)},
				{"pos": Vector2(440.0, -210.0), "size": Vector2(420.0, 62.0)},
			]
			pillars = [{"pos": Vector2(-220.0, 0.0), "r": 30.0}, {"pos": Vector2(220.0, 0.0), "r": 30.0}]
		elif chamber_in_act == 2:
			walls = [
				{"pos": Vector2(-460.0, 0.0), "size": Vector2(68.0, 390.0)},
				{"pos": Vector2(460.0, 0.0), "size": Vector2(68.0, 390.0)},
				{"pos": Vector2(0.0, -255.0), "size": Vector2(360.0, 62.0)},
			]
			pillars = [{"pos": Vector2(0.0, 30.0), "r": 38.0}, {"pos": Vector2(-720.0, -280.0), "r": 30.0}, {"pos": Vector2(720.0, 280.0), "r": 30.0}]
		else:
			walls = [
				{"pos": Vector2(-340.0, -80.0), "size": Vector2(320.0, 62.0)},
				{"pos": Vector2(340.0, 80.0), "size": Vector2(320.0, 62.0)},
			]
			pillars = [{"pos": Vector2(-560.0, -320.0), "r": 32.0}, {"pos": Vector2(560.0, -320.0), "r": 32.0}, {"pos": Vector2(-560.0, 320.0), "r": 32.0}, {"pos": Vector2(560.0, 320.0), "r": 32.0}]

		# Biome hazards (gentler in Act I Chamber 1 so new players learn layouts before hazard bursts)
		var haz_type := "spike_grate" if act_index == 0 else ("frost_mist" if act_index == 1 else ("lava_pool" if act_index == 2 else "morgul_curse"))
		var haz_dps: float = 9.0 if (act_index == 0 and chamber_in_act == 1) else (14.0 + float(act_index) * 4.5)
		hazards = [
			{"pos": Vector2(-320.0, -20.0), "r": 76.0, "type": haz_type, "dps": haz_dps},
			{"pos": Vector2(320.0, 20.0), "r": 76.0, "type": haz_type, "dps": haz_dps},
		]
		# Destructible Explosive Barrels / Magma Crystals
		var b_type := "oil_barrel" if act_index <= 1 else ("powder_keg" if act_index == 2 else "magma_crystal")
		barrels = [
			{"pos": Vector2(-180.0, 140.0), "hp": 25.0, "alive": true, "type": b_type},
			{"pos": Vector2(180.0, 140.0), "hp": 25.0, "alive": true, "type": b_type},
			{"pos": Vector2(-680.0, -140.0), "hp": 25.0, "alive": true, "type": b_type},
			{"pos": Vector2(680.0, -140.0), "hp": 25.0, "alive": true, "type": b_type},
		]
		# Randomized Curious Environmental Discovery Objects (Chests, Crates, Runestones, Relics, Ore Veins, Satchels!)
		caches = _generate_curious_caches(kind)
		braziers = [Vector2(-640.0, -440.0), Vector2(640.0, -440.0), Vector2(-640.0, 440.0), Vector2(640.0, 440.0), Vector2(-190.0, -480.0), Vector2(190.0, -480.0)]
	elif kind == "boss":
		pillars = [
			{"pos": Vector2(-410.0, -190.0), "r": 32.0}, {"pos": Vector2(410.0, -190.0), "r": 32.0},
			{"pos": Vector2(-410.0, 190.0), "r": 32.0}, {"pos": Vector2(410.0, 190.0), "r": 32.0},
		]
		barrels = [
			{"pos": Vector2(-560.0, 0.0), "hp": 25.0, "alive": true, "type": "oil_barrel" if act_index < 2 else "magma_crystal"},
			{"pos": Vector2(560.0, 0.0), "hp": 25.0, "alive": true, "type": "oil_barrel" if act_index < 2 else "magma_crystal"},
		]
		caches = _generate_curious_caches(kind)
		braziers = [Vector2(-590.0, -310.0), Vector2(590.0, -310.0), Vector2(-590.0, 310.0), Vector2(590.0, 310.0)]
	else:
		# Peaceful Hobbit Camp or Merry & Pippin Supply Cart clearing
		braziers = [Vector2(-240.0, -140.0), Vector2(240.0, -140.0), Vector2(-240.0, 140.0), Vector2(240.0, 140.0)]

	# Create physics colliders & handcrafted LPC pixel-art dungeon visuals!
	_build_pixel_floor_and_perimeter(hw, hh)
	var wall_tint: Color = current_biome.get("wall_top", Color("#5c6d63")).lightened(0.32)
	for w in walls:
		_add_solid_rect(w["pos"], w["size"])
		_add_pixel_wall_visual(w["pos"], w["size"], wall_tint)
	for p in pillars:
		_add_solid_circle(p["pos"], float(p["r"]))
		var pil := LPC.make_pixel_sprite("castlewalls.png", Rect2(0, 16, 32, 160), Vector2(2.0, 1.0), wall_tint)
		pil.position = (p["pos"] as Vector2) + Vector2(0.0, -46.0)
		arena_root.add_child(pil)

	# Standing LPC Pixel-Art Braziers + Flickering PointLight2D!
	var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png") if ResourceLoader.exists("res://assets/sprites/vfx/light_radial.png") else null
	for bp in braziers:
		var br_sp := LPC.make_pixel_sprite("castle_lightsources.png", Rect2(118, 10, 20, 96), Vector2(1.5, 1.3), Color.WHITE)
		br_sp.position = bp + Vector2(0.0, -42.0)
		arena_root.add_child(br_sp)
		if light_tex != null:
			var pl := PointLight2D.new()
			pl.position = bp + Vector2(0.0, -78.0)
			pl.texture = light_tex
			pl.texture_scale = 2.6
			pl.energy = 1.55
			pl.color = current_biome.get("brazier", Color("#ffaa44"))
			arena_root.add_child(pl)
			brazier_lights.append(pl)

	# Pixel-art LPC Barrels & Caches!
	for b in barrels:
		var b_node: Sprite2D
		if String(b["type"]) == "magma_crystal":
			b_node = LPC.make_pixel_sprite("lava.png", Rect2(32, 96, 32, 32), Vector2(1.3, 1.5), Color("#ff7024"))
		else:
			b_node = LPC.make_pixel_sprite("barrel.png", Rect2(0, 8, 32, 42), Vector2(1.45, 1.45), Color("#d9a373") if String(b["type"]) == "oil_barrel" else Color("#9e7a64"))
		b_node.position = (b["pos"] as Vector2) + Vector2(0.0, -10.0)
		arena_root.add_child(b_node)
		b["node"] = b_node

	for c in caches:
		var c_node: Sprite2D
		var ct := String(c["type"])
		var glow_col := Color("#fde047")
		if ct == "gold_chest":
			c_node = LPC.make_pixel_sprite("chests.png", Rect2(0, 0, 32, 32), Vector2(1.75, 1.75), Color("#f5d790"))
			glow_col = Color("#fbbf24")
		elif ct == "supply_crates":
			c_node = LPC.make_pixel_sprite("barrel.png", Rect2(64, 0, 64, 64), Vector2(1.15, 1.15), Color("#b89c74"))
			glow_col = Color("#86efac")
		elif ct == "forgotten_urn":
			c_node = LPC.make_pixel_sprite("inside.png", Rect2(0, 0, 64, 64), Vector2(1.05, 1.05), Color("#c4b5a0"))
			glow_col = Color("#7dd3fc")
		elif ct == "runestone":
			c_node = LPC.make_pixel_sprite("castlewalls.png", Rect2(0, 16, 32, 96), Vector2(1.15, 0.72), Color("#9fd4e8"))
			glow_col = Color("#c084fc")
		elif ct == "lembas_cache":
			c_node = LPC.make_pixel_sprite("vendors_table.png", Rect2(0, 0, 96, 96), Vector2(0.70, 0.65), Color("#9ad9a8"))
			glow_col = Color("#4ade80")
		elif ct == "power_relic" or ct == "power_drop":
			c_node = LPC.make_pixel_sprite("castlewalls.png", Rect2(0, 16, 32, 96), Vector2(1.05, 0.65), Color("#7dd3fc"))
			glow_col = c.get("power", {}).get("color", Color("#7dd3fc"))
		else:
			c_node = LPC.make_pixel_sprite("rock.png", Rect2(0, 0, 64, 64), Vector2(1.10, 1.10), Color("#8cc8e8"))
			glow_col = Color("#38bdf8")
		c_node.position = (c["pos"] as Vector2) + Vector2(0.0, -8.0)
		arena_root.add_child(c_node)
		c["node"] = c_node
		c["glow_color"] = glow_col
		if light_tex != null:
			var cpl := PointLight2D.new()
			cpl.position = (c["pos"] as Vector2) + Vector2(0.0, -10.0)
			cpl.texture = light_tex
			cpl.color = glow_col
			cpl.energy = 1.25
			cpl.texture_scale = 1.65
			arena_root.add_child(cpl)
			c["light"] = cpl


func _generate_curious_caches(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pool: Array[Dictionary] = [
		{"type": "gold_chest", "label": "Pry Open Iron-Bound Strongbox"},
		{"type": "supply_crates", "label": "Rummage Abandoned Supply Crates"},
		{"type": "forgotten_urn", "label": "Inspect Ancient Carved Relic"},
		{"type": "runestone", "label": "Examine Weathered Elven Runestone"},
		{"type": "mithril_cache", "label": "Chip Glinting Mithril Vein"},
		{"type": "lembas_cache", "label": "Search Hidden Shire Travel Bundle"},
	]
	pool.shuffle()
	var want_count := 1 if kind == "boss" else 2
	var chosen: Array[Dictionary] = []
	if kind == "boss":
		chosen.append({"type": "lembas_cache", "label": "Search Hidden Shire Travel Bundle"})
	else:
		var include_power: bool = (act_index == 0 and chamber_in_act == 1) or (randf() < 0.45)
		if include_power:
			chosen.append({"type": "power_relic", "label": "Inspect Glowing Middle-earth Relic"})
		for i in range(mini(want_count - chosen.size(), pool.size())):
			chosen.append(pool[i])

	var hw := arena_half.x - 125.0
	var hh := arena_half.y - 125.0
	for item in chosen:
		var placed := Vector2(randf_range(-hw, hw), randf_range(-hh, hh - 100.0))
		for _attempt in range(28):
			var cand := Vector2(randf_range(-hw, hw), randf_range(-hh, hh - 80.0))
			if cand.distance_to(Vector2(0.0, arena_half.y - 125.0)) < 260.0:
				continue
			if cand.distance_to(Vector2(0.0, -40.0)) < 170.0:
				continue
			var bad := false
			for w in walls:
				var r := Rect2((w["pos"] as Vector2) - (w["size"] as Vector2) * 0.5 - Vector2(52.0, 52.0), (w["size"] as Vector2) + Vector2(104.0, 104.0))
				if r.has_point(cand):
					bad = true
					break
			if bad:
				continue
			for p in pillars:
				if cand.distance_to(p["pos"]) < float(p["r"]) + 70.0:
					bad = true
					break
			if bad:
				continue
			for h in hazards:
				if cand.distance_to(h["pos"]) < float(h["r"]) + 60.0:
					bad = true
					break
			if bad:
				continue
			for prev in out:
				if cand.distance_to(prev["pos"]) < 260.0:
					bad = true
					break
			if not bad:
				placed = cand
				break
		out.append({
			"pos": placed,
			"type": String(item["type"]),
			"opened": false,
			"label": String(item["label"]),
		})
	return out


func _build_pixel_floor_and_perimeter(hw: float, hh: float) -> void:
	var floor_b: Color = current_biome.get("floor_b", Color("#1b2720"))
	var void_bg := ColorRect.new()
	void_bg.color = floor_b.darkened(0.75)
	void_bg.position = Vector2(-hw - 700.0, -hh - 500.0)
	void_bg.size = Vector2(hw * 2.0 + 1400.0, hh * 2.0 + 1000.0)
	floor_layer.add_child(void_bg)

	var floor_tint: Color = current_biome.get("floor_a", Color("#2a3b30")).lightened(0.55)
	var wall_tint: Color = current_biome.get("wall_top", Color("#4e5e54")).lightened(0.40)
	var floor_tex: AtlasTexture
	if act_index == 3:
		floor_tex = LPC.get_tile_atlas("lavarock.png", Rect2(32, 96, 32, 32))
	elif act_index == 1:
		floor_tex = LPC.get_tile_atlas("castlefloors.png", Rect2(48, 48, 64, 64))
	else:
		floor_tex = LPC.get_tile_atlas("castlefloors.png", Rect2(160, 192, 64, 64))
	var step := 128.0 if act_index != 3 else 96.0
	var scl := Vector2(2.0, 2.0) if act_index != 3 else Vector2(3.0, 3.0)
	var x := -hw
	while x < hw:
		var y := -hh
		while y < hh:
			var sp := Sprite2D.new()
			sp.texture = floor_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = scl
			sp.position = Vector2(x + step * 0.5, y + step * 0.5)
			sp.modulate = floor_tint
			floor_layer.add_child(sp)
			y += step
		x += step

	# Carved Stone North Perimeter Wall!
	var wall_file := "dungeon.png" if act_index >= 2 else "castlewalls.png"
	var wall_rect := Rect2(0, 0, 96, 96) if act_index >= 2 else Rect2(32, 208, 64, 96)
	var wall_tex := LPC.get_tile_atlas(wall_file, wall_rect)
	var seg_w := 128.0
	var wx := -hw
	while wx < hw:
		var wsp := Sprite2D.new()
		wsp.texture = wall_tex
		wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wsp.scale = Vector2(seg_w / wall_rect.size.x, 1.15)
		wsp.position = Vector2(wx + seg_w * 0.5, -hh - 26.0)
		wsp.modulate = wall_tint
		floor_layer.add_child(wsp)
		wx += seg_w


func _add_pixel_wall_visual(center: Vector2, sz: Vector2, tint: Color) -> void:
	var wall_file := "dungeon.png" if act_index >= 2 else "castlewalls.png"
	var wall_rect := Rect2(0, 0, 96, 96) if act_index >= 2 else Rect2(32, 208, 64, 96)
	var tex := LPC.get_tile_atlas(wall_file, wall_rect)
	var cols := maxi(1, int(round(sz.x / 96.0)))
	var rows := maxi(1, int(round(sz.y / 80.0)))
	var cw := sz.x / float(cols)
	var ch := sz.y / float(rows)
	for cx in range(cols):
		for cy in range(rows):
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.scale = Vector2(cw / wall_rect.size.x, (ch + 16.0) / wall_rect.size.y)
			sp.position = Vector2(center.x - sz.x * 0.5 + (float(cx) + 0.5) * cw, center.y - sz.y * 0.5 + (float(cy) + 0.5) * ch - 8.0)
			sp.modulate = tint
			arena_root.add_child(sp)


func _spawn_pedestal_visuals(kind: String, pos: Vector2, accent: Color) -> void:
	if kind == "hobbit":
		var h_key := String(current_hobbit.get("id", "frodo"))
		var sprite_key := "sam" if h_key == "sam" else "frodo"
		var hob := LPC.make_animated_sprite(sprite_key, 1.62, -22.0)
		hob.position = pos + Vector2(-42.0, -24.0)
		if h_key == "bilbo":
			hob.modulate = Color("#f6e0b5")
		arena_root.add_child(hob)
		var bar := LPC.make_pixel_sprite("barrel.png", Rect2(0, 8, 32, 42), Vector2(1.35, 1.35))
		bar.position = pos + Vector2(68.0, 6.0)
		arena_root.add_child(bar)
	elif kind == "shop":
		# Merry & Pippin stand clearly side-by-side behind a sleek low wooden supply counter (ZERO overlap!)
		var merry := LPC.make_animated_sprite("frodo", 1.58, -22.0)
		merry.position = pos + Vector2(-46.0, -34.0)
		merry.modulate = Color("#b8f5c8")
		arena_root.add_child(merry)
		var pippin := LPC.make_animated_sprite("sam", 1.58, -22.0)
		pippin.position = pos + Vector2(46.0, -34.0)
		pippin.modulate = Color("#ffe7b3")
		arena_root.add_child(pippin)
		# Sleek cropped wooden counter placed cleanly BELOW Merry & Pippin (+60px vertical clearance)
		var tbl := LPC.make_pixel_sprite("vendors_table.png", Rect2(0, 56, 96, 40), Vector2(1.28, 0.88))
		tbl.position = pos + Vector2(0.0, 26.0)
		arena_root.add_child(tbl)
		var bar_l := LPC.make_pixel_sprite("barrel.png", Rect2(0, 8, 32, 42), Vector2(1.35, 1.35))
		bar_l.position = pos + Vector2(-112.0, 10.0)
		arena_root.add_child(bar_l)
		var ch := LPC.make_pixel_sprite("chests.png", Rect2(0, 0, 32, 32), Vector2(1.45, 1.45), Color("#ffe4a0"))
		ch.position = pos + Vector2(112.0, 12.0)
		arena_root.add_child(ch)
	elif kind == "boon":
		var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png") if ResourceLoader.exists("res://assets/sprites/vfx/light_radial.png") else null
		if light_tex != null:
			var pl := PointLight2D.new()
			pl.position = pos
			pl.texture = light_tex
			pl.color = accent
			pl.energy = 1.8
			pl.texture_scale = 2.4
			arena_root.add_child(pl)


func add_camera_shake(amount: float) -> void:
	camera_trauma = minf(1.2, camera_trauma + clampf(amount / 18.0, 0.14, 0.65))


func trigger_hit_stop(duration: float = 0.042, priority: bool = false) -> void:
	if not priority and hit_stop_cooldown > 0.0:
		return
	var clamped := clampf(duration, 0.018, 0.095)
	if clamped > hit_stop_timer:
		hit_stop_timer = clamped
	if not priority:
		hit_stop_cooldown = 0.055
	if not _hitstop_frozen and not is_paused:
		_set_combat_frozen(true)


func _on_hero_damaged(_amount: int) -> void:
	trigger_hit_stop(0.050, true)
	add_camera_shake(9.5)
	screen_flash_requested.emit(Color("#ef4444"), 0.72)


func _add_solid_rect(center: Vector2, sz: Vector2) -> void:
	var sb := StaticBody2D.new()
	sb.position = center
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = sz
	col.shape = rect
	sb.add_child(col)
	arena_root.add_child(sb)


func _add_solid_circle(center: Vector2, radius: float) -> void:
	var sb := StaticBody2D.new()
	sb.position = center
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	col.shape = circle
	sb.add_child(col)
	arena_root.add_child(sb)


func _spawn_next_wave() -> void:
	if current_wave_idx >= pending_waves.size():
		return
	var wave_ids: Array = pending_waves[current_wave_idx]
	current_wave_idx += 1
	# Escalating Act difficulty curve: gentler Act I Ch.1 onboarding, steeper Acts II-IV challenge!
	var hp_scales: Array[float] = [1.0, 1.28, 1.62, 2.05]
	var dmg_scales: Array[float] = [0.95, 1.08, 1.22, 1.38]
	var act_scale: float = hp_scales[clampi(act_index, 0, hp_scales.size() - 1)]
	var dmg_scale: float = dmg_scales[clampi(act_index, 0, dmg_scales.size() - 1)]
	if act_index == 0 and chamber_in_act == 1:
		act_scale = 0.84
		dmg_scale = 0.78
	# Early-run mercy Mithril: reward surviving Wave 1 of Act I chambers so novices always progress!
	if act_index == 0 and current_wave_idx == 2:
		mithril_earned += 2
	for eid in wave_ids:
		_spawn_enemy(String(eid), _pick_safe_spawn_pos(), act_scale, false, dmg_scale)
	if current_wave_idx > 1:
		GameEvents.toast_requested.emit("[+] Wave %d / %d incoming!" % [current_wave_idx, total_waves], current_biome.get("brazier", Color("#fbbf24")))


func _spawn_enemy(eid: String, pos: Vector2, act_scale: float, hunt_allies: bool, dmg_scale: float = -1.0) -> Node2D:
	var def: Dictionary = RunCatalog.ENEMY_TYPES.get(eid, RunCatalog.ENEMY_TYPES["orc"])
	var unit := EnemyScript.new()
	unit.setup_from_def(def, act_scale, false, dmg_scale)
	unit.global_position = pos
	unit.hero_ref = hero
	unit.allies_ref = active_allies
	unit.hunt_allies = hunt_allies
	unit.projectile_mgr = projectile_mgr
	unit.vfx_layer = vfx_layer
	unit.died.connect(_on_enemy_died)
	entities_root.add_child(unit)
	active_enemies.append(unit)
	SaveManager.record_encounter("enemies", eid)
	return unit


func _spawn_miniboss() -> void:
	var mb_def: Dictionary = RunCatalog.pick_miniboss_for_act(act_index)
	var unit := EnemyScript.new()
	unit.setup_from_def(mb_def, 1.0, true)
	unit.global_position = Vector2(0.0, -340.0)
	unit.hero_ref = hero
	unit.allies_ref = active_allies
	unit.projectile_mgr = projectile_mgr
	unit.vfx_layer = vfx_layer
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
	boss.global_position = Vector2(0.0, -220.0)
	boss.hero_ref = hero
	boss.allies_ref = active_allies
	boss.projectile_mgr = projectile_mgr
	boss.vfx_layer = vfx_layer
	boss.arena_half = arena_half
	boss.boss_defeated.connect(_on_boss_defeated)
	boss.clone_requested.connect(_on_boss_clone_requested)
	boss.minions_requested.connect(_on_boss_minions_requested)
	entities_root.add_child(boss)
	active_bosses.append(boss)

	# Act I Corrupted Boromir: Spawn Frodo & Sam allies to protect!
	if boss_id == "boromir":
		for pair in [["frodo", Vector2(-210.0, 260.0)], ["sam", Vector2(210.0, 260.0)]]:
			var ally := HobbitAllyScript.new()
			ally.setup_hobbit(String(pair[0]), pair[1])
			ally.enemies_provider = Callable(self, "get_combat_targets")
			ally.vfx_layer = vfx_layer
			ally.arena_half = arena_half
			ally.ally_fell.connect(_on_hobbit_ally_fell)
			entities_root.add_child(ally)
			active_allies.append(ally)
		# Immediate Orc hunters chasing Frodo & Sam!
		_spawn_enemy("orc", Vector2(-340.0, -140.0), 1.0, true)
		_spawn_enemy("orc", Vector2(340.0, -140.0), 1.0, true)

	AudioManager.play_sfx("boss_roar", 0.04, -3.0)
	GameEvents.chamber_banner_requested.emit(String(def["name"]), String(def["subtitle"]), def["glow"])
	GameEvents.toast_requested.emit(String(def["quote"]), def["glow"])


func _on_boss_clone_requested(_parent: Node2D, clone_pos: Vector2, clone_hp: float) -> void:
	if active_bosses.size() >= 3:
		return
	var clone := BossScript.new()
	clone.setup_boss("nazgul", true, clone_hp)
	clone.global_position = clone_pos
	clone.hero_ref = hero
	clone.allies_ref = active_allies
	clone.projectile_mgr = projectile_mgr
	clone.vfx_layer = vfx_layer
	clone.arena_half = arena_half
	clone.boss_defeated.connect(_on_boss_defeated)
	entities_root.add_child(clone)
	active_bosses.append(clone)


func _on_boss_minions_requested(enemy_types: Array, hunt_allies: bool) -> void:
	if active_enemies.size() >= 8:
		return
	for eid in enemy_types:
		_spawn_enemy(String(eid), _pick_safe_spawn_pos(), 1.0 + float(act_index) * 0.12, hunt_allies)


func _on_enemy_died(unit: Node2D, g_drop: int, m_drop: int, is_mini: bool) -> void:
	kills += 1
	var kill_heal: int = int(hero.mods.get("kill_heal", 0))
	if kill_heal > 0 and hero.hp > 0:
		hero.hp = mini(hero.max_hp, hero.hp + kill_heal)
	_spawn_pickup(unit.global_position, "gold", g_drop)
	if m_drop > 0:
		_spawn_pickup(unit.global_position + Vector2(18.0, -10.0), "mithril", m_drop)
	if is_mini:
		# Mini-Bosses can drop powers up to 1 Act ahead as a rewarding elite discovery!
		var drop_p: Dictionary = RunCatalog.pick_random_cast_power(String(hero.equipped_cast_power.get("id", "")), mini(3, act_index + 1))
		var orb_pos: Vector2 = unit.global_position
		var p_node := LPC.make_pixel_sprite("castlewalls.png", Rect2(0, 16, 32, 96), Vector2(0.95, 0.58), drop_p.get("color", Color("#fbbf24")))
		p_node.position = orb_pos + Vector2(0.0, -8.0)
		arena_root.add_child(p_node)
		caches.append({
			"type": "power_drop",
			"pos": orb_pos,
			"opened": false,
			"label": "Claim Mini-Boss Power: %s" % String(drop_p["name"]),
			"power": drop_p,
			"node": p_node,
		})
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(orb_pos, 115.0, drop_p.get("color", Color("#fbbf24")), 0.48, 5.0)
		GameEvents.toast_requested.emit("[K] Mini-Boss dropped a Middle-earth Power: %s!" % String(drop_p["name"]), Color("#fbbf24"))


func _on_boss_defeated(boss_id: String, boss_node: Node2D) -> void:
	if boss_node.is_clone:
		GameEvents.toast_requested.emit("~ That Ringwraith was a phantom illusion! Keep hunting the true Nazgûl!", Color("#5eead4"))
		return

	# True Boss Defeated! Clear remaining clones & minions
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

	# Persist boss victory & Hero/Weapon/One Ring/Shrine unlocks!
	var def_map: Dictionary = SaveManager.current_save.get("defeated_bosses", {})
	var first_boss_clear: bool = not bool(def_map.get(boss_id, false))
	def_map[boss_id] = true
	SaveManager.current_save["defeated_bosses"] = def_map
	if first_boss_clear:
		var unlocked_mirror_names: Array[String] = []
		for msk in DataRegistry.MIRROR_TREE_SKILLS:
			if String(msk.get("requires_boss", "")) == boss_id:
				unlocked_mirror_names.append(String(msk["name"]))
		if not unlocked_mirror_names.is_empty():
			new_unlocks.append("Mirror of Galadriel Unlocked: %s!" % ", ".join(unlocked_mirror_names))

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
		celebration_timer = 2.0
		celebration_color = Color("#fbbf24")
		_finish_run(true, "You shattered Sauron's dominion at Mount Doom and saved Middle-earth!")
	else:
		# Grand Boss Victory Celebration Animation -> Auto-Open Victory Boon Draft!
		var giver: Dictionary = RunCatalog.BOON_GIVERS[randi() % RunCatalog.BOON_GIVERS.size()]
		room_pedestal = {"kind": "boon", "pos": Vector2(0.0, -40.0), "giver": giver, "label": "Claim %s's Victory Boon" % String(giver["name"]), "color": giver["color"]}
		_spawn_pedestal_visuals("boon", Vector2(0.0, -40.0), giver["color"])
		_spawn_exit_doors()
		celebration_timer = 2.35
		celebration_firework_tick = 0.0
		celebration_color = Color("#fbbf24")
		pending_auto_boon_giver = giver
		pending_auto_boon_timer = 2.15
		add_camera_shake(12.0)
		if is_instance_valid(hero) and vfx_layer != null:
			vfx_layer.spawn_shockwave(hero.global_position, 240.0, Color("#fbbf24"), 0.65, 8.0)
			vfx_layer.spawn_burst(hero.global_position, Color("#fde047"), 32, 280.0, 5.5, 0.7)
		var chips: Array[String] = ["+%d Mithril" % m_gain, "+%dg Gold" % g_gain]
		for u in new_unlocks:
			chips.append(u)
		GameEvents.celebration_requested.emit({
			"type": "boss_victory",
			"crest": "[K]",
			"eyebrow": "ACT %d GUARDIAN VANQUISHED" % (act_index + 1),
			"title": "%s DEFEATED!" % String(def.get("name", "Boss")),
			"subtitle": "Light breaks across %s! Preparing %s's Victory Boon..." % [String(current_biome.get("short_name", "Middle-earth")), String(giver["name"])],
			"rewards": chips,
			"color": Color("#fbbf24"),
			"duration": 2.3,
		})


func _on_hobbit_ally_fell(_ally_id: String, ally_name: String) -> void:
	if run_over:
		return
	_trigger_defeat_sequence("%s fell at Amon Hen before the Fellowship could escape!" % ally_name)


func _on_hero_died() -> void:
	if run_over:
		return
	if is_instance_valid(hero) and hero.anim_sprite != null:
		if hero.anim_sprite.sprite_frames != null and hero.anim_sprite.sprite_frames.has_animation("hurt"):
			hero.current_anim_name = "hurt"
			hero.anim_sprite.play("hurt")
	_trigger_defeat_sequence("You fell in %s (%s). Sauron's shadow deepens over Middle-earth..." % [String(current_biome.get("short_name", "Middle-earth")), current_room_title])


func _trigger_defeat_sequence(reason: String) -> void:
	if run_over:
		return
	run_over = true
	set_run_paused(true)
	AudioManager.play_sfx("boss_roar", 0.04, -2.0)
	AudioManager.play_sfx("defeat", 0.03, -3.0)
	add_camera_shake(14.0)
	if GameEvents.death_cinematic_requested.get_connections().size() > 0:
		GameEvents.death_cinematic_requested.emit(reason, Callable(self, "_finalize_defeat_summary").bind(reason))
	else:
		_finalize_defeat_summary(reason)


func _finalize_defeat_summary(reason: String) -> void:
	_finish_run(false, reason)


func _on_ring_toggled(active: bool) -> void:
	GameEvents.toast_requested.emit("(O) THE ONE RING ACTIVE — Unseen Power!" if active else "(O) The One Ring fades back to shadow.", Color("#fbbf24"))


func _on_combat_room_cleared() -> void:
	room_cleared = true
	total_chambers_cleared += 1
	var room_mithril := 2 + act_index
	var room_gold := 8 + act_index * 4
	mithril_earned += room_mithril
	gold += room_gold
	AudioManager.play_sfx("victory", 0.06, -5.0)
	var giver: Dictionary = RunCatalog.BOON_GIVERS[randi() % RunCatalog.BOON_GIVERS.size()]
	room_pedestal = {
		"kind": "boon",
		"pos": Vector2(0.0, -40.0),
		"giver": giver,
		"label": "Accept %s's Boon" % String(giver["name"]),
		"color": giver["color"],
	}
	_spawn_pedestal_visuals("boon", Vector2(0.0, -40.0), giver["color"])
	_spawn_exit_doors()
	# Joyful Room-Clear Celebration Animation -> Auto-Open Boon Draft (no need to walk to center!)
	celebration_timer = 1.65
	celebration_firework_tick = 0.0
	celebration_color = giver["color"]
	pending_auto_boon_giver = giver
	pending_auto_boon_timer = 1.48
	if is_instance_valid(hero) and vfx_layer != null:
		vfx_layer.spawn_shockwave(hero.global_position, 195.0, giver["color"], 0.55, 6.5)
		vfx_layer.spawn_burst(hero.global_position, Color("#fde047"), 24, 240.0, 4.8, 0.58)
	GameEvents.celebration_requested.emit({
		"type": "room_clear",
		"crest": "*",
		"eyebrow": "ACT %d • CHAMBER %d / 4 CLEARED" % [act_index + 1, chamber_in_act],
		"title": "CHAMBER CLEARED!",
		"subtitle": "%s steps forth with a Valar Blessing..." % String(giver["name"]),
		"rewards": ["+%d Mithril" % room_mithril, "+%dg Gold" % room_gold],
		"color": giver["color"],
		"duration": 1.6,
	})


func _spawn_exit_doors() -> void:
	doors.clear()
	var y_pos := -arena_half.y + 62.0
	var myst_col := Color("#cbd5e1")
	var left_names: Array[String] = ["Western Stone Archway", "Moss-Veiled Passage", "Echoing Vault Corridor", "Shadowed Gallery"]
	var right_names: Array[String] = ["Eastern Iron Gate", "Torchlit Deep Hall", "Forgotten Stairway", "Whispering Tunnel"]
	var ln: String = left_names[randi() % left_names.size()]
	var rn: String = right_names[randi() % right_names.size()]
	# Never reveal whether the next chamber is Combat, Hobbit Camp, or Shop!
	if chamber_kind == "boss":
		doors.append({"pos": Vector2(0.0, y_pos), "label": "Enter Unknown Passage Beyond", "target_act": act_index + 1, "target_chamber": 1, "target_kind": "combat", "color": Color("#d4af37")})
	elif chamber_kind == "combat":
		if chamber_in_act == 1:
			if not visited_hobbit_this_act:
				var swap_lr: bool = randf() < 0.5
				var x_hob: float = -240.0 if not swap_lr else 240.0
				var x_cmb: float = 240.0 if not swap_lr else -240.0
				doors.append({"pos": Vector2(x_hob, y_pos), "label": ln if x_hob < 0.0 else rn, "target_act": act_index, "target_chamber": 1, "target_kind": "hobbit", "color": myst_col})
				doors.append({"pos": Vector2(x_cmb, y_pos), "label": rn if x_cmb > 0.0 else ln, "target_act": act_index, "target_chamber": 2, "target_kind": "combat", "color": myst_col})
			else:
				doors.append({"pos": Vector2(0.0, y_pos), "label": "Northern Stone Passage", "target_act": act_index, "target_chamber": 2, "target_kind": "combat", "color": myst_col})
		elif chamber_in_act == 2:
			if not visited_shop_this_act:
				var swap_lr2: bool = randf() < 0.5
				var x_sh: float = -240.0 if not swap_lr2 else 240.0
				var x_c3: float = 240.0 if not swap_lr2 else -240.0
				doors.append({"pos": Vector2(x_sh, y_pos), "label": ln if x_sh < 0.0 else rn, "target_act": act_index, "target_chamber": 2, "target_kind": "shop", "color": myst_col})
				doors.append({"pos": Vector2(x_c3, y_pos), "label": rn if x_c3 > 0.0 else ln, "target_act": act_index, "target_chamber": 3, "target_kind": "combat", "color": myst_col})
			else:
				doors.append({"pos": Vector2(0.0, y_pos), "label": "Northern Stone Passage", "target_act": act_index, "target_chamber": 3, "target_kind": "combat", "color": myst_col})
		else:
			# After all 3 combat rooms, if the player has NOT met Merry & Pippin OR Frodo yet in this Act,
			# guarantee a Pre-Boss Respite (Merry & Pippin's Cart or Frodo's Fellowship Camp) before the Boss!
			if not visited_hobbit_this_act and not visited_shop_this_act:
				var respite_kind := "shop" if (gold >= 75 and randf() < 0.55) else "hobbit"
				doors.append({"pos": Vector2(0.0, y_pos), "label": "Lantern-Lit Sanctuary Alcove (Rest Before Boss)", "target_act": act_index, "target_chamber": 3, "target_kind": respite_kind, "color": Color("#86efac")})
			else:
				doors.append({"pos": Vector2(0.0, y_pos), "label": "Ancient Sealed Gate (Heavy Presence Beyond)", "target_act": act_index, "target_chamber": 4, "target_kind": "boss", "color": Color("#f59e0b")})
	elif chamber_kind == "hobbit":
		if chamber_in_act >= 3:
			doors.append({"pos": Vector2(0.0, y_pos), "label": "Ancient Sealed Gate (Heavy Presence Beyond)", "target_act": act_index, "target_chamber": 4, "target_kind": "boss", "color": Color("#f59e0b")})
		else:
			doors.append({"pos": Vector2(0.0, y_pos), "label": "Continue Down the Darkened Passage", "target_act": act_index, "target_chamber": 2, "target_kind": "combat", "color": myst_col})
	elif chamber_kind == "shop":
		if chamber_in_act >= 3:
			doors.append({"pos": Vector2(0.0, y_pos), "label": "Ancient Sealed Gate (Heavy Presence Beyond)", "target_act": act_index, "target_chamber": 4, "target_kind": "boss", "color": Color("#f59e0b")})
		else:
			doors.append({"pos": Vector2(0.0, y_pos), "label": "Continue Down the Darkened Passage", "target_act": act_index, "target_chamber": 3, "target_kind": "combat", "color": myst_col})

	for sp in doors:
		var arch := LPC.make_pixel_sprite("castlewalls.png", Rect2(16, 352, 96, 128), Vector2(1.45, 1.05), Color("#c2d0d8"))
		arch.position = (sp["pos"] as Vector2) + Vector2(0.0, -32.0)
		arena_root.add_child(arch)
		var light_tex: Texture2D = load("res://assets/sprites/vfx/light_radial.png") if ResourceLoader.exists("res://assets/sprites/vfx/light_radial.png") else null
		if light_tex != null:
			var pl := PointLight2D.new()
			pl.position = sp["pos"]
			pl.texture = light_tex
			pl.color = sp.get("color", Color("#fbbf24"))
			pl.energy = 1.65
			pl.texture_scale = 2.4
			arena_root.add_child(pl)


func _spawn_pickup(pos: Vector2, kind: String, amount: int) -> void:
	pickups.append({"pos": pos, "kind": kind, "amount": amount, "age": 0.0})


func _update_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		pk["age"] = float(pk["age"]) + delta
		var ppos: Vector2 = pk["pos"]
		var d := ppos.distance_to(hero.global_position)
		if d < 220.0:
			ppos = ppos.move_toward(hero.global_position, 420.0 * delta)
			pk["pos"] = ppos
		if d < 32.0:
			var k := String(pk["kind"])
			var amt := int(pk["amount"])
			if k == "gold":
				gold += amt
			elif k == "mithril":
				mithril_earned += amt
			AudioManager.play_sfx("pickup", 0.1, -9.0)
			pickups.remove_at(i)


func _update_hazards(delta: float) -> void:
	_hazard_tick += delta
	if _hazard_tick < 0.45:
		return
	_hazard_tick = 0.0
	for h in hazards:
		var hp_pos: Vector2 = h["pos"]
		var hr: float = float(h["r"])
		if hero.global_position.distance_to(hp_pos) < hr and hero.dash_timer <= 0.0:
			hero.take_damage(float(h["dps"]) * 0.45, hp_pos)


func _update_barrels_from_attacks() -> void:
	# Detonate barrels when hero strikes near them or enemy/hero projectiles pass through!
	for b in barrels:
		if not bool(b["alive"]):
			continue
		var bpos: Vector2 = b["pos"]
		var hit_it := false
		if hero.attack_anim > 0.08 and hero.global_position.distance_to(bpos) < 120.0:
			hit_it = true
		if not hit_it and projectile_mgr != null:
			for p in projectile_mgr.projectiles:
				if (p["pos"] as Vector2).distance_to(bpos) < 34.0:
					hit_it = true
					break
		if hit_it:
			b["alive"] = false
			if is_instance_valid(b.get("node")):
				b["node"].queue_free()
			_detonate_barrel(bpos, String(b["type"]))


func _detonate_barrel(pos: Vector2, _btype: String) -> void:
	AudioManager.play_sfx("barrel_boom", 0.08, -5.0)
	trigger_hit_stop(0.045)
	add_camera_shake(12.0)
	vfx_layer.spawn_ring(pos, 155.0, Color("#ff6a1a"), 7.0, 0.48)
	for t in get_combat_targets():
		if is_instance_valid(t) and t.global_position.distance_to(pos) <= 165.0:
			t.take_hit(95.0 + float(act_index) * 28.0, true, Color("#ff7024"), "barrel", 0.0)
			if t.has_method("apply_burn"):
				t.apply_burn(22.0, 3.0)


func _update_nearby_prompt() -> void:
	nearby_prompt = {}
	var best_d := 118.0
	if not room_pedestal.is_empty():
		var ppos: Vector2 = room_pedestal["pos"]
		var pd := hero.global_position.distance_to(ppos)
		if pd < best_d:
			best_d = pd
			nearby_prompt = {"type": "pedestal", "label": String(room_pedestal["label"]), "data": room_pedestal}
	for c in caches:
		if not bool(c["opened"]):
			var cd := hero.global_position.distance_to(c["pos"])
			if cd < best_d:
				best_d = cd
				nearby_prompt = {"type": "cache", "label": String(c["label"]), "data": c}
	for d in doors:
		var dd := hero.global_position.distance_to(d["pos"])
		if dd < best_d + 22.0:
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
		var ctype := String(data["type"])
		if is_instance_valid(data.get("light")):
			data["light"].queue_free()
		if is_instance_valid(data.get("node")):
			var cn: Sprite2D = data["node"]
			if ctype == "gold_chest":
				cn.texture = LPC.get_tile_atlas("chests.png", Rect2(0, 64, 32, 32))
				cn.modulate = Color("#94a3b8")
			else:
				cn.modulate = Color(0.42, 0.45, 0.50, 0.65)
		if ctype == "gold_chest":
			var amt := 18 + act_index * 7
			gold += amt
			AudioManager.play_sfx("pickup", 0.06, -5.0)
			GameEvents.item_acquired.emit({"badge": "TREASURE FOUND", "name": "Iron-Bound Strongbox", "effect": "+%d Gold Coins" % amt, "icon": "[G]", "color": Color("#fbbf24"), "duration": 1.85})
		elif ctype == "supply_crates":
			var g_amt := 12 + act_index * 5
			var h_amt := 20
			gold += g_amt
			hero.hp = minf(hero.max_hp, hero.hp + float(h_amt))
			AudioManager.play_sfx("pickup", 0.06, -5.0)
			GameEvents.item_acquired.emit({"badge": "SUPPLIES FOUND", "name": "Abandoned Supply Crates", "effect": "+%dg Gold  •  +%d HP Restored" % [g_amt, h_amt], "icon": "[+]", "color": Color("#86efac"), "duration": 1.85})
		elif ctype == "forgotten_urn":
			var sh_amt := 24 + act_index * 6
			var g_amt := 9 + act_index * 4
			hero.shield += float(sh_amt)
			gold += g_amt
			AudioManager.play_sfx("boon", 0.06, -5.0)
			GameEvents.item_acquired.emit({"badge": "RELIC AWAKENED", "name": "Ancient Carved Relic", "effect": "+%d Shield  •  +%dg Gold" % [sh_amt, g_amt], "icon": "[#]", "color": Color("#7dd3fc"), "duration": 1.85})
		elif ctype == "runestone":
			var m_amt := 3 + act_index
			mithril_earned += m_amt
			hero.max_hp += 8.0
			hero.hp = minf(hero.max_hp, hero.hp + 12.0)
			AudioManager.play_sfx("boon", 0.05, -5.0)
			GameEvents.item_acquired.emit({"badge": "ELVEN BLESSING", "name": "Weathered Elven Runestone", "effect": "+8 Max HP  •  +%d Mithril" % m_amt, "icon": "*", "color": Color("#c084fc"), "duration": 1.85})
		elif ctype == "lembas_cache":
			var heal_amt := 32
			var g_amt := 8 + act_index * 4
			var before_hp: float = float(hero.hp)
			hero.hp = minf(hero.max_hp, hero.hp + float(heal_amt))
			gold += g_amt
			if hero.hp - before_hp < 10.0:
				hero.shield += 15.0
			AudioManager.play_sfx("heal", 0.05, -5.0)
			GameEvents.item_acquired.emit({"badge": "SHIRE PROVISION", "name": "Hidden Lembas Bundle", "effect": "+%d HP  •  +%dg Gold%s" % [heal_amt, g_amt, "  •  +15 Shield" if (hero.hp - before_hp < 10.0) else ""], "icon": "[+]", "color": Color("#4ade80"), "duration": 1.85})
		elif ctype == "mithril_cache":
			var m_amt := 4 + act_index
			mithril_earned += m_amt
			AudioManager.play_sfx("boon", 0.06, -5.0)
			GameEvents.item_acquired.emit({"badge": "RARE ORE MINED", "name": "Glinting Mithril Vein", "effect": "+%d Mithril Shards" % m_amt, "icon": "[M]", "color": Color("#7dd3fc"), "duration": 1.85})
		elif ctype == "power_relic" or ctype == "power_drop":
			var found_p: Dictionary = data.get("power", {})
			if found_p.is_empty():
				found_p = RunCatalog.pick_random_cast_power(String(hero.equipped_cast_power.get("id", "")), act_index)
			var src_lbl := "MINI-BOSS RELIC DROP" if ctype == "power_drop" else "ANCIENT CHAMBER DISCOVERY"
			offer_cast_power(found_p, src_lbl)
	elif ptype == "door":
		AudioManager.play_sfx("door_open", 0.05, -5.0)
		var next_act := int(data["target_act"])
		if next_act != act_index:
			visited_hobbit_this_act = false
			visited_shop_this_act = false
		start_chamber(next_act, int(data["target_chamber"]), String(data["target_kind"]))


func offer_cast_power(new_power: Dictionary, source_label: String = "ANCIENT DISCOVERY") -> void:
	pending_power_offer = new_power.duplicate(true)
	AudioManager.play_sfx("boon", 0.05, -4.0)
	set_run_paused(true)
	GameEvents.cast_power_offered.emit(pending_power_offer, hero.equipped_cast_power.duplicate(true), source_label)


func resolve_cast_power_choice(accept: bool, new_power: Dictionary = {}) -> void:
	var chosen: Dictionary = new_power if not new_power.is_empty() else pending_power_offer
	pending_power_offer = {}
	if accept and not chosen.is_empty():
		var same_id: bool = String(hero.equipped_cast_power.get("id", "")) == String(chosen.get("id", ""))
		if same_id:
			var next_r: int = mini(3, int(hero.equipped_cast_power.get("rank", 1)) + 1)
			chosen["rank"] = next_r
			hero.equip_cast_power(chosen)
			GameEvents.item_acquired.emit({"badge": "POWER EMPOWERED", "name": "%s (Lv.%d)" % [String(chosen["name"]), next_r], "effect": String(chosen.get("summary", "Cast Power upgraded!")), "icon": String(chosen.get("icon", "[Q]")), "color": chosen.get("color", Color("#7dd3fc")), "duration": 1.9})
		else:
			if not chosen.has("rank"):
				chosen["rank"] = 1
			hero.equip_cast_power(chosen)
			GameEvents.item_acquired.emit({"badge": "POWER EQUIPPED [Q]", "name": String(chosen["name"]), "effect": String(chosen.get("summary", "Press Q to unleash!")), "icon": String(chosen.get("icon", "[Q]")), "color": chosen.get("color", Color("#7dd3fc")), "duration": 1.9})
		AudioManager.play_sfx("victory", 0.08, -5.0)
	else:
		GameEvents.toast_requested.emit("Kept current Cast Power.", Color("#94a3b8"))
	set_run_paused(false)


func get_upgrade_mode() -> String:
	if is_instance_valid(hero):
		if bool(hero.hero_data.get("is_mythic", false)):
			return "mythic_hero"
		if bool(hero.weapon_data.get("is_unique", false)):
			return "unique_weapon"
	return "normal"


func open_boon_draft(giver_override: Dictionary = {}) -> void:
	var w_group := String(hero.weapon_data.get("group", "swords"))
	var giver_id := String(giver_override.get("id", ""))
	var draft := RunCatalog.generate_boon_draft(w_group, active_boons, float(hero.mods.get("rarity_bonus", 0.0)), giver_id, hero.equipped_cast_power, act_index, get_upgrade_mode())
	set_run_paused(true)
	GameEvents.boon_draft_requested.emit(draft["giver"], draft["choices"])


func apply_selected_boon(choice: Dictionary) -> void:
	if String(choice.get("kind", "")) == "cast_power":
		var pdef: Dictionary = choice.get("power_def", RunCatalog.get_cast_power(String(choice.get("cast_power_id", "troll_ally")))).duplicate(true)
		pdef["rank"] = int(choice.get("power_next_rank", 1))
		hero.equip_cast_power(pdef)
	else:
		RunCatalog.apply_boon_choice(choice, hero, active_boons)
	boon_claimed = true
	room_pedestal = {}
	AudioManager.play_sfx("boon", 0.04, -4.0)
	GameEvents.item_acquired.emit({"badge": "VALAR BLESSING", "name": String(choice["name"]), "effect": String(choice.get("desc", "Blessing inscribed!")), "icon": "*", "color": choice.get("rarity", {}).get("color", Color("#fbbf24")), "duration": 1.8})
	set_run_paused(false)


func apply_hobbit_offer(offer: Dictionary) -> void:
	var oid := String(offer["id"])
	var umode := get_upgrade_mode()
	if not RunCatalog.is_hobbit_offer_allowed(oid, umode):
		GameEvents.toast_requested.emit("Restricted by %s rules!" % ("Mythic Hero (Cast & Healing Only)" if umode == "mythic_hero" else "Unique Relic (No Weapon Upgrades)"), Color("#f87171"))
		set_run_paused(false)
		return
	match oid:
		"phial_galadriel":
			hero.hp = mini(hero.max_hp, hero.hp + 45)
			hero.mods["cast_dmg_mult"] = float(hero.mods["cast_dmg_mult"]) + 0.40
		"sting_warning":
			hero.mods["crit_chance"] = float(hero.mods["crit_chance"]) + 0.15
			hero.mods["attack_speed_mult"] = float(hero.mods["attack_speed_mult"]) + 0.20
		"elven_cloak":
			hero.mods["damage_reduction"] = minf(0.48, float(hero.mods["damage_reduction"]) + 0.10)
			hero.shield += 25
		"lembas_feast":
			if umode != "mythic_hero":
				hero.max_hp += 25
			hero.hp = mini(hero.max_hp, hero.hp + int(round(float(hero.max_hp) * 0.75)))
		"sam_loyalty":
			hero.death_defiances += 1
			hero.hp = mini(hero.max_hp, hero.hp + 30)
		"shire_salt":
			hero.mods["attack_dmg_mult"] = float(hero.mods["attack_dmg_mult"]) + 0.18
			hero.mods["special_dmg_mult"] = float(hero.mods["special_dmg_mult"]) + 0.18
			gold += 20
		"mithril_shirt":
			hero.mods["room_shield"] = int(hero.mods["room_shield"]) + 24
			hero.shield += 35
			hero.mods["damage_reduction"] = minf(0.48, float(hero.mods["damage_reduction"]) + 0.09)
		"erebor_purse":
			gold += 45
			mithril_earned += 9
		"old_toby":
			hero.hp = mini(hero.max_hp, hero.hp + 40)
			hero.mods["move_speed_mult"] = float(hero.mods["move_speed_mult"]) + 0.18
			hero.mods["dash_cd_mult"] = maxf(0.45, float(hero.mods["dash_cd_mult"]) * 0.82)
	hobbit_blessings.append(String(offer["name"]))
	hobbit_claimed = true
	room_pedestal = {}
	AudioManager.play_sfx("heal", 0.05, -4.0)
	GameEvents.item_acquired.emit({"badge": "FELLOWSHIP GIFT", "name": String(offer["name"]), "effect": String(offer.get("desc", "Aid received!")), "icon": "[+]", "color": Color("#86efac"), "duration": 1.9})
	set_run_paused(false)


func buy_shop_item(item: Dictionary) -> bool:
	var sid := String(item["id"])
	if not RunCatalog.is_shop_item_allowed(sid, get_upgrade_mode()):
		return false
	var cost := RunCatalog.get_shop_item_cost(item, act_index)
	if gold < cost:
		return false
	gold -= cost
	match sid:
		"shop_lembas":
			hero.hp = mini(hero.max_hp, hero.hp + 50)
		"shop_pipeweed":
			hero.mods["attack_speed_mult"] = float(hero.mods["attack_speed_mult"]) + 0.12
			hero.mods["move_speed_mult"] = float(hero.mods["move_speed_mult"]) + 0.10
			hero.shield += 25
		"shop_mithril":
			mithril_earned += 10
		"shop_miruvor":
			hero.max_hp += 20
			hero.hp += 20
			hero.mods["attack_dmg_mult"] = float(hero.mods["attack_dmg_mult"]) + 0.12
			hero.mods["special_dmg_mult"] = float(hero.mods["special_dmg_mult"]) + 0.12
		"shop_barrow_whetstone":
			hero.mods["crit_chance"] = float(hero.mods["crit_chance"]) + 0.10
			hero.mods["boss_dmg_mult"] = float(hero.mods["boss_dmg_mult"]) + 0.20
	shop_purchases.append("%s (%dg)" % [String(item["name"]), cost])
	AudioManager.play_sfx("pickup", 0.05, -4.0)
	GameEvents.item_acquired.emit({"badge": "SHIRE PURCHASE", "name": String(item["name"]), "effect": String(item.get("desc", "Supply acquired!")), "icon": "[G]", "color": Color("#fbbf24"), "duration": 1.85})
	return true


func retreat_to_rivendell() -> void:
	if run_over:
		return
	_finish_run(false, "You retreated safely to Rivendell with your gathered Mithril.")


func _finish_run(victory: bool, reason: String) -> void:
	run_over = true
	set_run_paused(true)
	AudioManager.play_sfx("victory" if victory else "defeat", 0.03, -3.0)

	# Bank earned Mithril + update persistent stats!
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

	# Evaluate 100% Elvish Runestone Achievements on Victory (queues Rivendell unlock animation!)
	if victory and is_instance_valid(hero):
		var newly_ach: Array[Dictionary] = SaveManager.evaluate_achievements(String(hero.hero_data["id"]), String(hero.weapon_data["id"]))
		for na in newly_ach:
			new_unlocks.append("Runestone Unlocked: %s" % String(na["name"]))
			if String(na["id"]) == "ach_all_heroes":
				new_unlocks.append("MYTHIC HEROES UNLOCKED: Isildur, Lord Elrond & Radagast!")
			elif String(na["id"]) == "ach_all_weapons":
				new_unlocks.append("6 UNIQUE HERO-EXCLUSIVE WEAPONS UNLOCKED!")

	GameEvents.run_finished.emit({
		"victory": victory,
		"reason": reason,
		"act_reached": act_index + 1,
		"biome_name": String(current_biome.get("short_name", "Middle-earth")),
		"chambers_cleared": total_chambers_cleared,
		"kills": kills,
		"gold": gold,
		"mithril_earned": mithril_earned,
		"total_mithril": int(SaveManager.current_save.get("mithril", 0)),
		"run_time": run_time,
		"new_unlocks": new_unlocks,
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
	var ny := clampf((hero.global_position.y + arena_half.y) / (arena_half.y * 2.0), 0.0, 0.999)
	var cx := int(nx * float(FOG_COLS))
	var cy := int(ny * float(FOG_ROWS))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var tx := cx + dx
			var ty := cy + dy
			if tx >= 0 and tx < FOG_COLS and ty >= 0 and ty < FOG_ROWS:
				fog_grid[ty * FOG_COLS + tx] = 1


func _pick_safe_spawn_pos() -> Vector2:
	for _try in range(18):
		var px := randf_range(-arena_half.x + 110.0, arena_half.x - 110.0)
		var py := randf_range(-arena_half.y + 110.0, arena_half.y - 240.0)
		var cand := Vector2(px, py)
		if is_instance_valid(hero) and cand.distance_to(hero.global_position) < 250.0:
			continue
		var blocked := false
		for w in walls:
			var r := Rect2((w["pos"] as Vector2) - (w["size"] as Vector2) * 0.5 - Vector2(30.0, 30.0), (w["size"] as Vector2) + Vector2(60.0, 60.0))
			if r.has_point(cand):
				blocked = true
				break
		if not blocked:
			return cand
	return Vector2(0.0, -260.0)


func _clear_power_effects() -> void:
	for fx in active_power_effects:
		var node_ref = fx.get("node")
		if node_ref != null and is_instance_valid(node_ref):
			node_ref.queue_free()
		for sub in fx.get("nodes", []):
			if sub != null and is_instance_valid(sub):
				sub.queue_free()
	active_power_effects.clear()


func _execute_cast_power(power: Dictionary, origin: Vector2, aim_ang: float) -> void:
	var pid: String = String(power.get("id", "troll_ally"))
	var rank: int = clampi(int(power.get("rank", 1)), 1, 3)
	var rank_mult: float = 1.0 + float(rank - 1) * 0.28
	var dmg: float = float(power.get("base_dmg", 80.0)) * rank_mult * float(hero.mods.get("cast_dmg_mult", 1.0)) * (2.0 if hero.ring_active else 1.0)
	var col: Color = power.get("color", Color("#7dd3fc"))
	add_camera_shake(9.0)

	match pid:
		"troll_ally":
			# Summons a friendly armored Mountain Troll for 5.5s that charges & smashes enemies!
			AudioManager.play_sfx("boss_roar", 0.05, -4.0)
			var t_root := Node2D.new()
			t_root.position = origin + Vector2.from_angle(aim_ang) * 58.0
			var t_sp := LPC.make_animated_sprite("olog_hai", 2.05, -34.0)
			t_sp.modulate = Color(0.85, 1.18, 0.92, 1.0)
			t_root.add_child(t_sp)
			var t_wep := LPC.make_weapon_sprite("hammer", 2.05, -34.0)
			t_root.add_child(t_wep)
			entities_root.add_child(t_root)
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(t_root.position, 145.0, col, 0.45, 7.0)
			active_power_effects.append({
				"id": "troll_ally", "life": 5.5 + float(rank - 1) * 0.8, "max_life": 5.5 + float(rank - 1) * 0.8,
				"pos": t_root.position, "dmg": dmg, "tick": 0.15, "color": col,
				"node": t_root, "sprite": t_sp, "weapon": t_wep, "anim": "idle_down",
			})

		"great_eagles":
			# Summons 3 Great Eagles of Manwë swooping across enemies for 4.5s + Shield!
			AudioManager.play_sfx("victory", 0.08, -5.0)
			hero.shield += 14.0 * rank_mult
			var birds: Array[Dictionary] = []
			for i in range(3):
				var ang: float = aim_ang + (float(i) - 1.0) * 0.65
				birds.append({
					"pos": origin + Vector2.from_angle(ang + PI) * 160.0,
					"vel": Vector2.from_angle(ang) * 520.0,
					"swoop_cd": 0.15 + float(i) * 0.22,
					"flap": float(i) * 2.1,
				})
			active_power_effects.append({
				"id": "great_eagles", "life": 4.5 + float(rank - 1) * 0.6, "max_life": 4.5 + float(rank - 1) * 0.6,
				"dmg": dmg, "color": col, "birds": birds,
			})

		"wizard_blast":
			# Spectral Gandalf & Radagast appear beside you & fire converging beams into a huge arcane blast!
			AudioManager.play_sfx("magic", 0.04, -2.0)
			var target_pt: Vector2 = origin + Vector2.from_angle(aim_ang) * 190.0
			var best_t: Node2D = _nearest_target_to(origin, 420.0)
			if best_t != null:
				target_pt = best_t.global_position
			var wiz_nodes: Array[Node2D] = []
			var left_p: Vector2 = origin + Vector2.from_angle(aim_ang - 1.25) * 68.0
			var right_p: Vector2 = origin + Vector2.from_angle(aim_ang + 1.25) * 68.0
			for wp in [left_p, right_p]:
				var wn := Node2D.new()
				wn.position = wp
				var wsp := LPC.make_animated_sprite("gandalf", 1.65, -24.0)
				wsp.modulate = Color(0.68, 0.94, 1.35, 0.82)
				wsp.play("cast_" + LPC.angle_to_dir((target_pt - wp).angle()))
				wn.add_child(wsp)
				var ww := LPC.make_weapon_sprite("staff", 1.65, -24.0)
				LPC.sync_weapon_sprite(ww, wsp, wsp.animation)
				wn.add_child(ww)
				entities_root.add_child(wn)
				wiz_nodes.append(wn)
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(target_pt, 255.0, col, 0.52, 9.0)
				vfx_layer.spawn_burst(target_pt, Color("#fde047"), 28, 300.0, 5.2, 0.55)
			for t in get_combat_targets():
				if is_instance_valid(t) and t.global_position.distance_to(target_pt) <= 265.0:
					t.take_hit(dmg, true, col, "cast_power", 0.0)
					if t.has_method("apply_burn"):
						t.apply_burn(24.0 * rank_mult, 3.2)
			active_power_effects.append({
				"id": "wizard_blast", "life": 1.1, "max_life": 1.1,
				"p1": left_p, "p2": right_p, "target": target_pt, "color": col, "nodes": wiz_nodes,
			})

		"ent_roots":
			# Fangorn roots & boulders erupt beneath enemies, rooting for 2.6s & healing Hero!
			AudioManager.play_sfx("slam", 0.04, -3.0)
			hero.hp = minf(hero.max_hp, hero.hp + 12.0 * rank_mult)
			var roots: Array[Vector2] = []
			for t in get_combat_targets():
				if is_instance_valid(t) and t.global_position.distance_to(origin) <= 420.0 and roots.size() < 8:
					roots.append(t.global_position)
					t.take_hit(dmg, true, col, "cast_power", 0.0)
					if t.has_method("apply_stun"):
						t.apply_stun(2.6)
					if vfx_layer != null:
						vfx_layer.spawn_ring(t.global_position, 68.0, col, 5.0, 0.45)
			if roots.is_empty():
				roots.append(origin + Vector2.from_angle(aim_ang) * 140.0)
				if vfx_layer != null:
					vfx_layer.spawn_ring(roots[0], 120.0, col, 5.0, 0.45)
			active_power_effects.append({
				"id": "ent_roots", "life": 2.4, "max_life": 2.4, "roots": roots, "color": col,
			})

		"rohirrim_charge":
			# 5 golden spectral Riders of Rohan thunder straight across the room!
			AudioManager.play_sfx("boss_roar", 0.08, -4.0)
			var dir: Vector2 = Vector2.from_angle(aim_ang)
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			var riders: Array[Dictionary] = []
			for i in range(5):
				var off: float = (float(i) - 2.0) * 52.0
				riders.append({"pos": origin - dir * 130.0 + perp * off, "hit_ids": {}})
			active_power_effects.append({
				"id": "rohirrim_charge", "life": 1.35, "max_life": 1.35,
				"dir": dir, "dmg": dmg, "color": col, "riders": riders,
			})

		"oathbreakers":
			# 4 translucent emerald spectral warriors hunt enemies for 5s & leech HP!
			AudioManager.play_sfx("magic", 0.06, -4.0)
			var ghosts: Array[Dictionary] = []
			var g_nodes: Array[Node2D] = []
			for i in range(4):
				var ang: float = TAU * float(i) / 4.0
				var gp: Vector2 = origin + Vector2.from_angle(ang) * 68.0
				var gn := Node2D.new()
				gn.position = gp
				var gsp := LPC.make_animated_sprite("barrow_wight", 1.5, -22.0)
				gsp.modulate = Color(0.45, 1.35, 1.15, 0.72)
				gn.add_child(gsp)
				var gw := LPC.make_weapon_sprite("sword", 1.5, -22.0)
				gw.modulate = Color(0.45, 1.35, 1.15, 0.78)
				gn.add_child(gw)
				entities_root.add_child(gn)
				g_nodes.append(gn)
				ghosts.append({"pos": gp, "node": gn, "sprite": gsp, "weapon": gw, "cd": 0.1 + float(i) * 0.14, "anim": "idle_down"})
			active_power_effects.append({
				"id": "oathbreakers", "life": 5.0 + float(rank - 1) * 0.7, "max_life": 5.0 + float(rank - 1) * 0.7,
				"dmg": dmg, "color": col, "ghosts": ghosts, "nodes": g_nodes,
				"healed_total": 0.0, "heal_cap": 18.0 * rank_mult,
			})

		"phial_starlight":
			# Vaporizes ALL enemy projectiles + 330px starlight nova + Heal & Shield!
			AudioManager.play_sfx("victory", 0.04, -2.0)
			hero.hp = minf(hero.max_hp, hero.hp + 14.0 * rank_mult)
			hero.shield += 22.0 * rank_mult
			if projectile_mgr != null:
				for pi in range(projectile_mgr.projectiles.size() - 1, -1, -1):
					if String(projectile_mgr.projectiles[pi].get("team", "")) == "enemy":
						projectile_mgr.projectiles.remove_at(pi)
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(origin, 340.0, col, 0.55, 10.0)
				vfx_layer.spawn_burst(origin, Color.WHITE, 30, 320.0, 5.0, 0.55)
			for t in get_combat_targets():
				if is_instance_valid(t) and t.global_position.distance_to(origin) <= 340.0:
					t.take_hit(dmg, true, col, "cast_power", 0.0)
					if t.has_method("apply_chill"):
						t.apply_chill(3.2)

		"horn_of_helm":
			# 3 expanding golden shockwaves stunning foes for 2s + Hero Fury for 5s!
			AudioManager.play_sfx("boss_roar", 0.04, -2.0)
			hero.fury_timer = maxf(hero.fury_timer, 5.0 + float(rank - 1) * 0.8)
			active_power_effects.append({
				"id": "horn_of_helm", "life": 0.65, "max_life": 0.65,
				"pos": origin, "dmg": dmg, "color": col, "pulses": 3, "tick": 0.0,
			})


func _nearest_target_to(pos: Vector2, max_d: float = 900.0) -> Node2D:
	var best: Node2D = null
	var best_d: float = max_d
	for t in get_combat_targets():
		if is_instance_valid(t):
			var d := pos.distance_to(t.global_position)
			if d < best_d:
				best_d = d
				best = t
	return best


func _update_power_effects(delta: float) -> void:
	for i in range(active_power_effects.size() - 1, -1, -1):
		var fx: Dictionary = active_power_effects[i]
		fx["life"] = float(fx["life"]) - delta
		var pid: String = String(fx["id"])

		if pid == "troll_ally":
			var pos: Vector2 = fx["pos"]
			var tgt: Node2D = _nearest_target_to(pos, 720.0)
			var t_sp: AnimatedSprite2D = fx["sprite"]
			var t_wep: AnimatedSprite2D = fx["weapon"]
			var t_node: Node2D = fx["node"]
			fx["tick"] = float(fx["tick"]) - delta
			var anim_want: String = "idle_down"
			if tgt != null:
				var to_e: Vector2 = tgt.global_position - pos
				var dist_e: float = to_e.length()
				var d_str: String = LPC.angle_to_dir(to_e.angle())
				if dist_e > 76.0:
					pos += to_e.normalized() * 235.0 * delta
					pos.x = clampf(pos.x, -arena_half.x + 60.0, arena_half.x - 60.0)
					pos.y = clampf(pos.y, -arena_half.y + 60.0, arena_half.y - 60.0)
					anim_want = "walk_" + d_str
				else:
					anim_want = "slash_" + d_str
				if float(fx["tick"]) <= 0.0 and dist_e <= 145.0:
					fx["tick"] = 0.98
					anim_want = "slash_" + d_str
					AudioManager.play_sfx("slam", 0.08, -4.0)
					add_camera_shake(6.0)
					if vfx_layer != null:
						vfx_layer.spawn_shockwave(pos, 155.0, fx["color"], 0.36, 6.5)
					for en in get_combat_targets():
						if is_instance_valid(en) and en.global_position.distance_to(pos) <= 160.0:
							en.take_hit(float(fx["dmg"]), true, fx["color"], "troll_ally", 0.0)
							if en.has_method("apply_stun"):
								en.apply_stun(0.75)
							if en.has_method("apply_knockback"):
								en.apply_knockback((en.global_position - pos).normalized() * 340.0)
			fx["pos"] = pos
			if is_instance_valid(t_node):
				t_node.position = pos
			if is_instance_valid(t_sp) and t_sp.sprite_frames.has_animation(anim_want):
				if String(fx["anim"]) != anim_want or not t_sp.is_playing():
					fx["anim"] = anim_want
					t_sp.play(anim_want)
				LPC.sync_weapon_sprite(t_wep, t_sp, anim_want)

		elif pid == "great_eagles":
			var birds: Array = fx["birds"]
			for b in birds:
				b["flap"] = float(b["flap"]) + delta * 14.0
				b["swoop_cd"] = float(b["swoop_cd"]) - delta
				var bpos: Vector2 = b["pos"]
				var bvel: Vector2 = b["vel"]
				var tgt: Node2D = _nearest_target_to(bpos, 780.0)
				if tgt != null:
					var des: Vector2 = (tgt.global_position - bpos).normalized() * 540.0
					bvel = bvel.lerp(des, clampf(delta * 5.2, 0.0, 1.0))
					if float(b["swoop_cd"]) <= 0.0 and bpos.distance_to(tgt.global_position) <= 68.0:
						b["swoop_cd"] = 0.68
						AudioManager.play_sfx("slash", 0.14, -6.0)
						tgt.take_hit(float(fx["dmg"]), true, fx["color"], "great_eagles", 0.0)
						if tgt.has_method("apply_knockback"):
							tgt.apply_knockback(bvel.normalized() * 240.0)
						if vfx_layer != null:
							vfx_layer.spawn_slash_arc(bpos, bvel.angle(), 72.0, 1.8, Color("#fde047"))
				elif is_instance_valid(hero):
					var orb_t: Vector2 = hero.global_position + Vector2.from_angle(_time * 2.4 + float(b["flap"]) * 0.2) * 140.0
					bvel = bvel.lerp((orb_t - bpos).normalized() * 440.0, clampf(delta * 4.0, 0.0, 1.0))
				b["pos"] = bpos + bvel * delta
				b["vel"] = bvel

		elif pid == "rohirrim_charge":
			var dir: Vector2 = fx["dir"]
			for r in fx["riders"]:
				var rpos: Vector2 = (r["pos"] as Vector2) + dir * 720.0 * delta
				r["pos"] = rpos
				var hids: Dictionary = r["hit_ids"]
				for en in get_combat_targets():
					if is_instance_valid(en):
						var eid: int = en.get_instance_id()
						if not hids.has(eid) and rpos.distance_to(en.global_position) <= 64.0:
							hids[eid] = true
							en.take_hit(float(fx["dmg"]), true, fx["color"], "rohirrim", 0.0)
							if en.has_method("apply_burn"):
								en.apply_burn(18.0, 2.5)
							if en.has_method("apply_knockback"):
								en.apply_knockback(dir * 380.0)
							if vfx_layer != null:
								vfx_layer.spawn_burst(en.global_position, Color("#fbbf24"), 10, 200.0, 4.0, 0.32)

		elif pid == "oathbreakers":
			for g in fx["ghosts"]:
				var gpos: Vector2 = g["pos"]
				g["cd"] = float(g["cd"]) - delta
				var tgt: Node2D = _nearest_target_to(gpos, 720.0)
				var want_a: String = "idle_down"
				if tgt != null:
					var to_e: Vector2 = tgt.global_position - gpos
					var d_str: String = LPC.angle_to_dir(to_e.angle())
					if to_e.length() > 52.0:
						gpos += to_e.normalized() * 295.0 * delta
						want_a = "walk_" + d_str
					else:
						want_a = "slash_" + d_str
					if float(g["cd"]) <= 0.0 and to_e.length() <= 72.0:
						g["cd"] = 0.62
						want_a = "slash_" + d_str
						tgt.take_hit(float(fx["dmg"]), false, fx["color"], "oathbreakers", 0.0)
						var h_cap: float = float(fx.get("heal_cap", 18.0))
						var h_done: float = float(fx.get("healed_total", 0.0))
						if h_done < h_cap:
							var h_step: float = minf(1.5, h_cap - h_done)
							hero.hp = minf(hero.max_hp, hero.hp + h_step)
							fx["healed_total"] = h_done + h_step
						if vfx_layer != null:
							vfx_layer.spawn_slash_arc(gpos, to_e.angle(), 60.0, 1.6, Color("#5eead4"))
				g["pos"] = gpos
				if is_instance_valid(g["node"]):
					g["node"].position = gpos
				var gsp: AnimatedSprite2D = g["sprite"]
				if is_instance_valid(gsp) and gsp.sprite_frames.has_animation(want_a):
					if String(g["anim"]) != want_a or not gsp.is_playing():
						g["anim"] = want_a
						gsp.play(want_a)
					LPC.sync_weapon_sprite(g["weapon"], gsp, want_a)

		elif pid == "horn_of_helm":
			fx["tick"] = float(fx["tick"]) - delta
			if float(fx["tick"]) <= 0.0 and int(fx["pulses"]) > 0:
				fx["pulses"] = int(fx["pulses"]) - 1
				fx["tick"] = 0.20
				var hp: Vector2 = hero.global_position if is_instance_valid(hero) else (fx["pos"] as Vector2)
				if vfx_layer != null:
					vfx_layer.spawn_shockwave(hp, 265.0, fx["color"], 0.42, 6.5)
				for en in get_combat_targets():
					if is_instance_valid(en) and en.global_position.distance_to(hp) <= 265.0:
						en.take_hit(float(fx["dmg"]) * 0.42, false, fx["color"], "horn_of_helm", 0.0)
						if en.has_method("apply_stun"):
							en.apply_stun(2.0)

		if float(fx["life"]) <= 0.0:
			var n_ref = fx.get("node")
			if n_ref != null and is_instance_valid(n_ref):
				n_ref.queue_free()
			for sn in fx.get("nodes", []):
				if sn != null and is_instance_valid(sn):
					sn.queue_free()
			active_power_effects.remove_at(i)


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


func _draw() -> void:
	if current_biome.is_empty():
		return
	var hw := arena_half.x
	var hh := arena_half.y
	var wall_side: Color = current_biome.get("wall_side", Color("#16221b"))
	var trim: Color = current_biome.get("trim", Color("#6d9174"))

	# Outer stone fortress rim border
	draw_rect(Rect2(-hw - 18.0, -hh - 18.0, hw * 2.0 + 36.0, hh * 2.0 + 36.0), wall_side, false, 20.0)
	draw_rect(Rect2(-hw, -hh, hw * 2.0, hh * 2.0), trim.darkened(0.25), false, 3.0)

	# Hazards (Glowing Elemental Floor Zones / Iron Spike Grates)
	for h in hazards:
		var hp_pos: Vector2 = h["pos"]
		var hr: float = float(h["r"])
		var htype := String(h["type"])
		var hcol := Color("#ff491c") if htype == "lava_pool" else (Color("#38bdf8") if htype == "frost_mist" else (Color("#2dd4bf") if htype == "morgul_curse" else Color("#94a3b8")))
		var pulse := 0.24 + sin(_time * 4.0) * 0.08
		draw_circle(hp_pos, hr, Color(hcol.r, hcol.g, hcol.b, pulse))
		draw_arc(hp_pos, hr, 0.0, TAU, 32, Color(hcol.r, hcol.g, hcol.b, 0.72), 2.2, true)
		if htype == "spike_grate":
			for si in range(8):
				var sa := float(si) * TAU / 8.0
				var sp := hp_pos + Vector2(cos(sa), sin(sa)) * (hr * 0.55)
				draw_colored_polygon(PackedVector2Array([sp + Vector2(-5, 6), sp + Vector2(5, 6), sp + Vector2(0, -10)]), Color("#cbd5e1"))

	# Vivid interactive highlight on live explosive barrels & magma crystals!
	for b in barrels:
		if not bool(b["alive"]):
			continue
		var bpos: Vector2 = b["pos"]
		var spark_p := 1.0 + sin(_time * 10.5 + bpos.x) * 0.22
		var ring_r := 25.0 + sin(_time * 5.2 + bpos.y) * 3.0
		draw_circle(bpos + Vector2(0.0, 4.0), ring_r, Color("#ff6a1a", 0.14))
		draw_arc(bpos + Vector2(0.0, 4.0), ring_r, 0.0, TAU, 24, Color("#ff8c38", 0.55), 2.0, true)
		draw_circle(bpos + Vector2(0.0, -34.0), 7.5 * spark_p, Color("#ff7024", 0.85))
		draw_circle(bpos + Vector2(0.0, -34.0), 3.4, Color("#fef08a"))
		var mote_y := -38.0 - fmod(_time * 24.0 + absf(bpos.x), 18.0)
		draw_circle(bpos + Vector2(sin(_time * 7.0 + bpos.y) * 6.0, mote_y), 2.2, Color("#fde047", 0.78))

	# Unmistakable luminous highlight animation around ALL unopened collectible/investigatable caches!
	for c in caches:
		if bool(c["opened"]):
			continue
		var cpos: Vector2 = c["pos"]
		var dist_h: float = hero.global_position.distance_to(cpos) if is_instance_valid(hero) else 999.0
		var ct_draw := String(c.get("type", ""))
		var gcol: Color = c.get("glow_color", Color("#fde047"))
		if ct_draw == "power_relic" or ct_draw == "power_drop":
			gcol = c.get("power", {}).get("color", Color("#7dd3fc"))

		var pulse := 0.5 + 0.5 * sin(_time * 4.4 + cpos.x * 0.03)
		var ring_rad := 31.0 + pulse * 6.5
		var prox_boost := clampf(1.0 - (dist_h / 260.0), 0.0, 1.0)
		# 1. Soft radiant ground glow + dual rotating beacon rings
		draw_circle(cpos + Vector2(0.0, 4.0), ring_rad, Color(gcol.r, gcol.g, gcol.b, 0.16 + pulse * 0.10 + prox_boost * 0.12))
		draw_arc(cpos + Vector2(0.0, 4.0), ring_rad, 0.0, TAU, 32, Color(gcol.r, gcol.g, gcol.b, 0.62 + pulse * 0.30), 2.6, true)
		var rot_a := _time * 1.9 + cpos.x * 0.01
		for seg in range(4):
			var sa := rot_a + float(seg) * (TAU * 0.25)
			draw_arc(cpos + Vector2(0.0, 4.0), ring_rad + 7.5, sa, sa + 0.62, 10, Color(1.0, 0.98, 0.82, 0.52 + pulse * 0.32), 2.0, true)

		# 2. Orbiting rising starlight sparkles around the object
		for si in range(3):
			var sa2 := _time * 2.4 + float(si) * (TAU / 3.0) + cpos.y * 0.02
			var rise := fmod(_time * 22.0 + float(si) * 14.0, 42.0)
			var sp_pos := cpos + Vector2(cos(sa2) * 24.0, 6.0 - rise)
			var sp_a := sin((rise / 42.0) * PI)
			draw_circle(sp_pos, 3.2 * sp_a, Color(gcol.r, gcol.g, gcol.b, 0.9 * sp_a))
			draw_circle(sp_pos, 1.5 * sp_a, Color(1.0, 1.0, 1.0, sp_a))

		# 3. Crisp floating diamond investigation beacon bobbing clearly above the object!
		var bob_y := -42.0 + sin(_time * 5.0 + cpos.x * 0.04) * 5.5
		var top_pt := cpos + Vector2(0.0, bob_y)
		var d_sz := 8.5 if (ct_draw == "power_relic" or ct_draw == "power_drop") else 7.0
		var diamond := PackedVector2Array([
			top_pt + Vector2(0.0, -d_sz),
			top_pt + Vector2(d_sz * 0.78, 0.0),
			top_pt + Vector2(0.0, d_sz),
			top_pt + Vector2(-d_sz * 0.78, 0.0),
		])
		draw_circle(top_pt, d_sz + 5.0, Color(gcol.r, gcol.g, gcol.b, 0.28 + pulse * 0.18))
		draw_colored_polygon(diamond, gcol)
		draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color.WHITE, 1.6, true)

		# 4. Gentle light pulse on attached PointLight2D
		if is_instance_valid(c.get("light")):
			c["light"].energy = 1.05 + pulse * 0.45 + prox_boost * 0.35

	# Live Active Middle-earth Cast Power Visuals (Great Eagles, Rohirrim, Wizard Beams, Ent Roots, Troll Aura!)
	for fx in active_power_effects:
		var fpid: String = String(fx["id"])
		var fcol: Color = fx.get("color", Color("#7dd3fc"))
		if fpid == "troll_ally":
			var tp: Vector2 = fx["pos"]
			var frac: float = clampf(float(fx["life"]) / maxf(0.1, float(fx["max_life"])), 0.0, 1.0)
			draw_arc(tp + Vector2(0.0, 6.0), 44.0, 0.0, TAU, 28, Color(fcol.r, fcol.g, fcol.b, 0.75), 3.0, true)
			draw_rect(Rect2(tp.x - 32.0, tp.y - 102.0, 64.0, 6.0), Color(0.04, 0.06, 0.08, 0.9))
			draw_rect(Rect2(tp.x - 31.0, tp.y - 101.0, 62.0 * frac, 4.0), Color("#4ade80"))
		elif fpid == "great_eagles":
			for b in fx["birds"]:
				var bp: Vector2 = b["pos"]
				var bdir: Vector2 = (b["vel"] as Vector2).normalized()
				var bperp: Vector2 = Vector2(-bdir.y, bdir.x)
				var wing: float = 24.0 + sin(float(b["flap"])) * 10.0
				draw_line(bp - bdir * 34.0, bp, Color("#fde047", 0.45), 6.0, true)
				draw_polyline(PackedVector2Array([
					bp - bdir * 10.0 - bperp * wing,
					bp + bdir * 14.0,
					bp - bdir * 10.0 + bperp * wing,
				]), Color("#fef08a"), 5.5, true)
				draw_polyline(PackedVector2Array([
					bp - bdir * 8.0 - bperp * (wing * 0.8),
					bp + bdir * 12.0,
					bp - bdir * 8.0 + bperp * (wing * 0.8),
				]), Color("#92400e"), 2.8, true)
		elif fpid == "wizard_blast":
			var a: float = clampf(float(fx["life"]) / maxf(0.1, float(fx["max_life"])), 0.0, 1.0)
			draw_line(fx["p1"], fx["target"], Color(fcol.r, fcol.g, fcol.b, a * 0.85), 11.0 * a, true)
			draw_line(fx["p2"], fx["target"], Color(fcol.r, fcol.g, fcol.b, a * 0.85), 11.0 * a, true)
			draw_line(fx["p1"], fx["target"], Color(1.0, 1.0, 1.0, a), 4.0 * a, true)
			draw_line(fx["p2"], fx["target"], Color(1.0, 1.0, 1.0, a), 4.0 * a, true)
		elif fpid == "ent_roots":
			var a: float = clampf(float(fx["life"]) / maxf(0.1, float(fx["max_life"])), 0.0, 1.0)
			for rp in fx["roots"]:
				draw_arc(rp, 34.0, 0.0, TAU, 16, Color("#4ade80", a * 0.85), 4.0, true)
				for ri in range(5):
					var ra := float(ri) * TAU / 5.0
					draw_line(rp, rp + Vector2.from_angle(ra) * 38.0, Color("#78350f", a), 5.0, true)
		elif fpid == "rohirrim_charge":
			var rdir: Vector2 = fx["dir"]
			var rperp: Vector2 = Vector2(-rdir.y, rdir.x)
			for r in fx["riders"]:
				var rp: Vector2 = r["pos"]
				draw_line(rp - rdir * 54.0, rp + rdir * 18.0, Color("#fbbf24", 0.55), 14.0, true)
				draw_colored_polygon(PackedVector2Array([
					rp + rdir * 26.0,
					rp - rdir * 16.0 - rperp * 12.0,
					rp - rdir * 16.0 + rperp * 12.0,
				]), Color("#fef08a", 0.92))

	# Pickups (Spinning Gold Coins & Mithril Shards)
	for pk in pickups:
		var ppos: Vector2 = pk["pos"]
		var is_m := String(pk["kind"]) == "mithril"
		var pc := Color("#7dd3fc") if is_m else Color("#fbbf24")
		var bob := sin(_time * 6.0 + ppos.x) * 3.0
		draw_circle(ppos + Vector2(0.0, bob), 9.0 if is_m else 7.0, pc)
		draw_circle(ppos + Vector2(0.0, bob), 4.0, Color.WHITE)

	# Room Pedestal Auras (Valar Boon Orb / Hobbit Campfire / Shop)
	if not room_pedestal.is_empty():
		var rp: Vector2 = room_pedestal["pos"]
		var rc: Color = room_pedestal.get("color", Color("#fbbf24"))
		var rkind := String(room_pedestal["kind"])
		var pulse := 1.0 + sin(_time * 3.8) * 0.1
		draw_arc(rp, 54.0 * pulse, 0.0, TAU, 32, Color(rc.r, rc.g, rc.b, 0.65), 2.8, true)
		if rkind == "boon":
			var oy := -16.0 + sin(_time * 4.0) * 7.0
			draw_circle(rp + Vector2(0.0, oy), 22.0, Color(rc.r, rc.g, rc.b, 0.35))
			draw_circle(rp + Vector2(0.0, oy), 14.0, rc)
			draw_circle(rp + Vector2(0.0, oy), 7.0, Color.WHITE)
		elif rkind == "hobbit":
			var fp := rp + Vector2(22.0, 12.0)
			draw_circle(fp, 14.0 * pulse, Color("#ff7024", 0.55))
			draw_circle(fp, 8.0 * pulse, Color("#fde047"))

	# Glowing Portal Vortex inside each Gothic Exit Doorway
	for d in doors:
		var dp: Vector2 = d["pos"]
		var dc: Color = d.get("color", Color("#fbbf24"))
		var pulse := 1.0 + sin(_time * 4.5) * 0.08
		draw_circle(dp + Vector2(0.0, -14.0), 30.0 * pulse, Color(dc.r, dc.g, dc.b, 0.36))
		draw_arc(dp + Vector2(0.0, -14.0), 26.0 * pulse, _time * 2.5, _time * 2.5 + 2.4, 18, dc, 3.2, true)
		draw_circle(dp + Vector2(0.0, -14.0), 11.0, Color.WHITE)
