extends CharacterBody2D
## Animated Enemy & Elite Mini-Boss Unit supporting all 17 Tolkien enemy types + 5 Mini-Bosses.
## Features articulated animated body silhouettes, telegraph indicators, Armor & HP bars,
## Burn/Chill/Stun statuses, knockback wall-slams, and Mordor bullet-hell patterns.

const LPC := preload("res://src/world/LPCSpriteHelper.gd")

signal died(unit: Node2D, gold_drop: int, mithril_drop: int, is_miniboss: bool)
signal damaged_event(unit: Node2D, amount: int, is_crit: bool, color: Color)

var anim_sprite: AnimatedSprite2D = null
var weapon_sprite: AnimatedSprite2D = null
var overhead_bar: Node2D = null
var sprite_scale_val: float = 1.6
var current_anim_name: String = ""


class OverheadBarNode extends Node2D:
	var owner_unit: Node2D = null

	func _draw() -> void:
		if owner_unit == null or not is_instance_valid(owner_unit) or not bool(owner_unit.get("alive")):
			return
		var r: float = float(owner_unit.get("unit_radius"))
		var is_mb: bool = bool(owner_unit.get("is_miniboss"))
		var has_sp: bool = owner_unit.get("anim_sprite") != null
		var scl: float = float(owner_unit.get("sprite_scale_val"))
		var head_y: float = -(r * 0.95 + 28.0 * scl + 12.0) if has_sp else (-r - 22.0)
		var bw: float = maxf(42.0, r * 2.2)

		if is_mb:
			draw_colored_polygon(PackedVector2Array([
				Vector2(-13.0, head_y - 10.0), Vector2(-8.0, head_y - 23.0),
				Vector2(0.0, head_y - 15.0), Vector2(8.0, head_y - 23.0),
				Vector2(13.0, head_y - 10.0),
			]), Color("#fbbf24"))

		draw_rect(Rect2(-bw * 0.5 - 1.5, head_y - 1.5, bw + 3.0, 9.0), Color(0.04, 0.05, 0.08, 0.92))
		var hp_frac: float = clampf(float(owner_unit.get("hp")) / maxf(1.0, float(owner_unit.get("max_hp"))), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, head_y, bw * hp_frac, 6.0), Color("#f59e0b") if is_mb else Color("#ef4444"))
		var max_arm: float = float(owner_unit.get("max_armor"))
		var arm: float = float(owner_unit.get("armor"))
		if max_arm > 0.0 and arm > 0.0:
			var a_frac: float = clampf(arm / maxf(1.0, max_arm), 0.0, 1.0)
			draw_rect(Rect2(-bw * 0.5, head_y - 5.5, bw * a_frac, 3.8), Color("#fbbf24"))

var enemy_id: String = "orc"
var display_name: String = "Moria Orc Raider"
var subtitle: String = ""
var is_miniboss: bool = false
var visual_kind: String = "orc"

var max_hp: float = 94.0
var hp: float = 94.0
var max_armor: float = 0.0
var armor: float = 0.0
var move_speed: float = 168.0
var base_damage: float = 17.0
var unit_radius: float = 20.0
var attack_range: float = 140.0
var pref_dist: float = 0.0
var windup_time: float = 0.34
var attack_cd_base: float = 1.0
var proj_speed: float = 420.0
var attacks: Array = ["melee"]
var gold_drop: int = 4
var mithril_drop: int = 0
var body_color: Color = Color("#4e5d3e")
var accent_color: Color = Color("#8a3a2b")

var hero_ref: Node2D = null
var allies_ref: Array = []
var projectile_mgr: Node2D = null
var vfx_layer: Node2D = null
var hunt_allies: bool = false
var aggro_hero_timer: float = 0.0

var alive: bool = true
var state: String = "chase" # chase, windup, recover
var state_timer: float = 0.0
var attack_cd: float = 0.6
var current_attack: String = "melee"
var aim_dir: Vector2 = Vector2.RIGHT
var telegraph_pos: Vector2 = Vector2.ZERO
var telegraph_radius: float = 68.0

var kb_vel: Vector2 = Vector2.ZERO
var hit_flash: float = 0.0
var hitstun_timer: float = 0.0
var interrupt_immune_timer: float = 0.0
var hit_shake_timer: float = 0.0
var hurt_squash: float = 0.0
var hurt_dir_x: float = 1.0
var anim_phase: float = 0.0
var facing_x: float = 1.0
var chill_timer: float = 0.0
var stun_timer: float = 0.0
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var burn_tick_accum: float = 0.0
var spiral_angle: float = 0.0


func setup_from_def(def: Dictionary, act_scale: float = 1.0, mini: bool = false, dmg_scale: float = -1.0) -> void:
	is_miniboss = mini
	enemy_id = String(def.get("id", "orc"))
	visual_kind = String(def.get("visual", enemy_id))
	display_name = String(def.get("name", "Orc"))
	subtitle = String(def.get("subtitle", ""))
	max_hp = float(def.get("hp", 90)) * act_scale
	hp = max_hp
	max_armor = float(def.get("armor", 0)) * act_scale
	armor = max_armor
	move_speed = float(def.get("speed", 160.0))
	var eff_dmg_scale: float = dmg_scale if dmg_scale > 0.0 else (0.92 + act_scale * 0.08)
	base_damage = float(def.get("damage", 18)) * eff_dmg_scale
	unit_radius = float(def.get("radius", 20.0))
	attack_range = float(def.get("range", 160.0))
	pref_dist = float(def.get("pref_dist", 0.0))
	windup_time = float(def.get("windup", 0.36))
	attack_cd_base = float(def.get("cd", 1.15))
	proj_speed = float(def.get("proj_speed", 420.0))
	attacks = (def.get("attacks", ["melee"]) as Array).duplicate()
	var raw_gold: int = int(def.get("gold", 4))
	gold_drop = raw_gold if mini else maxi(2, int(round(float(raw_gold) * 0.55)))
	mithril_drop = int(def.get("mithril", 0))
	body_color = def.get("color", Color("#4e5d3e"))
	accent_color = def.get("accent", Color("#8a3a2b"))
	attack_cd = randf_range(0.35, 0.95)
	anim_phase = randf() * TAU

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = unit_radius * 0.85
	col.shape = shape
	add_child(col)
	collision_layer = 4
	collision_mask = 1

	# Attach handcrafted 64x64 4-directional LPC pixel-art AnimatedSprite2D for humanoid enemies!
	if not (visual_kind in ["warg", "crebain_swarm"]):
		var sheet_id := LPC.enemy_kind_to_sheet(visual_kind)
		var scl := clampf(unit_radius / 13.5, 1.45, 2.35) * (1.15 if is_miniboss else 1.0)
		sprite_scale_val = scl
		anim_sprite = LPC.make_animated_sprite(sheet_id, scl, -unit_radius * 0.95)
		add_child(anim_sprite)
		weapon_sprite = LPC.make_weapon_sprite(LPC.enemy_kind_to_weapon(visual_kind), scl, -unit_radius * 0.95)
		add_child(weapon_sprite)
		current_anim_name = "idle_down"

	# Always render HP/Armor bar & Mini-Boss crown ABOVE sprite (never hidden behind large enemies!)
	overhead_bar = OverheadBarNode.new()
	overhead_bar.owner_unit = self
	overhead_bar.z_index = 25
	add_child(overhead_bar)


func _process(delta: float) -> void:
	# Animate high-frequency impact shudder & squash-stretch recoil at 60fps EVEN during hitstop freeze-frames!
	if not alive:
		return
	if hit_shake_timer > 0.0 or hurt_squash > 0.0:
		hit_shake_timer = maxf(0.0, hit_shake_timer - delta)
		hurt_squash = maxf(0.0, hurt_squash - delta * 6.5)
		_apply_hurt_transform()


func _apply_hurt_transform() -> void:
	if anim_sprite == null:
		return
	var jx: float = sin(float(Time.get_ticks_msec()) * 0.16) * 6.5 * clampf(hit_shake_timer / 0.16, 0.0, 1.0) if hit_shake_timer > 0.0 else 0.0
	var sx: float = sprite_scale_val * (1.0 + hurt_squash * 0.28)
	var sy: float = sprite_scale_val * (1.0 - hurt_squash * 0.24)
	anim_sprite.position = Vector2(jx, -unit_radius * 0.95)
	anim_sprite.scale = Vector2(sx, sy)
	anim_sprite.rotation = hurt_dir_x * hurt_squash * 0.26
	LPC.sync_weapon_sprite(weapon_sprite, anim_sprite, current_anim_name)


func _physics_process(delta: float) -> void:
	if not alive:
		return

	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 5.2)
	if interrupt_immune_timer > 0.0:
		interrupt_immune_timer = maxf(0.0, interrupt_immune_timer - delta)
	if aggro_hero_timer > 0.0:
		aggro_hero_timer -= delta
	if chill_timer > 0.0:
		chill_timer -= delta
	if burn_timer > 0.0:
		burn_timer -= delta
		burn_tick_accum += delta
		if burn_tick_accum >= 0.45:
			burn_tick_accum -= 0.45
			take_hit(burn_dps * 0.45, false, Color("#ff7024"), "burn", 0.0)
			if not alive:
				return

	# Hitstun / Stagger Recovery Frames (with smooth knockback slide & wall-slam check!)
	if hitstun_timer > 0.0 or kb_vel.length() > 14.0:
		if hitstun_timer > 0.0:
			hitstun_timer = maxf(0.0, hitstun_timer - delta)
		if kb_vel.length() > 14.0:
			velocity = kb_vel
			var hit_wall := move_and_slide()
			kb_vel = kb_vel.move_toward(Vector2.ZERO, 1450.0 * delta)
			if hit_wall and kb_vel.length() > 200.0:
				kb_vel = Vector2.ZERO
				stun_timer = maxf(stun_timer, 0.48)
				take_hit(42.0, true, Color("#fde047"), "wall_slam", 0.0)
				if not alive:
					return
		else:
			velocity = Vector2.ZERO
		queue_redraw()
		return

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		queue_redraw()
		return

	var target := _pick_target()
	if target == null:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	var to_t: Vector2 = target.global_position - global_position
	var dist: float = to_t.length()
	var dir_to_t: Vector2 = to_t / maxf(dist, 0.001)
	if absf(dir_to_t.x) > 0.12:
		facing_x = 1.0 if dir_to_t.x >= 0.0 else -1.0

	var chill_mult: float = 0.64 if chill_timer > 0.0 else 1.0
	if attack_cd > 0.0:
		attack_cd -= delta * chill_mult

	match state:
		"chase":
			var desired_vel := Vector2.ZERO
			if pref_dist > 0.0:
				if dist > pref_dist + 40.0:
					desired_vel = dir_to_t * move_speed * chill_mult
				elif dist < pref_dist - 75.0:
					desired_vel = -dir_to_t * move_speed * 0.72 * chill_mult
				else:
					desired_vel = Vector2(-dir_to_t.y, dir_to_t.x) * move_speed * 0.42 * chill_mult
			else:
				if dist > unit_radius + 26.0:
					desired_vel = dir_to_t * move_speed * chill_mult

			velocity = desired_vel
			move_and_slide()
			if velocity.length() > 15.0:
				anim_phase += delta * (8.5 if move_speed > 195.0 else 6.6) * chill_mult

			if attack_cd <= 0.0 and dist <= attack_range:
				_begin_attack(target, dir_to_t)

		"windup":
			velocity = Vector2.ZERO
			state_timer -= delta * chill_mult
			if state_timer <= 0.0:
				_execute_attack(target)
				state = "recover"
				state_timer = 0.28

		"recover":
			velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
			move_and_slide()
			state_timer -= delta
			if state_timer <= 0.0:
				state = "chase"

	queue_redraw()


func _pick_target() -> Node2D:
	if hunt_allies and aggro_hero_timer <= 0.0:
		var best_ally: Node2D = null
		var best_d := 99999.0
		for a in allies_ref:
			if is_instance_valid(a) and a.get("alive"):
				var d := global_position.distance_to(a.global_position)
				if d < best_d:
					best_d = d
					best_ally = a
		if best_ally != null:
			return best_ally
	if is_instance_valid(hero_ref) and hero_ref.get("hp") > 0:
		return hero_ref
	return null


func _begin_attack(target: Node2D, dir: Vector2) -> void:
	current_attack = String(attacks[randi() % attacks.size()])
	aim_dir = dir
	telegraph_pos = target.global_position
	telegraph_radius = 78.0 if current_attack in ["ground_aoe", "bomber", "leap_aoe"] else (126.0 if current_attack == "shockwave_ring" else 68.0)
	state = "windup"
	state_timer = windup_time * (0.9 if is_miniboss else 1.0)
	attack_cd = attack_cd_base * randf_range(0.88, 1.16)


func _execute_attack(target: Node2D) -> void:
	if not is_instance_valid(target):
		return
	var dmg := base_damage
	match current_attack:
		"melee", "lunge", "line_thrust":
			velocity = aim_dir * (460.0 if current_attack != "melee" else 280.0)
			if global_position.distance_to(target.global_position) <= (118.0 if current_attack == "line_thrust" else 88.0) + unit_radius:
				_damage_target(target, dmg)
			if vfx_layer != null:
				vfx_layer.spawn_slash_arc(global_position + aim_dir * 24.0, aim_dir.angle(), 78.0, 1.4, accent_color)
		"cleave_aoe", "shockwave_ring":
			var rad := 132.0 if current_attack == "shockwave_ring" else 96.0
			if global_position.distance_to(target.global_position) <= rad + unit_radius:
				_damage_target(target, dmg * 1.12)
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, rad, accent_color, 5.0, 0.36)
		"charge", "leap_aoe", "blink_slash":
			if current_attack == "blink_slash":
				global_position = target.global_position - aim_dir * 52.0
			else:
				velocity = aim_dir * 620.0
			if global_position.distance_to(target.global_position) <= 95.0 + unit_radius:
				_damage_target(target, dmg * 1.1)
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, 86.0, accent_color, 4.0, 0.3)
		"bomber":
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, 118.0, Color("#ff6a1a"), 6.0, 0.45)
			AudioManager.play_sfx("barrel_boom", 0.08, -7.0)
			if global_position.distance_to(target.global_position) <= 122.0:
				_damage_target(target, dmg * 1.35)
			# Torch runner burns itself heavily on detonation
			take_hit(max_hp * 0.65, false, Color("#ff7722"), "self", 0.0)
		"ground_aoe":
			if vfx_layer != null:
				vfx_layer.spawn_ring(telegraph_pos, telegraph_radius, accent_color, 5.0, 0.42)
			if target.global_position.distance_to(telegraph_pos) <= telegraph_radius + 14.0:
				_damage_target(target, dmg * 1.08)
		"ranged_lead":
			_fire_enemy_proj(aim_dir, proj_speed, dmg, "enemy_arrow" if enemy_id in ["goblin_archer", "uruk_crossbow"] else "enemy_orb", 7.0, false)
		"ranged_fan":
			var count := 3 if not is_miniboss else 5
			var spread := 0.56
			for i in range(count):
				var frac := float(i) / float(maxi(1, count - 1)) - 0.5
				_fire_enemy_proj(aim_dir.rotated(frac * spread), proj_speed, dmg * 0.85, "enemy_orb", 7.0, false)
		"homing_wisp":
			_fire_enemy_proj(aim_dir, proj_speed * 0.85, dmg * 0.9, "enemy_orb", 8.5, true)
		"nova_burst":
			var count := 8 if not is_miniboss else 12
			for i in range(count):
				var ang := TAU * float(i) / float(count)
				_fire_enemy_proj(Vector2.from_angle(ang), proj_speed * 0.88, dmg * 0.82, "enemy_orb", 7.0, false)
		"shadow_spiral":
			spiral_angle += 0.55
			for i in range(6):
				var ang := spiral_angle + TAU * float(i) / 6.0
				_fire_enemy_proj(Vector2.from_angle(ang), proj_speed * 0.92, dmg * 0.85, "enemy_orb", 7.5, false)
		"mordor_barrage":
			for i in range(5):
				var frac := (float(i) - 2.0) * 0.14
				_fire_enemy_proj(aim_dir.rotated(frac), proj_speed, dmg * 0.85, "enemy_orb", 7.0, false)
		"volcanic_cascade":
			if vfx_layer != null:
				vfx_layer.spawn_ring(telegraph_pos, 84.0, Color("#ff491c"), 5.0, 0.42)
			if target.global_position.distance_to(telegraph_pos) <= 88.0:
				_damage_target(target, dmg * 1.1)
			for i in range(6):
				var ang := TAU * float(i) / 6.0
				_fire_enemy_proj(Vector2.from_angle(ang), 340.0, dmg * 0.78, "enemy_orb", 7.5, false)


func _fire_enemy_proj(dir: Vector2, spd: float, dmg: float, kind: String, rad: float, homing: bool) -> void:
	if projectile_mgr == null:
		return
	projectile_mgr.spawn_projectile({
		"pos": global_position + dir * (unit_radius + 6.0),
		"vel": dir.normalized() * spd,
		"damage": dmg,
		"radius": rad,
		"color": accent_color,
		"accent": Color("#fef08a"),
		"kind": kind,
		"from_enemy": true,
		"homing": homing,
		"life": 2.4,
	})


func _damage_target(target: Node2D, dmg: float) -> void:
	if target.has_method("take_damage"):
		target.take_damage(dmg, global_position, self)


func receive_combat_hit(payload: Dictionary) -> void:
	if not alive:
		return
	var raw_dmg: float = float(payload.get("damage", 15.0))
	var is_crit: bool = bool(payload.get("force_crit", false))
	var color: Color = payload.get("color", Color.WHITE)
	var source: String = String(payload.get("source", "attack"))
	var dir_v: Vector2 = payload.get("dir", Vector2.RIGHT)
	if dir_v.length() < 0.01:
		dir_v = Vector2(1.0 if facing_x >= 0.0 else -1.0, 0.0)
	else:
		dir_v = dir_v.normalized()
	var req_kb: float = float(payload.get("knockback", 180.0))
	var req_hitstun: float = float(payload.get("hitstun", 0.20))
	var req_stun: float = float(payload.get("stun", 0.0))
	var chill_d: float = float(payload.get("chill", 0.0))
	var burn_d: float = float(payload.get("burn_dps", 0.0))
	var crit_mult: float = float(payload.get("crit_mult", 1.68))

	if source != "burn" and source != "self":
		aggro_hero_timer = 5.5
	var final_dmg := maxf(1.0, raw_dmg * (crit_mult if is_crit and source != "burn" else 1.0))
	var armor_shred := float(payload.get("armor_shred", 0.0))
	if is_instance_valid(hero_ref) and hero_ref.get("mods") is Dictionary:
		armor_shred = maxf(armor_shred, float(hero_ref.mods.get("armor_shred", 0.0)))

	var had_armor: bool = armor > 0.0
	if had_armor:
		var a_dmg := final_dmg * (1.0 + armor_shred)
		armor = maxf(0.0, armor - a_dmg)
		hp -= final_dmg * 0.35
	else:
		hp -= final_dmg

	var armor_broken: bool = had_armor and armor <= 0.0
	if chill_d > 0.0:
		apply_chill(chill_d)
	if burn_d > 0.0:
		apply_burn(burn_d, 3.0)
	if req_stun > 0.0:
		apply_stun(req_stun)

	if source != "burn":
		hit_flash = 1.0
		hit_shake_timer = 0.16
		hurt_squash = 1.0
		hurt_dir_x = 1.0 if dir_v.x >= 0.0 else -1.0
		if vfx_layer != null:
			vfx_layer.spawn_burst(global_position + Vector2(0.0, -unit_radius * 0.6), color, 6 if not is_crit else 11, 180.0, 3.4, 0.22)

		if armor_broken:
			# Shattering Armor triggers a massive stagger & interrupts any attack windup!
			hitstun_timer = maxf(hitstun_timer, 0.65)
			if state == "windup":
				state = "chase"
				attack_cd = maxf(attack_cd, 0.55)
			apply_knockback(dir_v * maxf(req_kb, 310.0))
			GameEvents.hitstop_requested.emit(0.068, 8.5, true)
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(global_position, unit_radius * 3.0, Color("#fde047"), 0.38, 6.0)
				vfx_layer.spawn_text(global_position + Vector2(0.0, -unit_radius - 34.0), "ARMOR BREAK!", Color("#fde047"), 15, true)
		elif armor <= 0.0:
			# Unarmored enemies genuinely STAGGER and get interrupted out of attack windups (with brief anti-stunlock poise window)!
			var stun_scale: float = 0.55 if is_miniboss else (0.78 if unit_radius >= 32.0 else 1.0)
			var can_interrupt: bool = (interrupt_immune_timer <= 0.0) or (source in ["charged", "special"])
			if can_interrupt:
				hitstun_timer = maxf(hitstun_timer, req_hitstun * stun_scale)
				if state == "windup" and (not is_miniboss or req_hitstun >= 0.28):
					state = "chase"
					attack_cd = maxf(attack_cd, 0.38)
					interrupt_immune_timer = 0.72
			else:
				hitstun_timer = maxf(hitstun_timer, req_hitstun * stun_scale * 0.35)
			apply_knockback(dir_v * req_kb)
		else:
			# Armored poise resists full stagger, but still recoils slightly & shudders!
			apply_knockback(dir_v * (req_kb * 0.30))
		update_sprite_animation()

	if vfx_layer != null:
		vfx_layer.spawn_damage_number(global_position + Vector2(randf_range(-16.0, 16.0), -unit_radius - 12.0), int(round(final_dmg)), is_crit, color)
	damaged_event.emit(self, int(round(final_dmg)), is_crit, color)

	if hp <= 0.0:
		alive = false
		if source != "self" and source != "burn":
			GameEvents.hitstop_requested.emit(0.085 if is_miniboss else 0.056, 8.0 if is_miniboss else 4.5, true)
		if vfx_layer != null:
			vfx_layer.spawn_ring(global_position, unit_radius * 2.4, accent_color, 5.0, 0.34)
			vfx_layer.spawn_burst(global_position, color, 14 if is_miniboss else 9, 230.0, 4.2, 0.34)
		died.emit(self, gold_drop, mithril_drop, is_miniboss)
		queue_free()


func take_hit(raw_dmg: float, is_crit: bool, color: Color, source: String, dir_x: float = 0.0) -> void:
	var d_vec := Vector2(dir_x, randf_range(-0.22, 0.22)).normalized() if absf(dir_x) > 0.01 else Vector2(facing_x, 0.0)
	receive_combat_hit({
		"damage": raw_dmg,
		"force_crit": is_crit,
		"color": color,
		"source": source,
		"dir": d_vec,
		"knockback": 210.0 if absf(dir_x) > 0.01 else 140.0,
		"hitstun": 0.20 if source != "burn" else 0.0,
		"crit_mult": 1.0,
	})


func apply_burn(dps: float, duration: float = 3.2) -> void:
	burn_dps = maxf(burn_dps, dps)
	burn_timer = maxf(burn_timer, duration)


func apply_chill(duration: float = 2.4) -> void:
	chill_timer = maxf(chill_timer, duration)


func apply_stun(duration: float = 0.65) -> void:
	if is_miniboss:
		duration *= 0.5
	stun_timer = maxf(stun_timer, duration)


func apply_knockback(impulse: Vector2) -> void:
	var resist: float = 0.32 if is_miniboss else (0.45 if unit_radius >= 34.0 else 1.0)
	kb_vel += impulse * resist


func update_sprite_animation() -> void:
	if anim_sprite == null:
		return
	var look_ang := aim_dir.angle() if state == "windup" else (velocity.angle() if velocity.length() > 12.0 else aim_dir.angle())
	var dir_str := LPC.angle_to_dir(look_ang)
	var want_a := "idle_" + dir_str
	if hitstun_timer > 0.0 or stun_timer > 0.0:
		want_a = "hurt"
	elif state == "windup":
		if visual_kind in ["goblin_archer", "uruk_crossbow"]:
			want_a = "shoot_" + dir_str
		elif visual_kind in ["dunland_pyromancer", "haradrim_sorcerer", "barrow_wight", "moria_drummer"]:
			want_a = "cast_" + dir_str
		else:
			want_a = "slash_" + dir_str
	elif velocity.length() > 14.0:
		want_a = "walk_" + dir_str
	if current_anim_name != want_a or not anim_sprite.is_playing():
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(want_a):
			current_anim_name = want_a
			anim_sprite.play(want_a)
	if want_a == "hurt" and anim_sprite.frame > 2:
		anim_sprite.frame = 2
		anim_sprite.pause()
	if hit_flash > 0.45:
		anim_sprite.modulate = Color(2.8, 2.5, 2.3, 1.0)
	elif hit_flash > 0.08:
		anim_sprite.modulate = Color(1.9, 0.55, 0.55, 1.0)
	elif chill_timer > 0.0:
		anim_sprite.modulate = Color(0.75, 0.95, 1.3, 1.0)
	elif burn_timer > 0.0:
		anim_sprite.modulate = Color(1.35, 0.82, 0.65, 1.0)
	else:
		anim_sprite.modulate = Color.WHITE
	if weapon_sprite != null:
		weapon_sprite.visible = (want_a != "hurt")
	_apply_hurt_transform()


func _draw() -> void:
	var stride := sin(anim_phase)
	var bob := absf(stride) * 3.5
	var r := unit_radius

	# Windup telegraph warning!
	if state == "windup":
		var frac := 1.0 - clampf(state_timer / maxf(0.05, windup_time), 0.0, 1.0)
		if current_attack in ["ground_aoe", "volcanic_cascade"]:
			var local_tp := telegraph_pos - global_position
			draw_circle(local_tp, telegraph_radius * frac, Color(accent_color.r, accent_color.g, accent_color.b, 0.24))
			draw_arc(local_tp, telegraph_radius, 0.0, TAU, 32, Color("#ff491c", 0.92), 2.5, true)
		elif current_attack in ["cleave_aoe", "shockwave_ring", "bomber"]:
			draw_circle(Vector2.ZERO, telegraph_radius * frac, Color(1.0, 0.25, 0.15, 0.22))
			draw_arc(Vector2.ZERO, telegraph_radius, 0.0, TAU, 32, Color("#ff5c33", 0.9), 2.4, true)
		else:
			draw_line(Vector2.ZERO, aim_dir * (r + 58.0), Color(1.0, 0.35, 0.2, 0.45 + frac * 0.45), 3.0, true)

	# Ground shadow
	draw_circle(Vector2(0.0, r * 0.55), r * 0.9, Color(0.0, 0.0, 0.0, 0.42))

	# Status auras
	if chill_timer > 0.0:
		draw_arc(Vector2.ZERO, r + 5.0, 0.0, TAU, 24, Color("#67e8f9", 0.78), 2.5, true)
	if burn_timer > 0.0:
		draw_arc(Vector2.ZERO, r + 3.0, 0.0, TAU, 20, Color("#ff7024", 0.8), 2.5, true)
	if is_miniboss:
		draw_arc(Vector2(0.0, 4.0), r + 9.0, 0.0, TAU, 32, Color("#fbbf24", 0.7), 2.6, true)

	# Update 4-directional LPC AnimatedSprite2D state, hurt recoil frames & tint!
	update_sprite_animation()

	# Non-humanoid beasts (Warg / Crebain) use custom articulated silhouettes; humanoids use AnimatedSprite2D!
	if anim_sprite == null:
		var col := Color.WHITE if hit_flash > 0.25 else body_color
		var acc := Color.WHITE if hit_flash > 0.25 else accent_color
		var leg_l := Vector2(-r * 0.32, r * 0.45 + stride * 4.5)
		var leg_r := Vector2(r * 0.32, r * 0.45 - stride * 4.5)
		draw_line(Vector2(-r * 0.24, 0.0), leg_l, col.darkened(0.35), maxf(4.0, r * 0.24), true)
		draw_line(Vector2(r * 0.24, 0.0), leg_r, col.darkened(0.35), maxf(4.0, r * 0.24), true)
		if visual_kind == "warg":
			draw_circle(Vector2(-r * 0.3, -bob), r * 0.62, col)
			draw_circle(Vector2(r * 0.45 * facing_x, -r * 0.2 - bob), r * 0.54, col.lightened(0.08))
			draw_circle(Vector2(r * 0.62 * facing_x, -r * 0.32 - bob), 3.4, Color("#ef4444"))
		elif visual_kind == "crebain_swarm":
			var flap := sin(anim_phase * 2.2) * 10.0
			draw_polyline(PackedVector2Array([Vector2(-r, -bob + flap), Vector2(0.0, -bob - 6.0), Vector2(r, -bob + flap)]), col, 5.0, true)
			draw_circle(Vector2(0.0, -bob), r * 0.45, acc)

	if overhead_bar != null:
		overhead_bar.queue_redraw()
