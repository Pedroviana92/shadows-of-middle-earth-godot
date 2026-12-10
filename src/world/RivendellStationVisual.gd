extends Node2D
## Sculpted Architectural Visuals for all 6 Interactive Rivendell Courtyard Shrines!
## Draws rich multi-layered Elven stonework, weapons racks, Council banners, Mirror pedestal,
## levitating One Ring plinth, Red Book lectern, and the Grand Northern Embark Portal.

const LPC := preload("res://src/world/LPCSpriteHelper.gd")

var station_id: String = "heroes"
var accent_color: Color = Color("#fde047")
var anim_t: float = 0.0


func setup(p_id: String, p_color: Color) -> void:
	station_id = p_id
	accent_color = p_color
	# Attach authentic pixel-art LPC architectural backdrops behind shrine details!
	if station_id == "embark":
		var arch := LPC.make_pixel_sprite("castlewalls.png", Rect2(16, 352, 96, 128), Vector2(1.75, 1.35), Color("#cfe0d8"))
		arch.position = Vector2(0, -64)
		arch.z_index = -1
		add_child(arch)
	elif station_id == "weapons":
		var tbl := LPC.make_pixel_sprite("vendors_table.png", Rect2(0, 0, 96, 96), Vector2(1.25, 0.92), Color("#d8c2a6"))
		tbl.position = Vector2(0, -18)
		tbl.z_index = -1
		add_child(tbl)
	elif station_id == "heroes":
		for sx in [-48.0, 48.0]:
			var pil := LPC.make_pixel_sprite("castlewalls.png", Rect2(0, 16, 32, 160), Vector2(1.1, 0.65), Color("#c6dad2"))
			pil.position = Vector2(sx, -42)
			pil.z_index = -1
			add_child(pil)
	queue_redraw()


func _process(delta: float) -> void:
	anim_t += delta
	queue_redraw()


func _draw() -> void:
	# Shared dark carved Elven base plinth shadow
	draw_set_transform(Vector2(0, 12), 0.0, Vector2(1.0, 0.56))
	draw_circle(Vector2.ZERO, 44.0, Color(0.02, 0.03, 0.05, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if station_id == "heroes":
		_draw_council_pavilion()
	elif station_id == "weapons":
		_draw_armory_rack()
	elif station_id == "mirror":
		_draw_mirror_pedestal()
	elif station_id == "one_ring":
		_draw_one_ring_plinth()
	elif station_id == "codex":
		_draw_elrond_lectern()
	elif station_id == "achievements":
		_draw_completion_runestones()
	elif station_id == "embark":
		_draw_northern_gates()


func _draw_council_pavilion() -> void:
	# Carved marble Fellowship Council dais + Elven golden star-banners + hovering crossed swords
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.58))
	draw_circle(Vector2.ZERO, 42.0, Color("#2c384b"))
	draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 32, Color("#d4af37"), 3.2, true)
	draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 28, Color("#fde047", 0.55), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Flanking Elven marble columns with green-and-gold Fellowship banners
	for sx in [-34.0, 34.0]:
		draw_rect(Rect2(sx - 6, -54, 12, 58), Color("#cbd5e1"))
		draw_rect(Rect2(sx - 6, -54, 12, 58), Color("#09090d"), false, 2.0)
		draw_rect(Rect2(sx - 9, -58, 18, 7), Color("#e2e8f0"))
		# Banner cloth
		var sway := sin(anim_t * 2.5 + sx) * 2.5
		var b_poly := PackedVector2Array([
			Vector2(sx - 7, -48), Vector2(sx + 7, -48),
			Vector2(sx + 7 + sway, -12), Vector2(sx + sway, -4), Vector2(sx - 7 + sway, -12)
		])
		draw_colored_polygon(b_poly, Color("#1f4d3a"))
		draw_polyline(b_poly, Color("#fde047"), 1.6, true)

	# Floating golden crossed longswords crest above council dais
	var bob := sin(anim_t * 3.0) * 4.5
	var c := Vector2(0, -34 + bob)
	draw_line(c + Vector2(-18, 16), c + Vector2(18, -18), Color("#f8fafc"), 4.2, true)
	draw_line(c + Vector2(18, 16), c + Vector2(-18, -18), Color("#f8fafc"), 4.2, true)
	draw_line(c + Vector2(-16, 6), c + Vector2(-4, 16), Color("#fde047"), 3.5, true)
	draw_line(c + Vector2(16, 6), c + Vector2(4, 16), Color("#fde047"), 3.5, true)
	draw_circle(c, 5.5, Color("#fde047"))


func _draw_armory_rack() -> void:
	# Heavy Rivendell oak-and-iron weapon rack holding gleaming Sword, Elven Bow, Battle-Axe & Shield!
	draw_rect(Rect2(-42, -52, 84, 54), Color("#261c16", 0.92))
	draw_rect(Rect2(-42, -52, 84, 54), Color("#c9a14a"), false, 2.6)
	# Vertical frame posts & top beam
	draw_rect(Rect2(-46, -58, 10, 64), Color("#5c3d28"))
	draw_rect(Rect2(36, -58, 10, 64), Color("#5c3d28"))
	draw_rect(Rect2(-48, -60, 96, 10), Color("#785035"))
	draw_rect(Rect2(-48, -60, 96, 10), Color("#09090d"), false, 2.0)

	# 1. Gleaming Longsword on left
	draw_line(Vector2(-26, -46), Vector2(-26, -6), Color("#e2e8f0"), 4.5, true)
	draw_line(Vector2(-33, -15), Vector2(-19, -15), Color("#fde047"), 3.5, true)
	# 2. Curved Golden Bow center-left
	draw_arc(Vector2(-6, -28), 20.0, -PI * 0.42, PI * 0.42, 16, Color("#e2b45a"), 3.5, true)
	draw_line(Vector2(-1, -46), Vector2(-1, -10), Color("#f8fafc", 0.75), 1.4, true)
	# 3. Gondorian Round Shield center-right
	draw_circle(Vector2(14, -26), 13.0, Color("#334155"))
	draw_arc(Vector2(14, -26), 13.0, 0.0, TAU, 20, Color("#fde047"), 2.4, true)
	draw_circle(Vector2(14, -26), 4.0, Color("#e2e8f0"))
	# 4. Dwarven Battle-Axe on right
	draw_line(Vector2(30, -48), Vector2(30, -4), Color("#9a673e"), 3.6, true)
	draw_arc(Vector2(30, -38), 11.0, -0.7, 0.7, 12, Color("#cbd5e1"), 5.0, true)
	draw_arc(Vector2(30, -38), 11.0, PI - 0.7, PI + 0.7, 12, Color("#cbd5e1"), 5.0, true)


func _draw_mirror_pedestal() -> void:
	# Carved silver-ivory stone fountain basin rim around the Mirror of Galadriel water shader!
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.64))
	draw_circle(Vector2.ZERO, 60.0, Color("#334155"))
	draw_arc(Vector2.ZERO, 60.0, 0.0, TAU, 40, Color("#bae6fd"), 4.5, true)
	draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 36, Color("#fde047", 0.8), 2.2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Floating starlight prism motes rising from the Mirror
	for i in range(4):
		var a := anim_t * 1.4 + float(i) * TAU * 0.25
		var p := Vector2(cos(a) * 34.0, sin(a) * 18.0 - 24.0 - fmod(anim_t * 18.0 + float(i) * 9.0, 26.0))
		draw_circle(p, 3.2, Color("#7dd3fc", 0.9))
		draw_circle(p, 1.6, Color.WHITE)


func _draw_one_ring_plinth() -> void:
	# Dark obsidian-gold marble pedestal with spinning levitating Golden One Ring!
	var plinth := PackedVector2Array([
		Vector2(-24, 12), Vector2(24, 12), Vector2(18, -26), Vector2(-18, -26)
	])
	draw_colored_polygon(plinth, Color("#1e202d"))
	draw_polyline(plinth, Color("#d4af37"), 2.4, true)
	draw_rect(Rect2(-22, -32, 44, 8), Color("#2c2f42"))
	draw_rect(Rect2(-22, -32, 44, 8), Color("#fbbf24"), false, 2.0)

	# Levitating spinning One Ring
	var bob := sin(anim_t * 3.2) * 5.5
	var center := Vector2(0, -52 + bob)
	var spin_w := maxf(0.28, absf(cos(anim_t * 2.1)))
	draw_circle(center, 22.0, Color("#f59e0b", 0.2))
	draw_set_transform(center, -0.22, Vector2(spin_w, 1.0))
	draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 28, Color("#fbbf24"), 5.5, true)
	draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 28, Color("#fff3b0"), 2.0, true)
	draw_arc(Vector2.ZERO, 15.0, anim_t * 2.0, anim_t * 2.0 + 1.4, 12, Color("#ff491c"), 2.2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_elrond_lectern() -> void:
	# Carved golden Elven lectern holding the open Red Book of Westmarch!
	draw_rect(Rect2(-12, -32, 24, 38), Color("#4c3726"))
	draw_rect(Rect2(-12, -32, 24, 38), Color("#d4af37"), false, 2.0)
	draw_rect(Rect2(-22, 2, 44, 9), Color("#36261a"))

	# Open Red Book cover + luminous ivory parchment pages
	var bob := sin(anim_t * 2.4) * 2.0
	var cy := -38.0 + bob
	draw_rect(Rect2(-28, cy - 14, 56, 26), Color("#881337"))
	draw_rect(Rect2(-28, cy - 14, 56, 26), Color("#fde047"), false, 2.2)
	draw_rect(Rect2(-24, cy - 11, 22, 20), Color("#fef3c7"))
	draw_rect(Rect2(2, cy - 11, 22, 20), Color("#fef3c7"))
	# Script lines
	for row in range(3):
		draw_line(Vector2(-20, cy - 6 + row * 5), Vector2(-6, cy - 6 + row * 5), Color("#92400e", 0.7), 1.4)
		draw_line(Vector2(6, cy - 6 + row * 5), Vector2(20, cy - 6 + row * 5), Color("#92400e", 0.7), 1.4)


func _draw_northern_gates() -> void:
	# Towering Elven stone archway pillars + swirling golden-emerald Embark Portal!
	for sx in [-56.0, 56.0]:
		draw_rect(Rect2(sx - 12, -88, 24, 96), Color("#3b4a5e"))
		draw_rect(Rect2(sx - 12, -88, 24, 96), Color("#d4af37"), false, 2.4)
		draw_rect(Rect2(sx - 16, -94, 32, 10), Color("#64748b"))

	# Grand Elven stone arch connecting the two pillars
	draw_arc(Vector2(0, -68), 56.0, PI, TAU, 32, Color("#64748b"), 14.0, true)
	draw_arc(Vector2(0, -68), 56.0, PI, TAU, 32, Color("#fde047"), 2.8, true)

	# Swirling glowing Embark Portal Vortex
	var portal_c := Vector2(0, -40)
	draw_circle(portal_c, 40.0, Color("#f97316", 0.24))
	draw_circle(portal_c, 28.0, Color("#fde047", 0.36))
	for i in range(3):
		var a := anim_t * 2.6 + float(i) * TAU / 3.0
		draw_arc(portal_c, 34.0 - float(i) * 7.0, a, a + 2.1, 20, Color("#fde047") if i % 2 == 0 else Color("#86efac"), 3.2, true)
	draw_circle(portal_c, 9.0 + sin(anim_t * 5.0) * 2.0, Color("#fffbeb", 0.85))


func _draw_completion_runestones() -> void:
	# Carved Elvish Sanctuary Dais + 3 Standing Glowing Runestone Monoliths!
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.58))
	draw_circle(Vector2.ZERO, 48.0, Color("#241f35"))
	draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 36, Color("#c084fc"), 3.0, true)
	draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 32, Color("#fde047", 0.55), 1.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var stones: Array[Array] = [
		[-28.0, -48.0, 18.0, 52.0, Color("#7dd3fc")],
		[0.0, -68.0, 24.0, 72.0, Color("#fde047")],
		[28.0, -48.0, 18.0, 52.0, Color("#c084fc")],
	]
	for st in stones:
		var sx: float = float(st[0])
		var sy: float = float(st[1])
		var sw: float = float(st[2])
		var sh: float = float(st[3])
		var scol: Color = st[4]
		var poly := PackedVector2Array([
			Vector2(sx - sw * 0.5, sy + sh),
			Vector2(sx + sw * 0.5, sy + sh),
			Vector2(sx + sw * 0.42, sy + 8.0),
			Vector2(sx, sy),
			Vector2(sx - sw * 0.42, sy + 8.0),
		])
		draw_colored_polygon(poly, Color("#2a2c3d"))
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[0]]), Color("#cbd5e1", 0.85), 2.0, true)
		# Illuminated carved Elvish script runes pulsing down the monolith face!
		var glow_a := 0.58 + sin(anim_t * 3.4 + sx * 0.1) * 0.35
		for r in range(4):
			var ry := sy + 16.0 + float(r) * (sh * 0.17)
			draw_line(Vector2(sx - sw * 0.24, ry), Vector2(sx + sw * 0.24, ry), Color(scol.r, scol.g, scol.b, glow_a), 2.2, true)
		draw_circle(Vector2(sx, sy + 10.0), 3.0, Color(scol.r, scol.g, scol.b, glow_a))

	# Floating starlight runic motes ascending around the Elvish monoliths
	for i in range(4):
		var a := anim_t * 1.6 + float(i) * TAU * 0.25
		var rise := fmod(anim_t * 20.0 + float(i) * 14.0, 48.0)
		var mp := Vector2(cos(a) * 34.0, -10.0 - rise)
		var ma := sin((rise / 48.0) * PI)
		draw_circle(mp, 3.0 * ma, Color("#e9d5ff", ma))
		draw_circle(mp, 1.4 * ma, Color.WHITE)
