extends CharacterBody3D
## Articulated 2.5D Playable Hero Controller powered by TolkienCharacterRig3D + CombatVFX3D!
## Features real 3D skeletal running stride, billowing cloak, 3-hit melee combos, drawn bow shots
## firing visible 3D feathered arrows, charged strikes, dashes, One Ring Unseen World,
## all 28 Hero x Weapon Signature Specials, all 5 Special Evolutions, and visceral hit-stop combat!

const RigScript := preload("res://src/3d/TolkienCharacterRig3D.gd")

signal hero_died()
signal hero_damaged(amount: int)
signal ring_toggled(active: bool)

var hero_data: Dictionary = {}
var weapon_data: Dictionary = {}
var affinity_data: Dictionary = {}
var special_data: Dictionary = {}
var mods: Dictionary = {}

# Live Vitals
var hp: float = 115.0
var max_hp: float = 115.0
var shield: float = 0.0
var death_defiances: int = 0
var has_one_ring: bool = false
var ring_active: bool = false
var ring_timer: float = 0.0
var ring_cd: float = 0.0
var ring_drain_accum: float = 0.0
var fury_timer: float = 0.0
var invuln_timer: float = 0.0
var dash_strike_window: float = 0.0
var perfect_dash_window: float = 0.0

var rig: Node3D
var aura_light: OmniLight3D
var vfx: Node3D = null
var camera_ref: Camera3D = null
var enemies_provider: Callable

# Combat & Animation State
var aim_dir: Vector3 = Vector3.FORWARD # Normalized XZ aim vector
var aim_yaw: float = 0.0
var combo_step: int = 0
var combo_reset_timer: float = 0.0
var attack_cd: float = 0.0
var attack_anim: float = 0.0
var special_cd: float = 0.0
var special_max_cd: float = 2.2
var cast_cd: float = 0.0
var cast_max_cd: float = 2.9
var dash_cd: float = 0.0
var dash_max_cd: float = 0.58
var dash_timer: float = 0.0
var dash_dir: Vector3 = Vector3.FORWARD

var is_charging: bool = false
var charge_time: float = 0.0
var charge_required: float = 0.48
var charge_ready: bool = false
var charge_pinged: bool = false
var footstep_timer: float = 0.0
var pending_specials: Array[Dictionary] = []

var input_locked: bool = false
var is_hub_mode: bool = true


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	rig = RigScript.new()
	add_child(rig)

	aura_light = OmniLight3D.new()
	aura_light.position = Vector3(0.0, 1.8, 0.0)
	aura_light.light_energy = 1.35
	aura_light.omni_range = 8.5
	add_child(aura_light)

	apply_loadout(
		String(SaveManager.current_save.get("selected_hero_id", "aragorn")),
		String(SaveManager.current_save.get("selected_weapon_id", "sword"))
	)


static func create_default_mods() -> Dictionary:
	return {
		"attack_dmg_mult": 1.0, "special_dmg_mult": 1.0, "cast_dmg_mult": 1.0,
		"boss_dmg_mult": 1.0, "charge_dmg_mult": 1.0, "charge_speed_mult": 1.0,
		"attack_speed_mult": 1.0, "move_speed_mult": 1.0, "dash_cd_mult": 1.0,
		"cast_cd_mult": 1.0, "special_cd_mult": 1.0, "special_area_mult": 1.0,
		"crit_chance": 0.0, "crit_mult": 1.75, "damage_reduction": 0.0,
		"incoming_dmg_mult": 1.0, "knockback_mult": 1.0, "armor_shred": 0.0,
		"burn_dps": 0.0, "chain_lightning": 0.0, "chill_sec": 0.0,
		"dash_nova_dmg": 0.0, "room_heal": 0, "room_shield": 0, "kill_heal": 0,
		"thorns_dmg": 0.0, "extra_proj": 0, "weapon_moveset": "", "special_moveset": "",
	}


func apply_loadout(hero_id: String, weapon_id: String, run_mods: Dictionary = {}) -> void:
	hero_data = DataRegistry.get_hero(hero_id)
	weapon_data = DataRegistry.get_weapon(weapon_id)
	affinity_data = DataRegistry.get_weapon_affinity(hero_data, weapon_id)
	special_data = DataRegistry.get_hero_weapon_special(hero_id, weapon_id)
	mods = run_mods if not run_mods.is_empty() else create_default_mods()

	var totals := DataRegistry.get_hero_mirror_totals(hero_id)
	max_hp = float(int(hero_data["max_hp"]) + int(totals["bonus_hp"]))
	hp = max_hp
	shield = float(mods.get("room_shield", 0))
	death_defiances = int(totals["extra_lives"])
	has_one_ring = bool(SaveManager.current_save.get("one_ring_unlocked", false) and SaveManager.current_save.get("equip_one_ring", false))

	if rig != null:
		rig.build_hero(hero_id, weapon_id)
	if aura_light != null:
		aura_light.light_color = hero_data["color"]
	special_cd = 0.0
	special_max_cd = float(weapon_data["special_cd"])
	cast_cd = 0.0
	cast_max_cd = float(weapon_data["cast_cd"])
	dash_cd = 0.0
	dash_max_cd = float(hero_data["dash_cd"])


func _physics_process(delta: float) -> void:
	if vfx != null and vfx.hit_stop_timer > 0.0:
		return

	attack_cd = maxf(0.0, attack_cd - delta)
	attack_anim = maxf(0.0, attack_anim - delta)
	special_cd = maxf(0.0, special_cd - delta)
	cast_cd = maxf(0.0, cast_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	fury_timer = maxf(0.0, fury_timer - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	dash_strike_window = maxf(0.0, dash_strike_window - delta)
	perfect_dash_window = maxf(0.0, perfect_dash_window - delta)
	ring_cd = maxf(0.0, ring_cd - delta)

	if ring_active:
		ring_timer -= delta
		ring_drain_accum += max_hp * 0.06 * delta
		if ring_drain_accum >= 1.0:
			var drain := int(floor(ring_drain_accum))
			ring_drain_accum -= float(drain)
			hp = maxf(1.0, hp - float(drain))
		if ring_timer <= 0.0 or hp <= 1.0:
			ring_active = false
			ring_cd = 12.0
			ring_toggled.emit(false)

	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0

	_update_pending_specials(delta)

	if input_locked:
		velocity = Vector3.ZERO
		is_charging = false
		rig.stealth_alpha = 0.45 if ring_active else 1.0
		rig.update_animation(delta, 0.0, aim_yaw, false, 0.0)
		return

	# 3D Ground-Plane Mouse Raycast Aiming (or Gamepad Right Stick)
	_update_aim_direction()

	var mv2 := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_vec := Vector3(mv2.x, 0.0, mv2.y)
	if InputDeviceManager.current_mode != "keyboard" and move_vec.length() > 0.25:
		if absf(Input.get_joy_axis(InputDeviceManager.active_joy_device, JOY_AXIS_RIGHT_X)) < 0.25:
			aim_dir = move_vec.normalized()
			aim_yaw = atan2(aim_dir.x, aim_dir.z)

	var base_speed := float(hero_data["move_speed"]) / 34.0 # ~9.2 m/s
	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_dir * (base_speed * 2.85)
	else:
		var spd := base_speed * float(mods.get("move_speed_mult", 1.0)) * (1.28 if ring_active else 1.0)
		if is_charging:
			spd *= 0.68
		velocity = move_vec * spd

	move_and_slide()
	global_position.y = 0.0

	# Running Footstep Dust Sparks
	var spd_ratio := clampf(Vector2(velocity.x, velocity.z).length() / maxf(1.0, base_speed), 0.0, 1.4)
	if spd_ratio > 0.12:
		footstep_timer -= delta
		if footstep_timer <= 0.0:
			footstep_timer = 0.18 if dash_timer <= 0.0 else 0.045
			if vfx != null:
				var dcol: Color = hero_data["color"] if dash_timer > 0.0 else Color("#cbd5e1")
				vfx.spawn_impact_burst(global_position + Vector3(0.0, 0.15, 0.0), dcol, 4 if dash_timer > 0.0 else 2, 3.2)

	# Combat Actions
	if Input.is_action_just_pressed("dash") and dash_cd <= 0.0:
		_perform_dash(move_vec)
	if Input.is_action_just_pressed("one_ring") and has_one_ring and not ring_active and ring_cd <= 0.0:
		ring_active = true
		ring_timer = 6.0
		ring_toggled.emit(true)
		AudioManager.play_sfx("boon", 0.03, -2.0)
		if vfx != null:
			vfx.spawn_shockwave(global_position, 5.2, Color("#fbbf24"), 0.45)
			vfx.spawn_floating_text(global_position, "THE UNSEEN WORLD!", Color("#fde047"), true)

	if Input.is_action_just_pressed("attack"):
		_perform_primary_attack()
		is_charging = true
		charge_time = 0.0
		charge_ready = false
		charge_pinged = false

	if is_charging and Input.is_action_pressed("attack"):
		charge_time += delta * float(mods.get("charge_speed_mult", 1.0))
		if charge_time >= charge_required and not charge_ready:
			charge_ready = true
			if not charge_pinged:
				charge_pinged = true
				AudioManager.play_sfx("charge_ready", 0.03, -5.0)
				if vfx != null:
					vfx.spawn_shockwave(global_position, 2.2, Color("#fde047"), 0.25)

	if is_charging and not Input.is_action_pressed("attack"):
		if charge_ready:
			_perform_charged_attack()
		is_charging = false
		charge_time = 0.0
		charge_ready = false

	if Input.is_action_just_pressed("special") and special_cd <= 0.0:
		_perform_signature_special()

	if Input.is_action_just_pressed("cast") and cast_cd <= 0.0:
		_perform_cast()

	rig.stealth_alpha = 0.48 if ring_active else (0.68 if invuln_timer > 0.0 else 1.0)
	rig.update_animation(delta, spd_ratio, aim_yaw, dash_timer > 0.0, clampf(charge_time / charge_required, 0.0, 1.0) if is_charging else 0.0)


func _update_aim_direction() -> void:
	if InputDeviceManager.current_mode == "keyboard":
		var cam := camera_ref if camera_ref != null else get_viewport().get_camera_3d()
		if cam != null:
			var mpos := get_viewport().get_mouse_position()
			var ro := cam.project_ray_origin(mpos)
			var rd := cam.project_ray_normal(mpos)
			if absf(rd.y) > 0.001:
				var t := -ro.y / rd.y
				if t > 0.0:
					var hit := ro + rd * t
					var diff := Vector3(hit.x - global_position.x, 0.0, hit.z - global_position.z)
					if diff.length() > 0.15:
						aim_dir = diff.normalized()
						aim_yaw = atan2(aim_dir.x, aim_dir.z)
	else:
		var r_stick := Vector2(
			Input.get_joy_axis(InputDeviceManager.active_joy_device, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(InputDeviceManager.active_joy_device, JOY_AXIS_RIGHT_Y)
		)
		if r_stick.length() > 0.25:
			aim_dir = Vector3(r_stick.x, 0.0, r_stick.y).normalized()
			aim_yaw = atan2(aim_dir.x, aim_dir.z)


func _perform_dash(move_vec: Vector3) -> void:
	dash_dir = move_vec.normalized() if move_vec.length() > 0.1 else aim_dir
	dash_timer = 0.16
	invuln_timer = 0.24
	perfect_dash_window = 0.13
	dash_strike_window = 1.6
	dash_max_cd = maxf(0.24, float(hero_data["dash_cd"]) * float(mods.get("dash_cd_mult", 1.0)))
	dash_cd = dash_max_cd
	AudioManager.play_sfx("dash", 0.06, -5.0)
	if vfx != null:
		vfx.spawn_shockwave(global_position, 2.2, hero_data["color"], 0.24)
		var nova_dmg := float(mods.get("dash_nova_dmg", 0.0))
		if nova_dmg > 0.0:
			vfx.spawn_shockwave(global_position, 4.4, Color("#fde047"), 0.34)
			_hit_enemies_area(global_position, 4.4, nova_dmg, Color("#fde047"), "dash_nova", false, 8.0)


func _perform_primary_attack() -> void:
	if attack_cd > 0.0:
		return
	var spd_mult := float(weapon_data["attack_spd"]) * float(affinity_data["spd_mult"]) * float(mods.get("attack_speed_mult", 1.0)) * (1.25 if ring_active else 1.0)
	attack_cd = maxf(0.14, 0.38 / maxf(0.4, spd_mult))
	attack_anim = 0.24
	combo_reset_timer = 0.9
	var cur_combo := combo_step
	combo_step = (combo_step + 1) % 3

	rig.trigger_attack(cur_combo, attack_cd * 0.92)
	var dmg := _calc_attack_damage(1.0 + (0.28 if cur_combo == 2 else 0.0))
	var w_id := String(weapon_data["id"])
	var grp := String(weapon_data["group"])
	var col: Color = weapon_data["color"]
	var wm := String(mods.get("weapon_moveset", ""))
	var extra_p := int(mods.get("extra_proj", 0))

	if grp == "bows":
		AudioManager.play_sfx("bow", 0.07, -4.0)
		var count := 1 + extra_p + (1 if w_id == "fire_shortbow" or wm == "bow_twin" else 0) + (2 if wm == "bow_fan" else 0)
		var spread := 0.24 if count >= 3 else 0.10
		var pierce := 4 if (w_id == "greatbow" or wm == "bow_rail") else 2
		var spd := 31.0 if (w_id == "greatbow" or wm == "bow_rail") else 25.0
		for i in range(count):
			var frac := (float(i) / float(maxi(1, count - 1)) - 0.5) if count > 1 else 0.0
			var d := aim_dir.rotated(Vector3.UP, frac * spread)
			if vfx != null:
				vfx.spawn_projectile({
					"team": "player", "pos": global_position + d * 0.85, "dir": d, "speed": spd,
					"damage": dmg * (0.72 if count >= 3 else (0.85 if count == 2 else 1.0)),
					"color": col, "accent": Color("#fef08a"), "shape": "arrow", "pierce": pierce,
					"radius": 0.58, "life": 1.15, "explosive_radius": 2.6 if (w_id == "fire_shortbow" or wm == "bow_rail") else 0.0,
					"burn_dps": float(mods.get("burn_dps", 0.0)), "chill": float(mods.get("chill_sec", 0.0)),
				})
	elif grp == "magic":
		AudioManager.play_sfx("magic", 0.08, -6.0)
		var count := 1 + extra_p + (2 if wm == "magic_tribolt" else 0)
		for i in range(count):
			var frac := (float(i) / float(maxi(1, count - 1)) - 0.5) if count > 1 else 0.0
			var d := aim_dir.rotated(Vector3.UP, frac * 0.34)
			if vfx != null:
				vfx.spawn_projectile({
					"team": "player", "pos": global_position + d * 0.9, "dir": d, "speed": 21.0,
					"damage": dmg * (0.74 if count >= 3 else 1.0), "color": col, "accent": Color.WHITE,
					"shape": "orb", "homing": true, "pierce": 2 if w_id == "starlight" else 1,
					"radius": 0.62, "life": 1.25, "explosive_radius": 2.5 if wm == "magic_nova" else 0.0,
					"burn_dps": float(mods.get("burn_dps", 0.0)), "chill": 2.4 if w_id == "starlight" else float(mods.get("chill_sec", 0.0)),
				})
	else:
		# High-Impact Melee Swing (Swords & Heavy Weapons!)
		var is_heavy := grp == "heavy"
		AudioManager.play_sfx("heavy_slash" if is_heavy else "slash", 0.08, -4.0)
		var reach := (float(weapon_data["attack_range"]) / 28.0) * (1.22 if wm in ["sword_whirlwind", "heavy_vortex"] else 1.0)
		# Forward lunge step on combo finisher!
		global_position += aim_dir * (0.45 if cur_combo == 2 else 0.18)
		if vfx != null:
			vfx.spawn_slash_arc(global_position, aim_yaw, reach, col, 0.24)
			if wm == "heavy_tremor" or w_id == "hammer":
				vfx.spawn_shockwave(global_position + aim_dir * (reach * 0.65), 3.6, col, 0.3)
			if w_id == "scimitar" or wm == "sword_waves":
				vfx.spawn_projectile({
					"team": "player", "pos": global_position + aim_dir * 0.9, "dir": aim_dir, "speed": 22.0,
					"damage": dmg * 0.62, "color": col, "accent": Color.WHITE, "shape": "crescent", "pierce": 3, "radius": 0.95, "life": 0.72,
				})
			if wm == "heavy_boomerang" and cur_combo == 1:
				vfx.spawn_projectile({
					"team": "player", "pos": global_position + aim_dir * 0.9, "dir": aim_dir, "speed": 21.0,
					"damage": dmg * 0.85, "color": col, "accent": Color.WHITE, "shape": "axe", "boomerang": true, "pierce": 8, "radius": 0.85, "life": 1.3,
				})
		_hit_enemies_cone(global_position, aim_dir, reach + 0.65, 1.0 if wm == "sword_whirlwind" else 0.35, dmg, col, "attack", cur_combo == 2, 11.0 if is_heavy else 7.5)


func _perform_charged_attack() -> void:
	var dmg := _calc_attack_damage(2.25 * float(mods.get("charge_dmg_mult", 1.0)))
	var col: Color = weapon_data["color"]
	rig.trigger_attack(2, 0.34)
	AudioManager.play_sfx("heavy_slash", 0.05, -2.0)
	if vfx != null:
		vfx.trigger_hit_stop(0.045)
		vfx.add_camera_shake(0.38, aim_dir)
		vfx.spawn_shockwave(global_position, 4.2, Color("#fde047"), 0.34)
		vfx.spawn_floating_text(global_position, "CHARGED STRIKE!", Color("#fde047"), true)
	if String(weapon_data["group"]) in ["bows", "magic"]:
		for i in range(3):
			var d := aim_dir.rotated(Vector3.UP, (float(i) - 1.0) * 0.14)
			if vfx != null:
				vfx.spawn_projectile({
					"team": "player", "pos": global_position + d * 0.9, "dir": d, "speed": 30.0,
					"damage": dmg * 0.75, "color": col, "accent": Color("#fde047"), "shape": "arrow" if String(weapon_data["group"]) == "bows" else "orb",
					"pierce": 4, "force_crit": true, "radius": 0.72, "life": 1.25, "explosive_radius": 2.8,
				})
	else:
		if vfx != null:
			vfx.spawn_slash_arc(global_position, aim_yaw, 4.8, Color("#fde047"), 0.32)
		_hit_enemies_area(global_position + aim_dir * 1.4, 4.8, dmg, Color("#fde047"), "charged", true, 14.0)


func _perform_cast() -> void:
	cast_max_cd = maxf(1.1, float(weapon_data["cast_cd"]) * float(mods.get("cast_cd_mult", 1.0)))
	cast_cd = cast_max_cd
	var dmg := float(weapon_data["cast_dmg"]) * float(affinity_data["dmg_mult"]) * float(mods.get("cast_dmg_mult", 1.0)) * (1.8 if ring_active else 1.0)
	var col: Color = weapon_data["color"]
	rig.trigger_attack(1, 0.28)
	AudioManager.play_sfx("magic", 0.05, -4.0)
	if vfx != null:
		vfx.add_camera_shake(0.24, aim_dir)
		for i in range(3):
			var d := aim_dir.rotated(Vector3.UP, (float(i) - 1.0) * 0.22)
			vfx.spawn_projectile({
				"team": "player", "pos": global_position + d * 0.9, "dir": d, "speed": 24.0,
				"damage": dmg, "color": col, "accent": Color.WHITE, "shape": "knife" if String(weapon_data["group"]) == "swords" else ("axe" if String(weapon_data["group"]) == "heavy" else "orb"),
				"homing": String(weapon_data["group"]) == "magic", "boomerang": String(weapon_data["id"]) == "axe",
				"pierce": 3, "radius": 0.72, "life": 1.15, "source": "cast",
			})


func _perform_signature_special() -> void:
	var spec := special_data
	special_max_cd = maxf(0.9, float(weapon_data["special_cd"]) * float(mods.get("special_cd_mult", 1.0)))
	special_cd = special_max_cd
	var dmg := float(weapon_data["special_dmg"]) * float(affinity_data["dmg_mult"]) * float(mods.get("special_dmg_mult", 1.0)) * float(spec["dmg_mult"]) * (2.1 if ring_active else 1.0)
	var area_m := float(mods.get("special_area_mult", 1.0))
	var evo := String(mods.get("special_moveset", ""))
	GameEvents.special_cast.emit(String(hero_data["id"]), String(weapon_data["id"]), spec)
	if vfx != null:
		vfx.spawn_floating_text(global_position, String(spec["shout"]), spec["color"], true)

	# Mid-Run Special Evolutions!
	if evo == "shadow_flash":
		var ox := global_position
		global_position += aim_dir * 4.2
		invuln_timer = maxf(invuln_timer, 0.36)
		if vfx != null:
			vfx.spawn_shockwave(ox, 4.2, Color("#c084fc"), 0.35)
		_hit_enemies_area(ox, 4.2, dmg * 0.55, Color("#c084fc"), "special", false, 8.0)
	elif evo == "vortex_pull":
		_pull_enemies(global_position, 8.0 * area_m)
	elif evo == "star_barrage" and vfx != null:
		for i in range(8):
			var d := Vector3.FORWARD.rotated(Vector3.UP, float(i) * TAU / 8.0)
			vfx.spawn_projectile({"team": "player", "pos": global_position, "dir": d, "speed": 22.0, "damage": dmg * 0.45, "color": spec["accent"], "shape": "crescent", "pierce": 2, "radius": 0.75, "life": 0.75, "source": "special"})

	_launch_special_archetype(spec, dmg, area_m, false)
	if evo == "twin_echo":
		pending_specials.append({"kind": "twin_echo", "timer": 0.42, "dmg": dmg * 0.65, "area_m": area_m, "spec": spec})


func _launch_special_archetype(spec: Dictionary, dmg: float, area_m: float, is_echo: bool) -> void:
	var col: Color = Color("#fde047") if is_echo else spec["color"]
	var acc: Color = Color.WHITE if is_echo else spec["accent"]
	var arch := String(spec["archetype"])
	rig.trigger_special(arch, 0.48)

	match arch:
		"charged_super_bow":
			AudioManager.play_sfx("beam", 0.04, -2.0)
			if vfx != null:
				vfx.trigger_hit_stop(0.05)
				vfx.add_camera_shake(0.55, -aim_dir)
				vfx.spawn_beam(global_position, aim_yaw, 24.0, 1.55 * area_m, col, acc, 0.52)
				vfx.spawn_shockwave(global_position, 3.2, acc, 0.34)
			_hit_enemies_beam(24.0, 1.8 * area_m, dmg, col, "special")
		"magic_dome":
			AudioManager.play_sfx("slam", 0.04, -2.0)
			var rad := 7.2 * area_m
			if vfx != null:
				vfx.trigger_hit_stop(0.055)
				vfx.add_camera_shake(0.65)
				vfx.spawn_dome(global_position, rad, col, 0.62)
			if String(hero_data["id"]) == "aragorn":
				hp = minf(max_hp, hp + 10.0)
				shield += 16.0
			elif String(hero_data["id"]) == "galadriel":
				shield += 24.0
			_hit_enemies_area(global_position, rad, dmg, col, "special", true, 14.0)
		"leap_slam":
			AudioManager.play_sfx("slam", 0.05, -2.0)
			if not is_echo:
				global_position += aim_dir * 3.6
			var rad := 6.4 * area_m
			if vfx != null:
				vfx.trigger_hit_stop(0.055)
				vfx.add_camera_shake(0.72)
				vfx.spawn_shockwave(global_position, rad, col, 0.48)
				vfx.spawn_impact_burst(global_position, col, 22, 12.0)
			_hit_enemies_area(global_position, rad, dmg, col, "special", true, 15.0)
		"ranger_double_fan", "sky_barrage":
			AudioManager.play_sfx("bow", 0.05, -3.0)
			for i in range(7):
				var frac := float(i) / 6.0 - 0.5
				var d := aim_dir.rotated(Vector3.UP, frac * 0.95)
				if vfx != null:
					vfx.spawn_projectile({"team": "player", "pos": global_position + d * 0.8, "dir": d, "speed": 26.0, "damage": dmg * 0.65, "color": col, "accent": acc, "shape": "arrow", "pierce": 2, "radius": 0.65, "life": 1.1, "source": "special"})
		_:
			# wide_sword_sweep / phantom_dash_slash
			AudioManager.play_sfx("heavy_slash", 0.05, -2.0)
			if arch == "phantom_dash_slash" and not is_echo:
				global_position += aim_dir * 4.2
				invuln_timer = maxf(invuln_timer, 0.35)
			var rad := 5.6 * area_m
			if vfx != null:
				vfx.trigger_hit_stop(0.05)
				vfx.add_camera_shake(0.55)
				vfx.spawn_slash_arc(global_position, aim_yaw, rad, col, 0.34)
				vfx.spawn_shockwave(global_position, rad, acc, 0.40)
			_hit_enemies_area(global_position, rad, dmg, col, "special", true, 13.0)


func _update_pending_specials(delta: float) -> void:
	for i in range(pending_specials.size() - 1, -1, -1):
		var ps := pending_specials[i]
		ps["timer"] = float(ps["timer"]) - delta
		if float(ps["timer"]) <= 0.0:
			pending_specials.remove_at(i)
			if String(ps["kind"]) == "twin_echo":
				if vfx != null:
					vfx.spawn_floating_text(global_position, "* PHANTOM ECHO!", Color("#fde047"), true)
				_launch_special_archetype(ps["spec"], float(ps["dmg"]), float(ps["area_m"]), true)


func take_damage(raw_amount: float, attacker_pos: Vector3 = Vector3.ZERO, attacker: Node = null) -> void:
	if is_hub_mode or hp <= 0.0:
		return
	if perfect_dash_window > 0.0:
		perfect_dash_window = 0.0
		dash_cd = minf(dash_cd, 0.14)
		dash_strike_window = 2.0
		AudioManager.play_sfx("crit", 0.04, -3.0)
		if vfx != null:
			vfx.trigger_hit_stop(0.04)
			vfx.spawn_shockwave(global_position, 3.2, Color("#7dd3fc"), 0.30)
			vfx.spawn_floating_text(global_position, "* PERFECT DASH!", Color("#7dd3fc"), true)
		return
	if invuln_timer > 0.0 or ring_active:
		return

	var dr := clampf(float(hero_data["armor"]) + float(mods.get("damage_reduction", 0.0)), 0.0, 0.65)
	var dmg := maxf(1.0, raw_amount * (1.0 - dr) * float(mods.get("incoming_dmg_mult", 1.0)))
	var recoil_dir := (global_position - attacker_pos)
	recoil_dir.y = 0.0
	if recoil_dir.length() < 0.05:
		recoil_dir = -aim_dir
	else:
		recoil_dir = recoil_dir.normalized()

	# Visceral Getting-Hit Feedback!
	invuln_timer = 0.55
	rig.trigger_hit_recoil(recoil_dir)
	global_position += recoil_dir * 0.55
	AudioManager.play_sfx("hurt", 0.06, -3.0)
	if vfx != null:
		vfx.trigger_hit_stop(0.048)
		vfx.add_camera_shake(0.58, recoil_dir)
		vfx.trigger_screen_flash(Color("#ef4444"), 0.52)
		vfx.spawn_impact_burst(global_position + Vector3(0.0, 1.0, 0.0), Color("#ef4444"), 12, 8.5, recoil_dir)

	var thorns := float(mods.get("thorns_dmg", 0.0))
	if thorns > 0.0 and attacker != null and is_instance_valid(attacker) and attacker.has_method("take_hit"):
		attacker.take_hit(thorns, false, Color("#a3e635"), "thorns", -recoil_dir)

	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
		if shield <= 0.0 and vfx != null:
			vfx.spawn_shockwave(global_position, 2.8, Color("#38bdf8"), 0.28)
			vfx.spawn_floating_text(global_position, "SHIELD BROKEN!", Color("#7dd3fc"), false)

	if dmg > 0.0:
		hp = maxf(0.0, hp - dmg)
		hero_damaged.emit(int(round(dmg)))
		if vfx != null:
			vfx.spawn_floating_text(global_position, "-%d" % int(round(dmg)), Color("#fca5a5"), true)

	if hp <= 0.0:
		if death_defiances > 0:
			death_defiances -= 1
			hp = round(max_hp * 0.42)
			invuln_timer = 2.0
			AudioManager.play_sfx("boon", 0.03, -2.0)
			if vfx != null:
				vfx.spawn_dome(global_position, 6.5, Color("#fbbf24"), 0.65)
				vfx.spawn_floating_text(global_position, "DEATH DEFIANCE!", Color("#fde047"), true)
		else:
			rig.is_dead = true
			hero_died.emit()


func _calc_attack_damage(mult: float) -> float:
	var dash_b := 1.25 if dash_strike_window > 0.0 else 1.0
	var ring_b := 1.9 if ring_active else 1.0
	return float(weapon_data["attack_dmg"]) * float(affinity_data["dmg_mult"]) * float(mods.get("attack_dmg_mult", 1.0)) * mult * dash_b * ring_b


func _get_targets() -> Array:
	return enemies_provider.call() if enemies_provider.is_valid() else []


func _pull_enemies(center: Vector3, rad: float) -> void:
	if vfx != null:
		vfx.spawn_shockwave(center, rad, Color("#c084fc"), 0.38)
	for en in _get_targets():
		if is_instance_valid(en) and en.get("alive") != false and en.get("is_dummy") != true:
			var d := Vector2(center.x - en.global_position.x, center.z - en.global_position.z).length()
			if d > 1.2 and d <= rad:
				en.global_position = en.global_position.lerp(center, 0.48)


func _apply_hit_to(en: Node3D, dmg: float, col: Color, source: String, force_crit: bool, kb: float) -> void:
	var cc := float(hero_data["crit_chance"]) + float(weapon_data["crit_chance"]) + float(mods.get("crit_chance", 0.0))
	var is_crit := force_crit or ring_active or randf() < cc
	var final_dmg := dmg * (float(mods.get("crit_mult", 1.75)) if is_crit else 1.0)
	var push := en.global_position - global_position
	push.y = 0.0
	push = push.normalized() if push.length() > 0.05 else aim_dir
	if en.has_method("take_hit"):
		en.take_hit(final_dmg, is_crit, col, source, push * kb)
	if float(mods.get("burn_dps", 0.0)) > 0.0 and en.has_method("apply_burn"):
		en.apply_burn(float(mods.get("burn_dps", 0.0)), 3.0)
	if float(mods.get("chill_sec", 0.0)) > 0.0 and en.has_method("apply_chill"):
		en.apply_chill(float(mods.get("chill_sec", 0.0)))
	if vfx != null:
		vfx.spawn_impact_burst(en.global_position + Vector3(0.0, 1.0, 0.0), col, 12 if is_crit else 7, 9.5 if is_crit else 6.5, push)
		if is_crit:
			vfx.trigger_hit_stop(0.036)
			vfx.add_camera_shake(0.28, push)
			AudioManager.play_sfx("crit", 0.06, -4.0)
		else:
			vfx.add_camera_shake(0.14, push)
			AudioManager.play_sfx("hit", 0.08, -6.0)


func _hit_enemies_area(center: Vector3, rad: float, dmg: float, col: Color, source: String, force_crit: bool, kb: float) -> void:
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("alive") == false:
			continue
		var er: float = float(en.get("hit_radius")) if en.get("hit_radius") != null else 0.95
		var d := Vector2(center.x - en.global_position.x, center.z - en.global_position.z).length()
		if d <= rad + er:
			_apply_hit_to(en, dmg, col, source, force_crit, kb)


func _hit_enemies_cone(center: Vector3, dir: Vector3, rad: float, min_dot: float, dmg: float, col: Color, source: String, force_crit: bool, kb: float) -> void:
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("alive") == false:
			continue
		var er: float = float(en.get("hit_radius")) if en.get("hit_radius") != null else 0.95
		var rel := Vector3(en.global_position.x - center.x, 0.0, en.global_position.z - center.z)
		var d := rel.length()
		if d <= rad + er:
			if min_dot >= 0.99 or d < 1.2 or rel.normalized().dot(dir) >= min_dot:
				_apply_hit_to(en, dmg, col, source, force_crit, kb)


func _hit_enemies_beam(length: float, width: float, dmg: float, col: Color, source: String) -> void:
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("alive") == false:
			continue
		var er: float = float(en.get("hit_radius")) if en.get("hit_radius") != null else 0.95
		var rel := Vector3(en.global_position.x - global_position.x, 0.0, en.global_position.z - global_position.z)
		var along := rel.dot(aim_dir)
		var perp := absf(rel.x * -aim_dir.z + rel.z * aim_dir.x)
		if along >= -0.8 and along <= length + er and perp <= width * 0.65 + er:
			_apply_hit_to(en, dmg, col, source, true, 12.0)
