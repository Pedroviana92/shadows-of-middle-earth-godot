extends RefCounted
const RigScript := preload("res://src/3d/TolkienCharacterRig3D.gd")
## Handcrafted CC0 KayKit 3D Medieval Props, Shrines, Chests, Barrels, Trees, Walls, Pillars & Portals!
## Replaces primitive boxes/cylinders with authentic stylized 3D medieval architecture & props.

const DUNGEON_DIR := "res://assets/kaykit/dungeon/"
const WEAPON_DIR := "res://assets/kaykit/weapons/"
const NATURE_DIR := "res://assets/kaykit/nature/"

static var _prop_cache: Dictionary = {}


static func _get_packed(path: String) -> PackedScene:
	if not _prop_cache.has(path):
		if ResourceLoader.exists(path):
			_prop_cache[path] = load(path)
		else:
			_prop_cache[path] = null
	return _prop_cache[path] as PackedScene


static func add_gltf(
	parent: Node3D, path: String, pos: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
	tint: Color = Color.WHITE, emit_col: Color = Color.BLACK, emit_e: float = 0.0,
	shadow: bool = true
) -> Node3D:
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
	if tint != Color.WHITE or emit_e > 0.01 or not shadow:
		_style_tree(inst, tint, emit_col, emit_e, shadow)
	return inst


static func _style_tree(node: Node, tint: Color, emit_col: Color, emit_e: float, shadow: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tint != Color.WHITE or emit_e > 0.01:
			var scount := mi.mesh.get_surface_count() if mi.mesh != null else 0
			for si in range(scount):
				var base_mat := mi.get_active_material(si)
				var dup: StandardMaterial3D
				if base_mat is StandardMaterial3D:
					dup = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				else:
					dup = StandardMaterial3D.new()
				dup.albedo_color = dup.albedo_color * tint
				if emit_e > 0.01:
					dup.emission_enabled = true
					dup.emission = emit_col
					dup.emission_energy_multiplier = emit_e
				mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_style_tree(c, tint, emit_col, emit_e, shadow)


static func mat(col: Color, rough: float = 0.72, metal: float = 0.08, emit: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.01:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func add_mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func cyl(tr: float, br: float, h: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = tr
	c.bottom_radius = br
	c.height = h
	c.radial_segments = segs
	return c


static func sph(r: float, segs: int = 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = 6
	return s


# ==============================================================================
# RIVENDELL 3D MALLORN TREE (KAYKIT STYLIZED MEDIEVAL TREE IN GOLDEN AUTUMN TINT)
# ==============================================================================
static func build_mallorn_tree(variant: int = 0) -> Node3D:
	var root := Node3D.new()
	var path := NATURE_DIR + ("tree_single_A.gltf" if variant % 2 == 0 else "tree_single_B.gltf")
	var tree := add_gltf(root, path, Vector3(0.0, 0.35, 0.0), Vector3(0.0, float(variant) * 55.0, 0.0), Vector3(4.5, 4.7, 4.5), Color("#ffe066"), Color("#f59e0b"), 0.24)
	if tree == null:
		var m_bark := mat(Color("#9aa3a8"), 0.88, 0.02)
		var m_gold := mat(Color("#e8a832"), 0.72, 0.05, Color("#d97706"), 0.16)
		add_mesh(root, cyl(0.32, 0.56, 3.6, 10), m_bark, Vector3(0.0, 1.8, 0.0))
		add_mesh(root, sph(1.85, 12), m_gold, Vector3(0.0, 4.1, 0.0))
	return root


# ==============================================================================
# MEDIEVAL IRON FIRE BRAZIER (KAYKIT STONE COLUMN + LIT TORCH + OMNILIGHT3D)
# ==============================================================================
static func build_brazier(flame_col: Color, light_range: float = 16.0, energy: float = 2.4) -> Node3D:
	var root := Node3D.new()
	var col_n := add_gltf(root, DUNGEON_DIR + "column.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 0.85, 0.85))
	var torch_n := add_gltf(root, DUNGEON_DIR + "torch_lit.gltf.glb", Vector3(0.0, 1.55, 0.0), Vector3.ZERO, Vector3(1.45, 1.45, 1.45), Color.WHITE, flame_col, 0.65)
	if col_n == null or torch_n == null:
		var m_iron := mat(Color("#2a2d34"), 0.48, 0.75)
		add_mesh(root, cyl(0.18, 0.34, 0.95, 8), m_iron, Vector3(0.0, 0.47, 0.0))
	var m_core := mat(flame_col.lerp(Color("#fef08a"), 0.45), 0.1, 0.0, flame_col, 3.6)
	var flame := add_mesh(root, sph(0.24, 8), m_core, Vector3(0.0, 2.05, 0.0), Vector3.ZERO, false)
	flame.name = "FlameMesh"
	var light := OmniLight3D.new()
	light.name = "FlameLight"
	light.position = Vector3(0.0, 2.5, 0.0)
	light.light_color = flame_col
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	root.add_child(light)
	return root


# ==============================================================================
# 6 SCULPTED 3D RIVENDELL SHRINES (KAYKIT ARCHITECTURE, BANNERS, WEAPONS & RELICS)
# ==============================================================================
static func build_rivendell_shrine(station_id: String, accent: Color) -> Node3D:
	var root := Node3D.new()
	var m_marble := mat(Color("#cbd5e1"), 0.45, 0.12)
	var m_gold := mat(Color("#d4af37"), 0.28, 0.85, accent, 0.25)

	# Glowing subtle base rune circle
	var ring := TorusMesh.new()
	ring.inner_radius = 1.65
	ring.outer_radius = 1.80
	add_mesh(root, ring, mat(accent, 0.2, 0.1, accent, 1.8, 0.72), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)

	match station_id:
		"heroes":
			# Fellowship Council: KayKit Decorated Pillars + Emerald Banners + Hovering Crossed 2H Swords!
			add_gltf(root, DUNGEON_DIR + "pillar_decorated.gltf.glb", Vector3(-1.35, 0.0, -0.55), Vector3.ZERO, Vector3(0.68, 0.76, 0.68), Color("#dce6f2"))
			add_gltf(root, DUNGEON_DIR + "pillar_decorated.gltf.glb", Vector3(1.35, 0.0, -0.55), Vector3.ZERO, Vector3(0.68, 0.76, 0.68), Color("#dce6f2"))
			add_gltf(root, DUNGEON_DIR + "banner_green.gltf.glb", Vector3(-1.35, 0.15, -0.05), Vector3.ZERO, Vector3(0.65, 0.70, 0.65))
			add_gltf(root, DUNGEON_DIR + "banner_green.gltf.glb", Vector3(1.35, 0.15, -0.05), Vector3.ZERO, Vector3(0.65, 0.70, 0.65))
			add_gltf(root, DUNGEON_DIR + "column.gltf.glb", Vector3(0.0, 0.0, 0.0), Vector3.ZERO, Vector3(1.15, 0.55, 1.15), Color("#dce6f2"))
			var spinner := Node3D.new()
			spinner.name = "Spinner"
			spinner.position = Vector3(0.0, 1.85, 0.0)
			root.add_child(spinner)
			add_gltf(spinner, WEAPON_DIR + "sword_2handed.gltf", Vector3.ZERO, Vector3(0.0, 0.0, 35.0), Vector3(0.85, 0.85, 0.85), Color.WHITE, accent, 0.45)
			add_gltf(spinner, WEAPON_DIR + "sword_2handed.gltf", Vector3.ZERO, Vector3(0.0, 0.0, -35.0), Vector3(0.85, 0.85, 0.85), Color.WHITE, accent, 0.45)
		"weapons":
			# Armory of Rivendell: KayKit Decorated Oak Table + Real Displayed 3D Weapons & Shield!
			add_gltf(root, DUNGEON_DIR + "table_medium_decorated_A.gltf.glb", Vector3(0.0, 0.0, -0.1), Vector3.ZERO, Vector3(1.15, 0.82, 0.85))
			add_gltf(root, WEAPON_DIR + "sword_2handed.gltf", Vector3(-0.75, 1.42, 0.15), Vector3(12.0, 15.0, -14.0), Vector3(0.82, 0.82, 0.82), Color.WHITE, accent, 0.35)
			add_gltf(root, WEAPON_DIR + "axe_2handed.gltf", Vector3(0.75, 1.38, 0.15), Vector3(12.0, -15.0, 14.0), Vector3(0.85, 0.85, 0.85), Color.WHITE, accent, 0.35)
			add_gltf(root, WEAPON_DIR + "shield_badge.gltf", Vector3(0.0, 1.35, 0.42), Vector3(-18.0, 0.0, 0.0), Vector3(0.95, 0.95, 0.95), Color.WHITE, accent, 0.25)
			add_gltf(root, WEAPON_DIR + "crossbow_2handed.gltf", Vector3(0.0, 1.65, -0.25), Vector3(0.0, 90.0, 0.0), Vector3(0.82, 0.82, 0.82), Color.WHITE, accent, 0.30)
		"mirror":
			# Mirror of Galadriel: Carved KayKit Stone Pedestal + Elven Basin filled with Glowing Starlight Water!
			add_gltf(root, DUNGEON_DIR + "column.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(1.25, 0.85, 1.25), Color("#dbeafe"))
			add_mesh(root, cyl(1.45, 0.72, 0.42, 18), m_marble, Vector3(0.0, 1.24, 0.0))
			var water := add_mesh(root, cyl(1.25, 1.25, 0.08, 18), mat(Color("#0369a1"), 0.14, 0.35, Color("#0ea5e9"), 0.65), Vector3(0.0, 1.44, 0.0), Vector3.ZERO, false)
			water.name = "Spinner"
		"one_ring":
			# Pedestal of the One Ring: Dark Stone Column + Flanking Triple Candles + Hovering 3D Golden Ring!
			add_gltf(root, DUNGEON_DIR + "column.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.95, 1.15), Color("#3b3545"))
			add_gltf(root, DUNGEON_DIR + "candle_triple.gltf.glb", Vector3(-1.05, 0.0, 0.35), Vector3.ZERO, Vector3(1.1, 1.1, 1.1), Color.WHITE, Color("#fbbf24"), 0.35)
			add_gltf(root, DUNGEON_DIR + "candle_triple.gltf.glb", Vector3(1.05, 0.0, 0.35), Vector3.ZERO, Vector3(1.1, 1.1, 1.1), Color.WHITE, Color("#fbbf24"), 0.35)
			add_mesh(root, box(Vector3(1.05, 0.14, 1.05)), m_gold, Vector3(0.0, 1.38, 0.0))
			var spinner := Node3D.new()
			spinner.name = "Spinner"
			spinner.position = Vector3(0.0, 2.15, 0.0)
			root.add_child(spinner)
			var r_mesh := TorusMesh.new()
			r_mesh.inner_radius = 0.34
			r_mesh.outer_radius = 0.48
			add_mesh(spinner, r_mesh, mat(Color("#fbbf24"), 0.12, 0.95, Color("#f59e0b"), 2.2), Vector3.ZERO, Vector3(72.0, 0.0, 0.0))
		"codex":
			# Elrond's Chronicle: KayKit Decorated Pedestal + Real Open 3D Spellbook + Candles!
			add_gltf(root, DUNGEON_DIR + "column.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.88, 1.15), Color("#e2d4c8"))
			add_gltf(root, WEAPON_DIR + "spellbook_open.gltf", Vector3(0.0, 1.48, 0.06), Vector3(32.0, 0.0, 0.0), Vector3(1.45, 1.45, 1.45), Color.WHITE, Color("#fde68a"), 0.12)
			add_gltf(root, DUNGEON_DIR + "candle_triple.gltf.glb", Vector3(-0.92, 0.0, 0.25), Vector3.ZERO, Vector3(1.15, 1.15, 1.15), Color.WHITE, Color("#f472b6"), 0.30)
		"embark":
			# Northern Gates of Rivendell: Towering KayKit Stone Doorway + Golden Banners + Seated Portal Curtain!
			add_gltf(root, DUNGEON_DIR + "wall_doorway.glb", Vector3.ZERO, Vector3.ZERO, Vector3(1.22, 1.18, 1.22), Color("#dce4ee"))
			add_gltf(root, DUNGEON_DIR + "banner_yellow.gltf.glb", Vector3(-2.15, 0.2, 0.55), Vector3.ZERO, Vector3(0.75, 0.82, 0.75))
			add_gltf(root, DUNGEON_DIR + "banner_yellow.gltf.glb", Vector3(2.15, 0.2, 0.55), Vector3.ZERO, Vector3(0.75, 0.82, 0.75))
			add_mesh(root, box(Vector3(2.45, 3.35, 0.14)), mat(accent, 0.1, 0.2, accent, 2.0, 0.52), Vector3(0.0, 1.85, 0.0), Vector3.ZERO, false)

	var pl := OmniLight3D.new()
	pl.position = Vector3(0.0, 2.6, 0.4)
	pl.light_color = accent
	pl.light_energy = 1.9
	pl.omni_range = 10.5
	root.add_child(pl)
	return root


# ==============================================================================
# ARTICULATED 3D ORC TRAINING DUMMY (WOBBLES WHEN STRUCK!)
# ==============================================================================
static func build_training_dummy() -> Node3D:
	var root := Node3D.new()
	var m_wood := mat(Color("#6b4423"), 0.82, 0.04)
	var m_straw := mat(Color("#c9a35b"), 0.88, 0.0)
	var m_iron := mat(Color("#475569"), 0.4, 0.75)
	var m_red := mat(Color("#dc2626"), 0.65, 0.0)
	add_mesh(root, cyl(0.55, 0.68, 0.22, 10), m_wood, Vector3(0.0, 0.11, 0.0))
	var pivot := Node3D.new()
	pivot.name = "WobblePivot"
	pivot.position = Vector3(0.0, 0.22, 0.0)
	root.add_child(pivot)
	add_mesh(pivot, cyl(0.10, 0.12, 1.75, 8), m_wood, Vector3(0.0, 0.88, 0.0))
	add_mesh(pivot, cyl(0.36, 0.30, 0.92, 10), m_straw, Vector3(0.0, 1.08, 0.0))
	add_mesh(pivot, box(Vector3(1.25, 0.14, 0.14)), m_wood, Vector3(0.0, 1.32, 0.0))
	add_mesh(pivot, sph(0.24, 10), m_straw, Vector3(0.0, 1.78, 0.0))
	add_mesh(pivot, cyl(0.26, 0.28, 0.18, 8), m_iron, Vector3(0.0, 1.92, 0.0))
	add_mesh(pivot, cyl(0.22, 0.22, 0.08, 12), m_red, Vector3(0.0, 1.10, 0.33), Vector3(90.0, 0.0, 0.0))
	add_mesh(pivot, cyl(0.11, 0.11, 0.10, 10), mat(Color("#fde047"), 0.5, 0.1), Vector3(0.0, 1.10, 0.34), Vector3(90.0, 0.0, 0.0))
	return root


# ==============================================================================
# MODULAR KAYKIT DUNGEON WALLS & PILLARS (BIOME-TINTED STONE ARCHITECTURE!)
# ==============================================================================
static func build_wall_segment(sz: Vector3, biome_tint: Color) -> Node3D:
	var root := Node3D.new()
	var is_x_long := sz.x >= sz.z
	var length := sz.x if is_x_long else sz.z
	var thickness := sz.z if is_x_long else sz.x
	var count := maxi(1, int(round(length / 3.8)))
	var seg_len := length / float(count)
	var scale_x := seg_len / 4.0
	var scale_y := sz.y / 4.0
	var scale_z := maxf(0.85, thickness / 1.0)
	var rot_y := 0.0 if is_x_long else 90.0
	var start_off := -length * 0.5 + seg_len * 0.5

	for i in range(count):
		var path := DUNGEON_DIR + ("wall_cracked.gltf.glb" if i % 3 == 1 else "wall.gltf.glb")
		var offset := Vector3(start_off + float(i) * seg_len, -sz.y * 0.5, 0.0) if is_x_long else Vector3(0.0, -sz.y * 0.5, start_off + float(i) * seg_len)
		add_gltf(root, path, offset, Vector3(0.0, rot_y, 0.0), Vector3(scale_x, scale_y, scale_z), biome_tint)
	return root


static func build_pillar_prop(rad: float, biome_tint: Color) -> Node3D:
	var root := Node3D.new()
	var sc := maxf(0.75, (rad * 2.0) / 1.55)
	var p := add_gltf(root, DUNGEON_DIR + "pillar_decorated.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(sc, 1.05, sc), biome_tint)
	if p == null:
		add_mesh(root, cyl(rad * 0.88, rad, 4.2, 12), mat(biome_tint, 0.75, 0.12), Vector3(0.0, 2.1, 0.0))
	return root


# ==============================================================================
# DUNGEON 3D PROPS (KAYKIT BARRELS, GOLD CHESTS, COINS, PORTALS, CAMPS & SHOP!)
# ==============================================================================
static func build_barrel(b_type: String) -> Node3D:
	var root := Node3D.new()
	if b_type == "magma_crystal":
		var m_obs := mat(Color("#27191c"), 0.25, 0.4)
		var m_mag := mat(Color("#ff491c"), 0.15, 0.1, Color("#ff491c"), 3.2)
		add_gltf(root, DUNGEON_DIR + "rubble_large.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(0.65, 0.65, 0.65), Color("#3b2226"))
		add_mesh(root, cyl(0.06, 0.42, 1.45, 6), m_mag, Vector3(0.0, 0.72, 0.0))
		add_mesh(root, cyl(0.04, 0.28, 1.05, 6), m_obs, Vector3(-0.34, 0.50, 0.18), Vector3(12.0, 0.0, 22.0))
		add_mesh(root, cyl(0.04, 0.26, 0.95, 6), m_obs, Vector3(0.32, 0.45, -0.16), Vector3(-14.0, 0.0, -24.0))
	else:
		# Real KayKit Iron-Bound Oak Barrel with Glowing Explosive Fuse!
		var is_keg := b_type == "powder_keg"
		var tint := Color("#8a5c44") if is_keg else Color.WHITE
		var br := add_gltf(root, DUNGEON_DIR + "barrel_large_decorated.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(0.58, 0.54, 0.58), tint)
		if br == null:
			add_mesh(root, cyl(0.42, 0.42, 1.08, 12), mat(Color("#5e361c"), 0.82, 0.05), Vector3(0.0, 0.54, 0.0))
		var m_warn := mat(Color("#f97316"), 0.2, 0.0, Color("#ff6a1a"), 3.2)
		add_mesh(root, sph(0.16, 8), m_warn, Vector3(0.0, 1.46, 0.0), Vector3.ZERO, false)
	return root


static func build_cache(c_type: String) -> Node3D:
	var root := Node3D.new()
	if c_type == "gold_chest":
		# Real KayKit Iron-and-Gold Dwarven Treasure Chest!
		var ch := add_gltf(root, DUNGEON_DIR + "chest_gold.glb", Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3(0.90, 0.90, 0.90), Color.WHITE, Color("#fbbf24"), 0.22)
		if ch == null:
			add_mesh(root, box(Vector3(1.18, 0.62, 0.78)), mat(Color("#5c381a"), 0.78, 0.05), Vector3(0.0, 0.31, 0.0))
	elif c_type == "lembas_cache":
		# Elven Lembas Waybread Table + Glowing Mallorn Leaf Bundle + Candles!
		add_gltf(root, DUNGEON_DIR + "table_medium_decorated_A.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(0.62, 0.55, 0.62), Color("#cfe8d5"))
		var m_leaf := mat(Color("#15803d"), 0.65, 0.05, Color("#22c55e"), 0.8)
		var m_bread := mat(Color("#f4d06f"), 0.7, 0.0, Color("#fde047"), 0.6)
		add_mesh(root, box(Vector3(0.76, 0.24, 0.58)), m_leaf, Vector3(0.0, 1.15, 0.0))
		add_mesh(root, box(Vector3(0.48, 0.18, 0.40)), m_bread, Vector3(0.0, 1.28, 0.0))
	else:
		# Glowing Khazad-dûm Mithril Ore Vein studded in KayKit Rubble!
		add_gltf(root, DUNGEON_DIR + "rubble_large.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(0.68, 0.62, 0.68), Color("#64748b"))
		var m_mith := mat(Color("#7dd3fc"), 0.12, 0.6, Color("#38bdf8"), 2.8)
		add_mesh(root, cyl(0.05, 0.24, 1.22, 6), m_mith, Vector3(0.0, 0.82, 0.0))
		add_mesh(root, cyl(0.04, 0.19, 0.92, 6), m_mith, Vector3(-0.34, 0.60, 0.18), Vector3(16.0, 0.0, 28.0))
		add_mesh(root, cyl(0.04, 0.17, 0.85, 6), m_mith, Vector3(0.32, 0.56, -0.14), Vector3(-18.0, 0.0, -26.0))
	return root


static func build_pickup(kind: String) -> Node3D:
	var root := Node3D.new()
	if kind == "mithril":
		var m := mat(Color("#7dd3fc"), 0.1, 0.5, Color("#38bdf8"), 3.2)
		add_mesh(root, cyl(0.02, 0.22, 0.62, 6), m, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, false)
	else:
		# Real KayKit Spinning Gold Coin!
		var coin := add_gltf(root, DUNGEON_DIR + "coin.gltf.glb", Vector3(0.0, 0.48, 0.0), Vector3(90.0, 0.0, 0.0), Vector3(1.85, 1.85, 1.85), Color.WHITE, Color("#f59e0b"), 0.85, false)
		if coin == null:
			var m := mat(Color("#fbbf24"), 0.18, 0.9, Color("#f59e0b"), 1.6)
			add_mesh(root, cyl(0.24, 0.24, 0.08, 12), m, Vector3(0.0, 0.42, 0.0), Vector3(90.0, 0.0, 0.0), false)
	return root


static func build_portal_door(accent: Color) -> Node3D:
	var root := Node3D.new()
	var arch := add_gltf(root, DUNGEON_DIR + "wall_doorway.glb", Vector3.ZERO, Vector3.ZERO, Vector3(1.08, 1.05, 1.08), Color("#b4bfcc"))
	if arch == null:
		var m_stone := mat(Color("#3b4252"), 0.78, 0.12)
		add_mesh(root, box(Vector3(0.70, 3.6, 0.75)), m_stone, Vector3(-1.55, 1.8, 0.0))
		add_mesh(root, box(Vector3(0.70, 3.6, 0.75)), m_stone, Vector3(1.55, 1.8, 0.0))
		add_mesh(root, box(Vector3(3.9, 0.65, 0.88)), m_stone, Vector3(0.0, 3.72, 0.0))
	var m_field := mat(accent, 0.1, 0.1, accent, 2.8, 0.56)
	add_mesh(root, box(Vector3(2.25, 3.05, 0.14)), m_field, Vector3(0.0, 1.60, 0.0), Vector3.ZERO, false)
	var pl := OmniLight3D.new()
	pl.position = Vector3(0.0, 2.0, 0.8)
	pl.light_color = accent
	pl.light_energy = 2.6
	pl.omni_range = 10.0
	root.add_child(pl)
	return root


static func build_room_pedestal(kind: String, accent: Color) -> Node3D:
	var root := Node3D.new()
	if kind == "boon":
		# Floating Valar Starlight Relic above KayKit Carved Stone Pedestal
		add_gltf(root, DUNGEON_DIR + "column.gltf.glb", Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.72, 1.15), Color("#cbd5e1"))
		var orb := add_mesh(root, sph(0.46, 14), mat(accent, 0.1, 0.2, accent, 3.4), Vector3(0.0, 1.75, 0.0), Vector3.ZERO, false)
		orb.name = "Spinner"
		var ring := TorusMesh.new()
		ring.inner_radius = 0.62
		ring.outer_radius = 0.72
		var r_n := add_mesh(root, ring, mat(Color.WHITE, 0.1, 0.2, accent, 2.8), Vector3(0.0, 1.75, 0.0), Vector3(45.0, 0.0, 0.0), false)
		r_n.name = "OrbRing"
	elif kind == "hobbit":
		# Warm Shire Campfire + KayKit Stacked Crates & Barrels + Real KayKit Hobbit Ally!
		var m_log := mat(Color("#4a2d18"), 0.9, 0.0)
		add_mesh(root, cyl(0.10, 0.10, 1.15, 6), m_log, Vector3(0.0, 0.14, 0.0), Vector3(90.0, 35.0, 0.0))
		add_mesh(root, cyl(0.10, 0.10, 1.15, 6), m_log, Vector3(0.0, 0.14, 0.0), Vector3(90.0, -35.0, 0.0))
		add_mesh(root, sph(0.34, 8), mat(Color("#ff7024"), 0.1, 0.0, Color("#ff6a1a"), 3.6), Vector3(0.0, 0.36, 0.0), Vector3.ZERO, false)
		add_gltf(root, DUNGEON_DIR + "barrel_small_stack.gltf.glb", Vector3(1.55, 0.0, -0.45), Vector3(0.0, -25.0, 0.0), Vector3(0.65, 0.65, 0.65))
		add_gltf(root, DUNGEON_DIR + "crates_stacked.gltf.glb", Vector3(0.65, 0.0, -1.65), Vector3(0.0, 18.0, 0.0), Vector3(0.55, 0.55, 0.55))
		var hobbit_rig: Node3D = RigScript.new()
		hobbit_rig.build_enemy("frodo", Color("#2f6f5e"), accent, 1.0, false)
		hobbit_rig.position = Vector3(-1.45, 0.0, -0.35)
		root.add_child(hobbit_rig)
	elif kind == "shop":
		# Merry & Pippin's Second Breakfast Supply Stand (KayKit Table, Crates, Barrels, Gold Coins & Hobbit Merchant!)
		add_gltf(root, DUNGEON_DIR + "table_medium_decorated_A.gltf.glb", Vector3(0.0, 0.0, 0.0), Vector3.ZERO, Vector3(1.45, 0.85, 0.95))
		add_gltf(root, DUNGEON_DIR + "coin_stack_large.gltf.glb", Vector3(-0.75, 1.55, 0.15), Vector3.ZERO, Vector3(0.45, 0.45, 0.45), Color.WHITE, Color("#fbbf24"), 0.45)
		add_gltf(root, DUNGEON_DIR + "chest_gold.glb", Vector3(0.75, 1.55, 0.05), Vector3(0.0, -20.0, 0.0), Vector3(0.50, 0.50, 0.50))
		add_gltf(root, DUNGEON_DIR + "crates_stacked.gltf.glb", Vector3(-2.15, 0.0, -0.45), Vector3(0.0, 22.0, 0.0), Vector3(0.72, 0.72, 0.72))
		add_gltf(root, DUNGEON_DIR + "barrel_small_stack.gltf.glb", Vector3(2.15, 0.0, -0.40), Vector3(0.0, -20.0, 0.0), Vector3(0.72, 0.72, 0.72))
		var merch_rig: Node3D = RigScript.new()
		merch_rig.build_enemy("sam", Color("#c29b6d"), accent, 1.0, false)
		merch_rig.position = Vector3(0.0, 0.0, -1.25)
		root.add_child(merch_rig)
	var pl := OmniLight3D.new()
	pl.position = Vector3(0.0, 2.4, 0.4)
	pl.light_color = accent
	pl.light_energy = 2.4
	pl.omni_range = 11.0
	root.add_child(pl)
	return root


static func build_hazard(h_type: String, rad: float) -> Node3D:
	var root := Node3D.new()
	if h_type == "lava_pool":
		add_mesh(root, cyl(rad, rad * 1.06, 0.12, 18), mat(Color("#ff491c"), 0.15, 0.1, Color("#ff3b14"), 2.8), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)
	elif h_type == "frost_mist":
		add_mesh(root, cyl(rad, rad, 0.10, 18), mat(Color("#38bdf8"), 0.1, 0.3, Color("#7dd3fc"), 1.8, 0.55), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)
	elif h_type == "morgul_curse":
		add_mesh(root, cyl(rad, rad, 0.10, 18), mat(Color("#14b8a6"), 0.15, 0.1, Color("#2dd4bf"), 2.2, 0.55), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)
	else:
		# Real KayKit Dungeon Iron Spike Trap Floor Tile!
		var sc := rad / 2.05
		var sp := add_gltf(root, DUNGEON_DIR + "floor_tile_big_spikes.glb", Vector3(0.0, 0.05, 0.0), Vector3.ZERO, Vector3(sc, 0.65, sc))
		if sp == null:
			add_mesh(root, cyl(rad, rad, 0.08, 16), mat(Color("#1e293b"), 0.5, 0.8), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)
	return root
