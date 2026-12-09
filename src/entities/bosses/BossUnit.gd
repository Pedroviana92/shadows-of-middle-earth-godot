extends CharacterBody2D
const RunCatalog := preload("res://src/data/RunCatalog.gd")
## All 4 Multi-Phase Bosses of Shadows of Middle-earth:
## Act I:   Corrupted Boromir (hunts Frodo & Sam, summons Orc/Uruk hunters, Horn of Gondor stun)
## Act II:  The Nazgûl (starts as 1 Ringwraith, splits into up to 3 identical Ringwraiths — only 1 is real!)
## Act III: Saruman the White (immune Orthanc barriers until summoned Uruks fall, Storm Frenzy)
## Act IV:  Sauron, The Dark Lord (Great Mace, Lidless Eye, Mordor Spirals, One Ring Invisibility!)

signal boss_defeated(boss_id: String, boss_node: Node2D)
signal clone_requested(parent_boss: Node2D, clone_pos: Vector2, clone_hp: float)
signal minions_requested(enemy_types: Array, hunt_allies: bool)

var boss_id: String = "boromir"
var display_name: String = "BOROMIR, CORRUPTED"
var subtitle: String = ""
var is_clone: bool = false
var alive: bool = true

var max_hp: float = 1750.0
var hp: float = 1750.0
var move_speed: float = 192.0
var boss_radius: float = 30.0
var body_color: Color = Color("#242934")
var accent_color: Color = Color("#e0c068")
var glow_color: Color = Color("#fbbf24")
var mithril_reward: int = 18
var gold_reward: int = 45

var phase: int = 1
var shield_immune: bool = false
var invisible_timer: float = 0.0
var aggro_hero_timer: float = 0.0

var hero_ref: Node2D = null
var allies_ref: Array = []
var projectile_mgr: Node2D = null
var vfx_layer: Node2D = null
var arena_half: Vector2 = Vector2(780.0, 470.0)

var state: String = "move"
var state_timer: float = 0.0
var attack_cd: float = 1.1
var summon_cd: float = 7.5
var current_attack: String = "cleave"
var aim_dir: Vector2 = Vector2.RIGHT
var telegraph_pos: Vector2 = Vector2.ZERO
var telegraph_radius: float = 110.0
var anim_phase: float = 0.0
var hit_flash: float = 0.0
var spiral_angle: float = 0.0
var split_count: int = 0
var barrier_triggers: int = 0
var ring_cooldown: float = 8.0


func setup_boss(id: String, clone_mode: bool = false, custom_hp: float = -1.0) -> void:
	boss_id = id
	is_clone = clone_mode
	var def: Dictionary = RunCatalog.BOSS_DEFINITIONS.get(id, RunCatalog.BOSS_DEFINITIONS["boromir"])
	display_name = String(def["name"])
	subtitle = String(def["subtitle"])
	max_hp = custom_hp if custom_hp > 0.0 else float(def["max_hp"])
	hp = max_hp
	move_speed = float(def["speed"]) * (1.05 if is_clone else 1.0)
	boss_radius = float(def["radius"])
	body_color = def["color"]
	accent_color = def["accent"]
	glow_color = def["glow"]
	mithril_reward = 0 if is_clone else int(def.get("mithril", 20))
	gold_reward = 0 if is_clone else int(def.get("gold", 50))
	attack_cd = randf_range(0.7, 1.2)
	summon_cd = 6.5

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = boss_radius * 0.85
	col.shape = shape
	add_child(col)
	collision_layer = 4
	collision_mask = 1


func _physics_process(delta: float) -> void:
	if not alive:
		return

	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 6.0)
	if aggro_hero_timer > 0.0:
		aggro_hero_timer -= delta
	if invisible_timer > 0.0:
		invisible_timer -= delta
	if ring_cooldown > 0.0:
		ring_cooldown -= delta

	# Phase escalations
	var hp_ratio := hp / maxf(1.0, max_hp)
	if not is_clone:
		if hp_ratio < 0.65 and phase == 1:
			phase = 2
			_on_phase_change(2)
		elif hp_ratio < 0.34 and phase == 2:
			phase = 3
			_on_phase_change(3)

		# Boss-specific periodic mechanics
		if boss_id == "boromir":
			summon_cd -= delta
			if summon_cd <= 0.0:
				summon_cd = 10.5 if phase == 1 else 8.2
				minions_requested.emit(["orc", "orc", "uruk_hai"] if phase >= 2 else ["orc", "orc"], true)
		elif boss_id == "sauron" and phase >= 2 and ring_cooldown <= 0.0 and invisible_timer <= 0.0:
			invisible_timer = 3.2
			ring_cooldown = 12.0
			GameEvents.toast_requested.emit(" SAURON SLIPS ON THE ONE RING — WATCH THE SHIMMER!", Color("#ff491c"))
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, 145.0, Color("#fbbf24"), 5.0, 0.45)

	var target := _pick_target()
	if target == null:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	var to_t := target.global_position - global_position
	var dist := to_t.length()
	var dir_to_t := to_t / maxf(dist, 0.001)
	attack_cd -= delta * (1.0 + float(phase - 1) * 0.16)

	match state:
		"move":
			var spd := move_speed * (1.28 if invisible_timer > 0.0 else 1.0) * (1.0 + float(phase - 1) * 0.1)
			if boss_id == "saruman" and dist < 240.0:
				velocity = -dir_to_t * spd * 0.65
			else:
				velocity = dir_to_t * spd
			move_and_slide()
			global_position.x = clampf(global_position.x, -arena_half.x + 60.0, arena_half.x - 60.0)
			global_position.y = clampf(global_position.y, -arena_half.y + 60.0, arena_half.y - 60.0)
			anim_phase += delta * 7.2
			if attack_cd <= 0.0:
				_begin_boss_attack(target, dir_to_t, dist)

		"windup":
			velocity = Vector2.ZERO
			state_timer -= delta
			if state_timer <= 0.0:
				_execute_boss_attack(target)
				state = "recover"
				state_timer = 0.34

		"recover":
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
			state_timer -= delta
			if state_timer <= 0.0:
				state = "move"

	queue_redraw()


func _on_phase_change(new_phase: int) -> void:
	AudioManager.play_sfx("boss_roar", 0.05, -3.0)
	if vfx_layer != null:
		vfx_layer.spawn_ring(global_position, 190.0, glow_color, 7.0, 0.55)

	if boss_id == "nazgul" and split_count < 2:
		split_count += 1
		var offset := Vector2(180.0 if split_count == 1 else -180.0, randf_range(-110.0, 110.0))
		var clone_pos := (global_position + offset).clamp(-arena_half + Vector2(100.0, 100.0), arena_half - Vector2(100.0, 100.0))
		clone_requested.emit(self, clone_pos, hp)
		GameEvents.toast_requested.emit(" THE NAZGÛL SPLITS! Find which Ringwraith is real!", Color("#5eead4"))
	elif boss_id == "saruman" and barrier_triggers < 2:
		barrier_triggers += 1
		shield_immune = true
		minions_requested.emit(["uruk_hai", "uruk_crossbow", "dunland_pyromancer"] if new_phase >= 3 else ["uruk_hai", "uruk_hai"], false)
		GameEvents.toast_requested.emit("[#] SARUMAN RAISES ORTHANC BARRIER — Slay his Uruk-hai guards!", Color("#ffae52"))
	elif boss_id == "boromir":
		GameEvents.toast_requested.emit("[+] BOROMIR ENRAGES! Keep him away from Frodo & Sam!", Color("#fbbf24"))
	elif boss_id == "sauron":
		GameEvents.toast_requested.emit("* SAURON PHASE %d — THE EYE OF MORDOR BLAZES!" % new_phase, Color("#ff491c"))


func _pick_target() -> Node2D:
	if boss_id == "boromir" and aggro_hero_timer <= 0.0:
		for a in allies_ref:
			if is_instance_valid(a) and a.get("alive"):
				return a
	if is_instance_valid(hero_ref) and hero_ref.get("hp") > 0:
		return hero_ref
	return null


func _begin_boss_attack(target: Node2D, dir: Vector2, dist: float) -> void:
	aim_dir = dir
	telegraph_pos = target.global_position
	var pool: Array[String] = []
	match boss_id:
		"boromir":
			pool = ["shield_charge", "horn_wave", "royal_cleave"] if dist < 240.0 else ["shield_charge", "javelin_fan"]
		"nazgul":
			pool = ["morgul_blink", "wraith_nova", "shadow_spiral"]
		"saruman":
			pool = ["orthanc_storm", "fire_fan", "shadow_spiral"]
		"sauron":
			pool = ["mace_quake", "lidless_eye", "mordor_spiral", "shadow_ambush"]
	current_attack = pool[randi() % pool.size()]
	telegraph_radius = 135.0 if current_attack in ["horn_wave", "mace_quake", "orthanc_storm", "lidless_eye"] else 95.0
	state = "windup"
	state_timer = 0.44 if phase == 1 else 0.36
	attack_cd = maxf(0.85, 1.55 - float(phase - 1) * 0.22)


func _execute_boss_attack(target: Node2D) -> void:
	if not is_instance_valid(target):
		return
	var dmg: float = 24.0 + float(phase) * 4.0
	if boss_id == "sauron":
		dmg += 8.0
	elif boss_id == "saruman":
		dmg += 5.0

	match current_attack:
		"shield_charge":
			velocity = aim_dir * 720.0
			if global_position.distance_to(target.global_position) <= 108.0:
				_hit_target(target, dmg * 1.15)
			if vfx_layer != null:
				vfx_layer.spawn_slash_arc(global_position + aim_dir * 30.0, aim_dir.angle(), 98.0, 1.5, glow_color)
		"royal_cleave", "mace_quake":
			var rad := 148.0 if current_attack == "mace_quake" else 112.0
			if global_position.distance_to(target.global_position) <= rad:
				_hit_target(target, dmg * 1.25)
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, rad, glow_color, 7.0, 0.45)
			if current_attack == "mace_quake":
				AudioManager.play_sfx("slam", 0.05, -4.0)
				for i in range(8):
					_fire_proj(Vector2.from_angle(TAU * float(i) / 8.0), 400.0, dmg * 0.85, false)
		"horn_wave":
			AudioManager.play_sfx("boss_roar", 0.05, -5.0)
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, 155.0, Color("#fde047"), 6.0, 0.48)
			if global_position.distance_to(target.global_position) <= 155.0:
				_hit_target(target, dmg)
			for i in range(6):
				_fire_proj(Vector2.from_angle(TAU * float(i) / 6.0), 390.0, dmg * 0.78, false)
		"javelin_fan", "fire_fan":
			var cnt := 5 if phase >= 2 else 3
			for i in range(cnt):
				var frac := float(i) / float(maxi(1, cnt - 1)) - 0.5
				_fire_proj(aim_dir.rotated(frac * 0.85), 490.0, dmg * 0.85, false)
		"morgul_blink", "shadow_ambush":
			global_position = (target.global_position - aim_dir * 66.0).clamp(-arena_half + Vector2(80.0, 80.0), arena_half - Vector2(80.0, 80.0))
			invisible_timer = 0.0
			if global_position.distance_to(target.global_position) <= 106.0:
				_hit_target(target, dmg * 1.15)
			if vfx_layer != null:
				vfx_layer.spawn_slash_arc(global_position, aim_dir.angle(), 102.0, 2.2, glow_color)
		"wraith_nova":
			var cnt := 10 if phase >= 2 else 8
			for i in range(cnt):
				_fire_proj(Vector2.from_angle(TAU * float(i) / float(cnt)), 395.0, dmg * 0.8, false)
		"orthanc_storm", "lidless_eye":
			if vfx_layer != null:
				vfx_layer.spawn_ring(telegraph_pos, 128.0, glow_color, 7.0, 0.45)
			if target.global_position.distance_to(telegraph_pos) <= 132.0:
				_hit_target(target, dmg * 1.2)
			for i in range(3):
				_fire_proj(aim_dir.rotated((float(i) - 1.0) * 0.25), 420.0, dmg * 0.82, true)
		"shadow_spiral", "mordor_spiral":
			spiral_angle += 0.48
			var spokes := 10 if current_attack == "mordor_spiral" else 7
			for i in range(spokes):
				var ang := spiral_angle + TAU * float(i) / float(spokes)
				_fire_proj(Vector2.from_angle(ang), 430.0 if boss_id == "sauron" else 390.0, dmg * 0.82, false)


func _fire_proj(dir: Vector2, spd: float, dmg: float, homing: bool) -> void:
	if projectile_mgr == null:
		return
	projectile_mgr.spawn_projectile({
		"pos": global_position + dir * (boss_radius + 8.0),
		"vel": dir.normalized() * spd,
		"damage": dmg,
		"radius": 9.0,
		"color": glow_color,
		"accent": Color.WHITE,
		"kind": "enemy_orb",
		"from_enemy": true,
		"homing": homing,
		"life": 2.8,
	})


func _hit_target(target: Node2D, dmg: float) -> void:
	if target.has_method("take_damage"):
		target.take_damage(dmg, global_position, self)


func take_hit(raw_dmg: float, is_crit: bool, color: Color, _source: String, _dir_x: float = 0.0) -> void:
	if not alive:
		return
	aggro_hero_timer = 6.0 # Player hitting Boromir peels him from Frodo & Sam!
	if shield_immune:
		if vfx_layer != null:
			vfx_layer.spawn_damage_number(global_position + Vector2(0.0, -boss_radius - 16.0), 0, false, Color("#94a3b8"))
		return

	var boss_mult := 1.0
	if is_instance_valid(hero_ref) and hero_ref.get("mods") is Dictionary:
		boss_mult = float(hero_ref.mods.get("boss_dmg_mult", 1.0))

	var final_dmg := maxf(1.0, raw_dmg * boss_mult)
	if invisible_timer > 0.0:
		invisible_timer = 0.0 # Striking Sauron breaks his Ring stealth!
	hp -= final_dmg
	hit_flash = 1.0

	if vfx_layer != null:
		vfx_layer.spawn_damage_number(global_position + Vector2(randf_range(-20.0, 20.0), -boss_radius - 14.0), int(round(final_dmg)), is_crit, color)

	if hp <= 0.0:
		alive = false
		if vfx_layer != null:
			vfx_layer.spawn_ring(global_position, 180.0, glow_color, 8.0, 0.65)
		boss_defeated.emit(boss_id, self)
		queue_free()


func apply_burn(dps: float, _dur: float = 3.0) -> void:
	take_hit(dps * 0.4, false, Color("#ff7024"), "burn", 0.0)


func apply_chill(_dur: float = 2.0) -> void:
	pass


func apply_stun(_dur: float = 0.4) -> void:
	pass


func apply_knockback(_imp: Vector2) -> void:
	pass


func _draw() -> void:
	var alpha := 0.22 if invisible_timer > 0.0 else 1.0
	var bob := absf(sin(anim_phase)) * 4.0
	var r := boss_radius

	if state == "windup":
		var frac := 1.0 - clampf(state_timer / 0.42, 0.0, 1.0)
		if current_attack in ["orthanc_storm", "lidless_eye"]:
			var tp := telegraph_pos - global_position
			draw_circle(tp, telegraph_radius * frac, Color(glow_color.r, glow_color.g, glow_color.b, 0.22))
			draw_arc(tp, telegraph_radius, 0.0, TAU, 36, Color("#ff491c", 0.92), 3.0, true)
		else:
			draw_circle(Vector2.ZERO, telegraph_radius * frac, Color(glow_color.r, glow_color.g, glow_color.b, 0.22))
			draw_arc(Vector2.ZERO, telegraph_radius, 0.0, TAU, 36, glow_color, 3.0, true)

	# Boss ground aura & shadow
	draw_circle(Vector2(0.0, r * 0.55), r * 1.15, Color(0.0, 0.0, 0.0, 0.45 * alpha))
	draw_arc(Vector2(0.0, 4.0), r + 10.0, 0.0, TAU, 36, Color(glow_color.r, glow_color.g, glow_color.b, 0.65 * alpha), 3.0, true)

	if shield_immune:
		draw_circle(Vector2.ZERO, r + 18.0, Color(1.0, 0.72, 0.28, 0.22))
		draw_arc(Vector2.ZERO, r + 18.0, 0.0, TAU, 36, Color("#ffe082", 0.95), 4.0, true)

	var col := (Color.WHITE if hit_flash > 0.25 else body_color)
	col.a = alpha
	var acc := (Color.WHITE if hit_flash > 0.25 else accent_color)
	acc.a = alpha

	if boss_id == "nazgul":
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -r * 1.35 - bob), Vector2(r * 1.05, r * 0.75), Vector2(0.0, r * 0.45), Vector2(-r * 1.05, r * 0.75)
		]), col)
		draw_circle(Vector2(-6.0, -r * 0.68 - bob), 3.8, Color(glow_color.r, glow_color.g, glow_color.b, alpha))
		draw_circle(Vector2(6.0, -r * 0.68 - bob), 3.8, Color(glow_color.r, glow_color.g, glow_color.b, alpha))
		# Crown of Nine spikes
		draw_polyline(PackedVector2Array([Vector2(-12.0, -r * 1.1 - bob), Vector2(-6.0, -r * 1.5 - bob), Vector2(0.0, -r * 1.18 - bob), Vector2(6.0, -r * 1.5 - bob), Vector2(12.0, -r * 1.1 - bob)]), acc, 2.5, true)
	elif boss_id == "sauron":
		# Towering Dark Lord armored silhouette + Spiked Crown + Great Mace
		draw_colored_polygon(PackedVector2Array([
			Vector2(-r * 0.9, r * 0.7), Vector2(-r * 0.75, -r * 0.95 - bob),
			Vector2(r * 0.75, -r * 0.95 - bob), Vector2(r * 0.9, r * 0.7)
		]), col)
		draw_polyline(PackedVector2Array([
			Vector2(-20.0, -r * 0.95 - bob), Vector2(-14.0, -r * 1.75 - bob), Vector2(-6.0, -r * 1.1 - bob),
			Vector2(0.0, -r * 1.92 - bob), Vector2(6.0, -r * 1.1 - bob), Vector2(14.0, -r * 1.75 - bob), Vector2(20.0, -r * 0.95 - bob)
		]), acc, 3.5, true)
		# Blazing Eye of Sauron slit
		draw_circle(Vector2(0.0, -r * 0.52 - bob), 8.0, Color(1.0, 0.35, 0.12, alpha))
		draw_line(Vector2(0.0, -r * 0.68 - bob), Vector2(0.0, -r * 0.36 - bob), Color(0.05, 0.02, 0.02, alpha), 3.0)
		# Great Mace
		draw_line(Vector2(r * 0.65, -bob), Vector2(r * 0.65, -bob) + aim_dir * 62.0, acc, 6.0, true)
	elif boss_id == "saruman":
		# Flowing White Robes + Staff of Orthanc
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -r * 1.2 - bob), Vector2(r * 0.95, r * 0.8), Vector2(-r * 0.95, r * 0.8)
		]), col)
		draw_circle(Vector2(0.0, -r * 0.88 - bob), r * 0.42, Color("#f1e4d4", alpha))
		draw_line(Vector2(r * 0.65, r * 0.5), Vector2(r * 0.72, -r * 1.45 - bob), Color("#1e1b24", alpha), 4.5, true)
		draw_circle(Vector2(r * 0.72, -r * 1.5 - bob), 7.5, Color(glow_color.r, glow_color.g, glow_color.b, alpha))
	else:
		# Corrupted Boromir (Gondor Shield + Horn + Broadsword + Ring Aura)
		draw_circle(Vector2(0.0, -bob), r * 0.92, col)
		draw_circle(Vector2(0.0, -r * 0.78 - bob), r * 0.48, Color("#e8c39e", alpha))
		draw_circle(Vector2(-r * 0.78, -bob), r * 0.55, acc) # Gondor Shield
		draw_line(Vector2(r * 0.68, -bob), Vector2(r * 0.68, -bob) + aim_dir * 52.0, Color("#f8fafc", alpha), 4.5, true)
