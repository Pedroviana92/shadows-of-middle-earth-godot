extends Node3D
## 3D High-Impact Combat VFX, Physical 3D Projectiles, Hit-Stop & Camera Trauma Engine!
## Renders 3D feathered arrows with glowing trails, spinning boomerang axes, melee slash ribbons,
## Super-Bow laser beams, expanding shockwaves, flying spark showers, and pop-animated 3D damage numbers.

const Props := preload("res://src/3d/MedievalProps3D.gd")

signal screen_flash_requested(color: Color, intensity: float)

var projectiles: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var texts: Array[Dictionary] = []

var hero_ref: Node3D = null
var enemies_provider: Callable
var allies_provider: Callable
var arena_half: Vector2 = Vector2(26.0, 18.0) # X and Z half-extents in 3D world meters
var wall_boxes: Array[AABB] = []

# Visceral Combat Feel State
var hit_stop_timer: float = 0.0
var camera_trauma: float = 0.0
var trauma_dir: Vector3 = Vector3.ZERO
var _rng_phase: float = 0.0


func clear_all() -> void:
	hit_stop_timer = 0.0
	camera_trauma = 0.0
	for p in projectiles:
		if is_instance_valid(p["node"]):
			p["node"].queue_free()
	projectiles.clear()
	for e in effects:
		if is_instance_valid(e["node"]):
			e["node"].queue_free()
	effects.clear()
	for s in sparks:
		if is_instance_valid(s["node"]):
			s["node"].queue_free()
	sparks.clear()
	for t in texts:
		if is_instance_valid(t["node"]):
			t["node"].queue_free()
	texts.clear()


func trigger_hit_stop(duration: float = 0.045) -> void:
	hit_stop_timer = maxf(hit_stop_timer, clampf(duration, 0.015, 0.085))


func add_camera_shake(amount: float, dir: Vector3 = Vector3.ZERO) -> void:
	camera_trauma = minf(1.2, camera_trauma + amount)
	if dir.length() > 0.01:
		trauma_dir = dir.normalized()


func trigger_screen_flash(color: Color, intensity: float = 0.55) -> void:
	screen_flash_requested.emit(color, intensity)


func consume_camera_shake_offset(delta: float) -> Vector3:
	if camera_trauma <= 0.001:
		return Vector3.ZERO
	_rng_phase += delta * 58.0
	var mag := camera_trauma * camera_trauma * 0.72
	var off := Vector3(
		sin(_rng_phase * 1.3) * mag + trauma_dir.x * mag * 0.45,
		cos(_rng_phase * 1.9) * mag * 0.35,
		cos(_rng_phase * 1.1) * mag + trauma_dir.z * mag * 0.45
	)
	camera_trauma = maxf(0.0, camera_trauma - delta * 2.8)
	return off


func _physics_process(delta: float) -> void:
	if hit_stop_timer > 0.0:
		hit_stop_timer = maxf(0.0, hit_stop_timer - delta)
		return

	_update_projectiles(delta)
	_update_effects(delta)
	_update_sparks(delta)
	_update_texts(delta)


# ==============================================================================
# PHYSICAL 3D PROJECTILES (ARROWS, ORBS, KNIVES, CRESCENTS, SPEARS, BOOMERANG AXES)
# ==============================================================================
func spawn_projectile(cfg: Dictionary) -> void:
	var team_val: String = "enemy" if bool(cfg.get("from_enemy", false)) else String(cfg.get("team", "player"))
	var pos: Vector3 = cfg.get("pos", Vector3.ZERO)
	var dir: Vector3 = cfg.get("dir", Vector3.FORWARD)
	dir.y = 0.0
	if dir.length() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var spd: float = float(cfg.get("speed", 22.0))
	var shape: String = String(cfg.get("shape", "arrow"))
	var col: Color = cfg.get("color", Color("#86efac"))
	var acc: Color = cfg.get("accent", Color.WHITE)

	var node := _build_projectile_mesh(shape, col, acc)
	node.position = Vector3(pos.x, maxf(0.95, pos.y), pos.z)
	node.rotation.y = atan2(dir.x, dir.z)
	add_child(node)

	projectiles.append({
		"node": node,
		"team": team_val,
		"dir": dir,
		"speed": spd,
		"damage": float(cfg.get("damage", 20.0)),
		"radius": float(cfg.get("radius", 0.55)),
		"pierce": int(cfg.get("pierce", 1)),
		"life": float(cfg.get("life", 1.25)),
		"max_life": float(cfg.get("life", 1.25)),
		"shape": shape,
		"color": col,
		"homing": bool(cfg.get("homing", false)),
		"boomerang": bool(cfg.get("boomerang", false)),
		"returning": false,
		"explosive_radius": float(cfg.get("explosive_radius", 0.0)),
		"source": String(cfg.get("source", "attack")),
		"chill": float(cfg.get("chill", 0.0)),
		"burn_dps": float(cfg.get("burn_dps", 0.0)),
		"force_crit": bool(cfg.get("force_crit", false)),
		"hit_ids": {},
	})


func _build_projectile_mesh(shape: String, col: Color, acc: Color) -> Node3D:
	var root := Node3D.new()
	var m_glow := Props.mat(col, 0.1, 0.2, col, 3.4)
	var m_core := Props.mat(acc, 0.1, 0.1, acc, 4.0)
	var m_wood := Props.mat(Color("#7c4d25"), 0.75, 0.05)

	match shape:
		"arrow", "enemy_arrow":
			# Real KayKit 3D Feathered Arrow + Bright Luminous Flight Streak!
			var arr := Props.add_gltf(root, Props.WEAPON_DIR + "arrow.gltf", Vector3.ZERO, Vector3(90.0, 0.0, 0.0), Vector3(1.85, 1.95, 1.85), Color.WHITE, col, 1.35, false)
			if arr == null:
				Props.add_mesh(root, Props.cyl(0.035, 0.035, 1.35, 6), m_wood, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), false)
				Props.add_mesh(root, Props.cyl(0.005, 0.12, 0.36, 6), m_core, Vector3(0.0, 0.0, 0.72), Vector3(90.0, 0.0, 0.0), false)
			# Luminous flight trail so every arrow pops cleanly against dark stone floors!
			Props.add_mesh(root, Props.cyl(0.09, 0.01, 1.90, 6), Props.mat(col, 0.1, 0.0, col, 3.0, 0.58), Vector3(0.0, 0.0, -1.20), Vector3(90.0, 0.0, 0.0), false)
		"crescent":
			Props.add_mesh(root, Props.box(Vector3(1.55, 0.12, 0.38)), m_glow, Vector3.ZERO, Vector3.ZERO, false)
			Props.add_mesh(root, Props.box(Vector3(1.15, 0.08, 0.22)), m_core, Vector3(0.0, 0.02, 0.06), Vector3.ZERO, false)
		"spear":
			Props.add_mesh(root, Props.cyl(0.05, 0.05, 2.0, 6), m_glow, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), false)
			Props.add_mesh(root, Props.cyl(0.005, 0.16, 0.55, 6), m_core, Vector3(0.0, 0.0, 1.15), Vector3(90.0, 0.0, 0.0), false)
		"axe":
			var ax := Props.add_gltf(root, Props.WEAPON_DIR + "axe_1handed.gltf", Vector3.ZERO, Vector3(90.0, 0.0, 0.0), Vector3(1.15, 1.15, 1.15), Color.WHITE, col, 1.2, false)
			if ax == null:
				Props.add_mesh(root, Props.cyl(0.05, 0.05, 1.0, 6), m_wood, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), false)
				Props.add_mesh(root, Props.box(Vector3(0.75, 0.10, 0.42)), m_glow, Vector3(0.0, 0.0, 0.25), Vector3.ZERO, false)
		"knife":
			var dg := Props.add_gltf(root, Props.WEAPON_DIR + "dagger.gltf", Vector3.ZERO, Vector3(90.0, 0.0, 0.0), Vector3(1.1, 1.1, 1.1), Color.WHITE, acc, 1.4, false)
			if dg == null:
				Props.add_mesh(root, Props.box(Vector3(0.16, 0.06, 0.85)), m_core, Vector3.ZERO, Vector3.ZERO, false)
		_:
			# Arcane Orb or High-Contrast Enemy/Mordor Bullet-Hell Orb!
			var rad := 0.34 if shape == "enemy_orb" else 0.28
			Props.add_mesh(root, Props.sph(rad, 10), m_glow, Vector3.ZERO, Vector3.ZERO, false)
			Props.add_mesh(root, Props.sph(rad * 0.55, 8), m_core, Vector3.ZERO, Vector3.ZERO, false)
			Props.add_mesh(root, Props.cyl(rad * 0.5, 0.02, 1.0, 6), Props.mat(col, 0.1, 0.0, col, 2.2, 0.48), Vector3(0.0, 0.0, -0.58), Vector3(90.0, 0.0, 0.0), false)
	return root


func _update_projectiles(delta: float) -> void:
	if projectiles.is_empty():
		return
	var enemies: Array = enemies_provider.call() if enemies_provider.is_valid() else []
	var allies: Array = allies_provider.call() if allies_provider.is_valid() else []

	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		var node: Node3D = pr["node"]
		pr["life"] = float(pr["life"]) - delta
		if float(pr["life"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			projectiles.remove_at(i)
			continue

		var dir: Vector3 = pr["dir"]
		if bool(pr["boomerang"]) and not bool(pr["returning"]) and float(pr["life"]) < float(pr["max_life"]) * 0.52:
			pr["returning"] = true
			pr["hit_ids"] = {}

		if bool(pr["returning"]) and is_instance_valid(hero_ref):
			var to_h: Vector3 = hero_ref.global_position - node.global_position
			to_h.y = 0.0
			if to_h.length() < 1.1:
				node.queue_free()
				projectiles.remove_at(i)
				continue
			dir = to_h.normalized()
			pr["dir"] = dir
		elif bool(pr["homing"]):
			var target: Node3D = null
			if String(pr["team"]) == "player":
				var best_d := 12.0
				for en in enemies:
					if is_instance_valid(en) and en.get("alive") != false:
						var d := Vector2(node.global_position.x - en.global_position.x, node.global_position.z - en.global_position.z).length()
						if d < best_d:
							best_d = d
							target = en
			elif is_instance_valid(hero_ref):
				target = hero_ref
			if target != null:
				var want: Vector3 = target.global_position - node.global_position
				want.y = 0.0
				if want.length() > 0.1:
					dir = dir.lerp(want.normalized(), clampf(delta * 5.2, 0.0, 1.0)).normalized()
					pr["dir"] = dir

		node.global_position += dir * float(pr["speed"]) * delta
		if String(pr["shape"]) in ["axe", "knife"]:
			node.rotation.y += delta * 18.0
		else:
			node.rotation.y = atan2(dir.x, dir.z)

		# Arena & interior wall bounds
		var p2 := Vector2(node.global_position.x, node.global_position.z)
		var hit_wall := absf(p2.x) > arena_half.x or absf(p2.y) > arena_half.y
		if not hit_wall:
			for wb in wall_boxes:
				if wb.has_point(Vector3(node.global_position.x, 1.0, node.global_position.z)):
					hit_wall = true
					break
		if hit_wall:
			if float(pr["explosive_radius"]) > 0.0:
				_explode_projectile(pr, node.global_position, enemies)
			else:
				spawn_impact_burst(node.global_position, pr["color"], 6, 6.5)
			node.queue_free()
			projectiles.remove_at(i)
			continue

		# Collisions
		if String(pr["team"]) == "player":
			var consumed := false
			for en in enemies:
				if not is_instance_valid(en) or en.get("alive") == false:
					continue
				var eid: int = en.get_instance_id()
				if (pr["hit_ids"] as Dictionary).has(eid):
					continue
				var e_rad: float = float(en.get("hit_radius")) if en.get("hit_radius") != null else 0.95
				var dist := Vector2(node.global_position.x - en.global_position.x, node.global_position.z - en.global_position.z).length()
				if dist <= float(pr["radius"]) + e_rad:
					pr["hit_ids"][eid] = true
					_hit_enemy(en, pr, node.global_position)
					if float(pr["explosive_radius"]) > 0.0:
						_explode_projectile(pr, node.global_position, enemies)
						consumed = true
						break
					pr["pierce"] = int(pr["pierce"]) - 1
					if int(pr["pierce"]) <= 0:
						consumed = true
						break
			if consumed:
				node.queue_free()
				projectiles.remove_at(i)
		else:
			var consumed := false
			if is_instance_valid(hero_ref) and hero_ref.has_method("take_damage"):
				var hd := Vector2(node.global_position.x - hero_ref.global_position.x, node.global_position.z - hero_ref.global_position.z).length()
				if hd <= float(pr["radius"]) + 0.72:
					hero_ref.take_damage(float(pr["damage"]), node.global_position)
					spawn_impact_burst(node.global_position, pr["color"], 8, 7.0)
					consumed = true
			if not consumed:
				for al in allies:
					if is_instance_valid(al) and al.get("alive") and al.has_method("take_damage"):
						var ad := Vector2(node.global_position.x - al.global_position.x, node.global_position.z - al.global_position.z).length()
						if ad <= float(pr["radius"]) + 0.65:
							al.take_damage(float(pr["damage"]), node.global_position)
							spawn_impact_burst(node.global_position, pr["color"], 6, 6.0)
							consumed = true
							break
			if consumed:
				node.queue_free()
				projectiles.remove_at(i)


func _hit_enemy(en: Node3D, pr: Dictionary, hit_pos: Vector3) -> void:
	var is_crit := bool(pr["force_crit"]) or randf() < 0.16
	var dmg := float(pr["damage"]) * (1.7 if is_crit else 1.0)
	var dir: Vector3 = pr["dir"]
	if en.has_method("take_hit"):
		en.take_hit(dmg, is_crit, pr["color"], String(pr["source"]), dir)
	if float(pr["burn_dps"]) > 0.0 and en.has_method("apply_burn"):
		en.apply_burn(float(pr["burn_dps"]), 3.0)
	if float(pr["chill"]) > 0.0 and en.has_method("apply_chill"):
		en.apply_chill(float(pr["chill"]))
	spawn_impact_burst(hit_pos, pr["color"], 12 if is_crit else 7, 9.0 if is_crit else 6.5, dir)
	if is_crit:
		trigger_hit_stop(0.032)
		add_camera_shake(0.24, dir)
		AudioManager.play_sfx("crit", 0.06, -5.0)
	else:
		add_camera_shake(0.11, dir)
		AudioManager.play_sfx("hit", 0.08, -7.0)


func _explode_projectile(pr: Dictionary, pos: Vector3, enemies: Array) -> void:
	var rad := float(pr["explosive_radius"])
	spawn_shockwave(pos, rad, pr["color"], 0.42)
	spawn_impact_burst(pos, pr["color"], 18, 11.0)
	trigger_hit_stop(0.045)
	add_camera_shake(0.45)
	AudioManager.play_sfx("barrel_boom", 0.08, -5.0)
	for en in enemies:
		if is_instance_valid(en) and en.get("alive") != false:
			var d := Vector2(pos.x - en.global_position.x, pos.z - en.global_position.z).length()
			if d <= rad + 0.9:
				var push: Vector3 = (en.global_position - pos).normalized()
				en.take_hit(float(pr["damage"]) * 1.15, true, pr["color"], "explosion", push)


# ==============================================================================
# 3D SLASH ARCS, SUPER-BOW BEAMS, SHOCKWAVES, SPARKS & FLOATING NUMBERS
# ==============================================================================
func spawn_slash_arc(pos: Vector3, yaw: float, radius: float, color: Color, dur: float = 0.24) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(pos.x, 1.05, pos.z)
	holder.rotation.y = yaw
	var arc := TorusMesh.new()
	arc.inner_radius = radius * 0.68
	arc.outer_radius = radius
	arc.rings = 8
	arc.ring_segments = 18
	var mat := Props.mat(color, 0.1, 0.2, color, 3.6, 0.85)
	Props.add_mesh(holder, arc, mat, Vector3(0.0, 0.0, radius * 0.28), Vector3.ZERO, false)
	add_child(holder)
	effects.append({"node": holder, "mat": mat, "kind": "slash", "life": dur, "max_life": dur, "base_scale": Vector3.ONE, "end_scale": Vector3(1.22, 0.35, 1.22)})


func spawn_beam(pos: Vector3, yaw: float, length: float, width: float, color: Color, accent: Color, dur: float = 0.48) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(pos.x, 1.12, pos.z)
	holder.rotation.y = yaw
	var m_out := Props.mat(color, 0.1, 0.1, color, 4.0, 0.78)
	var m_in := Props.mat(accent, 0.1, 0.1, accent, 5.0, 0.95)
	Props.add_mesh(holder, Props.cyl(width * 0.5, width * 0.5, length, 10), m_out, Vector3(0.0, 0.0, length * 0.5), Vector3(90.0, 0.0, 0.0), false)
	Props.add_mesh(holder, Props.cyl(width * 0.22, width * 0.22, length, 8), m_in, Vector3(0.0, 0.0, length * 0.5), Vector3(90.0, 0.0, 0.0), false)
	add_child(holder)
	effects.append({"node": holder, "mat": m_out, "kind": "beam", "life": dur, "max_life": dur, "base_scale": Vector3.ONE, "end_scale": Vector3(0.18, 0.18, 1.0)})


func spawn_shockwave(pos: Vector3, max_radius: float, color: Color, dur: float = 0.42) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(pos.x, 0.18, pos.z)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.78
	ring.outer_radius = 1.0
	var mat := Props.mat(color, 0.1, 0.1, color, 3.6, 0.88)
	Props.add_mesh(holder, ring, mat, Vector3.ZERO, Vector3.ZERO, false)
	add_child(holder)
	effects.append({"node": holder, "mat": mat, "kind": "ring", "life": dur, "max_life": dur, "base_scale": Vector3(0.35, 1.0, 0.35), "end_scale": Vector3(max_radius, 0.4, max_radius)})


func spawn_dome(pos: Vector3, max_radius: float, color: Color, dur: float = 0.58) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(pos.x, 0.1, pos.z)
	var mat := Props.mat(color, 0.1, 0.1, color, 3.2, 0.42)
	Props.add_mesh(holder, Props.sph(1.0, 14), mat, Vector3.ZERO, Vector3.ZERO, false)
	add_child(holder)
	effects.append({"node": holder, "mat": mat, "kind": "dome", "life": dur, "max_life": dur, "base_scale": Vector3(0.4, 0.4, 0.4), "end_scale": Vector3(max_radius, max_radius * 0.72, max_radius)})
	spawn_shockwave(pos, max_radius * 1.15, Color.WHITE, dur * 0.85)


func spawn_impact_burst(pos: Vector3, color: Color, count: int = 10, speed: float = 8.0, bias_dir: Vector3 = Vector3.ZERO) -> void:
	var mat := Props.mat(color, 0.15, 0.1, color, 3.6)
	var mesh := Props.box(Vector3(0.14, 0.14, 0.14))
	for i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(pos.x, maxf(0.35, pos.y), pos.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var ang := randf() * TAU
		var v := Vector3(cos(ang), randf_range(0.45, 1.15), sin(ang)) * speed * randf_range(0.45, 1.15)
		if bias_dir.length() > 0.05:
			v += bias_dir.normalized() * speed * 0.65
		sparks.append({"node": mi, "vel": v, "life": randf_range(0.22, 0.42), "max_life": 0.42})


func spawn_floating_text(pos: Vector3, text_str: String, color: Color = Color.WHITE, big: bool = false) -> void:
	var lbl := Label3D.new()
	lbl.text = text_str
	lbl.font_size = 56 if big else 38
	lbl.pixel_size = 0.018
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = color
	lbl.outline_modulate = Color("#080a0f")
	lbl.outline_size = 10
	lbl.position = Vector3(pos.x + randf_range(-0.35, 0.35), maxf(1.85, pos.y + 1.6), pos.z)
	add_child(lbl)
	texts.append({"node": lbl, "vy": 2.9 if big else 2.2, "life": 0.92 if big else 0.72, "max_life": 0.92 if big else 0.72})


func _update_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var ef: Dictionary = effects[i]
		ef["life"] = float(ef["life"]) - delta
		var node: Node3D = ef["node"]
		if float(ef["life"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			effects.remove_at(i)
			continue
		var prog := 1.0 - (float(ef["life"]) / maxf(0.01, float(ef["max_life"])))
		node.scale = (ef["base_scale"] as Vector3).lerp(ef["end_scale"] as Vector3, prog)
		var mat: StandardMaterial3D = ef["mat"]
		mat.albedo_color.a = clampf((1.0 - prog) * 0.88, 0.0, 1.0)
		if String(ef["kind"]) == "slash":
			node.rotation.y += delta * 9.5


func _update_sparks(delta: float) -> void:
	for i in range(sparks.size() - 1, -1, -1):
		var sp: Dictionary = sparks[i]
		sp["life"] = float(sp["life"]) - delta
		var node: Node3D = sp["node"]
		if float(sp["life"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			sparks.remove_at(i)
			continue
		var v: Vector3 = sp["vel"]
		v.y -= 24.0 * delta
		node.global_position += v * delta
		if node.global_position.y < 0.08:
			node.global_position.y = 0.08
			v.y = absf(v.y) * 0.42
			v.x *= 0.75
			v.z *= 0.75
		sp["vel"] = v
		var s := clampf(float(sp["life"]) / float(sp["max_life"]), 0.1, 1.0)
		node.scale = Vector3.ONE * s


func _update_texts(delta: float) -> void:
	for i in range(texts.size() - 1, -1, -1):
		var tx: Dictionary = texts[i]
		tx["life"] = float(tx["life"]) - delta
		var node: Label3D = tx["node"]
		if float(tx["life"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			texts.remove_at(i)
			continue
		node.position.y += float(tx["vy"]) * delta
		tx["vy"] = float(tx["vy"]) * pow(0.18, delta)
		var prog := 1.0 - (float(tx["life"]) / float(tx["max_life"]))
		var pop := 1.0 + sin(minf(1.0, prog * 3.5) * PI) * 0.25
		node.scale = Vector3.ONE * pop
		node.modulate.a = clampf(1.0 - maxf(0.0, (prog - 0.55) / 0.45), 0.0, 1.0)
