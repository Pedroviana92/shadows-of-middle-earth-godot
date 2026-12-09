extends Node3D
## Articulated 3D Medieval / Lord of the Rings Character & Creature Rig System!
## Replaces static 2D images and colored circles with full hierarchical 3D body joints:
## Hips -> Torso -> Head/Helm/Hair/Beard/Crown, Shoulders -> Arms -> Held 3D Weapon / Shield,
## Hips -> Left/Right Legs & Boots, and a dynamically billowing Cloak!
## Drives real-time skeletal animations: Idle Breathing, Full Running Stride, 3-Hit Melee Combos,
## Drawn Bow / Staff Casting, Charge Windup, Signature Specials, Dash Lunge, Hit Stagger, and Collapse!

var rig_kind: String = "humanoid" # humanoid | quadruped | wraith | troll | flock
var archetype_id: String = "aragorn"
var weapon_id: String = "sword"

# Joint Pivots
var root_pivot: Node3D
var hips: Node3D
var torso: Node3D
var head_pivot: Node3D
var cloak_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var leg_bl: Node3D # For quadruped Wargs
var leg_br: Node3D
var weapon_socket: Node3D
var offhand_socket: Node3D
var aura_ring: MeshInstance3D

# Materials for hit-flash & ring stealth
var body_mats: Array[StandardMaterial3D] = []
var orig_colors: Array[Color] = []
var orig_emissions: Array[Color] = []

# Animation State
var walk_phase: float = 0.0
var idle_time: float = 0.0
var attack_timer: float = 0.0
var attack_duration: float = 0.28
var attack_combo: int = 0
var attack_style: String = "sword" # sword | bow | magic | heavy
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
var base_scale_val: float = 1.0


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
	root_pivot = Node3D.new()
	add_child(root_pivot)


# ==============================================================================
# BUILD HERO RIG (ALL 7 FELLOWSHIP HEROES + DYNAMIC 3D WEAPON SOCKET!)
# ==============================================================================
func build_hero(hero_id: String, wep_id: String) -> void:
	_clear_rig()
	rig_kind = "humanoid"
	archetype_id = hero_id
	weapon_id = wep_id

	var h_scale := 1.0
	var tunic_col := Color("#233b2e")
	var armor_col := Color("#4b5563")
	var cloak_col := Color("#1c2b23")
	var skin_col := Color("#e8be9e")
	var hair_col := Color("#231a14")
	var trim_col := Color("#d4af37")
	var beard_col := Color.TRANSPARENT
	var helm_style := "none"
	var body_width := 1.0

	match hero_id:
		"aragorn":
			tunic_col = Color("#24332a")
			armor_col = Color("#3a424d")
			cloak_col = Color("#1e2d24")
			hair_col = Color("#1d1612")
			trim_col = Color("#e0c068")
		"legolas":
			tunic_col = Color("#245238")
			armor_col = Color("#38704b")
			cloak_col = Color("#1b432b")
			hair_col = Color("#f2dc88")
			trim_col = Color("#86efac")
			body_width = 0.92
			h_scale = 1.03
		"gimli":
			tunic_col = Color("#6b241d")
			armor_col = Color("#646b75")
			cloak_col = Color("#4a1b16")
			hair_col = Color("#b3451c")
			beard_col = Color("#c44e1e")
			trim_col = Color("#f59e0b")
			helm_style = "dwarf_helm"
			h_scale = 0.84
			body_width = 1.28
		"gandalf":
			tunic_col = Color("#7a828f")
			armor_col = Color("#94a3b8")
			cloak_col = Color("#646d7a")
			hair_col = Color("#e2e8f0")
			beard_col = Color("#f1f5f9")
			trim_col = Color("#ffe082")
			helm_style = "wizard_hat"
			h_scale = 1.05
		"galadriel":
			tunic_col = Color("#d8ecf8")
			armor_col = Color("#b8e4f7")
			cloak_col = Color("#e0f2fe")
			hair_col = Color("#fae38e")
			trim_col = Color("#7dd3fc")
			helm_style = "circlet"
			body_width = 0.90
			h_scale = 1.04
		"boromir":
			tunic_col = Color("#1e293b")
			armor_col = Color("#737d8c")
			cloak_col = Color("#3a1e24")
			hair_col = Color("#5e3a22")
			beard_col = Color("#4d2f1b")
			trim_col = Color("#f2c76e")
			body_width = 1.12
		"isildur":
			tunic_col = Color("#1d323a")
			armor_col = Color("#8fa3ad")
			cloak_col = Color("#172b30")
			hair_col = Color("#1e1b18")
			trim_col = Color("#62f2b0")
			helm_style = "king_crown"
			h_scale = 1.06

	base_scale_val = h_scale
	root_pivot.scale = Vector3.ONE * h_scale
	_build_humanoid_skeleton(tunic_col, armor_col, cloak_col, skin_col, hair_col, trim_col, beard_col, helm_style, body_width, hero_id == "gandalf" or hero_id == "galadriel")
	equip_weapon(wep_id, trim_col)

	# Crisp subtle ground hero ring
	var r_mesh := TorusMesh.new()
	r_mesh.inner_radius = 0.62
	r_mesh.outer_radius = 0.72
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(trim_col.r, trim_col.g, trim_col.b, 0.72)
	r_mat.emission_enabled = true
	r_mat.emission = trim_col
	r_mat.emission_energy_multiplier = 1.4
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_ring = _add_part(self, r_mesh, r_mat, Vector3(0.0, 0.04, 0.0))
	aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_humanoid_skeleton(
	tunic_col: Color, armor_col: Color, cloak_col: Color, skin_col: Color,
	hair_col: Color, trim_col: Color, beard_col: Color, helm_style: String,
	body_width: float, long_robe: bool, glowing_eyes: Color = Color.TRANSPARENT
) -> void:
	var m_tunic := _make_mat(tunic_col, 0.72, 0.08)
	var m_armor := _make_mat(armor_col, 0.36, 0.65)
	var m_cloak := _make_mat(cloak_col, 0.85, 0.02)
	var m_skin := _make_mat(skin_col, 0.65, 0.0)
	var m_hair := _make_mat(hair_col, 0.78, 0.05)
	var m_trim := _make_mat(trim_col, 0.28, 0.82, trim_col, 0.25)
	var m_boot := _make_mat(Color("#2a1d15"), 0.8, 0.05)

	hips = Node3D.new()
	hips.position = Vector3(0.0, 0.82, 0.0)
	root_pivot.add_child(hips)

	# Belt & Tunic Skirt / Robe lower half
	_add_part(hips, _box(Vector3(0.54 * body_width, 0.16, 0.34)), m_trim, Vector3(0.0, 0.02, 0.0))
	if long_robe:
		_add_part(hips, _cyl(0.28 * body_width, 0.44 * body_width, 0.74, 12), m_tunic, Vector3(0.0, -0.36, 0.0))

	# Legs (articulated left & right thighs + shins + medieval boots)
	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.16 * body_width, -0.05, 0.0)
	hips.add_child(leg_l)
	_add_part(leg_l, _cyl(0.11 * body_width, 0.095 * body_width, 0.44, 8), m_tunic, Vector3(0.0, -0.22, 0.0))
	_add_part(leg_l, _cyl(0.095 * body_width, 0.105 * body_width, 0.36, 8), m_boot, Vector3(0.0, -0.58, 0.03))
	_add_part(leg_l, _box(Vector3(0.16 * body_width, 0.12, 0.28)), m_boot, Vector3(0.0, -0.72, 0.08))

	leg_r = Node3D.new()
	leg_r.position = Vector3(0.16 * body_width, -0.05, 0.0)
	hips.add_child(leg_r)
	_add_part(leg_r, _cyl(0.11 * body_width, 0.095 * body_width, 0.44, 8), m_tunic, Vector3(0.0, -0.22, 0.0))
	_add_part(leg_r, _cyl(0.095 * body_width, 0.105 * body_width, 0.36, 8), m_boot, Vector3(0.0, -0.58, 0.03))
	_add_part(leg_r, _box(Vector3(0.16 * body_width, 0.12, 0.28)), m_boot, Vector3(0.0, -0.72, 0.08))

	# Torso & Chestplate
	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.10, 0.0)
	hips.add_child(torso)
	_add_part(torso, _box(Vector3(0.58 * body_width, 0.64, 0.36)), m_tunic, Vector3(0.0, 0.32, 0.0))
	_add_part(torso, _box(Vector3(0.62 * body_width, 0.42, 0.40)), m_armor, Vector3(0.0, 0.38, 0.01))
	_add_part(torso, _box(Vector3(0.20 * body_width, 0.28, 0.42)), m_trim, Vector3(0.0, 0.38, 0.02))

	# Flowing Medieval Cloak behind shoulders
	cloak_pivot = Node3D.new()
	cloak_pivot.position = Vector3(0.0, 0.60, -0.20)
	torso.add_child(cloak_pivot)
	_add_part(cloak_pivot, _box(Vector3(0.64 * body_width, 1.05, 0.08)), m_cloak, Vector3(0.0, -0.50, -0.06), Vector3(12.0, 0.0, 0.0))

	# Pauldrons & Left Arm
	arm_l = Node3D.new()
	arm_l.position = Vector3(-0.38 * body_width, 0.56, 0.0)
	torso.add_child(arm_l)
	_add_part(arm_l, _sph(0.16 * body_width, 10), m_armor, Vector3(0.0, 0.02, 0.0))
	_add_part(arm_l, _cyl(0.095, 0.08, 0.54, 8), m_tunic, Vector3(0.0, -0.26, 0.0))
	_add_part(arm_l, _sph(0.09, 8), m_skin, Vector3(0.0, -0.56, 0.02))
	offhand_socket = Node3D.new()
	offhand_socket.position = Vector3(0.0, -0.54, 0.10)
	arm_l.add_child(offhand_socket)

	# Pauldrons & Right Weapon Arm
	arm_r = Node3D.new()
	arm_r.position = Vector3(0.38 * body_width, 0.56, 0.0)
	torso.add_child(arm_r)
	_add_part(arm_r, _sph(0.16 * body_width, 10), m_armor, Vector3(0.0, 0.02, 0.0))
	_add_part(arm_r, _cyl(0.095, 0.08, 0.54, 8), m_tunic, Vector3(0.0, -0.26, 0.0))
	_add_part(arm_r, _sph(0.09, 8), m_skin, Vector3(0.0, -0.56, 0.02))
	weapon_socket = Node3D.new()
	weapon_socket.position = Vector3(0.0, -0.54, 0.12)
	arm_r.add_child(weapon_socket)

	# Head, Face, Hair, Beard & Tolkien Headgear!
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.70, 0.0)
	torso.add_child(head_pivot)
	_add_part(head_pivot, _sph(0.22, 12), m_skin, Vector3(0.0, 0.16, 0.0))
	# Hair back & top
	_add_part(head_pivot, _box(Vector3(0.44, 0.28, 0.32)), m_hair, Vector3(0.0, 0.16, -0.10))
	_add_part(head_pivot, _sph(0.23, 10), m_hair, Vector3(0.0, 0.24, -0.04))

	if beard_col.a > 0.05:
		var m_beard := _make_mat(beard_col, 0.82, 0.0)
		_add_part(head_pivot, _cyl(0.16, 0.07, 0.36, 8), m_beard, Vector3(0.0, -0.02, 0.16))

	if glowing_eyes.a > 0.05:
		var m_eye := _make_mat(glowing_eyes, 0.1, 0.0, glowing_eyes, 3.2)
		_add_part(head_pivot, _sph(0.04, 6), m_eye, Vector3(-0.08, 0.18, 0.20))
		_add_part(head_pivot, _sph(0.04, 6), m_eye, Vector3(0.08, 0.18, 0.20))

	match helm_style:
		"wizard_hat":
			var m_hat := _make_mat(Color("#545b66"), 0.85, 0.0)
			_add_part(head_pivot, _cyl(0.44, 0.46, 0.05, 14), m_hat, Vector3(0.0, 0.34, 0.0))
			_add_part(head_pivot, _cyl(0.03, 0.24, 0.62, 10), m_hat, Vector3(0.0, 0.64, -0.04), Vector3(-12.0, 0.0, 0.0))
		"dwarf_helm":
			_add_part(head_pivot, _cyl(0.25, 0.27, 0.26, 12), m_armor, Vector3(0.0, 0.28, 0.0))
			_add_part(head_pivot, _box(Vector3(0.56, 0.08, 0.08)), m_trim, Vector3(0.0, 0.30, 0.04))
		"circlet":
			var c_mesh := TorusMesh.new()
			c_mesh.inner_radius = 0.21
			c_mesh.outer_radius = 0.25
			_add_part(head_pivot, c_mesh, m_trim, Vector3(0.0, 0.32, 0.0))
		"king_crown":
			_add_part(head_pivot, _cyl(0.24, 0.23, 0.18, 12), m_trim, Vector3(0.0, 0.34, 0.0))
			for a in range(5):
				var ang := float(a) * TAU / 5.0
				_add_part(head_pivot, _cyl(0.01, 0.045, 0.18, 6), m_trim, Vector3(cos(ang) * 0.20, 0.46, sin(ang) * 0.20))
		"sauron_crown":
			_add_part(head_pivot, _cyl(0.26, 0.28, 0.34, 10), m_armor, Vector3(0.0, 0.24, 0.0))
			for a in range(6):
				var ang := float(a) * TAU / 6.0
				_add_part(head_pivot, _cyl(0.01, 0.06, 0.48, 6), m_armor, Vector3(cos(ang) * 0.22, 0.56, sin(ang) * 0.22))
		"orc_helm":
			_add_part(head_pivot, _cyl(0.22, 0.25, 0.22, 8), m_armor, Vector3(0.0, 0.28, 0.0))
			_add_part(head_pivot, _cyl(0.01, 0.05, 0.20, 6), m_trim, Vector3(0.0, 0.44, 0.0))


# ==============================================================================
# DYNAMIC 3D WEAPON MODELS IN HERO'S HAND (ALL 14 WEAPONS!)
# ==============================================================================
func equip_weapon(wep_id: String, accent_col: Color = Color("#fde047")) -> void:
	weapon_id = wep_id
	if weapon_socket == null or offhand_socket == null:
		return
	for c in weapon_socket.get_children():
		c.queue_free()
	for c in offhand_socket.get_children():
		c.queue_free()

	var w_data: Dictionary = DataRegistry.get_weapon(wep_id)
	var grp := String(w_data.get("group", "swords"))
	var w_col: Color = w_data.get("color", accent_col)
	attack_style = "bow" if grp == "bows" else ("magic" if grp == "magic" else ("heavy" if grp == "heavy" else "sword"))

	var m_steel := _make_mat(Color("#cbd5e1"), 0.22, 0.88, w_col, 0.32)
	var m_gold := _make_mat(Color("#e0b84c"), 0.28, 0.85)
	var m_wood := _make_mat(Color("#5c3a21"), 0.82, 0.04)
	var m_glow := _make_mat(w_col, 0.15, 0.2, w_col, 2.4)

	match wep_id:
		"bow", "greatbow", "fire_shortbow":
			# Curved Elven Bow held in left hand + drawn glowing arrow in right hand!
			var b_len := 1.45 if wep_id == "greatbow" else 1.15
			_add_part(offhand_socket, _cyl(0.04, 0.04, b_len, 8), m_wood, Vector3(0.0, 0.05, 0.22), Vector3(15.0, 0.0, 0.0))
			_add_part(offhand_socket, _box(Vector3(0.03, b_len * 0.92, 0.02)), m_glow, Vector3(0.0, 0.05, 0.05))
			_add_part(weapon_socket, _cyl(0.025, 0.025, 0.88, 6), m_glow, Vector3(0.0, 0.0, 0.38), Vector3(90.0, 0.0, 0.0))
		"wand", "staff_sword", "starlight":
			# Tall Wizard / Elven Staff with glowing crystal orb!
			_add_part(weapon_socket, _cyl(0.045, 0.055, 1.78, 8), m_wood, Vector3(0.0, 0.36, 0.16), Vector3(18.0, 0.0, 0.0))
			_add_part(weapon_socket, _sph(0.16, 10), m_glow, Vector3(0.0, 1.24, 0.44))
			if wep_id == "staff_sword":
				_add_part(offhand_socket, _box(Vector3(0.08, 0.04, 1.12)), m_steel, Vector3(0.0, 0.0, 0.56))
		"axe":
			_add_part(weapon_socket, _cyl(0.045, 0.05, 1.25, 8), m_wood, Vector3(0.0, 0.15, 0.36), Vector3(68.0, 0.0, 0.0))
			_add_part(weapon_socket, _box(Vector3(0.46, 0.34, 0.08)), m_steel, Vector3(0.0, 0.32, 0.86), Vector3(0.0, 90.0, 0.0))
		"hammer":
			_add_part(weapon_socket, _cyl(0.05, 0.055, 1.32, 8), m_wood, Vector3(0.0, 0.15, 0.38), Vector3(68.0, 0.0, 0.0))
			_add_part(weapon_socket, _box(Vector3(0.42, 0.32, 0.34)), m_steel, Vector3(0.0, 0.35, 0.92))
			_add_part(weapon_socket, _box(Vector3(0.44, 0.12, 0.12)), m_glow, Vector3(0.0, 0.35, 0.92))
		"spear":
			_add_part(weapon_socket, _cyl(0.038, 0.042, 1.95, 8), m_wood, Vector3(0.0, 0.0, 0.65), Vector3(88.0, 0.0, 0.0))
			_add_part(weapon_socket, _cyl(0.005, 0.09, 0.44, 6), m_steel, Vector3(0.0, 0.02, 1.72), Vector3(88.0, 0.0, 0.0))
		"shield_sword":
			# Gondorian Broadsword + Round Shield on Left Arm!
			_add_part(weapon_socket, _box(Vector3(0.09, 0.04, 1.12)), m_steel, Vector3(0.0, 0.0, 0.56))
			_add_part(weapon_socket, _box(Vector3(0.32, 0.06, 0.08)), m_gold, Vector3(0.0, 0.0, 0.08))
			_add_part(offhand_socket, _cyl(0.42, 0.42, 0.09, 14), m_gold, Vector3(-0.08, 0.12, 0.16), Vector3(90.0, 0.0, 0.0))
			_add_part(offhand_socket, _cyl(0.34, 0.34, 0.11, 12), _make_mat(Color("#1e293b"), 0.4, 0.6), Vector3(-0.08, 0.12, 0.16), Vector3(90.0, 0.0, 0.0))
		"twin_daggers":
			_add_part(weapon_socket, _box(Vector3(0.07, 0.03, 0.72)), m_steel, Vector3(0.0, 0.0, 0.36))
			_add_part(offhand_socket, _box(Vector3(0.07, 0.03, 0.72)), m_steel, Vector3(0.0, 0.0, 0.36))
		"greatsword":
			_add_part(weapon_socket, _box(Vector3(0.13, 0.05, 1.56)), m_steel, Vector3(0.0, 0.0, 0.78))
			_add_part(weapon_socket, _box(Vector3(0.46, 0.08, 0.10)), m_gold, Vector3(0.0, 0.0, 0.10))
		_:
			# Westernesse Longsword / Rohirrim War Sabre
			_add_part(weapon_socket, _box(Vector3(0.10, 0.04, 1.24)), m_steel, Vector3(0.0, 0.0, 0.62))
			_add_part(weapon_socket, _box(Vector3(0.36, 0.07, 0.08)), m_gold, Vector3(0.0, 0.0, 0.08))


# ==============================================================================
# BUILD ENEMY, MINI-BOSS, HOBBIT ALLY, AND 4 MULTI-PHASE BOSS RIGS!
# ==============================================================================
func build_enemy(visual_kind: String, body_col: Color, acc_col: Color, scale_mult: float = 1.0, is_miniboss: bool = false) -> void:
	_clear_rig()
	archetype_id = visual_kind
	base_scale_val = scale_mult
	root_pivot.scale = Vector3.ONE * scale_mult

	if visual_kind == "warg":
		rig_kind = "quadruped"
		_build_warg_rig(body_col, acc_col, is_miniboss)
	elif visual_kind in ["barrow_wight", "morgul_stalker", "nazgul"]:
		rig_kind = "wraith"
		_build_wraith_rig(body_col, acc_col, visual_kind == "nazgul" or is_miniboss)
	elif visual_kind == "crebain_swarm":
		rig_kind = "flock"
		_build_crebain_rig(body_col, acc_col)
	elif visual_kind in ["olog_hai", "sauron"]:
		rig_kind = "humanoid"
		var is_sauron := visual_kind == "sauron"
		_build_humanoid_skeleton(
			body_col, body_col.darkened(0.25), Color("#120c10"),
			Color("#3c403c") if not is_sauron else Color("#141016"),
			Color("#1a1a1a"), acc_col, Color.TRANSPARENT,
			"sauron_crown" if is_sauron else "orc_helm",
			1.42 if not is_sauron else 1.32, is_sauron,
			Color("#ff491c") if is_sauron else Color("#f59e0b")
		)
		equip_weapon("hammer" if not is_sauron else "hammer", acc_col)
	elif visual_kind in ["frodo", "sam"]:
		rig_kind = "humanoid"
		_build_humanoid_skeleton(
			body_col, body_col.lightened(0.12), body_col.darkened(0.2),
			Color("#f2c8a2"), Color("#3a2416") if visual_kind == "frodo" else Color("#8f6234"),
			acc_col, Color.TRANSPARENT, "none", 0.94, false
		)
		equip_weapon("twin_daggers" if visual_kind == "frodo" else "hammer", acc_col)
	elif visual_kind == "saruman":
		rig_kind = "humanoid"
		_build_humanoid_skeleton(
			Color("#eef2f6"), Color("#cbd5e1"), Color("#e2e8f0"),
			Color("#f1dec9"), Color("#f8fafc"), acc_col, Color("#f8fafc"),
			"none", 1.05, true
		)
		equip_weapon("wand", acc_col)
	elif visual_kind == "boromir":
		rig_kind = "humanoid"
		_build_humanoid_skeleton(
			Color("#1c222e"), Color("#4b5563"), Color("#3b151c"),
			Color("#e2b996"), Color("#52331f"), acc_col, Color("#4a2d1b"),
			"none", 1.18, false, Color("#fbbf24")
		)
		equip_weapon("shield_sword", acc_col)
	else:
		# Moria Orcs, Goblins, Dunlendings, Uruk-hai, Pikemen, Pyromancers, Haradrim!
		rig_kind = "humanoid"
		var is_uruk := visual_kind in ["uruk_hai", "black_uruk", "uruk_pikeman"]
		var is_ranged := visual_kind in ["goblin_archer", "uruk_crossbow"]
		var is_caster := visual_kind in ["dunland_pyromancer", "haradrim_sorcerer", "moria_drummer"]
		_build_humanoid_skeleton(
			body_col, body_col.darkened(0.28), body_col.darkened(0.4),
			Color("#4f5941") if not is_uruk else Color("#3b2c2a"),
			Color("#1c1a18"), acc_col, Color.TRANSPARENT,
			"king_crown" if is_miniboss else "orc_helm",
			1.16 if is_uruk else 0.96, is_caster,
			Color("#fde047") if is_miniboss else Color("#ff5c33")
		)
		var wep := "bow" if is_ranged else ("wand" if is_caster else ("spear" if visual_kind in ["uruk_pikeman", "haradrim_lancer"] else ("axe" if is_uruk else "sword")))
		equip_weapon(wep, acc_col)

	if is_miniboss:
		var r_mesh := TorusMesh.new()
		r_mesh.inner_radius = 0.78
		r_mesh.outer_radius = 0.92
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
	# Snarling Wolf Head & Jaw
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.20, 0.68)
	torso.add_child(head_pivot)
	_add_part(head_pivot, _box(Vector3(0.46, 0.38, 0.56)), m_fur, Vector3(0.0, 0.0, 0.22))
	_add_part(head_pivot, _sph(0.055, 6), m_eye, Vector3(-0.14, 0.08, 0.44))
	_add_part(head_pivot, _sph(0.055, 6), m_eye, Vector3(0.14, 0.08, 0.44))
	# Tail
	cloak_pivot = Node3D.new()
	cloak_pivot.position = Vector3(0.0, 0.14, -0.64)
	torso.add_child(cloak_pivot)
	_add_part(cloak_pivot, _cyl(0.06, 0.10, 0.62, 6), m_dark, Vector3(0.0, -0.10, -0.26), Vector3(68.0, 0.0, 0.0))
	if crowned:
		_add_part(head_pivot, _cyl(0.16, 0.16, 0.16, 8), _make_mat(Color("#fbbf24"), 0.25, 0.85), Vector3(0.0, 0.26, 0.12))

	# 4 Articulated Legs
	leg_l = Node3D.new(); leg_l.position = Vector3(-0.24, -0.10, 0.44); hips.add_child(leg_l)
	_add_part(leg_l, _cyl(0.09, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))
	leg_r = Node3D.new(); leg_r.position = Vector3(0.24, -0.10, 0.44); hips.add_child(leg_r)
	_add_part(leg_r, _cyl(0.09, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))
	leg_bl = Node3D.new(); leg_bl.position = Vector3(-0.24, -0.10, -0.44); hips.add_child(leg_bl)
	_add_part(leg_bl, _cyl(0.10, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))
	leg_br = Node3D.new(); leg_br.position = Vector3(0.24, -0.10, -0.44); hips.add_child(leg_br)
	_add_part(leg_br, _cyl(0.10, 0.07, 0.58, 6), m_dark, Vector3(0.0, -0.28, 0.0))


func _build_wraith_rig(body_col: Color, acc_col: Color, crowned: bool) -> void:
	var m_robe := _make_mat(body_col, 0.85, 0.05)
	var m_glow := _make_mat(acc_col, 0.15, 0.1, acc_col, 2.8)
	var m_iron := _make_mat(Color("#475569"), 0.35, 0.8)

	hips = Node3D.new()
	hips.position = Vector3(0.0, 0.95, 0.0)
	root_pivot.add_child(hips)
	torso = Node3D.new()
	hips.add_child(torso)
	_add_part(torso, _cyl(0.26, 0.56, 1.48, 12), m_robe, Vector3(0.0, 0.0, 0.0))

	cloak_pivot = Node3D.new()
	cloak_pivot.position = Vector3(0.0, 0.58, -0.22)
	torso.add_child(cloak_pivot)
	_add_part(cloak_pivot, _box(Vector3(0.76, 1.32, 0.08)), m_robe, Vector3(0.0, -0.58, -0.06), Vector3(14.0, 0.0, 0.0))

	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.82, 0.0)
	torso.add_child(head_pivot)
	_add_part(head_pivot, _cyl(0.14, 0.32, 0.44, 10), m_robe, Vector3(0.0, 0.16, -0.02))
	_add_part(head_pivot, _sph(0.05, 6), m_glow, Vector3(-0.08, 0.14, 0.18))
	_add_part(head_pivot, _sph(0.05, 6), m_glow, Vector3(0.08, 0.14, 0.18))
	if crowned:
		for a in range(5):
			var ang := float(a) * TAU / 5.0
			_add_part(head_pivot, _cyl(0.01, 0.05, 0.36, 6), m_iron, Vector3(cos(ang) * 0.20, 0.42, sin(ang) * 0.20))

	arm_l = Node3D.new(); arm_l.position = Vector3(-0.38, 0.54, 0.0); torso.add_child(arm_l)
	_add_part(arm_l, _cyl(0.11, 0.08, 0.68, 8), m_robe, Vector3(0.0, -0.32, 0.0))
	arm_r = Node3D.new(); arm_r.position = Vector3(0.38, 0.54, 0.0); torso.add_child(arm_r)
	_add_part(arm_r, _cyl(0.11, 0.08, 0.68, 8), m_robe, Vector3(0.0, -0.32, 0.0))
	weapon_socket = Node3D.new(); weapon_socket.position = Vector3(0.0, -0.60, 0.12); arm_r.add_child(weapon_socket)
	_add_part(weapon_socket, _box(Vector3(0.09, 0.04, 1.38)), m_glow, Vector3(0.0, 0.0, 0.68))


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
# REAL-TIME PROCEDURAL SKELETAL ANIMATION DRIVER!
# ==============================================================================
func trigger_attack(combo_idx: int = 0, dur: float = 0.28) -> void:
	attack_combo = combo_idx % 3
	attack_duration = maxf(0.14, dur)
	attack_timer = attack_duration


func trigger_special(style: String, dur: float = 0.48) -> void:
	special_style = style
	special_duration = maxf(0.2, dur)
	special_timer = special_duration


func trigger_hit_recoil(from_dir: Vector3) -> void:
	hit_recoil_timer = 0.22
	hit_recoil_dir = from_dir.normalized() if from_dir.length() > 0.01 else Vector3.BACK
	flash_amount = 1.0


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

	if is_dead:
		death_prog = minf(1.0, death_prog + delta * 3.8)
		root_pivot.rotation.x = lerpf(0.0, -PI * 0.48, death_prog)
		root_pivot.position.y = lerpf(0.0, 0.15, death_prog)
		return

	# Smoothly rotate rig toward facing / aim direction (+Z is forward in our rig!)
	root_pivot.rotation.y = lerp_angle(root_pivot.rotation.y, aim_yaw, clampf(delta * 18.0, 0.0, 1.0))

	var spd := clampf(move_speed_ratio, 0.0, 1.4)
	if spd > 0.06:
		walk_phase += delta * (11.5 + spd * 4.5)

	var stride := sin(walk_phase) * spd
	var bounce := absf(sin(walk_phase)) * 0.14 * spd
	var breath := sin(idle_time * 2.8) * 0.025

	if hips != null:
		var base_h := 0.82 if rig_kind == "humanoid" else (0.65 if rig_kind == "quadruped" else (0.95 if rig_kind == "wraith" else 1.25))
		var lift := 0.0
		if special_timer > 0.0 and special_style == "leap_slam":
			var p := 1.0 - (special_timer / special_duration)
			lift = sin(p * PI) * 2.2
		elif special_timer > 0.0 and special_style == "magic_dome":
			var p := 1.0 - (special_timer / special_duration)
			lift = sin(p * PI) * 0.85
		elif rig_kind == "wraith":
			lift = sin(idle_time * 3.2) * 0.16
		hips.position.y = base_h + bounce + breath + lift

	if torso != null:
		var lean_x := 0.24 * spd + (0.38 if is_dashing else 0.0)
		var twist_y := -stride * 0.14
		if hit_recoil_timer > 0.0:
			var r_p := hit_recoil_timer / 0.22
			lean_x -= 0.42 * r_p
		if charge_ratio > 0.05:
			twist_y -= 0.55 * charge_ratio
			lean_x -= 0.10 * charge_ratio
		torso.rotation = Vector3(lean_x, twist_y, 0.0)

	# Articulated Leg Stride!
	if leg_l != null and leg_r != null:
		if rig_kind == "quadruped":
			leg_l.rotation.x = stride * 0.85
			leg_r.rotation.x = -stride * 0.85
			if leg_bl != null and leg_br != null:
				leg_bl.rotation.x = -stride * 0.85
				leg_br.rotation.x = stride * 0.85
		else:
			leg_l.rotation.x = stride * 0.88
			leg_r.rotation.x = -stride * 0.88

	# Billowing Cloak!
	if cloak_pivot != null:
		cloak_pivot.rotation.x = 0.18 + spd * 0.55 + (0.65 if is_dashing else 0.0) + sin(idle_time * 5.2 + walk_phase * 0.5) * (0.08 + spd * 0.14)

	# Wing flap for Crebain flock
	if rig_kind == "flock" and arm_l != null and arm_r != null:
		var flap := sin(idle_time * 16.0) * 0.72
		arm_l.rotation.z = flap
		arm_r.rotation.z = -flap
		return

	# Arms: Idle / Run Pump -> Charge Coil -> Active Attack Swing -> Signature Special Pose!
	if arm_l != null and arm_r != null:
		var al_rot := Vector3(-stride * 0.65, 0.0, -0.14)
		var ar_rot := Vector3(stride * 0.65, 0.0, 0.14)

		if attack_style == "bow":
			# Archer ready / draw pose: left arm extended holding bow, right arm pulls bowstring!
			al_rot = Vector3(-1.35, 0.18, 0.0)
			ar_rot = Vector3(-1.30, -0.25, 0.0)
			if charge_ratio > 0.05 or attack_timer > 0.0:
				var pull := maxf(charge_ratio, attack_timer / maxf(0.01, attack_duration))
				ar_rot = Vector3(-1.45, -0.75 * pull, 0.35 * pull)
		elif attack_timer > 0.0:
			var p := 1.0 - (attack_timer / attack_duration)
			if attack_style == "magic":
				ar_rot = Vector3(lerpf(-2.2, -0.8, p), 0.0, 0.25)
				al_rot = Vector3(lerpf(-1.6, -0.6, p), 0.0, -0.25)
			else:
				# 3-Hit Visceral Melee Combo Swings!
				if attack_combo == 0:
					ar_rot = Vector3(-1.15, lerpf(-1.25, 1.35, p), 0.55)
					if torso != null:
						torso.rotation.y = lerpf(-0.55, 0.65, p)
				elif attack_combo == 1:
					ar_rot = Vector3(-1.10, lerpf(1.35, -1.25, p), -0.35)
					if torso != null:
						torso.rotation.y = lerpf(0.55, -0.65, p)
				else:
					# Overhead Cleave Finisher!
					ar_rot = Vector3(lerpf(-2.65, -0.35, p), 0.0, 0.12)
					al_rot = Vector3(lerpf(-2.1, -0.4, p), 0.0, -0.12)
		elif charge_ratio > 0.05:
			ar_rot = Vector3(-1.85 * charge_ratio, -0.85 * charge_ratio, 0.45 * charge_ratio)

		# Signature Special Full-Body Poses!
		if special_timer > 0.0:
			var sp_p := 1.0 - (special_timer / special_duration)
			if special_style == "wide_sword_sweep":
				# Full upright 360° whirlwind torso spin (never upside down!)
				if torso != null:
					torso.rotation.y = sp_p * TAU * 2.0
				ar_rot = Vector3(-1.35, 0.6, 1.25)
				al_rot = Vector3(-1.1, -0.4, -0.9)
			elif special_style == "magic_dome":
				ar_rot = Vector3(-2.6, 0.0, 0.6)
				al_rot = Vector3(-2.6, 0.0, -0.6)
			elif special_style == "leap_slam":
				ar_rot = Vector3(lerpf(-2.8, -0.2, sp_p), 0.0, 0.1)
				al_rot = Vector3(lerpf(-2.8, -0.2, sp_p), 0.0, -0.1)
			elif special_style == "charged_super_bow":
				al_rot = Vector3(-1.5, 0.1, 0.0)
				ar_rot = Vector3(-1.5, -0.95, 0.45)

		arm_l.rotation = al_rot
		arm_r.rotation = ar_rot


func _apply_material_fx() -> void:
	for i in range(body_mats.size()):
		var m := body_mats[i]
		var base_c := orig_colors[i]
		var base_e := orig_emissions[i]
		if flash_amount > 0.05:
			m.albedo_color = base_c.lerp(Color.WHITE, flash_amount * 0.85)
			m.emission_enabled = true
			m.emission = Color("#fff3c4")
			m.emission_energy_multiplier = flash_amount * 2.6
		else:
			m.albedo_color = Color(base_c.r, base_c.g, base_c.b, stealth_alpha)
			if base_e != Color.BLACK:
				m.emission_enabled = true
				m.emission = base_e
				m.emission_energy_multiplier = 1.6
			else:
				m.emission_enabled = false
		if stealth_alpha < 0.98:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
