extends Node2D
## High-Craft World-Space Special VFX & Dynamic Spell Light Layer.
## Renders GrandSlashes, Super-Bow Beams, Magic RuneDomes, Tectonic Fissures,
## SkyStrikes, Shockwaves, Floating Numbers, and real-time PointLight2D spell flashes!

var grand_slashes: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var rune_domes: Array[Dictionary] = []
var fissures: Array[Dictionary] = []
var sky_strikes: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var _light_tex: Texture2D = null


func _ready() -> void:
	z_index = 40
	if ResourceLoader.exists("res://assets/sprites/vfx/light_radial.png"):
		_light_tex = load("res://assets/sprites/vfx/light_radial.png")


func _process(delta: float) -> void:
	var dirty := false
	for list in [grand_slashes, beams, rune_domes, fissures, sky_strikes, shockwaves]:
		for i in range(list.size() - 1, -1, -1):
			list[i]["life"] -= delta
			if list == rune_domes:
				list[i]["rot"] += delta * 2.0
			if list[i]["life"] <= 0.0:
				list.remove_at(i)
			dirty = true

	for i in range(sparks.size() - 1, -1, -1):
		var sp := sparks[i]
		sp["life"] -= delta
		if sp["life"] <= 0.0:
			sparks.remove_at(i)
		else:
			sp["pos"] += sp["vel"] * delta
			sp["vel"] *= pow(0.08, delta)
		dirty = true

	for i in range(floating_texts.size() - 1, -1, -1):
		var ft := floating_texts[i]
		ft["life"] -= delta
		if ft["life"] <= 0.0:
			floating_texts.remove_at(i)
		else:
			ft["pos"].y += ft["vy"] * delta
			ft["vy"] *= pow(0.2, delta)
		dirty = true

	if dirty:
		queue_redraw()


func spawn_spell_light(pos: Vector2, color: Color, energy: float = 2.4, scale_val: float = 2.6, duration: float = 0.42) -> void:
	if _light_tex == null:
		return
	var light := PointLight2D.new()
	light.texture = _light_tex
	light.color = color
	light.energy = energy
	light.texture_scale = scale_val
	light.position = pos
	add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "energy", 0.0, duration).set_ease(Tween.EASE_OUT)
	tw.tween_callback(light.queue_free)


func spawn_grand_slash(pos: Vector2, angle: float, radius: float, spread: float, color: Color, accent: Color, duration: float = 0.38, spin_dir: float = 1.0) -> void:
	grand_slashes.append({
		"pos": pos, "angle": angle, "radius": radius, "spread": spread,
		"color": color, "accent": accent, "life": duration, "max_life": duration, "spin_dir": spin_dir,
	})
	spawn_spell_light(pos, color, 2.2, radius / 95.0, duration)
	queue_redraw()


func spawn_beam(pos: Vector2, angle: float, length: float, width: float, color: Color, accent: Color, duration: float = 0.48) -> void:
	beams.append({
		"pos": pos, "angle": angle, "length": length, "width": width,
		"color": color, "accent": accent, "life": duration, "max_life": duration,
	})
	spawn_spell_light(pos + Vector2.from_angle(angle) * 140.0, color, 3.0, 3.2, duration)
	queue_redraw()


func spawn_rune_dome(pos: Vector2, max_radius: float, color: Color, accent: Color, pillars: int = 6, duration: float = 0.68) -> void:
	rune_domes.append({
		"pos": pos, "max_radius": max_radius, "color": color, "accent": accent,
		"pillars": pillars, "rot": randf() * TAU, "life": duration, "max_life": duration,
	})
	spawn_spell_light(pos, color, 3.2, max_radius / 75.0, duration)
	queue_redraw()


func spawn_fissure(pos: Vector2, angle: float, length: float, color: Color, accent: Color, duration: float = 0.68) -> void:
	var pts := PackedVector2Array([pos])
	var perp := Vector2(-sin(angle), cos(angle))
	for i in range(1, 7):
		var t := float(i) / 6.0
		var jit := 0.0 if i == 6 else randf_range(-16.0, 16.0)
		pts.append(pos + Vector2.from_angle(angle) * length * t + perp * jit)
	fissures.append({"pts": pts, "color": color, "accent": accent, "life": duration, "max_life": duration})
	queue_redraw()


func spawn_sky_strike(pos: Vector2, radius: float, color: Color, accent: Color, duration: float = 0.46) -> void:
	sky_strikes.append({"pos": pos, "radius": radius, "color": color, "accent": accent, "life": duration, "max_life": duration})
	spawn_spell_light(pos, color, 2.0, 1.8, duration)
	queue_redraw()


func spawn_shockwave(pos: Vector2, max_radius: float, color: Color, duration: float = 0.4, line_width: float = 7.0) -> void:
	shockwaves.append({"pos": pos, "max_radius": max_radius, "color": color, "life": duration, "max_life": duration, "line_width": line_width})
	queue_redraw()


func spawn_ring(pos: Vector2, max_radius: float, color: Color, line_width: float = 5.0, duration: float = 0.4) -> void:
	spawn_shockwave(pos, max_radius, color, duration, line_width)


func spawn_slash_arc(pos: Vector2, angle: float, radius: float, spread: float, color: Color) -> void:
	spawn_grand_slash(pos, angle, radius, spread, color, Color.WHITE, 0.28, 1.0)


func spawn_damage_number(pos: Vector2, amount: int, is_crit: bool, color: Color) -> void:
	var txt := ("%d!" % amount) if is_crit else str(amount)
	spawn_text(pos, txt, color, 20 if is_crit else 15, is_crit)


func spawn_burst(pos: Vector2, color: Color, count: int = 16, speed: float = 220.0, size: float = 4.5, life: float = 0.42) -> void:
	for i in range(count):
		var ang := randf() * TAU
		var spd := speed * randf_range(0.35, 1.1)
		sparks.append({
			"pos": pos, "vel": Vector2.from_angle(ang) * spd,
			"color": color, "size": size * randf_range(0.6, 1.3),
			"life": life * randf_range(0.65, 1.15), "max_life": life,
		})
	queue_redraw()


func spawn_text(pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 18, big: bool = false) -> void:
	floating_texts.append({
		"pos": pos + Vector2(randf_range(-12.0, 12.0), -14.0),
		"vy": -68.0 if big else -48.0,
		"text": text, "color": color,
		"font_size": font_size + (5 if big else 0),
		"life": 1.0 if big else 0.75, "max_life": 1.0 if big else 0.75,
	})
	queue_redraw()


func _draw() -> void:
	# 1. Tectonic Fissures
	for f in fissures:
		var a := clampf(f["life"] / f["max_life"], 0.0, 1.0)
		var pts: PackedVector2Array = f["pts"]
		draw_polyline(pts, Color(0.04, 0.04, 0.06, a * 0.85), 11.0 * a + 3.0, true)
		var c: Color = f["color"]
		draw_polyline(pts, Color(c.r, c.g, c.b, a * 0.95), 6.0 * a + 1.5, true)
		var ac: Color = f["accent"]
		draw_polyline(pts, Color(ac.r, ac.g, ac.b, a), maxf(1.5, 2.5 * a), true)

	# 2. Shockwaves (isometric ellipse)
	for sw in shockwaves:
		var a := clampf(sw["life"] / sw["max_life"], 0.0, 1.0)
		var prog := 1.0 - a
		var rad: float = sw["max_radius"] * (0.16 + 0.84 * (1.0 - pow(1.0 - prog, 2.0)))
		var c: Color = sw["color"]
		draw_set_transform(sw["pos"], 0.0, Vector2(1.0, 0.65))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 48, Color(c.r, c.g, c.b, a), maxf(1.5, sw["line_width"] * a), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. Magic Rune Domes + Vertical Light Pillars
	for d in rune_domes:
		var a := clampf(d["life"] / d["max_life"], 0.0, 1.0)
		var prog := 1.0 - a
		var cur_r: float = maxf(16.0, d["max_radius"] * (0.2 + 0.8 * (1.0 - pow(1.0 - minf(1.0, prog * 1.45), 3.0))))
		var c: Color = d["color"]
		var ac: Color = d["accent"]
		draw_set_transform(d["pos"], 0.0, Vector2(1.0, 0.66))
		draw_circle(Vector2.ZERO, cur_r, Color(c.r, c.g, c.b, a * 0.22))
		draw_arc(Vector2.ZERO, cur_r, 0.0, TAU, 56, Color(c.r, c.g, c.b, a * 0.92), maxf(2.5, 6.5 * a), true)
		draw_arc(Vector2.ZERO, cur_r * 0.74, 0.0, TAU, 48, Color(ac.r, ac.g, ac.b, a * 0.8), maxf(1.5, 3.0 * a), true)
		var p_cnt: int = maxi(4, int(d["pillars"]))
		var poly := PackedVector2Array()
		for i in range(p_cnt + 1):
			var ang: float = d["rot"] + (float(i) / float(p_cnt)) * TAU
			poly.append(Vector2.from_angle(ang) * cur_r * 0.92)
		draw_polyline(poly, Color(ac.r, ac.g, ac.b, a * 0.85), maxf(1.5, 3.0 * a), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Vertical pillars of light
		var p_h := 165.0 * a
		for i in range(p_cnt):
			var ang: float = d["rot"] * 0.6 + (float(i) / float(p_cnt)) * TAU
			var px: float = d["pos"].x + cos(ang) * cur_r * 0.85
			var py: float = d["pos"].y + sin(ang) * cur_r * 0.56
			draw_rect(Rect2(px - 7.0 * a, py - p_h, 14.0 * a, p_h), Color(c.r, c.g, c.b, a * 0.52))
			draw_rect(Rect2(px - 2.5 * a, py - p_h * 1.12, 5.0 * a, p_h * 1.12), Color(ac.r, ac.g, ac.b, a * 0.88))

	# 4. Grand Sweeping Sword Ribbons
	for s in grand_slashes:
		var a := clampf(s["life"] / s["max_life"], 0.0, 1.0)
		var prog := 1.0 - a
		var r_out: float = s["radius"] * (0.78 + 0.28 * minf(1.0, prog * 2.2))
		var shift: float = prog * 0.9 * s["spin_dir"]
		var a0: float = s["angle"] - s["spread"] * 0.5 + shift
		var a1: float = s["angle"] + s["spread"] * 0.5 + shift
		var c: Color = s["color"]
		var ac: Color = s["accent"]
		draw_set_transform(s["pos"] + Vector2(0, -16), 0.0, Vector2(1.0, 0.72))
		draw_arc(Vector2.ZERO, r_out * 0.86, a0, a1, 44, Color(c.r, c.g, c.b, a * 0.42), r_out * 0.28 * a, true)
		draw_arc(Vector2.ZERO, r_out, a0, a1, 48, Color(c.r, c.g, c.b, a * 0.95), maxf(4.0, 15.0 * a), true)
		draw_arc(Vector2.ZERO, r_out - 5.0, a0 + 0.1, a1 - 0.1, 44, Color(ac.r, ac.g, ac.b, a), maxf(2.0, 6.0 * a), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Super-Bow Piercing Beams
	for b in beams:
		var a := clampf(b["life"] / b["max_life"], 0.0, 1.0)
		var prog := 1.0 - a
		var w: float = b["width"] * (0.45 + 0.85 * sin(minf(1.0, a * 1.4) * PI * 0.5))
		var c: Color = b["color"]
		var ac: Color = b["accent"]
		draw_set_transform(b["pos"] + Vector2(0, -22), b["angle"], Vector2.ONE)
		draw_line(Vector2(14, 0), Vector2(b["length"], 0), Color(c.r, c.g, c.b, a * 0.35), w * 1.9, true)
		draw_line(Vector2(14, 0), Vector2(b["length"], 0), Color(c.r, c.g, c.b, a * 0.92), w, true)
		draw_line(Vector2(12, 0), Vector2(b["length"], 0), Color(ac.r, ac.g, ac.b, minf(1.0, a * 1.2)), maxf(3.0, w * 0.42), true)
		# Sonic shock rings along beam
		var d_step := 145.0
		var d_cur := 85.0
		var b_len: float = float(b["length"])
		while d_cur < b_len:
			var rh: float = (w * 0.72 + prog * 28.0) * (1.0 - d_cur / (b_len * 1.6))
			draw_set_transform(b["pos"] + Vector2(0, -22) + Vector2.from_angle(b["angle"]) * (d_cur + prog * 45.0), b["angle"], Vector2(0.32, 1.0))
			draw_arc(Vector2.ZERO, maxf(8.0, rh), 0.0, TAU, 24, Color(ac.r, ac.g, ac.b, a * 0.85), maxf(1.5, 3.5 * a), true)
			d_cur += d_step
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Sky Strikes
	for sk in sky_strikes:
		var a := clampf(sk["life"] / sk["max_life"], 0.0, 1.0)
		var bw: float = maxf(4.0, sk["radius"] * 0.38 * a)
		var c: Color = sk["color"]
		var ac: Color = sk["accent"]
		draw_rect(Rect2(sk["pos"].x - bw, sk["pos"].y - 290.0, bw * 2.0, 290.0), Color(c.r, c.g, c.b, a * 0.55))
		draw_rect(Rect2(sk["pos"].x - bw * 0.35, sk["pos"].y - 290.0, bw * 0.7, 290.0), Color(ac.r, ac.g, ac.b, a * 0.95))

	# 7. Sparks
	for sp in sparks:
		var a := clampf(sp["life"] / sp["max_life"], 0.0, 1.0)
		var c: Color = sp["color"]
		draw_circle(sp["pos"], sp["size"] * a, Color(c.r, c.g, c.b, a))

	# 8. Floating Combat Numbers & Battle Shouts
	var font := ThemeDB.fallback_font
	if font != null:
		for ft in floating_texts:
			var a := clampf(ft["life"] / ft["max_life"], 0.0, 1.0)
			var c: Color = ft["color"]
			var fsize: int = int(ft["font_size"])
			var text_str: String = ft["text"]
			var t_size := font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			var draw_pos: Vector2 = ft["pos"] - Vector2(t_size.x * 0.5, 0.0)
			draw_string_outline(font, draw_pos, text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, Color(0.03, 0.03, 0.06, a * 0.92))
			draw_string(font, draw_pos, text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(c.r, c.g, c.b, a))
