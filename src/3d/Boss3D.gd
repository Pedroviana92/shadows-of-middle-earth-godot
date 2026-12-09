extends CharacterBody3D
## All 4 Towering Articulated 2.5D Multi-Phase Bosses:
## Act I:   Corrupted Boromir (hunts Frodo & Sam, summons Orc/Uruk hunters, Horn of Gondor wave)
## Act II:  The Nazgûl (splits into up to 3 identical Ringwraiths — only 1 is real!)
## Act III: Saruman the White (immune glowing 3D Orthanc barrier dome until summoned Uruks fall)
## Act IV:  Sauron, The Dark Lord (Great Mace, Lidless Eye, Mordor spirals, One Ring stealth!)

const RunCatalog := preload("res://src/data/RunCatalog.gd")
const RigScript := preload("res://src/3d/TolkienCharacterRig3D.gd")
const Props := preload("res://src/3d/MedievalProps3D.gd")

signal boss_defeated(boss_id: String, boss_node: Node3D)
signal clone_requested(parent_boss: Node3D, clone_pos: Vector3, clone_hp: float)
signal minions_requested(enemy_types: Array, hunt_allies: bool)

var boss_id: String = "boromir"
var display_name: String = "BOROMIR, CORRUPTED"
var subtitle: String = ""
var is_clone: bool = false
var alive: bool = true

var max_hp: float = 1750.0
var hp: float = 1750.0
var move_speed: float = 5.8
var hit_radius: float = 1.35
var body_color: Color = Color("#242934")
var accent_color: Color = Color("#e0c068")
var glow_color: Color = Color("#fbbf24")
var mithril_reward: int = 18
var gold_reward: int = 45

var phase: int = 1
var shield_immune: bool = false
var invisible_timer: float = 0.0
var aggro_hero_timer: float = 0.0

var hero_ref: Node3D = null
var allies_ref: Array = []
var vfx: Node3D = null
var arena_half: Vector2 = Vector2(22.0, 14.0)

var rig: Node3D
var barrier_mesh: MeshInstance3D
var telegraph_ring: MeshInstance3D

var state: String = "move"
var state_timer: float = 0.0
var attack_cd: float = 1.1
var summon_cd: float = 7.0
var current_attack: String = "royal_cleave"
var aim_dir: Vector3 = Vector3.FORWARD
var aim_yaw: float = 0.0
var telegraph_pos: Vector3 = Vector3.ZERO
var telegraph_rad: float = 3.8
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
	move_speed = (float(def["speed"]) / 32.0) * (1.06 if is_clone else 1.0)
	var b_scale := 1.85 if id == "sauron" else 1.42
	hit_radius = 1.65 if id == "sauron" else 1.25
	body_color = def["color"]
	accent_color = def["accent"]
	glow_color = def["glow"]
	mithril_reward = 0 if is_clone else int(def.get("mithril", 20))
	gold_reward = 0 if is_clone else int(def.get("gold", 50))
	attack_cd = randf_range(0.7, 1.2)
	summon_cd = 6.5

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = hit_radius * 0.72
	cap.height = 2.4 * b_scale * 0.65
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)
	collision_layer = 4
	collision_mask = 1

	rig = RigScript.new()
	rig.build_enemy(id, body_color, accent_color, b_scale, true)
	add_child(rig)

	# Glowing 3D Boss Aura Light
	var pl := OmniLight3D.new()
	pl.position = Vector3(0.0, 2.2, 0.0)
	pl.light_color = glow_color
	pl.light_energy = 2.2
	pl.omni_range = 10.0
	add_child(pl)

	# Saruman Immune Orthanc Barrier Sphere
	barrier_mesh = Props.add_mesh(self, Props.sph(2.4, 16), Props.mat(Color("#ffe082"), 0.1, 0.2, Color("#fbbf24"), 2.4, 0.32), Vector3(0.0, 1.5, 0.0), Vector3.ZERO, false)
	barrier_mesh.visible = false

	var t_mesh := TorusMesh.new()
	t_mesh.inner_radius = 0.85
	t_mesh.outer_radius = 1.0
	telegraph_ring = Props.add_mesh(self, t_mesh, Props.mat(glow_color, 0.1, 0.0, glow_color, 3.4, 0.78), Vector3(0.0, 0.08, 0.0), Vector3.ZERO, false)
	telegraph_ring.visible = false


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if vfx != null and vfx.hit_stop_timer > 0.0:
		return

	if aggro_hero_timer > 0.0:
		aggro_hero_timer -= delta
	if invisible_timer > 0.0:
		invisible_timer -= delta
	if ring_cooldown > 0.0:
		ring_cooldown -= delta

	barrier_mesh.visible = shield_immune
	rig.stealth_alpha = 0.20 if invisible_timer > 0.0 else 1.0

	var hp_ratio := hp / maxf(1.0, max_hp)
	if not is_clone:
		if hp_ratio < 0.65 and phase == 1:
			phase = 2
			_on_phase_change(2)
		elif hp_ratio < 0.34 and phase == 2:
			phase = 3
			_on_phase_change(3)

		if boss_id == "boromir":
			summon_cd -= delta
			if summon_cd <= 0.0:
				summon_cd = 10.5 if phase == 1 else 8.2
				minions_requested.emit(["orc", "orc", "uruk_hai"] if phase >= 2 else ["orc", "orc"], true)
		elif boss_id == "sauron" and phase >= 2 and ring_cooldown <= 0.0 and invisible_timer <= 0.0:
			invisible_timer = 3.2
			ring_cooldown = 12.0
			GameEvents.toast_requested.emit("SAURON SLIPS ON THE ONE RING — WATCH THE SHIMMER!", Color("#ff491c"))
			if vfx != null:
				vfx.spawn_shockwave(global_position, 5.2, Color("#fbbf24"), 0.45)

	var target := _pick_target()
	if target == null:
		velocity = Vector3.ZERO
		rig.update_animation(delta, 0.0, aim_yaw)
		return

	var to_t := Vector3(target.global_position.x - global_position.x, 0.0, target.global_position.z - global_position.z)
	var dist := to_t.length()
	var dir_to_t := to_t / maxf(dist, 0.001)
	aim_yaw = atan2(dir_to_t.x, dir_to_t.z)
	attack_cd -= delta * (1.0 + float(phase - 1) * 0.16)

	match state:
		"move":
			telegraph_ring.visible = false
			var spd := move_speed * (1.28 if invisible_timer > 0.0 else 1.0) * (1.0 + float(phase - 1) * 0.1)
			if boss_id == "saruman" and dist < 7.2:
				velocity = -dir_to_t * spd * 0.65
			else:
				velocity = dir_to_t * spd
			move_and_slide()
			global_position.y = 0.0
			global_position.x = clampf(global_position.x, -arena_half.x + 1.8, arena_half.x - 1.8)
			global_position.z = clampf(global_position.z, -arena_half.y + 1.8, arena_half.y - 1.8)
			if attack_cd <= 0.0:
				_begin_boss_attack(target, dir_to_t, dist)

		"windup":
			velocity = Vector3.ZERO
			state_timer -= delta
			telegraph_ring.visible = true
			var frac := 1.0 - clampf(state_timer / 0.42, 0.0, 1.0)
			if current_attack in ["orthanc_storm", "lidless_eye"]:
				telegraph_ring.global_position = Vector3(telegraph_pos.x, 0.08, telegraph_pos.z)
			else:
				telegraph_ring.position = Vector3(0.0, 0.08, 0.0)
			telegraph_ring.scale = Vector3(telegraph_rad * (0.4 + frac * 0.6), 1.0, telegraph_rad * (0.4 + frac * 0.6))
			if state_timer <= 0.0:
				telegraph_ring.visible = false
				_execute_boss_attack(target)
				state = "recover"
				state_timer = 0.34

		"recover":
			velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
			move_and_slide()
			global_position.y = 0.0
			state_timer -= delta
			if state_timer <= 0.0:
				state = "move"

	var spd_r := clampf(Vector2(velocity.x, velocity.z).length() / maxf(1.0, move_speed), 0.0, 1.3)
	rig.update_animation(delta, spd_r, aim_yaw, false, 0.9 if state == "windup" else 0.0)


func _on_phase_change(new_phase: int) -> void:
	AudioManager.play_sfx("boss_roar", 0.05, -3.0)
	if vfx != null:
		vfx.add_camera_shake(0.55)
		vfx.spawn_shockwave(global_position, 6.2, glow_color, 0.55)
	if boss_id == "nazgul" and split_count < 2:
		split_count += 1
		var off := Vector3(5.5 if split_count == 1 else -5.5, 0.0, randf_range(-3.0, 3.0))
		var cpos := Vector3(
			clampf(global_position.x + off.x, -arena_half.x + 2.5, arena_half.x - 2.5),
			0.0,
			clampf(global_position.z + off.z, -arena_half.y + 2.5, arena_half.y - 2.5)
		)
		clone_requested.emit(self, cpos, hp)
		GameEvents.toast_requested.emit("THE NAZGÛL SPLITS! Find which Ringwraith is real!", Color("#5eead4"))
	elif boss_id == "saruman" and barrier_triggers < 2:
		barrier_triggers += 1
		shield_immune = true
		minions_requested.emit(["uruk_hai", "uruk_crossbow", "dunland_pyromancer"] if new_phase >= 3 else ["uruk_hai", "uruk_hai"], false)
		GameEvents.toast_requested.emit("[#] SARUMAN RAISES ORTHANC BARRIER — Slay his Uruk-hai guards!", Color("#ffae52"))
	elif boss_id == "boromir":
		GameEvents.toast_requested.emit("[+] BOROMIR ENRAGES! Keep him away from Frodo & Sam!", Color("#fbbf24"))
	elif boss_id == "sauron":
		GameEvents.toast_requested.emit("* SAURON PHASE %d — THE EYE OF MORDOR BLAZES!" % new_phase, Color("#ff491c"))


func _pick_target() -> Node3D:
	if boss_id == "boromir" and aggro_hero_timer <= 0.0:
		for a in allies_ref:
			if is_instance_valid(a) and a.get("alive"):
				return a
	if is_instance_valid(hero_ref) and hero_ref.get("hp") > 0:
		return hero_ref
	return null


func _begin_boss_attack(target: Node3D, dir: Vector3, dist: float) -> void:
	aim_dir = dir
	aim_yaw = atan2(dir.x, dir.z)
	telegraph_pos = target.global_position
	var pool: Array[String] = []
	match boss_id:
		"boromir":
			pool = ["shield_charge", "horn_wave", "royal_cleave"] if dist < 7.5 else ["shield_charge", "javelin_fan"]
		"nazgul":
			pool = ["morgul_blink", "wraith_nova", "shadow_spiral"]
		"saruman":
			pool = ["orthanc_storm", "fire_fan", "shadow_spiral"]
		"sauron":
			pool = ["mace_quake", "lidless_eye", "mordor_spiral", "shadow_ambush"]
	current_attack = pool[randi() % pool.size()]
	telegraph_rad = 4.6 if current_attack in ["horn_wave", "mace_quake", "orthanc_storm", "lidless_eye"] else 3.2
	state = "windup"
	state_timer = 0.44 if phase == 1 else 0.36
	attack_cd = maxf(0.85, 1.55 - float(phase - 1) * 0.22)


func _execute_boss_attack(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	rig.trigger_attack(2, 0.36)
	var dmg: float = 24.0 + float(phase) * 4.0 + (8.0 if boss_id == "sauron" else (5.0 if boss_id == "saruman" else 0.0))
	var dist := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()

	match current_attack:
		"shield_charge":
			velocity = aim_dir * 20.0
			if dist <= 3.6:
				_hit_target(target, dmg * 1.15)
			if vfx != null:
				vfx.spawn_slash_arc(global_position, aim_yaw, 3.4, glow_color, 0.28)
		"royal_cleave", "mace_quake":
			var rad := 4.8 if current_attack == "mace_quake" else 3.6
			if dist <= rad:
				_hit_target(target, dmg * 1.25)
			if vfx != null:
				vfx.add_camera_shake(0.5)
				vfx.spawn_shockwave(global_position, rad, glow_color, 0.45)
			if current_attack == "mace_quake":
				AudioManager.play_sfx("slam", 0.05, -4.0)
				for i in range(8):
					_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 8.0), 14.0, dmg * 0.85, false)
		"horn_wave":
			AudioManager.play_sfx("boss_roar", 0.05, -5.0)
			if vfx != null:
				vfx.spawn_shockwave(global_position, 5.2, Color("#fde047"), 0.48)
			if dist <= 5.2:
				_hit_target(target, dmg)
			for i in range(6):
				_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 6.0), 13.5, dmg * 0.78, false)
		"javelin_fan", "fire_fan":
			var cnt := 5 if phase >= 2 else 3
			for i in range(cnt):
				var f := float(i) / float(maxi(1, cnt - 1)) - 0.5
				_fire_proj(aim_dir.rotated(Vector3.UP, f * 0.85), 16.5, dmg * 0.85, false)
		"morgul_blink", "shadow_ambush":
			global_position = Vector3(
				clampf(target.global_position.x - aim_dir.x * 2.0, -arena_half.x + 2.0, arena_half.x - 2.0),
				0.0,
				clampf(target.global_position.z - aim_dir.z * 2.0, -arena_half.y + 2.0, arena_half.y - 2.0)
			)
			invisible_timer = 0.0
			if Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length() <= 3.5:
				_hit_target(target, dmg * 1.15)
			if vfx != null:
				vfx.spawn_slash_arc(global_position, aim_yaw, 3.6, glow_color, 0.30)
		"wraith_nova":
			var cnt := 10 if phase >= 2 else 8
			for i in range(cnt):
				_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / float(cnt)), 13.5, dmg * 0.8, false)
		"orthanc_storm", "lidless_eye":
			if vfx != null:
				vfx.spawn_dome(telegraph_pos, 4.2, glow_color, 0.45)
			if Vector2(target.global_position.x - telegraph_pos.x, target.global_position.z - telegraph_pos.z).length() <= 4.3:
				_hit_target(target, dmg * 1.2)
			for i in range(3):
				_fire_proj(aim_dir.rotated(Vector3.UP, (float(i) - 1.0) * 0.25), 14.5, dmg * 0.82, true)
		"shadow_spiral", "mordor_spiral":
			spiral_angle += 0.48
			var spk := 10 if current_attack == "mordor_spiral" else 7
			for i in range(spk):
				_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, spiral_angle + TAU * float(i) / float(spk)), 14.5 if boss_id == "sauron" else 13.0, dmg * 0.82, false)


func _fire_proj(dir: Vector3, spd: float, dmg: float, homing: bool) -> void:
	if vfx == null:
		return
	vfx.spawn_projectile({
		"from_enemy": true, "pos": global_position + dir * (hit_radius + 0.4), "dir": dir,
		"speed": spd, "damage": dmg, "radius": 0.52, "color": glow_color, "accent": Color.WHITE,
		"shape": "enemy_orb", "homing": homing, "life": 2.8,
	})


func _hit_target(target: Node3D, dmg: float) -> void:
	if target.has_method("take_damage"):
		target.take_damage(dmg, global_position, self)


func take_hit(raw_dmg: float, is_crit: bool, color: Color, _source: String, kb_vec: Variant = Vector3.ZERO) -> void:
	if not alive:
		return
	aggro_hero_timer = 6.0
	if shield_immune:
		if vfx != null:
			vfx.spawn_floating_text(global_position, "IMMUNE!", Color("#94a3b8"), false)
		return
	var boss_mult := 1.0
	if is_instance_valid(hero_ref) and hero_ref.get("mods") is Dictionary:
		boss_mult = float(hero_ref.mods.get("boss_dmg_mult", 1.0))
	var final_dmg := maxf(1.0, raw_dmg * boss_mult)
	if invisible_timer > 0.0:
		invisible_timer = 0.0
	hp -= final_dmg
	var push: Vector3 = kb_vec if kb_vec is Vector3 else Vector3.ZERO
	rig.trigger_hit_recoil(push)
	if vfx != null:
		vfx.spawn_floating_text(global_position, ("%d!" % int(round(final_dmg))) if is_crit else str(int(round(final_dmg))), color, is_crit)
	if hp <= 0.0:
		alive = false
		if vfx != null:
			vfx.trigger_hit_stop(0.08)
			vfx.add_camera_shake(0.95)
			vfx.spawn_dome(global_position, 7.5, glow_color, 0.72)
			vfx.spawn_impact_burst(global_position + Vector3(0.0, 1.5, 0.0), glow_color, 26, 13.0)
		boss_defeated.emit(boss_id, self)
		queue_free()


func apply_burn(dps: float, _dur: float = 3.0) -> void:
	take_hit(dps * 0.4, false, Color("#ff7024"), "burn", Vector3.ZERO)


func apply_chill(_dur: float = 2.0) -> void:
	pass


func apply_stun(_dur: float = 0.4) -> void:
	pass
