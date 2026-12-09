extends CharacterBody3D
## Articulated 2.5D Tolkien Enemy & Elite Mini-Boss Unit (all 17 Enemies + 5 Mini-Bosses).
## Powered by TolkienCharacterRig3D with real leg stride, attack swings, 3D ground telegraph rings,
## knockback wall-slam crushes, Burn/Chill/Stun, and overhead 3D Armor + HP bars!

const RigScript := preload("res://src/3d/TolkienCharacterRig3D.gd")
const Props := preload("res://src/3d/MedievalProps3D.gd")

signal died(unit: Node3D, gold_drop: int, mithril_drop: int, is_miniboss: bool)

var enemy_id: String = "orc"
var display_name: String = "Moria Orc Raider"
var is_miniboss: bool = false
var visual_kind: String = "orc"

var max_hp: float = 94.0
var hp: float = 94.0
var max_armor: float = 0.0
var armor: float = 0.0
var move_speed: float = 5.2
var base_damage: float = 17.0
var hit_radius: float = 0.85
var attack_range: float = 4.6
var pref_dist: float = 0.0
var windup_time: float = 0.36
var attack_cd_base: float = 1.05
var proj_speed: float = 14.5
var attacks: Array = ["melee"]
var gold_drop: int = 4
var mithril_drop: int = 0
var body_color: Color = Color("#4e5d3e")
var accent_color: Color = Color("#8a3a2b")

var hero_ref: Node3D = null
var allies_ref: Array = []
var vfx: Node3D = null
var hunt_allies: bool = false
var aggro_hero_timer: float = 0.0

var rig: Node3D
var hp_bar_fill: MeshInstance3D
var armor_bar_fill: MeshInstance3D
var telegraph_ring: MeshInstance3D

var alive: bool = true
var state: String = "chase"
var state_timer: float = 0.0
var attack_cd: float = 0.65
var current_attack: String = "melee"
var aim_dir: Vector3 = Vector3.FORWARD
var aim_yaw: float = 0.0
var telegraph_pos: Vector3 = Vector3.ZERO
var telegraph_rad: float = 2.6

var kb_vel: Vector3 = Vector3.ZERO
var chill_timer: float = 0.0
var stun_timer: float = 0.0
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var burn_tick: float = 0.0
var spiral_angle: float = 0.0


func setup_from_def(def: Dictionary, act_scale: float = 1.0, mini: bool = false) -> void:
	is_miniboss = mini
	enemy_id = String(def.get("id", "orc"))
	visual_kind = String(def.get("visual", enemy_id))
	display_name = String(def.get("name", "Orc"))
	max_hp = float(def.get("hp", 90)) * act_scale
	hp = max_hp
	max_armor = float(def.get("armor", 0)) * act_scale
	armor = max_armor
	move_speed = float(def.get("speed", 160.0)) / 33.0
	base_damage = float(def.get("damage", 18)) * (0.92 + act_scale * 0.08)
	var px_r := float(def.get("radius", 20.0))
	hit_radius = clampf(px_r / 24.0, 0.72, 1.75)
	attack_range = float(def.get("range", 160.0)) / 31.0
	pref_dist = float(def.get("pref_dist", 0.0)) / 31.0
	windup_time = float(def.get("windup", 0.38))
	attack_cd_base = float(def.get("cd", 1.15))
	proj_speed = maxf(11.0, float(def.get("proj_speed", 420.0)) / 30.0)
	attacks = (def.get("attacks", ["melee"]) as Array).duplicate()
	gold_drop = int(def.get("gold", 4))
	mithril_drop = int(def.get("mithril", 0))
	body_color = def.get("color", Color("#4e5d3e"))
	accent_color = def.get("accent", Color("#8a3a2b"))
	attack_cd = randf_range(0.35, 0.95)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = hit_radius * 0.68
	cap.height = 1.65 * clampf(px_r / 21.0, 0.85, 1.75)
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)
	collision_layer = 4
	collision_mask = 1

	var scale_m := clampf(px_r / 21.0, 0.82, 1.75) * (1.22 if is_miniboss else 1.0)
	rig = RigScript.new()
	rig.build_enemy(visual_kind, body_color, accent_color, scale_m, is_miniboss)
	add_child(rig)

	# Overhead 3D HP & Armor Bar!
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0.0, 2.35 * scale_m, 0.0)
	add_child(bar_root)
	var bg_m := Props.mat(Color(0.04, 0.05, 0.08, 0.88), 0.9, 0.0, Color.BLACK, 0.0, 0.88)
	bg_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var hp_m := Props.mat(Color("#f59e0b") if is_miniboss else Color("#ef4444"), 0.5, 0.0, Color("#f59e0b") if is_miniboss else Color("#ef4444"), 0.8)
	hp_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	Props.add_mesh(bar_root, Props.box(Vector3(1.45, 0.14, 0.02)), bg_m, Vector3.ZERO, Vector3.ZERO, false)
	hp_bar_fill = Props.add_mesh(bar_root, Props.box(Vector3(1.38, 0.10, 0.03)), hp_m, Vector3(0.0, 0.0, 0.01), Vector3.ZERO, false)
	if max_armor > 0.0:
		var ar_m := Props.mat(Color("#fbbf24"), 0.4, 0.2, Color("#fbbf24"), 0.9)
		ar_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		armor_bar_fill = Props.add_mesh(bar_root, Props.box(Vector3(1.38, 0.07, 0.03)), ar_m, Vector3(0.0, 0.12, 0.01), Vector3.ZERO, false)

	# 3D Red Warning Telegraph Ring (hidden until attack windup!)
	var t_mesh := TorusMesh.new()
	t_mesh.inner_radius = 0.85
	t_mesh.outer_radius = 1.0
	var t_mat := Props.mat(Color("#ff491c"), 0.1, 0.0, Color("#ff491c"), 3.2, 0.72)
	telegraph_ring = Props.add_mesh(self, t_mesh, t_mat, Vector3(0.0, 0.08, 0.0), Vector3.ZERO, false)
	telegraph_ring.visible = false


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if vfx != null and vfx.hit_stop_timer > 0.0:
		return

	if aggro_hero_timer > 0.0:
		aggro_hero_timer -= delta
	if chill_timer > 0.0:
		chill_timer -= delta
	if burn_timer > 0.0:
		burn_timer -= delta
		burn_tick += delta
		if burn_tick >= 0.45:
			burn_tick -= 0.45
			take_hit(burn_dps * 0.45, false, Color("#ff7024"), "burn", Vector3.ZERO)
			if not alive:
				return

	# Physical Knockback + Wall-Slam Bonus Crush!
	if kb_vel.length() > 0.6:
		velocity = kb_vel
		var hit_wall := move_and_slide()
		global_position.y = 0.0
		kb_vel = kb_vel.move_toward(Vector3.ZERO, 34.0 * delta)
		if hit_wall and kb_vel.length() > 5.2:
			kb_vel = Vector3.ZERO
			stun_timer = maxf(stun_timer, 0.48)
			if vfx != null:
				vfx.trigger_hit_stop(0.04)
				vfx.add_camera_shake(0.32)
				vfx.spawn_floating_text(global_position, "WALL SLAM! +45", Color("#fde047"), true)
			take_hit(45.0, true, Color("#fde047"), "wall_slam", Vector3.ZERO)
			if not alive:
				return
		rig.update_animation(delta, 0.0, aim_yaw)
		return

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector3.ZERO
		telegraph_ring.visible = false
		rig.update_animation(delta, 0.0, aim_yaw)
		return

	var target := _pick_target()
	if target == null:
		velocity = Vector3.ZERO
		rig.update_animation(delta, 0.0, aim_yaw)
		return

	var to_t := Vector3(target.global_position.x - global_position.x, 0.0, target.global_position.z - global_position.z)
	var dist := to_t.length()
	var dir_to_t := to_t / maxf(dist, 0.001)
	aim_yaw = atan2(dir_to_t.x, dir_to_t.z)

	var chill_m := 0.62 if chill_timer > 0.0 else 1.0
	if attack_cd > 0.0:
		attack_cd -= delta * chill_m

	match state:
		"chase":
			telegraph_ring.visible = false
			var want_vel := Vector3.ZERO
			if pref_dist > 0.0:
				if dist > pref_dist + 1.2:
					want_vel = dir_to_t * move_speed * chill_m
				elif dist < pref_dist - 2.2:
					want_vel = -dir_to_t * move_speed * 0.72 * chill_m
				else:
					want_vel = Vector3(-dir_to_t.z, 0.0, dir_to_t.x) * move_speed * 0.45 * chill_m
			else:
				if dist > hit_radius + 0.95:
					want_vel = dir_to_t * move_speed * chill_m

			velocity = want_vel
			move_and_slide()
			global_position.y = 0.0
			if attack_cd <= 0.0 and dist <= attack_range:
				_begin_attack(target, dir_to_t)

		"windup":
			velocity = Vector3.ZERO
			state_timer -= delta * chill_m
			telegraph_ring.visible = true
			var frac := 1.0 - clampf(state_timer / maxf(0.05, windup_time), 0.0, 1.0)
			if current_attack in ["ground_aoe", "volcanic_cascade"]:
				telegraph_ring.global_position = Vector3(telegraph_pos.x, 0.08, telegraph_pos.z)
				telegraph_ring.scale = Vector3(telegraph_rad * (0.4 + frac * 0.6), 1.0, telegraph_rad * (0.4 + frac * 0.6))
			else:
				telegraph_ring.position = Vector3(0.0, 0.08, 0.0)
				telegraph_ring.scale = Vector3(telegraph_rad * (0.4 + frac * 0.6), 1.0, telegraph_rad * (0.4 + frac * 0.6))
			if state_timer <= 0.0:
				telegraph_ring.visible = false
				_execute_attack(target)
				state = "recover"
				state_timer = 0.28

		"recover":
			velocity = velocity.move_toward(Vector3.ZERO, 26.0 * delta)
			move_and_slide()
			global_position.y = 0.0
			state_timer -= delta
			if state_timer <= 0.0:
				state = "chase"

	var spd_r := clampf(Vector2(velocity.x, velocity.z).length() / maxf(1.0, move_speed), 0.0, 1.3)
	rig.update_animation(delta, spd_r, aim_yaw, false, 0.8 if state == "windup" else 0.0)


func _pick_target() -> Node3D:
	if hunt_allies and aggro_hero_timer <= 0.0:
		var best: Node3D = null
		var bd := 9999.0
		for a in allies_ref:
			if is_instance_valid(a) and a.get("alive"):
				var d := global_position.distance_to(a.global_position)
				if d < bd:
					bd = d
					best = a
		if best != null:
			return best
	if is_instance_valid(hero_ref) and hero_ref.get("hp") > 0:
		return hero_ref
	return null


func _begin_attack(target: Node3D, dir: Vector3) -> void:
	current_attack = String(attacks[randi() % attacks.size()])
	aim_dir = dir
	aim_yaw = atan2(dir.x, dir.z)
	telegraph_pos = target.global_position
	telegraph_rad = 3.8 if current_attack == "shockwave_ring" else (2.8 if current_attack in ["ground_aoe", "bomber", "cleave_aoe"] else 2.0)
	state = "windup"
	state_timer = windup_time * (0.9 if is_miniboss else 1.0)
	attack_cd = attack_cd_base * randf_range(0.88, 1.16)


func _execute_attack(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	rig.trigger_attack(randi() % 3, 0.30)
	var dmg := base_damage
	var dist := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()
	match current_attack:
		"melee", "lunge", "line_thrust":
			velocity = aim_dir * (13.0 if current_attack != "melee" else 7.5)
			if dist <= (3.6 if current_attack == "line_thrust" else 2.7) + hit_radius:
				_damage_target(target, dmg)
			if vfx != null:
				vfx.spawn_slash_arc(global_position, aim_yaw, 2.5, accent_color, 0.22)
		"cleave_aoe", "shockwave_ring":
			var rad := 4.0 if current_attack == "shockwave_ring" else 3.0
			if dist <= rad + hit_radius:
				_damage_target(target, dmg * 1.12)
			if vfx != null:
				vfx.spawn_shockwave(global_position, rad, accent_color, 0.36)
		"charge", "leap_aoe", "blink_slash":
			if current_attack == "blink_slash":
				global_position = target.global_position - aim_dir * 1.6
			else:
				velocity = aim_dir * 17.5
			if Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length() <= 2.9 + hit_radius:
				_damage_target(target, dmg * 1.1)
			if vfx != null:
				vfx.spawn_shockwave(global_position, 2.8, accent_color, 0.30)
		"bomber":
			AudioManager.play_sfx("barrel_boom", 0.08, -6.0)
			if vfx != null:
				vfx.spawn_shockwave(global_position, 3.8, Color("#ff6a1a"), 0.42)
				vfx.spawn_impact_burst(global_position, Color("#ff7722"), 16, 10.0)
			if dist <= 3.8:
				_damage_target(target, dmg * 1.35)
			take_hit(max_hp * 0.68, false, Color("#ff7722"), "self", Vector3.ZERO)
		"ground_aoe":
			if vfx != null:
				vfx.spawn_shockwave(telegraph_pos, telegraph_rad, accent_color, 0.42)
			if Vector2(target.global_position.x - telegraph_pos.x, target.global_position.z - telegraph_pos.z).length() <= telegraph_rad + 0.5:
				_damage_target(target, dmg * 1.08)
		"ranged_lead":
			_fire_proj(aim_dir, proj_speed, dmg, "enemy_arrow" if enemy_id in ["goblin_archer", "uruk_crossbow"] else "enemy_orb", false)
		"ranged_fan":
			var cnt := 3 if not is_miniboss else 5
			for i in range(cnt):
				var f := float(i) / float(maxi(1, cnt - 1)) - 0.5
				_fire_proj(aim_dir.rotated(Vector3.UP, f * 0.58), proj_speed, dmg * 0.85, "enemy_orb", false)
		"homing_wisp":
			_fire_proj(aim_dir, proj_speed * 0.82, dmg * 0.9, "enemy_orb", true)
		"nova_burst":
			var cnt := 8 if not is_miniboss else 12
			for i in range(cnt):
				_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / float(cnt)), proj_speed * 0.85, dmg * 0.82, "enemy_orb", false)
		"shadow_spiral":
			spiral_angle += 0.55
			for i in range(6):
				_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, spiral_angle + TAU * float(i) / 6.0), proj_speed * 0.9, dmg * 0.85, "enemy_orb", false)
		"mordor_barrage":
			for i in range(5):
				_fire_proj(aim_dir.rotated(Vector3.UP, (float(i) - 2.0) * 0.14), proj_speed, dmg * 0.85, "enemy_orb", false)
		"volcanic_cascade":
			if vfx != null:
				vfx.spawn_shockwave(telegraph_pos, 3.0, Color("#ff491c"), 0.42)
			if Vector2(target.global_position.x - telegraph_pos.x, target.global_position.z - telegraph_pos.z).length() <= 3.1:
				_damage_target(target, dmg * 1.1)
			for i in range(6):
				_fire_proj(Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 6.0), 12.5, dmg * 0.78, "enemy_orb", false)


func _fire_proj(dir: Vector3, spd: float, dmg: float, shape: String, homing: bool) -> void:
	if vfx == null:
		return
	vfx.spawn_projectile({
		"from_enemy": true, "pos": global_position + dir * (hit_radius + 0.35), "dir": dir,
		"speed": spd, "damage": dmg, "radius": 0.45, "color": accent_color, "accent": Color("#fef08a"),
		"shape": shape, "homing": homing, "life": 2.4,
	})


func _damage_target(target: Node3D, dmg: float) -> void:
	if target.has_method("take_damage"):
		target.take_damage(dmg, global_position, self)


func take_hit(raw_dmg: float, is_crit: bool, color: Color, source: String, kb_vec: Variant = Vector3.ZERO) -> void:
	if not alive:
		return
	if source != "burn" and source != "self":
		aggro_hero_timer = 5.5
	var final_dmg := maxf(1.0, raw_dmg)
	var shred := 0.0
	if is_instance_valid(hero_ref) and hero_ref.get("mods") is Dictionary:
		shred = float(hero_ref.mods.get("armor_shred", 0.0))

	if armor > 0.0:
		armor = maxf(0.0, armor - final_dmg * (1.0 + shred))
		hp -= final_dmg * 0.35
	else:
		hp -= final_dmg

	var push := Vector3.ZERO
	if kb_vec is Vector3:
		push = kb_vec
		push.y = 0.0
	rig.trigger_hit_recoil(push)
	if push.length() > 0.05 and not is_miniboss:
		kb_vel += push * (0.45 if hit_radius >= 1.3 else 0.95)

	_update_bars()
	if vfx != null:
		vfx.spawn_floating_text(global_position, ("%d!" % int(round(final_dmg))) if is_crit else str(int(round(final_dmg))), color, is_crit)

	if hp <= 0.0:
		alive = false
		if vfx != null:
			vfx.spawn_shockwave(global_position, hit_radius * 2.4, accent_color, 0.34)
			vfx.spawn_impact_burst(global_position + Vector3(0.0, 0.9, 0.0), accent_color, 14, 9.5)
		died.emit(self, gold_drop, mithril_drop, is_miniboss)
		queue_free()


func _update_bars() -> void:
	if hp_bar_fill != null:
		hp_bar_fill.scale.x = clampf(hp / maxf(1.0, max_hp), 0.01, 1.0)
	if armor_bar_fill != null:
		armor_bar_fill.visible = armor > 0.0
		armor_bar_fill.scale.x = clampf(armor / maxf(1.0, max_armor), 0.01, 1.0)


func apply_burn(dps: float, dur: float = 3.0) -> void:
	burn_dps = maxf(burn_dps, dps)
	burn_timer = maxf(burn_timer, dur)


func apply_chill(dur: float = 2.4) -> void:
	chill_timer = maxf(chill_timer, dur)


func apply_stun(dur: float = 0.65) -> void:
	stun_timer = maxf(stun_timer, dur * (0.5 if is_miniboss else 1.0))
