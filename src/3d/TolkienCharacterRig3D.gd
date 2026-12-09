extends Node3D
## Curated CC0 3D Medieval Character & Creature Rig System (Powered by KayKit Adventurers & Skeletons)!
## Instantiates handcrafted rigged 3D .glb characters with 41-bone Skeleton3D + 76+ real keyframed
## AnimationPlayer clips (Idle, Running, 3-Hit Melee Combos, Dual-Wield, Ranged Aim/Shoot, Spellcast,
## Whirlwind Spin, Dodge, Hit Recoil, Death) and mounts all 14 weapons onto real handslot.r/handslot.l bones!
## Retains articulated 3D quadruped Warg & winged Crebain Swarm rigs for non-humanoid beasts.

const CHAR_SCENES := {
	"knight": "res://assets/kaykit/characters/Knight.glb",
	"rogue": "res://assets/kaykit/characters/Rogue_Hooded.glb",
	"barbarian": "res://assets/kaykit/characters/Barbarian.glb",
	"mage": "res://assets/kaykit/characters/Mage.glb",
	"skel_warrior": "res://assets/kaykit/characters/Skeleton_Warrior.glb",
	"skel_rogue": "res://assets/kaykit/characters/Skeleton_Rogue.glb",
	"skel_mage": "res://assets/kaykit/characters/Skeleton_Mage.glb",
	"skel_minion": "res://assets/kaykit/characters/Skeleton_Minion.glb",
}

const WEAPON_SCENES := {
	"sword_1h": "res://assets/kaykit/weapons/sword_1handed.gltf",
	"sword_2h": "res://assets/kaykit/weapons/sword_2handed.gltf",
	"dagger": "res://assets/kaykit/weapons/dagger.gltf",
	"axe_1h": "res://assets/kaykit/weapons/axe_1handed.gltf",
	"axe_2h": "res://assets/kaykit/weapons/axe_2handed.gltf",
	"crossbow": "res://assets/kaykit/weapons/crossbow_2handed.gltf",
	"arrow": "res://assets/kaykit/weapons/arrow.gltf",
	"staff": "res://assets/kaykit/weapons/staff.gltf",
	"wand": "res://assets/kaykit/weapons/wand.gltf",
	"shield_round": "res://assets/kaykit/weapons/shield_round.gltf",
	"shield_badge": "res://assets/kaykit/weapons/shield_badge.gltf",
	"spellbook": "res://assets/kaykit/weapons/spellbook_open.gltf",
	"quiver": "res://assets/kaykit/weapons/quiver.gltf",
}

# Built-in weapon/prop mesh names inside KayKit Adventurer .glb files that must be hidden before equipping
const EMBEDDED_PROP_MESHES := [
	"1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield",
	"1H_Sword", "2H_Sword", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable",
	"1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Mug",
	"Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff",
]

static var _packed_cache: Dictionary = {}

var rig_kind: String = "kaykit" # kaykit | quadruped | flock
var archetype_id: String = "aragorn"
var weapon_id: String = "sword"
var has_kaykit_rig: bool = false

# KayKit Skeleton & AnimationPlayer references
var root_pivot: Node3D
var model_root: Node3D
var skel: Skeleton3D
var anim_player: AnimationPlayer
var current_anim: String = ""
var hand_r_attach: BoneAttachment3D
var hand_l_attach: BoneAttachment3D
var head_attach: BoneAttachment3D
var chest_attach: BoneAttachment3D
var weapon_socket: Node3D
var offhand_socket: Node3D
var back_socket: Node3D
var aura_ring: MeshInstance3D

# Fallback procedural creature joints (Warg / Crebain Swarm)
var hips: Node3D
var torso: Node3D
var head_pivot: Node3D
var cloak_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var leg_bl: Node3D
var leg_br: Node3D

# Materials for hit-flash & ring stealth
var body_mats: Array[StandardMaterial3D] = []
var orig_colors: Array[Color] = []
var orig_emissions: Array[Color] = []
var orig_emit_energies: Array[float] = []

# Animation State
var walk_phase: float = 0.0
var idle_time: float = 0.0
var attack_timer: float = 0.0
var attack_duration: float = 0.28
var attack_combo: int = 0
var attack_style: String = "sword" # sword | heavy | dual | bow | magic
var special_style: String = ""
var special_timer: float = 0.0
var special_duration: float = 0.45
var hit_recoil_timer: float = 0.0
var hit_recoil_dir: Vector3 = Vector3.BACK
var flash_amount: float = 0.0
var charge_ratio: float = 0.0
var is_dashing: bool = false
var is_dead: bool = false
var death_prog: float = 0.0
var stealth_alpha: float = 1.0
var base_scale_vec: Vector3 = Vector3.ONE
var _action_anim_nonce: int = 0
var _last_played_nonce: int = -1


static func _get_packed(path: String) -> PackedScene:
	if not _packed_cache.has(path):
		if ResourceLoader.exists(path):
			_packed_cache[path] = load(path)
		else:
			_packed_cache[path] = null
	return _packed_cache[path] as PackedScene


func _make_mat(col: Color, rough: float = 0.65, metal: float = 0.1, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.01:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	body_mats.append(m)
	orig_colors.append(col)
	orig_emissions.append(emit if emit_energy > 0.01 else Color.BLACK)
	orig_emit_energies.append(emit_energy)
	return m


func _add_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _cyl(top_r: float, bot_r: float, h: float, segs: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	return c


func _sph(r: float, segs: int = 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = 6
	return s


func _clear_rig() -> void:
	for c in get_children():
		c.queue_free()
	body_mats.clear()
	orig_colors.clear()
	orig_emissions.clear()
	orig_emit_energies.clear()
	skel = null
	anim_player = null
	model_root = null
	hand_r_attach = null
	hand_l_attach = null
	head_attach = null
	chest_attach = null
	weapon_socket = null
	offhand_socket = null
	back_socket = null
	aura_ring = null
	hips = null
	torso = null
	head_pivot = null
	cloak_pivot = null
	arm_l = null
	arm_r = null
	leg_l = null
	leg_r = null
	leg_bl = null
	leg_br = null
	has_kaykit_rig = false
	current_anim = ""
	is_dead = false
	death_prog = 0.0
	root_pivot = Node3D.new()
	add_child(root_pivot)


func _instantiate_kaykit(char_key: String, tint: Color, emit_col: Color, emit_energy: float, scale_vec: Vector3, hide_meshes: Array[String], crown_style: String = "none", crown_col: Color = Color("#fbbf24")) -> bool:
	var path: String = String(CHAR_SCENES.get(char_key, ""))
	var ps := _get_packed(path)
	if ps == null:
		return false

	var inst := ps.instantiate() as Node3D
	if inst == null:
		return false

	rig_kind = "kaykit"
	has_kaykit_rig = true
	model_root = inst
	base_scale_vec = scale_vec
	root_pivot.scale = scale_vec
	root_pivot.add_child(inst)

	# Locate Skeleton3D, AnimationPlayer, and customize all character meshes
	var meshes: Array[MeshInstance3D] = []
	_collect_kaykit_nodes(inst, meshes)

	for mi in meshes:
		if mi.name in EMBEDDED_PROP_MESHES or mi.name in hide_meshes:
			mi.visible = false
			continue
		mi.visible = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var is_eye := "Eyes" in mi.name
		var scount := mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si in range(scount):
			var base_mat := mi.get_active_material(si)
			var dup: StandardMaterial3D
			if base_mat is StandardMaterial3D:
				dup = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			else:
				dup = StandardMaterial3D.new()
			if is_eye and emit_energy > 0.05:
				dup.albedo_color = emit_col
				dup.emission_enabled = true
				dup.emission = emit_col
				dup.emission_energy_multiplier = maxf(2.6, emit_energy * 3.0)
				orig_colors.append(emit_col)
				orig_emissions.append(emit_col)
				orig_emit_energies.append(dup.emission_energy_multiplier)
			else:
				dup.albedo_color = tint
				dup.roughness = clampf(dup.roughness, 0.35, 0.85)
				if emit_energy > 0.01:
					dup.emission_enabled = true
					dup.emission = emit_col
					dup.emission_energy_multiplier = emit_energy
					orig_emissions.append(emit_col)
					orig_emit_energies.append(emit_energy)
				else:
					orig_emissions.append(Color.BLACK)
					orig_emit_energies.append(0.0)
				orig_colors.append(tint)
			body_mats.append(dup)
			mi.set_surface_override_material(si, dup)

	# Set up BoneAttachment3D sockets on real Skeleton3D bones!
	if skel != null:
		hand_r_attach = _make_bone_attach("handslot.r")
		weapon_socket = Node3D.new()
		hand_r_attach.add_child(weapon_socket)

		hand_l_attach = _make_bone_attach("handslot.l")
		offhand_socket = Node3D.new()
		hand_l_attach.add_child(offhand_socket)

		chest_attach = _make_bone_attach("chest")
		back_socket = Node3D.new()
		chest_attach.add_child(back_socket)

		head_attach = _make_bone_attach("head")
		_build_head_ornament(crown_style, crown_col)

	# Configure looping animations on AnimationPlayer
	if anim_player != null:
		for loop_name in ["Idle", "Idle_Combat", "Running_A", "Running_B", "Walking_A", "2H_Ranged_Aiming", "Spellcasting", "Blocking", "2H_Melee_Idle"]:
			if anim_player.has_animation(loop_name):
				var anim := anim_player.get_animation(loop_name)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle", 0.0, 1.0)
	return true


func _collect_kaykit_nodes(node: Node, meshes: Array[MeshInstance3D]) -> void:
	if node is Skeleton3D and skel == null:
		skel = node as Skeleton3D
	elif node is AnimationPlayer and anim_player == null:
		anim_player = node as AnimationPlayer
	elif node is MeshInstance3D:
		meshes.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_kaykit_nodes(c, meshes)


func _make_bone_attach(bone_name: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone_name
	skel.add_child(ba)
	return ba


func _build_head_ornament(crown_style: String, crown_col: Color) -> void:
	if head_attach == null or crown_style == "none":
		return
	var m_crown := _make_mat(crown_col, 0.22, 0.88, crown_col, 0.75)
	match crown_style:
		"circlet":
			var c_mesh := TorusMesh.new()
			c_mesh.inner_radius = 0.28
			c_mesh.outer_radius = 0.33
			_add_part(head_attach, c_mesh, m_crown, Vector3(0.0, 0.44, 0.02))
		"king_crown":
			_add_part(head_attach, _cyl(0.30, 0.28, 0.16, 12), m_crown, Vector3(0.0, 0.56, 0.0))
			for a in range(5):
				var ang := float(a) * TAU / 5.0
				_add_part(head_attach, _cyl(0.01, 0.05, 0.20, 6), m_crown, Vector3(cos(ang) * 0.26, 0.70, sin(ang) * 0.26))
		"sauron_crown":
			var m_obs := _make_mat(Color("#1f2229"), 0.28, 0.90, Color("#ff491c"), 0.35)
			_add_part(head_attach, _cyl(0.32, 0.34, 0.22, 10), m_obs, Vector3(0.0, 0.52, 0.0))
			for a in range(6):
				var ang := float(a) * TAU / 6.0
				_add_part(head_attach, _cyl(0.01, 0.065, 0.56, 6), m_obs, Vector3(cos(ang) * 0.28, 0.86, sin(ang) * 0.28))
		"nazgul_crown":
			var m_iron := _make_mat(Color("#334155"), 0.32, 0.88, crown_col, 0.55)
			for a in range(5):
				var ang := float(a) * TAU / 5.0
				_add_part(head_attach, _cyl(0.01, 0.05, 0.42, 6), m_iron, Vector3(cos(ang) * 0.24, 0.74, sin(ang) * 0.24))


# ==============================================================================
# BUILD HERO RIG (ALL 7 FELLOWSHIP HEROES — CURATED CC0 KAYKIT 3D MODELS!)
# ==============================================================================
func build_hero(hero_id: String, wep_id: String) -> void:
	_clear_rig()
	archetype_id = hero_id
	weapon_id = wep_id

	var char_key := "knight"
	var tint := Color("#d4e4d6")
	var emit_col := Color.BLACK
	var emit_e := 0.0
	var scl := Vector3(0.92, 0.92, 0.92)
	var hide_m: Array[String] = []
	var crown := "none"
	var trim_col := Color("#fde047")

	match hero_id:
		"aragorn":
			char_key = "knight"
			tint = Color("#86a68d") # Ranger forest-green & weathered Gondor steel
			hide_m = ["Knight_Helmet"]
			trim_col = Color("#e0c068")
			scl = Vector3(1.02, 1.04, 1.02)
		"legolas":
			char_key = "rogue"
			tint = Color("#88c499") # Mirkwood emerald-green hooded archer
			trim_col = Color("#86efac")
			scl = Vector3(0.96, 1.05, 0.96)
		"gimli":
			char_key = "barbarian"
			tint = Color("#d9917e") # Dwarven crimson & bronze-iron mail
			trim_col = Color("#f59e0b")
			scl = Vector3(1.14, 0.84, 1.14) # Stout Dwarven build!
		"gandalf":
			char_key = "mage"
			tint = Color("#c8d2de") # Gandalf the Grey/White wizard robes + iconic pointed hat!
			trim_col = Color("#ffe082")
			scl = Vector3(1.02, 1.06, 1.02)
		"galadriel":
			char_key = "mage"
			tint = Color("#e8f6ff") # Radiant Lothlórien starlight silver robes
			emit_col = Color("#7dd3fc")
			emit_e = 0.22
			hide_m = ["Mage_Hat"]
			crown = "circlet"
			trim_col = Color("#7dd3fc")
			scl = Vector3(0.95, 1.05, 0.95)
		"boromir":
			char_key = "knight"
			tint = Color("#aebfd4") # Gondor silver-navy & golden horn trim
			hide_m = ["Knight_Helmet"]
			trim_col = Color("#f2c76e")
			scl = Vector3(1.08, 1.04, 1.08)
		"isildur":
			char_key = "knight"
			tint = Color("#92d4cc") # Númenórean sea-emerald & silver plate
			emit_col = Color("#34d399")
			emit_e = 0.14
			hide_m = ["Knight_Helmet"]
			crown = "king_crown"
			trim_col = Color("#62f2b0")
			scl = Vector3(1.04, 1.06, 1.04)

	_instantiate_kaykit(char_key, tint, emit_col, emit_e, scl, hide_m, crown, trim_col)
	equip_weapon(wep_id, trim_col)

	# Crisp subtle ground hero locator ring
	var r_mesh := TorusMesh.new()
	r_mesh.inner_radius = 0.64
	r_mesh.outer_radius = 0.74
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(trim_col.r, trim_col.g, trim_col.b, 0.70)
	r_mat.emission_enabled = true
	r_mat.emission = trim_col
	r_mat.emission_energy_multiplier = 1.4
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_ring = _add_part(self, r_mesh, r_mat, Vector3(0.0, 0.04, 0.0))
	aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# DYNAMIC KAYKIT 3D WEAPON MOUNTING ON REAL HAND BONES (ALL 14 WEAPONS!)
# ==============================================================================
func _attach_weapon_scene(parent: Node3D, wep_key: String, glow_col: Color, glow_e: float = 0.22, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
	var path: String = String(WEAPON_SCENES.get(wep_key, ""))
	var ps := _get_packed(path)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)
	_tint_weapon_tree(inst, glow_col, glow_e)
	return inst


func _tint_weapon_tree(node: Node, glow_col: Color, glow_e: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var scount := mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si in range(scount):
			var base_mat := mi.get_active_material(si)
			var dup: StandardMaterial3D
			if base_mat is StandardMaterial3D:
				dup = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			else:
				dup = StandardMaterial3D.new()
			if glow_e > 0.01:
				dup.emission_enabled = true
				dup.emission = glow_col
				dup.emission_energy_multiplier = glow_e
			mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_weapon_tree(c, glow_col, glow_e)


func equip_weapon(wep_id: String, accent_col: Color = Color("#fde047")) -> void:
	weapon_id = wep_id
	if weapon_socket == null or offhand_socket == null:
		return
	for c in weapon_socket.get_children():
		c.queue_free()
	for c in offhand_socket.get_children():
		c.queue_free()
	if back_socket != null:
		for c in back_socket.get_children():
			c.queue_free()

	var w_data: Dictionary = DataRegistry.get_weapon(wep_id)
	var grp := String(w_data.get("group", "swords"))
	var w_col: Color = w_data.get("color", accent_col)
	if wep_id == "twin_daggers":
		attack_style = "dual"
	elif grp == "bows":
		attack_style = "bow"
	elif grp == "magic":
		attack_style = "magic"
	elif grp == "heavy" or wep_id in ["greatsword", "spear"]:
		attack_style = "heavy"
	else:
		attack_style = "sword"

	match wep_id:
		"bow", "greatbow", "fire_shortbow":
			var sc := Vector3(1.15, 1.15, 1.15) if wep_id == "greatbow" else Vector3(0.95, 0.95, 0.95)
			_attach_weapon_scene(weapon_socket, "crossbow", w_col, 0.30, Vector3.ZERO, Vector3.ZERO, sc)
			if back_socket != null:
				_attach_weapon_scene(back_socket, "quiver", w_col, 0.12, Vector3(0.0, 0.18, -0.34), Vector3(0.0, 0.0, -18.0), Vector3(0.95, 0.95, 0.95))
		"wand":
			_attach_weapon_scene(weapon_socket, "staff", w_col, 0.45, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
			_attach_weapon_scene(offhand_socket, "spellbook", w_col, 0.32, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 0.85, 0.85))
		"starlight":
			_attach_weapon_scene(weapon_socket, "wand", w_col, 0.65, Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 1.15, 1.15))
			_attach_weapon_scene(offhand_socket, "spellbook", w_col, 0.45, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 0.9, 0.9))
		"staff_sword":
			_attach_weapon_scene(weapon_socket, "staff", w_col, 0.42, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
			_attach_weapon_scene(offhand_socket, "sword_1h", Color("#bae6fd"), 0.35, Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 0.95, 0.95))
		"axe":
			_attach_weapon_scene(weapon_socket, "axe_2h", w_col, 0.22, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.05, 1.05))
		"hammer":
			# Dwarven War-Axe/Maul — heavy 2H axe with glowing forge core
			_attach_weapon_scene(weapon_socket, "axe_2h", w_col, 0.48, Vector3.ZERO, Vector3.ZERO, Vector3(1.18, 1.10, 1.18))
		"spear":
			_attach_weapon_scene(weapon_socket, "staff", w_col, 0.25, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 1.18, 0.85))
			var m_tip := _make_mat(Color("#e2e8f0"), 0.2, 0.9, w_col, 0.5)
			_add_part(weapon_socket, _cyl(0.01, 0.11, 0.52, 6), m_tip, Vector3(0.0, 1.38, 0.0))
		"shield_sword":
			_attach_weapon_scene(weapon_socket, "sword_1h", w_col, 0.25, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
			_attach_weapon_scene(offhand_socket, "shield_round", w_col, 0.18, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.0))
		"twin_daggers":
			_attach_weapon_scene(weapon_socket, "dagger", w_col, 0.35, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.05, 1.05))
			_attach_weapon_scene(offhand_socket, "dagger", w_col, 0.35, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.05, 1.05))
		"greatsword":
			_attach_weapon_scene(weapon_socket, "sword_2h", w_col, 0.35, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.05, 1.05))
		"sabre":
			_attach_weapon_scene(weapon_socket, "sword_1h", w_col, 0.32, Vector3.ZERO, Vector3.ZERO, Vector3(1.02, 1.08, 1.02))
		_:
			# Westernesse Longsword / Andúril
			_attach_weapon_scene(weapon_socket, "sword_1h", w_col, 0.28, Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.05, 1.05))


# ==============================================================================
# BUILD ENEMY, MINI-BOSS, HOBBIT ALLY, AND 4 MULTI-PHASE BOSS RIGS!
# ==============================================================================
func build_enemy(visual_kind: String, body_col: Color, acc_col: Color, scale_mult: float = 1.0, is_miniboss: bool = false) -> void:
	_clear_rig()
	archetype_id = visual_kind

	if visual_kind == "warg":
		rig_kind = "quadruped"
		base_scale_vec = Vector3.ONE * scale_mult
		root_pivot.scale = base_scale_vec
		_build_warg_rig(body_col, acc_col, is_miniboss)
	elif visual_kind == "crebain_swarm":
		rig_kind = "flock"
		base_scale_vec = Vector3.ONE * scale_mult
		root_pivot.scale = base_scale_vec
		_build_crebain_rig(body_col, acc_col)
	elif visual_kind == "sauron":
		# SAURON, THE DARK LORD — Towering Obsidian Plate + Spiked Iron Crown + Mount Doom Ember Glow!
		_instantiate_kaykit(
			"skel_warrior", Color("#2a222c"), Color("#ff491c"), 0.55,
			Vector3.ONE * (1.28 * scale_mult), ["Skeleton_Warrior_Helmet"], "sauron_crown", Color("#ff491c")
		)
		equip_weapon("hammer", Color("#ff6a1a"))
	elif visual_kind == "saruman":
		# SARUMAN THE WHITE — Stark White Wizard Robes + Fiery Orthanc Staff!
		_instantiate_kaykit(
			"mage", Color("#f4f6fa"), Color("#fbbf24"), 0.16,
			Vector3.ONE * (0.98 * scale_mult), ["Mage_Hat"], "none", acc_col
		)
		equip_weapon("wand", Color("#f97316"))
	elif visual_kind == "boromir":
		# CORRUPTED BOROMIR — Fallen Captain of Gondor with Ring-Touched Gold Aura!
		_instantiate_kaykit(
			"knight", Color("#646f82"), Color("#fbbf24"), 0.28,
			Vector3.ONE * (1.02 * scale_mult), ["Knight_Helmet"], "none", Color("#fbbf24")
		)
		equip_weapon("shield_sword", Color("#fbbf24"))
	elif visual_kind == "nazgul":
		# THE NAZGÛL (WITCH-KING) — Pitch-Black Spectral Robes + Iron Crown + Morgul Greatsword!
		_instantiate_kaykit(
			"skel_mage", Color("#1e293b"), Color("#2dd4bf"), 0.58,
			Vector3.ONE * (1.05 * scale_mult), ["Skeleton_Mage_Hat"], "nazgul_crown", Color("#2dd4bf")
		)
		equip_weapon("greatsword", Color("#2dd4bf"))
	elif visual_kind in ["frodo", "sam"]:
		# HOBBIT ALLIES — Shire Cloaks at True Hobbit Scale!
		var h_tint := Color("#6ec492") if visual_kind == "frodo" else Color("#e69a55")
		_instantiate_kaykit(
			"rogue", h_tint, Color.BLACK, 0.0,
			Vector3.ONE * (0.72 * scale_mult), [], "none", acc_col
		)
		equip_weapon("twin_daggers" if visual_kind == "frodo" else "axe", acc_col)
	elif visual_kind == "olog_hai":
		# HULKING MORDOR OLOG-HAI TROLL
		_instantiate_kaykit(
			"skel_warrior", body_col.lightened(0.22), acc_col, 0.20,
			Vector3(1.18, 1.06, 1.18) * scale_mult, [], "king_crown" if is_miniboss else "none", Color("#fbbf24")
		)
		equip_weapon("hammer", acc_col)
	elif visual_kind in ["barrow_wight", "morgul_stalker", "dunland_pyromancer", "haradrim_sorcerer", "moria_drummer"]:
		var is_wraith := visual_kind in ["barrow_wight", "morgul_stalker"]
		_instantiate_kaykit(
			"skel_mage", body_col.lightened(0.18), acc_col, 0.42 if is_wraith else 0.22,
			Vector3.ONE * (0.90 * scale_mult), [], "king_crown" if is_miniboss else "none", Color("#fbbf24")
		)
		equip_weapon("sword" if is_wraith else "wand", acc_col)
	elif visual_kind in ["goblin_archer", "uruk_crossbow"]:
		_instantiate_kaykit(
			"skel_rogue", body_col.lightened(0.28), acc_col, 0.15,
			Vector3.ONE * (0.86 * scale_mult), [], "king_crown" if is_miniboss else "none", Color("#fbbf24")
		)
		equip_weapon("bow", acc_col)
	elif visual_kind in ["uruk_hai", "black_uruk", "uruk_pikeman", "haradrim_lancer"]:
		_instantiate_kaykit(
			"skel_warrior", body_col.lightened(0.25), acc_col, 0.16,
			Vector3.ONE * (0.94 * scale_mult), [], "king_crown" if is_miniboss else "none", Color("#fbbf24")
		)
		equip_weapon("spear" if visual_kind in ["uruk_pikeman", "haradrim_lancer"] else "axe", acc_col)
	else:
		# Moria Orcs, Goblins, Snaga, Dunlendings
		_instantiate_kaykit(
			"skel_minion", body_col.lightened(0.32), acc_col, 0.12,
			Vector3.ONE * (0.84 * scale_mult), [], "king_crown" if is_miniboss else "none", Color("#fbbf24")
		)
		equip_weapon("sword", acc_col)

	if is_miniboss:
		var r_mesh := TorusMesh.new()
		r_mesh.inner_radius = 0.80
		r_mesh.outer_radius = 0.94
		var r_mat := StandardMaterial3D.new()
		r_mat.albedo_color = Color("#fbbf24")
		r_mat.emission_enabled = true
		r_mat.emission = Color("#fbbf24")
		r_mat.emission_energy_multiplier = 2.0
		aura_ring = _add_part(self, r_mesh, r_mat, Vector3(0.0, 0.05, 0.0))


func _build_warg_rig(body_col: Color, acc_col: Color, crowned: bool) -> void:
	var m_fur := _make_mat(body_col, 0.88, 0.0)
	var m_dark := _make_mat(body_col.darkened(0.35), 0.9, 0.0)
	var m_eye := _make_mat(acc_col, 0.1, 0.0, acc_col, 3.2)

	hips = Node3D.new()
	hips.position = Vector3(0.0, 0.65, 0.0)
	root_pivot.add_child(hips)
	torso = Node3D.new()
	hips.add_child(torso)
	_add_part(torso, _box(Vector3(0.62, 0.50, 1.28)), m_fur, Vector3(0.0, 0.05, 0.0))
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.20, 0.68)
	torso.add_child(head_pivot)
	_add_part(head_pivot, _box(Vector3(0.46, 0.38, 0.56)), m_fur, Vector3(0.0, 0.0, 0.22))
	_add_part(head_pivot, _sph(0.055, 6), m_eye, Vector3(-0.14, 0.08, 0.44))
	_add_part(head_pivot, _sph(0.055, 6), m_eye, Vector3(0.14, 0.08, 0.44))
	cloak_pivot = Node3D.new()
	cloak_pivot.position = Vector3(0.0, 0.14, -0.64)
	torso.add_child(cloak_pivot)
	_add_part(cloak_pivot, _cyl(0.06, 0.10, 0.62, 6), m_dark, Vector3(0.0, -0.10, -0.26), Vector3(68.0, 0.0, 0.0))
	if crowned:
		_add_part(head_pivot, _cyl(0.16, 0.16, 0.16, 8), _make_mat(Color("#fbbf24"), 0.25, 0.85), Vector3(0.0, 0.26, 0.12))

	leg_l = Node3D.new(); leg_l.position = Vector3(-0.24, -0.10, 0.44); hips.add_child(leg_l)
	_add_part(leg_l, _cyl(0.09, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))
	leg_r = Node3D.new(); leg_r.position = Vector3(0.24, -0.10, 0.44); hips.add_child(leg_r)
	_add_part(leg_r, _cyl(0.09, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))
	leg_bl = Node3D.new(); leg_bl.position = Vector3(-0.24, -0.10, -0.44); hips.add_child(leg_bl)
	_add_part(leg_bl, _cyl(0.10, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))
	leg_br = Node3D.new(); leg_br.position = Vector3(0.24, -0.10, -0.44); hips.add_child(leg_br)
	_add_part(leg_br, _cyl(0.10, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))


func _build_crebain_rig(body_col: Color, acc_col: Color) -> void:
	var m_bird := _make_mat(body_col, 0.75, 0.1)
	var m_eye := _make_mat(acc_col, 0.1, 0.0, acc_col, 2.2)
	hips = Node3D.new()
	hips.position = Vector3(0.0, 1.25, 0.0)
	root_pivot.add_child(hips)
	torso = Node3D.new()
	hips.add_child(torso)
	_add_part(torso, _sph(0.28, 10), m_bird, Vector3.ZERO)
	_add_part(torso, _sph(0.05, 6), m_eye, Vector3(0.0, 0.05, 0.24))
	arm_l = Node3D.new(); arm_l.position = Vector3(-0.22, 0.0, 0.0); torso.add_child(arm_l)
	_add_part(arm_l, _box(Vector3(0.75, 0.06, 0.34)), m_bird, Vector3(-0.36, 0.0, 0.0))
	arm_r = Node3D.new(); arm_r.position = Vector3(0.22, 0.0, 0.0); torso.add_child(arm_r)
	_add_part(arm_r, _box(Vector3(0.75, 0.06, 0.34)), m_bird, Vector3(0.36, 0.0, 0.0))


# ==============================================================================
# REAL KEYFRAMED SKELETAL ANIMATION STATE MACHINE!
# ==============================================================================
func trigger_attack(combo_idx: int = 0, dur: float = 0.28) -> void:
	attack_combo = combo_idx % 3
	attack_duration = maxf(0.16, dur)
	attack_timer = attack_duration
	_action_anim_nonce += 1


func trigger_special(style: String, dur: float = 0.48) -> void:
	special_style = style
	special_duration = maxf(0.24, dur)
	special_timer = special_duration
	_action_anim_nonce += 1


func trigger_hit_recoil(from_dir: Vector3) -> void:
	hit_recoil_timer = 0.22
	hit_recoil_dir = from_dir.normalized() if from_dir.length() > 0.01 else Vector3.BACK
	flash_amount = 1.0


func _play_anim(clip: String, blend: float = 0.12, speed: float = 1.0, force_restart: bool = false) -> void:
	if anim_player == null:
		return
	var chosen := clip
	if not anim_player.has_animation(chosen):
		chosen = "Idle"
	if not anim_player.has_animation(chosen):
		return
	if force_restart or current_anim != chosen or not anim_player.is_playing():
		current_anim = chosen
		anim_player.speed_scale = speed
		anim_player.play(chosen, blend)
	else:
		anim_player.speed_scale = speed


func update_animation(delta: float, move_speed_ratio: float, aim_yaw: float, dashing: bool = false, charging: float = 0.0) -> void:
	idle_time += delta
	is_dashing = dashing
	charge_ratio = clampf(charging, 0.0, 1.0)
	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	if special_timer > 0.0:
		special_timer = maxf(0.0, special_timer - delta)
	if hit_recoil_timer > 0.0:
		hit_recoil_timer = maxf(0.0, hit_recoil_timer - delta)
	if flash_amount > 0.0:
		flash_amount = maxf(0.0, flash_amount - delta * 6.5)
	_apply_material_fx()

	if has_kaykit_rig:
		_update_kaykit_animation(delta, move_speed_ratio, aim_yaw)
	else:
		_update_creature_animation(delta, move_speed_ratio, aim_yaw)


func _update_kaykit_animation(delta: float, move_speed_ratio: float, aim_yaw: float) -> void:
	if is_dead:
		death_prog = minf(1.0, death_prog + delta * 3.0)
		_play_anim("Death_A", 0.08, 1.2)
		return

	# Smoothly rotate character toward aim/movement direction (+Z forward in KayKit glTF!)
	root_pivot.rotation.y = lerp_angle(root_pivot.rotation.y, aim_yaw, clampf(delta * 18.0, 0.0, 1.0))

	# Dramatic vertical lift for Leap Slam / Magic Dome specials & hover for Nazgûl
	var lift_y := 0.0
	if special_timer > 0.0 and special_style == "leap_slam":
		var p := 1.0 - (special_timer / special_duration)
		lift_y = sin(p * PI) * 2.1
	elif special_timer > 0.0 and special_style == "magic_dome":
		var p := 1.0 - (special_timer / special_duration)
		lift_y = sin(p * PI) * 0.75
	elif archetype_id in ["nazgul", "barrow_wight", "morgul_stalker"]:
		lift_y = 0.14 + sin(idle_time * 3.2) * 0.12
	root_pivot.position.y = lerpf(root_pivot.position.y, lift_y, clampf(delta * 16.0, 0.0, 1.0))

	# Select the highest-priority real KayKit skeletal clip!
	var force_new := _last_played_nonce != _action_anim_nonce
	if special_timer > 0.0:
		_last_played_nonce = _action_anim_nonce
		if special_style == "wide_sword_sweep":
			_play_anim("2H_Melee_Attack_Spin", 0.06, 1.75, force_new)
		elif special_style == "magic_dome":
			_play_anim("Spellcast_Raise", 0.06, 1.4, force_new)
		elif special_style == "leap_slam":
			_play_anim("2H_Melee_Attack_Chop", 0.06, 1.35, force_new)
		elif special_style == "charged_super_bow":
			_play_anim("2H_Ranged_Shoot", 0.05, 1.3, force_new)
		else:
			_play_anim("2H_Melee_Attack_Slice", 0.06, 1.5, force_new)
	elif attack_timer > 0.0:
		_last_played_nonce = _action_anim_nonce
		var atk_clip := "1H_Melee_Attack_Slice_Diagonal"
		if attack_style == "bow":
			atk_clip = "2H_Ranged_Shoot"
		elif attack_style == "magic":
			atk_clip = "Spellcast_Shoot"
		elif attack_style == "dual":
			atk_clip = "Dualwield_Melee_Attack_Slice" if attack_combo == 0 else ("Dualwield_Melee_Attack_Chop" if attack_combo == 1 else "Dualwield_Melee_Attack_Stab")
		elif attack_style == "heavy":
			atk_clip = "2H_Melee_Attack_Slice" if attack_combo == 0 else ("2H_Melee_Attack_Chop" if attack_combo == 1 else "2H_Melee_Attack_Stab")
		else:
			atk_clip = "1H_Melee_Attack_Slice_Diagonal" if attack_combo == 0 else ("1H_Melee_Attack_Slice_Horizontal" if attack_combo == 1 else "1H_Melee_Attack_Chop")
		_play_anim(atk_clip, 0.05, 1.85, force_new)
	elif is_dashing:
		_play_anim("Dodge_Forward", 0.05, 1.75)
	elif hit_recoil_timer > 0.08:
		_play_anim("Hit_A", 0.04, 1.6)
	elif charge_ratio > 0.08:
		if attack_style == "bow":
			_play_anim("2H_Ranged_Aiming", 0.08, 1.0)
		elif attack_style == "magic":
			_play_anim("Spellcasting", 0.08, 1.2)
		else:
			_play_anim("Block", 0.08, 1.0)
	elif move_speed_ratio > 0.08:
		_play_anim("Running_A", 0.12, clampf(0.85 + move_speed_ratio * 0.55, 0.85, 1.65))
	else:
		_play_anim("Idle", 0.15, 1.0)


func _update_creature_animation(delta: float, move_speed_ratio: float, aim_yaw: float) -> void:
	if is_dead:
		death_prog = minf(1.0, death_prog + delta * 3.8)
		root_pivot.rotation.x = lerpf(0.0, -PI * 0.48, death_prog)
		root_pivot.position.y = lerpf(0.0, 0.15, death_prog)
		return

	root_pivot.rotation.y = lerp_angle(root_pivot.rotation.y, aim_yaw, clampf(delta * 18.0, 0.0, 1.0))
	var spd := clampf(move_speed_ratio, 0.0, 1.4)
	if spd > 0.06:
		walk_phase += delta * (11.5 + spd * 4.5)
	var stride := sin(walk_phase) * spd
	var bounce := absf(sin(walk_phase)) * 0.14 * spd
	var breath := sin(idle_time * 2.8) * 0.025

	if hips != null:
		var base_h := 0.65 if rig_kind == "quadruped" else 1.25
		hips.position.y = base_h + bounce + breath

	if leg_l != null and leg_r != null:
		leg_l.rotation.x = stride * 0.85
		leg_r.rotation.x = -stride * 0.85
		if leg_bl != null and leg_br != null:
			leg_bl.rotation.x = -stride * 0.85
			leg_br.rotation.x = stride * 0.85

	if rig_kind == "flock" and arm_l != null and arm_r != null:
		var flap := sin(idle_time * 16.0) * 0.72
		arm_l.rotation.z = flap
		arm_r.rotation.z = -flap


func _apply_material_fx() -> void:
	for i in range(body_mats.size()):
		var m := body_mats[i]
		var base_c := orig_colors[i]
		var base_e := orig_emissions[i]
		var base_en := orig_emit_energies[i]
		if flash_amount > 0.05:
			m.albedo_color = base_c.lerp(Color.WHITE, flash_amount * 0.85)
			m.emission_enabled = true
			m.emission = Color("#fff3c4")
			m.emission_energy_multiplier = flash_amount * 2.4
		else:
			m.albedo_color = Color(base_c.r, base_c.g, base_c.b, stealth_alpha)
			if base_en > 0.01:
				m.emission_enabled = true
				m.emission = base_e
				m.emission_energy_multiplier = base_en
			else:
				m.emission_enabled = false
		if stealth_alpha < 0.98:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
