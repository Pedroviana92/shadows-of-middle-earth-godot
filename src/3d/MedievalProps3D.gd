extends RefCounted
const RigScript := preload("res://src/3d/TolkienCharacterRig3D.gd")
## Handcrafted 3D Lord of the Rings Medieval Props, Shrines, Chests, Barrels, Trees, and Portals!
## Eliminates every colored circle & colored square in favor of sculpted 3D Tolkien architecture.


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
# RIVENDELL 3D MALLORN TREE (GOLDEN CANOPY + CARVED SILVER TRUNK)
# ==============================================================================
static func build_mallorn_tree() -> Node3D:
	var root := Node3D.new()
	var m_bark := mat(Color("#9aa3a8"), 0.88, 0.02)
	var m_gold := mat(Color("#e8a832"), 0.72, 0.05, Color("#d97706"), 0.16)
	var m_amber := mat(Color("#f5c84c"), 0.70, 0.05, Color("#f59e0b"), 0.22)
	add_mesh(root, cyl(0.32, 0.56, 3.6, 10), m_bark, Vector3(0.0, 1.8, 0.0))
	add_mesh(root, sph(1.85, 12), m_gold, Vector3(0.0, 4.1, 0.0))
	add_mesh(root, sph(1.35, 10), m_amber, Vector3(-1.1, 3.6, 0.5))
	add_mesh(root, sph(1.35, 10), m_amber, Vector3(1.1, 3.5, -0.4))
	add_mesh(root, sph(1.15, 10), m_gold, Vector3(0.2, 4.9, 0.2))
	return root


# ==============================================================================
# MEDIEVAL IRON FIRE BRAZIER WITH GLOWING FLAME & OMNILIGHT3D
# ==============================================================================
static func build_brazier(flame_col: Color, light_range: float = 16.0, energy: float = 2.4) -> Node3D:
	var root := Node3D.new()
	var m_iron := mat(Color("#2a2d34"), 0.48, 0.75)
	var m_coal := mat(flame_col, 0.2, 0.0, flame_col, 3.2)
	var m_core := mat(Color("#fef08a"), 0.1, 0.0, Color("#fef08a"), 4.0)
	add_mesh(root, cyl(0.18, 0.34, 0.95, 8), m_iron, Vector3(0.0, 0.47, 0.0))
	add_mesh(root, cyl(0.54, 0.34, 0.36, 10), m_iron, Vector3(0.0, 1.05, 0.0))
	add_mesh(root, sph(0.32, 8), m_coal, Vector3(0.0, 1.24, 0.0), Vector3.ZERO, false)
	var flame := add_mesh(root, cyl(0.04, 0.24, 0.56, 8), m_core, Vector3(0.0, 1.48, 0.0), Vector3.ZERO, false)
	flame.name = "FlameMesh"
	var light := OmniLight3D.new()
	light.name = "FlameLight"
	light.position = Vector3(0.0, 2.1, 0.0)
	light.light_color = flame_col
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false # Fast on WebGL2!
	root.add_child(light)
	return root


# ==============================================================================
# 6 SCULPTED 3D RIVENDELL SHRINES (COUNCIL, ARMORY, MIRROR, RING, CODEX, GATES)
# ==============================================================================
static func build_rivendell_shrine(station_id: String, accent: Color) -> Node3D:
	var root := Node3D.new()
	var m_marble := mat(Color("#cbd5e1"), 0.45, 0.12)
	var m_stone := mat(Color("#475569"), 0.75, 0.10)
	var m_gold := mat(Color("#d4af37"), 0.28, 0.85, accent, 0.25)
	var m_wood := mat(Color("#5c3a21"), 0.80, 0.05)
	var m_glow := mat(accent, 0.15, 0.1, accent, 2.8)

	# Glowing subtle base rune circle
	var ring := TorusMesh.new()
	ring.inner_radius = 1.65
	ring.outer_radius = 1.80
	add_mesh(root, ring, mat(accent, 0.2, 0.1, accent, 1.8, 0.72), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)

	match station_id:
		"heroes":
			# Fellowship Council: Marble Dais + 2 Fluted Columns + Emerald Banners + Hovering Crossed Swords
			add_mesh(root, cyl(1.55, 1.75, 0.30, 16), m_marble, Vector3(0.0, 0.15, 0.0))
			add_mesh(root, cyl(0.20, 0.24, 2.8, 10), m_marble, Vector3(-1.15, 1.5, -0.55))
			add_mesh(root, cyl(0.20, 0.24, 2.8, 10), m_marble, Vector3(1.15, 1.5, -0.55))
			add_mesh(root, box(Vector3(2.8, 0.28, 0.55)), m_gold, Vector3(0.0, 2.95, -0.55))
			var m_banner := mat(Color("#15803d"), 0.82, 0.0)
			add_mesh(root, box(Vector3(0.45, 1.45, 0.06)), m_banner, Vector3(-1.15, 1.85, -0.25))
			add_mesh(root, box(Vector3(0.45, 1.45, 0.06)), m_banner, Vector3(1.15, 1.85, -0.25))
			var spinner := Node3D.new()
			spinner.name = "Spinner"
			spinner.position = Vector3(0.0, 1.55, 0.0)
			root.add_child(spinner)
			add_mesh(spinner, box(Vector3(0.14, 1.65, 0.06)), m_glow, Vector3.ZERO, Vector3(0.0, 0.0, 38.0))
			add_mesh(spinner, box(Vector3(0.14, 1.65, 0.06)), m_glow, Vector3.ZERO, Vector3(0.0, 0.0, -38.0))
		"weapons":
			# Armory of Rivendell: Oak Timber Weapon Rack holding 3D Sword, Bow, Axe & Shield!
			add_mesh(root, box(Vector3(2.8, 0.24, 1.4)), m_stone, Vector3(0.0, 0.12, 0.0))
			add_mesh(root, box(Vector3(0.18, 2.2, 0.18)), m_wood, Vector3(-1.15, 1.2, -0.3))
			add_mesh(root, box(Vector3(0.18, 2.2, 0.18)), m_wood, Vector3(1.15, 1.2, -0.3))
			add_mesh(root, box(Vector3(2.5, 0.18, 0.16)), m_wood, Vector3(0.0, 2.15, -0.3))
			add_mesh(root, box(Vector3(2.5, 0.16, 0.16)), m_wood, Vector3(0.0, 1.15, -0.3))
			var m_steel := mat(Color("#e2e8f0"), 0.22, 0.9, accent, 0.4)
			add_mesh(root, box(Vector3(0.12, 1.65, 0.06)), m_steel, Vector3(-0.65, 1.35, -0.14))
			add_mesh(root, cyl(0.05, 0.05, 1.55, 8), m_gold, Vector3(0.0, 1.35, -0.14))
			add_mesh(root, box(Vector3(0.45, 0.32, 0.07)), m_steel, Vector3(0.65, 1.75, -0.14))
			add_mesh(root, cyl(0.05, 0.05, 1.35, 8), m_wood, Vector3(0.65, 1.15, -0.14))
		"mirror":
			# Mirror of Galadriel: Carved Silver Elven Basin filled with Glowing Starlight Water!
			add_mesh(root, cyl(0.55, 0.85, 0.95, 12), m_marble, Vector3(0.0, 0.48, 0.0))
			add_mesh(root, cyl(1.45, 0.72, 0.45, 18), m_marble, Vector3(0.0, 1.12, 0.0))
			var water := add_mesh(root, cyl(1.25, 1.25, 0.08, 18), mat(Color("#0284c7"), 0.12, 0.35, Color("#38bdf8"), 1.25), Vector3(0.0, 1.34, 0.0), Vector3.ZERO, false)
			water.name = "Spinner"
		"one_ring":
			# Pedestal of the One Ring: Obsidian Plinth + Hovering Spinning 3D Golden Ring!
			add_mesh(root, cyl(0.72, 0.96, 1.25, 8), mat(Color("#1e1b24"), 0.35, 0.5), Vector3(0.0, 0.62, 0.0))
			add_mesh(root, box(Vector3(1.1, 0.14, 1.1)), m_gold, Vector3(0.0, 1.28, 0.0))
			var spinner := Node3D.new()
			spinner.name = "Spinner"
			spinner.position = Vector3(0.0, 2.05, 0.0)
			root.add_child(spinner)
			var r_mesh := TorusMesh.new()
			r_mesh.inner_radius = 0.34
			r_mesh.outer_radius = 0.48
			add_mesh(spinner, r_mesh, mat(Color("#fbbf24"), 0.12, 0.95, Color("#f59e0b"), 2.6), Vector3.ZERO, Vector3(72.0, 0.0, 0.0))
		"codex":
			# Elrond's Chronicle: Carved Oak Lectern with Open Red Book of Westmarch!
			add_mesh(root, cyl(0.75, 0.95, 0.24, 10), m_marble, Vector3(0.0, 0.12, 0.0))
			add_mesh(root, box(Vector3(0.45, 1.15, 0.45)), m_wood, Vector3(0.0, 0.78, 0.0))
			add_mesh(root, box(Vector3(1.05, 0.12, 0.76)), mat(Color("#7f1d1d"), 0.7, 0.1), Vector3(0.0, 1.44, 0.05), Vector3(22.0, 0.0, 0.0))
			add_mesh(root, box(Vector3(0.92, 0.14, 0.64)), mat(Color("#fef3c7"), 0.85, 0.0, Color("#fde68a"), 0.4), Vector3(0.0, 1.48, 0.05), Vector3(22.0, 0.0, 0.0))
		"embark":
			# Northern Gates of Rivendell: Towering Stone Archway + Swirling Golden Portal!
			add_mesh(root, box(Vector3(0.75, 4.2, 0.85)), m_marble, Vector3(-1.85, 2.1, 0.0))
			add_mesh(root, box(Vector3(0.75, 4.2, 0.85)), m_marble, Vector3(1.85, 2.1, 0.0))
			add_mesh(root, box(Vector3(4.6, 0.72, 1.0)), m_marble, Vector3(0.0, 4.35, 0.0))
			add_mesh(root, box(Vector3(4.2, 0.22, 1.08)), m_gold, Vector3(0.0, 4.02, 0.0))
			var portal := add_mesh(root, box(Vector3(2.95, 3.7, 0.12)), mat(accent, 0.1, 0.2, accent, 2.4, 0.55), Vector3(0.0, 1.95, 0.0), Vector3.ZERO, false)
			portal.name = "Spinner"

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
	# Bullseye Target on chest
	add_mesh(pivot, cyl(0.22, 0.22, 0.08, 12), m_red, Vector3(0.0, 1.10, 0.33), Vector3(90.0, 0.0, 0.0))
	add_mesh(pivot, cyl(0.11, 0.11, 0.10, 10), mat(Color("#fde047"), 0.5, 0.1), Vector3(0.0, 1.10, 0.34), Vector3(90.0, 0.0, 0.0))
	return root


# ==============================================================================
# DUNGEON 3D PROPS (BARRELS, MAGMA CRYSTALS, CHESTS, LEMBAS, MITHRIL, COINS, DOORS)
# ==============================================================================
static func build_barrel(b_type: String) -> Node3D:
	var root := Node3D.new()
	if b_type == "magma_crystal":
		var m_obs := mat(Color("#27191c"), 0.25, 0.4)
		var m_mag := mat(Color("#ff491c"), 0.15, 0.1, Color("#ff491c"), 3.2)
		add_mesh(root, cyl(0.06, 0.42, 1.45, 6), m_mag, Vector3(0.0, 0.72, 0.0))
		add_mesh(root, cyl(0.04, 0.28, 1.05, 6), m_obs, Vector3(-0.34, 0.50, 0.18), Vector3(12.0, 0.0, 22.0))
		add_mesh(root, cyl(0.04, 0.26, 0.95, 6), m_obs, Vector3(0.32, 0.45, -0.16), Vector3(-14.0, 0.0, -24.0))
	else:
		# Medieval Oak Oil Barrel / Orthanc Powder Keg with Iron Bands & Glowing Fuse!
		var is_keg := b_type == "powder_keg"
		var m_oak := mat(Color("#5e361c") if not is_keg else Color("#3b2218"), 0.82, 0.05)
		var m_iron := mat(Color("#334155"), 0.4, 0.85)
		var m_warn := mat(Color("#f97316"), 0.2, 0.0, Color("#ff6a1a"), 2.8)
		add_mesh(root, cyl(0.42, 0.42, 1.08, 12), m_oak, Vector3(0.0, 0.54, 0.0))
		add_mesh(root, cyl(0.45, 0.45, 0.10, 12), m_iron, Vector3(0.0, 0.24, 0.0))
		add_mesh(root, cyl(0.45, 0.45, 0.10, 12), m_iron, Vector3(0.0, 0.84, 0.0))
		add_mesh(root, sph(0.14, 8), m_warn, Vector3(0.0, 1.15, 0.0), Vector3.ZERO, false)
	return root


static func build_cache(c_type: String) -> Node3D:
	var root := Node3D.new()
	if c_type == "gold_chest":
		# Iron-Bound Dwarven Treasure Chest with Gold Trim!
		var m_oak := mat(Color("#5c381a"), 0.78, 0.05)
		var m_gold := mat(Color("#fbbf24"), 0.24, 0.88, Color("#f59e0b"), 0.65)
		add_mesh(root, box(Vector3(1.18, 0.62, 0.78)), m_oak, Vector3(0.0, 0.31, 0.0))
		add_mesh(root, box(Vector3(1.24, 0.14, 0.84)), m_gold, Vector3(0.0, 0.62, 0.0))
		var lid := add_mesh(root, box(Vector3(1.18, 0.28, 0.76)), m_oak, Vector3(0.0, 0.78, 0.0))
		lid.name = "ChestLid"
		add_mesh(root, box(Vector3(0.20, 0.22, 0.86)), m_gold, Vector3(0.0, 0.55, 0.0))
	elif c_type == "lembas_cache":
		# Mallorn Leaf-Wrapped Elven Lembas Waybread Shrine!
		var m_leaf := mat(Color("#15803d"), 0.7, 0.05, Color("#22c55e"), 0.5)
		var m_bread := mat(Color("#f4d06f"), 0.75, 0.0, Color("#fde047"), 0.4)
		add_mesh(root, cyl(0.75, 0.85, 0.32, 10), mat(Color("#64748b"), 0.7, 0.1), Vector3(0.0, 0.16, 0.0))
		add_mesh(root, box(Vector3(0.86, 0.28, 0.68)), m_leaf, Vector3(0.0, 0.46, 0.0))
		add_mesh(root, box(Vector3(0.56, 0.22, 0.46)), m_bread, Vector3(0.0, 0.62, 0.0))
	else:
		# Glowing Khazad-dûm Mithril Ore Vein!
		var m_rock := mat(Color("#334155"), 0.85, 0.1)
		var m_mith := mat(Color("#7dd3fc"), 0.12, 0.6, Color("#38bdf8"), 2.8)
		add_mesh(root, sph(0.68, 8), m_rock, Vector3(0.0, 0.32, 0.0))
		add_mesh(root, cyl(0.05, 0.22, 1.15, 6), m_mith, Vector3(0.0, 0.78, 0.0))
		add_mesh(root, cyl(0.04, 0.18, 0.85, 6), m_mith, Vector3(-0.34, 0.58, 0.18), Vector3(16.0, 0.0, 28.0))
		add_mesh(root, cyl(0.04, 0.16, 0.78, 6), m_mith, Vector3(0.32, 0.54, -0.14), Vector3(-18.0, 0.0, -26.0))
	return root


static func build_pickup(kind: String) -> Node3D:
	var root := Node3D.new()
	if kind == "mithril":
		var m := mat(Color("#7dd3fc"), 0.1, 0.5, Color("#38bdf8"), 3.2)
		add_mesh(root, cyl(0.02, 0.22, 0.62, 6), m, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, false)
	else:
		var m := mat(Color("#fbbf24"), 0.18, 0.9, Color("#f59e0b"), 1.6)
		add_mesh(root, cyl(0.24, 0.24, 0.08, 12), m, Vector3(0.0, 0.42, 0.0), Vector3(90.0, 0.0, 0.0), false)
	return root


static func build_portal_door(accent: Color) -> Node3D:
	var root := Node3D.new()
	var m_stone := mat(Color("#3b4252"), 0.78, 0.12)
	var m_trim := mat(accent, 0.22, 0.75, accent, 1.2)
	var m_field := mat(accent, 0.1, 0.1, accent, 2.8, 0.58)
	add_mesh(root, box(Vector3(0.70, 3.6, 0.75)), m_stone, Vector3(-1.55, 1.8, 0.0))
	add_mesh(root, box(Vector3(0.70, 3.6, 0.75)), m_stone, Vector3(1.55, 1.8, 0.0))
	add_mesh(root, box(Vector3(3.9, 0.65, 0.88)), m_stone, Vector3(0.0, 3.72, 0.0))
	add_mesh(root, box(Vector3(3.5, 0.18, 0.94)), m_trim, Vector3(0.0, 3.42, 0.0))
	add_mesh(root, box(Vector3(2.45, 3.25, 0.14)), m_field, Vector3(0.0, 1.68, 0.0), Vector3.ZERO, false)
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
		# Floating Valar Starlight Relic above Carved Stone Altar
		add_mesh(root, cyl(0.68, 0.92, 0.85, 10), mat(Color("#475569"), 0.65, 0.15), Vector3(0.0, 0.42, 0.0))
		var orb := add_mesh(root, sph(0.46, 14), mat(accent, 0.1, 0.2, accent, 3.4), Vector3(0.0, 1.65, 0.0), Vector3.ZERO, false)
		orb.name = "Spinner"
		var ring := TorusMesh.new()
		ring.inner_radius = 0.62
		ring.outer_radius = 0.72
		var r_n := add_mesh(root, ring, mat(Color.WHITE, 0.1, 0.2, accent, 2.8), Vector3(0.0, 1.65, 0.0), Vector3(45.0, 0.0, 0.0), false)
		r_n.name = "OrbRing"
	elif kind == "hobbit":
		# Warm Shire Campfire + Cast-Iron Stew Pot + Supply Packs + Hobbit Guide!
		var m_log := mat(Color("#4a2d18"), 0.9, 0.0)
		add_mesh(root, cyl(0.10, 0.10, 1.15, 6), m_log, Vector3(0.0, 0.14, 0.0), Vector3(90.0, 35.0, 0.0))
		add_mesh(root, cyl(0.10, 0.10, 1.15, 6), m_log, Vector3(0.0, 0.14, 0.0), Vector3(90.0, -35.0, 0.0))
		add_mesh(root, sph(0.34, 8), mat(Color("#ff7024"), 0.1, 0.0, Color("#ff6a1a"), 3.6), Vector3(0.0, 0.36, 0.0), Vector3.ZERO, false)
		add_mesh(root, cyl(0.32, 0.26, 0.42, 10), mat(Color("#1f2937"), 0.45, 0.75), Vector3(0.0, 0.86, 0.0))
		var hobbit_rig: Node3D = RigScript.new()
		hobbit_rig.build_enemy("frodo", Color("#2f6f5e"), accent, 0.88, false)
		hobbit_rig.position = Vector3(-1.35, 0.0, -0.35)
		root.add_child(hobbit_rig)
	elif kind == "shop":
		# Merry & Pippin's Wooden Second Breakfast Supply Cart with Spoked Wheels & Goods!
		var m_wood := mat(Color("#6b4423"), 0.82, 0.04)
		var m_cloth := mat(Color("#d97706"), 0.85, 0.0)
		var m_wheel := mat(Color("#3a2210"), 0.85, 0.05)
		add_mesh(root, box(Vector3(3.2, 0.85, 1.75)), m_wood, Vector3(0.0, 1.02, 0.0))
		add_mesh(root, box(Vector3(3.35, 0.18, 1.95)), m_cloth, Vector3(0.0, 2.55, 0.0))
		add_mesh(root, cyl(0.07, 0.07, 1.4, 6), m_wood, Vector3(-1.45, 1.85, -0.78))
		add_mesh(root, cyl(0.07, 0.07, 1.4, 6), m_wood, Vector3(1.45, 1.85, -0.78))
		add_mesh(root, cyl(0.07, 0.07, 1.4, 6), m_wood, Vector3(-1.45, 1.85, 0.78))
		add_mesh(root, cyl(0.07, 0.07, 1.4, 6), m_wood, Vector3(1.45, 1.85, 0.78))
		for wx in [-1.15, 1.15]:
			for wz in [-0.94, 0.94]:
				add_mesh(root, cyl(0.55, 0.55, 0.14, 12), m_wheel, Vector3(wx, 0.55, wz), Vector3(90.0, 0.0, 0.0))
		# Barrels & crates inside cart
		add_mesh(root, cyl(0.32, 0.32, 0.75, 10), mat(Color("#854d0e"), 0.8, 0.05), Vector3(-0.75, 1.75, 0.0))
		add_mesh(root, box(Vector3(0.75, 0.65, 0.75)), mat(Color("#15803d"), 0.75, 0.0), Vector3(0.65, 1.72, 0.0))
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
		# Medieval Iron Spike Trap Grate with real protruding 3D iron spikes!
		add_mesh(root, cyl(rad, rad, 0.08, 16), mat(Color("#1e293b"), 0.5, 0.8), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)
		var m_spike := mat(Color("#94a3b8"), 0.25, 0.9)
		for i in range(9):
			var ang := float(i) * TAU / 9.0
			var dist := rad * (0.42 if i % 2 == 0 else 0.72)
			add_mesh(root, cyl(0.01, 0.09, 0.58, 6), m_spike, Vector3(cos(ang) * dist, 0.32, sin(ang) * dist))
	return root
