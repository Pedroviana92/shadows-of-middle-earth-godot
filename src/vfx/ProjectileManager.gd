extends Node2D
## High-Visibility Physical Projectile Manager for both Player & Enemy Projectiles!
## Renders crisp feathered Arrows, Magic Orbs, Spinning Knives, Boomerang Axes, Wind Crescents,
## Starlight Spears, and high-contrast Enemy / Mordor Bullet-Hell Orbs with motion trails!

var projectiles: Array[Dictionary] = []
var vfx_layer: Node = null
var hero_ref: Node2D = null
var arena_bounds: Rect2 = Rect2(-1600, -1080, 3200, 2160)
var wall_rects: Array[Rect2] = []
var enemies_provider: Callable # returns Array of active enemy/dummy nodes
var allies_provider: Callable  # returns Array of protected Hobbit allies


func _ready() -> void:
	z_index = 36


func clear_all() -> void:
	projectiles.clear()
	queue_redraw()


func spawn_projectile(cfg: Dictionary) -> void:
	var team_val: String = "enemy" if bool(cfg.get("from_enemy", false)) else String(cfg.get("team", "player"))
	var ang_val: float = float(cfg.get("angle", 0.0))
	var spd_val: float = float(cfg.get("speed", 680.0))
	if cfg.has("vel") and cfg["vel"] is Vector2:
		var vv: Vector2 = cfg["vel"]
		ang_val = vv.angle()
		spd_val = vv.length()
	var shape_val: String = String(cfg.get("shape", cfg.get("kind", "arrow")))
	var p := {
		"team": team_val, # "player" | "enemy"
		"pos": cfg.get("pos", Vector2.ZERO) as Vector2,
		"prev_pos": cfg.get("pos", Vector2.ZERO) as Vector2,
		"angle": ang_val,
		"speed": spd_val,
		"damage": float(cfg.get("damage", 20.0)),
		"color": cfg.get("color", Color("#86efac")) as Color,
		"accent": cfg.get("accent", Color.WHITE) as Color,
		"shape": shape_val, # arrow | orb | knife | crescent | spear | axe | enemy_orb | enemy_arrow
		"radius": float(cfg.get("radius", 10.0)),
		"pierce": int(cfg.get("pierce", 1)),
		"life": float(cfg.get("life", 1.1)),
		"max_life": float(cfg.get("life", 1.1)),
		"homing": bool(cfg.get("homing", false)),
		"boomerang": bool(cfg.get("boomerang", false)),
		"returning": false,
		"explosive_radius": float(cfg.get("explosive_radius", 0.0)),
		"source": String(cfg.get("source", "attack")),
		"hitstun": float(cfg.get("hitstun", 0.16)),
		"hitstop": float(cfg.get("hitstop", 0.026)),
		"knockback": float(cfg.get("knockback", 155.0)),
		"poise_dmg": float(cfg.get("poise_dmg", 24.0)),
		"shake": float(cfg.get("shake", 2.8)),
		"chill": float(cfg.get("chill", 0.0)),
		"burn_dps": float(cfg.get("burn_dps", 0.0)),
		"force_crit": bool(cfg.get("force_crit", false)),
		"hit_ids": {},
		"spin": 0.0,
		"trail": PackedVector2Array([cfg.get("pos", Vector2.ZERO) as Vector2]),
	}
	projectiles.append(p)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if projectiles.is_empty():
		return

	var enemies: Array = enemies_provider.call() if enemies_provider.is_valid() else []
	var allies: Array = allies_provider.call() if allies_provider.is_valid() else []

	for i in range(projectiles.size() - 1, -1, -1):
		var pr := projectiles[i]
		pr["life"] -= delta
		if pr["life"] <= 0.0:
			projectiles.remove_at(i)
			continue

		pr["prev_pos"] = pr["pos"]
		pr["spin"] += delta * 18.0

		# Boomerang return logic (Gimli Throwing Axe & Heavy Boomerang moveset!)
		if pr["boomerang"] and not pr["returning"] and pr["life"] < pr["max_life"] * 0.52:
			pr["returning"] = true
			pr["hit_ids"] = {}

		if pr["returning"] and hero_ref != null and is_instance_valid(hero_ref):
			var to_hero := hero_ref.global_position - (pr["pos"] as Vector2)
			pr["angle"] = to_hero.angle()
			if to_hero.length() < 30.0:
				projectiles.remove_at(i)
				continue
		elif pr["homing"] and pr["team"] == "player":
			var nearest := _find_nearest_enemy(pr["pos"], enemies, 380.0)
			if nearest != null:
				var desired := (nearest.global_position - (pr["pos"] as Vector2)).angle()
				pr["angle"] = lerp_angle(float(pr["angle"]), desired, clampf(delta * 7.5, 0.0, 1.0))

		var vel := Vector2.from_angle(float(pr["angle"])) * float(pr["speed"])
		var next_pos: Vector2 = (pr["pos"] as Vector2) + vel * delta
		pr["pos"] = next_pos

		# Append crisp motion trail points (max 7 points)
		var tr: PackedVector2Array = pr["trail"]
		tr.append(next_pos)
		if tr.size() > 7:
			tr.remove_at(0)
		pr["trail"] = tr

		# Wall / Arena bounds collision
		var hit_wall := not arena_bounds.has_point(next_pos)
		if not hit_wall:
			for wr in wall_rects:
				if wr.has_point(next_pos):
					hit_wall = true
					break
		if hit_wall:
			if float(pr["explosive_radius"]) > 0.0:
				_trigger_explosion(pr, enemies)
			elif vfx_layer != null:
				vfx_layer.spawn_burst(next_pos, pr["color"], 5, 110.0, 3.0, 0.22)
			projectiles.remove_at(i)
			continue

		# Entity Collisions
		if pr["team"] == "player":
			var consumed := false
			for en in enemies:
				if not is_instance_valid(en):
					continue
				if en.get("dead") == true:
					continue
				var eid: int = en.get_instance_id()
				if pr["hit_ids"].has(eid):
					continue
				var e_rad := float(en.get("hit_radius")) if en.get("hit_radius") != null else 28.0
				if (next_pos - en.global_position).length() <= float(pr["radius"]) + e_rad:
					pr["hit_ids"][eid] = true
					_hit_target_with_projectile(en, pr)
					if float(pr["explosive_radius"]) > 0.0:
						_trigger_explosion(pr, enemies)
						consumed = true
						break
					pr["pierce"] = int(pr["pierce"]) - 1
					if int(pr["pierce"]) <= 0:
						consumed = true
						break
			if consumed:
				projectiles.remove_at(i)
		else:
			# Enemy Projectile -> Check Hero & Protected Hobbit Allies!
			var consumed := false
			if hero_ref != null and is_instance_valid(hero_ref) and hero_ref.has_method("take_damage"):
				if (next_pos - hero_ref.global_position).length() <= float(pr["radius"]) + 20.0:
					hero_ref.take_damage(float(pr["damage"]), pr["pos"])
					consumed = true
			if not consumed:
				for ally in allies:
					if not is_instance_valid(ally) or ally.get("dead") == true:
						continue
					if (next_pos - ally.global_position).length() <= float(pr["radius"]) + 18.0:
						if ally.has_method("take_damage"):
							ally.take_damage(float(pr["damage"]))
						consumed = true
						break
			if consumed:
				if vfx_layer != null:
					vfx_layer.spawn_burst(next_pos, pr["color"], 7, 130.0, 3.4, 0.24)
				projectiles.remove_at(i)

	queue_redraw()


func _find_nearest_enemy(origin: Vector2, enemies: Array, max_d: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_d
	for en in enemies:
		if not is_instance_valid(en) or en.get("dead") == true:
			continue
		var d := origin.distance_to(en.global_position)
		if d < best_d:
			best_d = d
			best = en
	return best


func _hit_target_with_projectile(target: Node, pr: Dictionary) -> void:
	var dir_v := Vector2.from_angle(float(pr["angle"]))
	var is_heavy: bool = String(pr["source"]) in ["charged", "special"] or bool(pr["force_crit"])
	GameEvents.hitstop_requested.emit(float(pr.get("hitstop", 0.026)), float(pr.get("shake", 2.8)), is_heavy)
	if vfx_layer != null:
		vfx_layer.spawn_burst(pr["pos"], pr["color"], 8, 175.0, 3.6, 0.24)
	if target.has_method("receive_combat_hit"):
		target.receive_combat_hit({
			"damage": float(pr["damage"]),
			"color": pr["color"],
			"source": pr["source"],
			"knockback": float(pr.get("knockback", 155.0)),
			"hitstun": float(pr.get("hitstun", 0.16)),
			"hitstop": float(pr.get("hitstop", 0.026)),
			"poise_dmg": float(pr.get("poise_dmg", 24.0)),
			"dir": dir_v,
			"chill": float(pr["chill"]),
			"burn_dps": float(pr["burn_dps"]),
			"force_crit": bool(pr["force_crit"]),
		})
	elif target.has_method("take_hit"):
		target.take_hit(float(pr["damage"]), bool(pr["force_crit"]), pr["color"], pr["source"], dir_v.x)


func _trigger_explosion(pr: Dictionary, enemies: Array) -> void:
	var rad := float(pr["explosive_radius"])
	var pos: Vector2 = pr["pos"]
	AudioManager.play_sfx("slam", 0.08, -6.0)
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(pos, rad, pr["color"], 0.36, 7.0)
		vfx_layer.spawn_burst(pos, pr["color"], 18, 220.0, 4.4, 0.4)
	for en in enemies:
		if not is_instance_valid(en) or en.get("dead") == true:
			continue
		if pos.distance_to(en.global_position) <= rad + 28.0:
			_hit_target_with_projectile(en, pr)


func _draw() -> void:
	for pr in projectiles:
		var pos: Vector2 = pr["pos"] + Vector2(0, -24)
		var ang: float = float(pr["angle"])
		var col: Color = pr["color"]
		var acc: Color = pr["accent"]
		var shape: String = pr["shape"]
		var tr: PackedVector2Array = pr["trail"]

		# Glowing Motion Trail behind projectile
		if tr.size() >= 2:
			var shifted := PackedVector2Array()
			for pt in tr:
				shifted.append(pt + Vector2(0, -24))
			draw_polyline(shifted, Color(col.r, col.g, col.b, 0.42), maxf(3.0, float(pr["radius"]) * 0.65), true)

		draw_set_transform(pos, ang, Vector2.ONE)

		if shape == "arrow" or shape == "enemy_arrow":
			# Crisp high-contrast feathered arrow!
			draw_line(Vector2(-22, 0), Vector2(18, 0), Color("#09090d"), 6.5, true)
			draw_line(Vector2(-20, 0), Vector2(16, 0), col, 3.6, true)
			# Bright glowing arrowhead triangle
			var head := PackedVector2Array([Vector2(24, 0), Vector2(11, -6.5), Vector2(13, 0), Vector2(11, 6.5)])
			draw_colored_polygon(head, acc)
			draw_polyline(head, Color("#09090d"), 1.5, true)
			# Crisp white/gold fletching feathers at tail
			draw_line(Vector2(-19, 0), Vector2(-25, -5.5), acc, 2.2, true)
			draw_line(Vector2(-19, 0), Vector2(-25, 5.5), acc, 2.2, true)
		elif shape == "crescent":
			draw_arc(Vector2(-8, 0), 22.0, -1.05, 1.05, 16, col, 8.0, true)
			draw_arc(Vector2(-8, 0), 22.0, -0.85, 0.85, 14, acc, 3.2, true)
		elif shape == "spear":
			draw_line(Vector2(-28, 0), Vector2(22, 0), Color("#09090d"), 7.0, true)
			draw_line(Vector2(-26, 0), Vector2(20, 0), col, 4.0, true)
			var tip := PackedVector2Array([Vector2(30, 0), Vector2(14, -7), Vector2(14, 7)])
			draw_colored_polygon(tip, acc)
		elif shape == "knife" or shape == "axe":
			draw_set_transform(pos, float(pr["spin"]), Vector2.ONE)
			if shape == "axe":
				draw_line(Vector2(-16, 0), Vector2(16, 0), Color("#9a673e"), 4.2, true)
				draw_arc(Vector2(0, 0), 16.0, -0.8, 0.8, 12, col, 7.5, true)
				draw_arc(Vector2(0, 0), 16.0, PI - 0.8, PI + 0.8, 12, col, 7.5, true)
			else:
				var blade := PackedVector2Array([Vector2(14, 0), Vector2(-4, -5), Vector2(-12, 0), Vector2(-4, 5)])
				draw_colored_polygon(blade, acc)
				draw_polyline(blade, col, 2.0, true)
		elif shape == "enemy_orb":
			# High-contrast Mordor / Sorcerer Bullet-Hell Orb!
			var r: float = float(pr["radius"])
			draw_circle(Vector2.ZERO, r * 1.45, Color(col.r, col.g, col.b, 0.35))
			draw_circle(Vector2.ZERO, r, col)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, Color("#09090d"), 2.0, true)
			draw_circle(Vector2.ZERO, r * 0.48, Color("#fffbeb"))
		else:
			# Player Magic Orb (Ember Bolt / Starlight Orb / Homing Shard)
			var r: float = float(pr["radius"])
			draw_circle(Vector2.ZERO, r * 1.7, Color(col.r, col.g, col.b, 0.32))
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2.ZERO, r * 0.52, acc)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
