extends CharacterBody2D
## Playable Articulated Painted 2D Hero Controller for Rivendell Hub & Dungeon Combat.
## Supports 8-way movement, KBM/PS5/Xbox aiming, 3-hit Attack Combo, Hold-to-Charge,
## Dash with Afterimages, Cast, and all 28 Hero x Weapon Signature Specials!

var hero_data: Dictionary = {}
var weapon_data: Dictionary = {}
var affinity_data: Dictionary = {}
var special_data: Dictionary = {}

var sprite: Sprite2D
var shadow_poly: Polygon2D
var aura_light: PointLight2D
var vfx_layer: Node = null
var target_dummy: Node = null
var camera_shake_cb: Callable

var aim_angle: float = 0.0
var combo_step: int = 0
var combo_reset_timer: float = 0.0
var attack_cd: float = 0.0
var special_cd: float = 0.0
var special_max_cd: float = 2.2
var cast_cd: float = 0.0
var dash_cd: float = 0.0
var dash_timer: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT

var is_charging: bool = false
var charge_time: float = 0.0
var charge_required: float = 0.50
var charge_ready: bool = false
var charge_pinged: bool = false

# Dramatic Special Choreography State
var special_anim: Dictionary = {}
var pending_specials: Array[Dictionary] = []
var walk_phase: float = 0.0
var input_locked: bool = false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	col.shape = shape
	add_child(col)

	# Ground Shadow ellipse
	shadow_poly = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(20):
		var a := (float(i) / 20.0) * TAU
		pts.append(Vector2(cos(a) * 28.0, sin(a) * 13.0 + 4.0))
	shadow_poly.polygon = pts
	shadow_poly.color = Color(0.0, 0.0, 0.0, 0.48)
	add_child(shadow_poly)

	# Painted Hero Sprite + Normal Map + Hit Flash Shader
	sprite = Sprite2D.new()
	sprite.scale = Vector2(0.46, 0.46)
	sprite.position = Vector2(0, -48)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/hit_flash.gdshader")
	sprite.material = mat
	add_child(sprite)

	# Subtle hero rim PointLight2D so the hero illuminates nearby flagstones!
	aura_light = PointLight2D.new()
	if ResourceLoader.exists("res://assets/sprites/vfx/light_radial.png"):
		aura_light.texture = load("res://assets/sprites/vfx/light_radial.png")
	aura_light.energy = 0.65
	aura_light.texture_scale = 1.65
	aura_light.position = Vector2(0, -24)
	add_child(aura_light)

	apply_loadout(SaveManager.current_save["selected_hero_id"], SaveManager.current_save["selected_weapon_id"])


func apply_loadout(hero_id: String, weapon_id: String) -> void:
	hero_data = DataRegistry.get_hero(hero_id)
	weapon_data = DataRegistry.get_weapon(weapon_id)
	affinity_data = DataRegistry.get_weapon_affinity(hero_data, weapon_id)
	special_data = DataRegistry.get_hero_weapon_special(hero_id, weapon_id)

	sprite.texture = DataRegistry.make_lit_canvas_texture(
		String(hero_data["sprite"]),
		String(hero_data["normal"])
	)
	aura_light.color = hero_data["color"]
	special_cd = 0.0
	special_max_cd = float(weapon_data["special_cd"])
	special_anim = {}
	pending_specials.clear()
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(global_position, 82.0, hero_data["color"], 0.36, 5.0)
		vfx_layer.spawn_burst(global_position + Vector2(0, -26), hero_data["color"], 16, 150.0, 3.8)


func _physics_process(delta: float) -> void:
	attack_cd = maxf(0.0, attack_cd - delta)
	special_cd = maxf(0.0, special_cd - delta)
	cast_cd = maxf(0.0, cast_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)

	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0

	_update_pending_specials(delta)

	if input_locked:
		velocity = Vector2.ZERO
		is_charging = false
		_update_visual_animation(delta)
		queue_redraw()
		return

	# Aiming (Mouse or Controller Right Stick)
	if InputDeviceManager.current_mode == "keyboard":
		aim_angle = (get_global_mouse_position() - global_position).angle()
	else:
		var r_stick := Vector2(Input.get_joy_axis(InputDeviceManager.active_joy_device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(InputDeviceManager.active_joy_device, JOY_AXIS_RIGHT_Y))
		if r_stick.length() > 0.25:
			aim_angle = r_stick.angle()

	# Movement & Dash
	var move_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if InputDeviceManager.current_mode != "keyboard" and move_vec.length() > 0.25 and absf(Input.get_joy_axis(InputDeviceManager.active_joy_device, JOY_AXIS_RIGHT_X)) < 0.25:
		aim_angle = move_vec.angle()

	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_dir * (float(hero_data["dash_dist"]) / 0.16)
	else:
		var spd := float(hero_data["move_speed"]) * (0.72 if is_charging else 1.0)
		velocity = move_vec * spd

	move_and_slide()

	# Actions
	if Input.is_action_just_pressed("dash") and dash_cd <= 0.0:
		_perform_dash(move_vec)

	if Input.is_action_just_pressed("attack"):
		_perform_primary_attack()
		is_charging = true
		charge_time = 0.0
		charge_ready = false
		charge_pinged = false

	if is_charging and Input.is_action_pressed("attack"):
		charge_time += delta
		if charge_time >= charge_required and not charge_ready:
			charge_ready = true
			if not charge_pinged:
				charge_pinged = true
				AudioManager.play_sfx("charge_ready", 0.03, -6.0)
				if vfx_layer != null:
					vfx_layer.spawn_burst(global_position + Vector2(0, -24), Color("#fde047"), 10, 130.0, 3.4, 0.3)
	elif is_charging:
		if charge_ready:
			_perform_charged_attack()
		is_charging = false
		charge_time = 0.0
		charge_ready = false

	if Input.is_action_just_pressed("special") and special_cd <= 0.0:
		_perform_signature_special()

	if Input.is_action_just_pressed("cast") and cast_cd <= 0.0:
		_perform_cast()

	_update_visual_animation(delta)
	queue_redraw()


func _update_visual_animation(delta: float) -> void:
	var moving := velocity.length() > 14.0
	if moving:
		walk_phase += delta * 13.0
	var bob := absf(sin(walk_phase)) * 5.0 if moving else sin(Time.get_ticks_msec() * 0.004) * 1.6
	var lift := 0.0
	var extra_rot := 0.0
	var scale_boost := 1.0

	if not special_anim.is_empty():
		special_anim["timer"] -= delta
		if special_anim["timer"] <= 0.0:
			special_anim.clear()
		else:
			var prog: float = 1.0 - (float(special_anim["timer"]) / maxf(0.01, float(special_anim["max_timer"])))
			var t := String(special_anim["type"])
			if t == "leap_slam":
				lift = sin(prog * PI) * 58.0
				extra_rot = (-0.18 if prog < 0.5 else 0.24) * (-1.0 if sprite.flip_h else 1.0)
			elif t == "magic_dome":
				lift = sin(minf(1.0, prog * 1.35) * PI) * 20.0
				scale_boost = 1.0 + sin(prog * PI) * 0.1
			elif t == "spin":
				extra_rot = prog * TAU * 1.5
				scale_boost = 1.0 + sin(prog * PI) * 0.08
			elif t == "bow_charge":
				extra_rot = -0.12 * (-1.0 if sprite.flip_h else 1.0)
			elif t == "rush":
				extra_rot = 0.26 * (-1.0 if sprite.flip_h else 1.0)

	sprite.flip_h = cos(aim_angle) < 0.0
	sprite.position = Vector2(0, -48.0 - bob - lift)
	sprite.rotation = clampf(velocity.x * 0.0003, -0.12, 0.12) + extra_rot
	sprite.scale = Vector2(0.46 * scale_boost, 0.46 * scale_boost)

	var shadow_scale := maxf(0.42, 1.0 - lift * 0.01)
	shadow_poly.scale = Vector2(shadow_scale, shadow_scale)


func _perform_dash(move_vec: Vector2) -> void:
	dash_cd = float(hero_data["dash_cd"])
	dash_timer = 0.16
	dash_dir = move_vec.normalized() if move_vec.length() > 0.1 else Vector2.from_angle(aim_angle)
	AudioManager.play_sfx("dash", 0.08, -7.0)
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(global_position, 56.0, hero_data["color"], 0.26, 4.0)
		vfx_layer.spawn_burst(global_position + Vector2(0, -18), hero_data["color"], 10, 150.0, 3.5, 0.28)


func _perform_primary_attack() -> void:
	if attack_cd > 0.0:
		return
	var spd := float(weapon_data["attack_spd"]) * float(affinity_data["spd_mult"])
	attack_cd = 0.34 / maxf(0.5, spd)
	combo_step = (combo_step + 1) % 3
	combo_reset_timer = 0.9
	var dmg := float(weapon_data["attack_dmg"]) * float(affinity_data["dmg_mult"]) * (1.28 if combo_step == 2 else 1.0)
	var col: Color = weapon_data["color"]
	var grp := String(weapon_data["group"])

	if grp == "bows":
		AudioManager.play_sfx("bow", 0.08)
		if vfx_layer != null:
			vfx_layer.spawn_beam(global_position, aim_angle, 420.0, 8.0, col, Color.WHITE, 0.14)
		_try_hit_dummy_beam(420.0, 30.0, dmg, col, "attack")
	elif grp == "magic":
		AudioManager.play_sfx("magic", 0.1, -9.0)
		if vfx_layer != null:
			vfx_layer.spawn_beam(global_position, aim_angle, 360.0, 14.0, col, Color.WHITE, 0.18)
		_try_hit_dummy_beam(360.0, 34.0, dmg, col, "attack")
	else:
		AudioManager.play_sfx("slash", 0.1)
		var rng := float(weapon_data["attack_range"])
		if vfx_layer != null:
			vfx_layer.spawn_grand_slash(global_position, aim_angle, rng, 1.75, col, Color.WHITE, 0.2, 1.0 if combo_step % 2 == 0 else -1.0)
		_try_hit_dummy_area(global_position, rng + 26.0, dmg, col, "attack")


func _perform_charged_attack() -> void:
	var dmg := float(weapon_data["attack_dmg"]) * float(affinity_data["dmg_mult"]) * 2.15
	var col := Color("#fde047")
	AudioManager.play_sfx("heavy_slash", 0.05, -4.0)
	InputDeviceManager.rumble(0.35, 0.65, 0.12)
	if camera_shake_cb.is_valid():
		camera_shake_cb.call(8.0)
	if vfx_layer != null:
		vfx_layer.spawn_grand_slash(global_position, aim_angle, 145.0, TAU * 0.95, col, Color.WHITE, 0.34, 1.0)
		vfx_layer.spawn_shockwave(global_position, 150.0, col, 0.36, 6.0)
		vfx_layer.spawn_text(global_position + Vector2(0, -56), "CHARGED STRIKE!", col, 15, true)
	_try_hit_dummy_area(global_position, 185.0, dmg, col, "charged", true)


func _perform_cast() -> void:
	cast_cd = float(weapon_data["cast_cd"])
	var dmg := float(weapon_data["cast_dmg"]) * float(affinity_data["dmg_mult"])
	var col: Color = hero_data["accent"]
	AudioManager.play_sfx("magic", 0.06, -5.0)
	if vfx_layer != null:
		vfx_layer.spawn_beam(global_position, aim_angle, 480.0, 20.0, col, Color.WHITE, 0.26)
		vfx_layer.spawn_shockwave(global_position, 105.0, col, 0.32, 5.0)
	_try_hit_dummy_beam(480.0, 42.0, dmg, col, "cast")


func _perform_signature_special() -> void:
	var spec := special_data
	special_cd = float(weapon_data["special_cd"])
	special_max_cd = special_cd
	var dmg := float(weapon_data["special_dmg"]) * float(affinity_data["dmg_mult"]) * float(spec["dmg_mult"])
	var col: Color = spec["color"]
	var acc: Color = spec["accent"]
	var arch := String(spec["archetype"])

	GameEvents.special_cast.emit(String(hero_data["id"]), String(weapon_data["id"]), spec)
	if vfx_layer != null:
		vfx_layer.spawn_text(global_position + Vector2(0, -76), String(spec["shout"]), col, 17, true)

	if arch == "charged_super_bow":
		special_anim = {"type": "bow_charge", "timer": 0.28, "max_timer": 0.28, "color": col, "accent": acc}
		AudioManager.play_sfx("charge_ready", 0.04, -5.0)
		pending_specials.append({"kind": "bow_beam", "timer": 0.28, "dmg": dmg, "spec": spec})
	elif arch == "leap_slam":
		var target := global_position + Vector2.from_angle(aim_angle) * 140.0
		special_anim = {"type": "leap_slam", "timer": 0.36, "max_timer": 0.36, "color": col, "accent": acc}
		AudioManager.play_sfx("dash", 0.05, -4.0)
		pending_specials.append({"kind": "leap_land", "timer": 0.24, "total": 0.24, "start": global_position, "target": target, "dmg": dmg, "spec": spec})
	elif arch == "magic_dome":
		special_anim = {"type": "magic_dome", "timer": 0.48, "max_timer": 0.48, "color": col, "accent": acc}
		AudioManager.play_sfx("slam", 0.04, -3.0)
		AudioManager.play_sfx("magic", 0.05, -4.0)
		InputDeviceManager.rumble(0.55, 0.88, 0.18)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(14.0)
		var rad := float(spec["radius"])
		if vfx_layer != null:
			vfx_layer.spawn_rune_dome(global_position, rad, col, acc, 6, 0.72)
			vfx_layer.spawn_shockwave(global_position, rad, col, 0.5, 9.0)
			vfx_layer.spawn_burst(global_position + Vector2(0, -16), col, 32, 290.0, 5.2, 0.56)
		_try_hit_dummy_area(global_position, rad, dmg, col, "special")
	elif arch == "sky_barrage":
		special_anim = {"type": "magic_dome", "timer": 0.4, "max_timer": 0.4, "color": col, "accent": acc}
		AudioManager.play_sfx("bow", 0.05)
		AudioManager.play_sfx("magic", 0.05)
		var center := global_position + Vector2.from_angle(aim_angle) * 200.0
		if vfx_layer != null:
			vfx_layer.spawn_rune_dome(center, 150.0, col, acc, 6, 0.55)
			for i in range(6):
				var p := center + (Vector2.ZERO if i == 0 else Vector2.from_angle(float(i) * TAU / 5.0) * 76.0)
				vfx_layer.spawn_sky_strike(p, 82.0, col, acc, 0.48)
				vfx_layer.spawn_shockwave(p, 82.0, col, 0.4, 5.0)
		_try_hit_dummy_area(center, 180.0, dmg * 1.4, col, "special")
	elif arch == "phantom_dash_slash":
		var start := global_position
		global_position += Vector2.from_angle(aim_angle) * 185.0
		special_anim = {"type": "rush", "timer": 0.32, "max_timer": 0.32, "color": col, "accent": acc}
		AudioManager.play_sfx("heavy_slash", 0.05, -3.0)
		InputDeviceManager.rumble(0.4, 0.7, 0.14)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(10.0)
		if vfx_layer != null:
			vfx_layer.spawn_beam(start, aim_angle, 185.0, 22.0, col, acc, 0.28)
			vfx_layer.spawn_grand_slash(global_position, aim_angle, 155.0, TAU * 0.9, col, acc, 0.38, -1.0)
			vfx_layer.spawn_shockwave(global_position, 155.0, col, 0.36, 7.0)
		_try_hit_dummy_area(global_position, 185.0, dmg, col, "special", true)
	elif arch == "ranger_double_fan":
		AudioManager.play_sfx("bow", 0.05)
		global_position -= Vector2.from_angle(aim_angle) * 60.0
		for i in range(-3, 4):
			if vfx_layer != null:
				vfx_layer.spawn_beam(global_position, aim_angle + float(i) * 0.13, 420.0, 10.0, col, acc, 0.2)
		_try_hit_dummy_beam(420.0, 85.0, dmg * 1.6, col, "special")
	else:
		# Wide 360° Royal Sword Sweep (Aragorn / Gimli / Gandalf / Galadriel / Boromir Swords!)
		global_position += Vector2.from_angle(aim_angle) * 65.0
		special_anim = {"type": "spin", "timer": 0.38, "max_timer": 0.38, "color": col, "accent": acc}
		AudioManager.play_sfx("heavy_slash", 0.05, -3.0)
		InputDeviceManager.rumble(0.45, 0.75, 0.14)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(11.0)
		var rad := float(spec["radius"])
		if vfx_layer != null:
			vfx_layer.spawn_grand_slash(global_position, aim_angle, rad, TAU * 0.96, col, acc, 0.4, 1.0)
			vfx_layer.spawn_grand_slash(global_position, aim_angle + 0.5, rad * 0.82, TAU * 0.85, acc, col, 0.32, -1.0)
			vfx_layer.spawn_shockwave(global_position, rad, col, 0.42, 7.0)
			vfx_layer.spawn_burst(global_position + Vector2(0, -14), col, 26, 260.0, 4.5, 0.46)
		_try_hit_dummy_area(global_position, rad, dmg, col, "special")


func _update_pending_specials(delta: float) -> void:
	for i in range(pending_specials.size() - 1, -1, -1):
		var ps := pending_specials[i]
		ps["timer"] -= delta
		if ps["kind"] == "leap_land":
			var prog := clampf(1.0 - ps["timer"] / ps["total"], 0.0, 1.0)
			global_position = (ps["start"] as Vector2).lerp(ps["target"] as Vector2, prog)
		if ps["timer"] <= 0.0:
			pending_specials.remove_at(i)
			var spec: Dictionary = ps["spec"]
			var col: Color = spec["color"]
			var acc: Color = spec["accent"]
			if ps["kind"] == "bow_beam":
				AudioManager.play_sfx("beam", 0.04, -2.0)
				InputDeviceManager.rumble(0.6, 0.9, 0.18)
				if camera_shake_cb.is_valid():
					camera_shake_cb.call(14.0)
				var beam_len := float(spec["radius"])
				if vfx_layer != null:
					vfx_layer.spawn_beam(global_position, aim_angle, beam_len, 46.0, col, acc, 0.5)
					vfx_layer.spawn_shockwave(global_position, 96.0, acc, 0.34, 6.0)
					vfx_layer.spawn_burst(global_position + Vector2.from_angle(aim_angle) * 28.0, col, 24, 280.0, 4.6)
				global_position -= Vector2.from_angle(aim_angle) * 38.0
				_try_hit_dummy_beam(beam_len, 52.0, float(ps["dmg"]), col, "special", true)
			elif ps["kind"] == "leap_land":
				AudioManager.play_sfx("slam", 0.04, -2.0)
				InputDeviceManager.rumble(0.6, 0.92, 0.18)
				if camera_shake_cb.is_valid():
					camera_shake_cb.call(15.0)
				var rad := float(spec["radius"])
				if vfx_layer != null:
					vfx_layer.spawn_shockwave(global_position, rad, col, 0.48, 10.0)
					vfx_layer.spawn_grand_slash(global_position, aim_angle, rad * 0.9, TAU * 0.95, col, acc, 0.36, 1.0)
					vfx_layer.spawn_burst(global_position, col, 30, 290.0, 5.2, 0.52)
					for k in range(5):
						vfx_layer.spawn_fissure(global_position, aim_angle + float(k) * TAU / 5.0, rad * 1.1, col, acc, 0.68)
				_try_hit_dummy_area(global_position, rad, float(ps["dmg"]), col, "special", true)


func _try_hit_dummy_area(center: Vector2, rad: float, dmg: float, col: Color, source: String, force_crit: bool = false) -> void:
	if target_dummy == null or not is_instance_valid(target_dummy):
		return
	if center.distance_to(target_dummy.global_position) <= rad + 34.0:
		var crit := force_crit or randf() < (float(hero_data["crit_chance"]) + float(weapon_data["crit_chance"]))
		target_dummy.take_hit(dmg, crit, col, source, target_dummy.global_position.x - center.x)


func _try_hit_dummy_beam(length: float, width: float, dmg: float, col: Color, source: String, force_crit: bool = false) -> void:
	if target_dummy == null or not is_instance_valid(target_dummy):
		return
	var dir := Vector2.from_angle(aim_angle)
	var rel: Vector2 = target_dummy.global_position - global_position
	var proj := rel.dot(dir)
	var perp := absf(rel.x * -dir.y + rel.y * dir.x)
	if proj >= -24.0 and proj <= length + 32.0 and perp <= width * 0.6 + 32.0:
		var crit := force_crit or randf() < (float(hero_data["crit_chance"]) + float(weapon_data["crit_chance"]))
		target_dummy.take_hit(dmg, crit, col, source, dir.x)


func _draw() -> void:
	# Crisp ground aim indicator
	var col: Color = hero_data.get("color", Color("#ffd27d"))
	draw_arc(Vector2(0, 4), 38.0, aim_angle - 0.36, aim_angle + 0.36, 18, Color(col.r, col.g, col.b, 0.8), 2.8, true)

	# Hold-to-Charge Golden Ring
	if is_charging and charge_time > 0.12:
		var pct := clampf(charge_time / charge_required, 0.0, 1.0)
		draw_arc(Vector2(0, 4), 46.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 32, Color.WHITE if charge_ready else Color("#fde047"), 5.0 if charge_ready else 3.4, true)

	# Super-Bow Charge Converging Laser Sightline!
	if not special_anim.is_empty() and special_anim["type"] == "bow_charge":
		var prog: float = 1.0 - (float(special_anim["timer"]) / maxf(0.01, float(special_anim["max_timer"])))
		var sc: Color = special_anim["color"]
		var ac: Color = special_anim["accent"]
		var start := Vector2(0, -24) + Vector2.from_angle(aim_angle) * 26.0
		var end_pt := start + Vector2.from_angle(aim_angle) * 820.0
		draw_line(start, end_pt, Color(sc.r, sc.g, sc.b, 0.38 + prog * 0.5), maxf(3.0, (1.0 - prog) * 32.0), true)
		draw_line(start, end_pt, Color(ac.r, ac.g, ac.b, 0.85), 2.5 + prog * 4.0, true)
		draw_arc(start, maxf(6.0, (1.0 - prog) * 42.0), 0.0, TAU, 24, ac, 3.0, true)
