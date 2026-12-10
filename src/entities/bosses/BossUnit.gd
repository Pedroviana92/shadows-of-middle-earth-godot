extends CharacterBody2D
const RunCatalog := preload("res://src/data/RunCatalog.gd")
const LPC := preload("res://src/world/LPCSpriteHelper.gd")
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
var hitstun_timer: float = 0.0
var hit_shake_timer: float = 0.0
var hurt_squash: float = 0.0
var hurt_dir_x: float = 1.0
var poise_meter: float = 0.0
var poise_threshold: float = 280.0
var stagger_cd: float = 0.0
var phase_invuln_timer: float = 0.0
var spiral_angle: float = 0.0
var split_count: int = 0
var barrier_triggers: int = 0
var ring_cooldown: float = 8.0
var anim_sprite: AnimatedSprite2D = null
var weapon_sprite: AnimatedSprite2D = null
var primary_weapon_frames: SpriteFrames = null
var bow_weapon_frames: SpriteFrames = null
var overhead_bar: Node2D = null
var boss_scale_val: float = 2.15
var current_anim_name: String = ""
var attack_vis_timer: float = 0.0
var attack_vis_mode: String = "slash"
var charge_active_timer: float = 0.0
var charge_hit_ids: Dictionary = {}
var combo_followup_timer: float = 0.0
var combo_target: Node2D = null
var boromir_bow_mode: bool = false


class BossOverheadBar extends Node2D:
	var owner_boss: Node2D = null

	func _draw() -> void:
		if owner_boss == null or not is_instance_valid(owner_boss) or not bool(owner_boss.get("alive")):
			return
		var r: float = float(owner_boss.get("boss_radius"))
		var scl: float = float(owner_boss.get("boss_scale_val"))
		var head_y: float = -(r * 1.15 + 29.0 * scl + 14.0)
		var bw: float = 88.0
		var hp_frac: float = clampf(float(owner_boss.get("hp")) / maxf(1.0, float(owner_boss.get("max_hp"))), 0.0, 1.0)
		var gcol: Color = owner_boss.get("glow_color") if owner_boss.get("glow_color") is Color else Color("#fbbf24")
		draw_rect(Rect2(-bw * 0.5 - 2.0, head_y - 2.0, bw + 4.0, 10.0), Color(0.05, 0.03, 0.06, 0.92))
		draw_rect(Rect2(-bw * 0.5, head_y, bw * hp_frac, 6.0), gcol)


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

	var sheet_id := LPC.enemy_kind_to_sheet(boss_id)
	var b_scale := 2.45 if boss_id == "sauron" else 2.15
	boss_scale_val = b_scale
	anim_sprite = LPC.make_animated_sprite(sheet_id, b_scale, -boss_radius * 1.15)
	add_child(anim_sprite)
	weapon_sprite = LPC.make_weapon_sprite(LPC.enemy_kind_to_weapon(boss_id), b_scale, -boss_radius * 1.15)
	primary_weapon_frames = weapon_sprite.sprite_frames
	if boss_id == "boromir":
		bow_weapon_frames = LPC.get_weapon_frames("bow")
	add_child(weapon_sprite)
	current_anim_name = "idle_down"

	overhead_bar = BossOverheadBar.new()
	overhead_bar.owner_boss = self
	overhead_bar.z_index = 25
	add_child(overhead_bar)
	poise_threshold = 340.0 if boss_id in ["saruman", "sauron"] else 265.0


func _process(delta: float) -> void:
	if not alive:
		return
	if hit_shake_timer > 0.0 or hurt_squash > 0.0:
		hit_shake_timer = maxf(0.0, hit_shake_timer - delta)
		hurt_squash = maxf(0.0, hurt_squash - delta * 6.5)
		_apply_boss_hurt_transform()


func _apply_boss_hurt_transform() -> void:
	if anim_sprite == null:
		return
	var jx: float = sin(float(Time.get_ticks_msec()) * 0.16) * 7.5 * clampf(hit_shake_timer / 0.16, 0.0, 1.0) if hit_shake_timer > 0.0 else 0.0
	var sx: float = boss_scale_val * (1.0 + hurt_squash * 0.22)
	var sy: float = boss_scale_val * (1.0 - hurt_squash * 0.18)
	anim_sprite.position = Vector2(jx, -boss_radius * 1.15)
	anim_sprite.scale = Vector2(sx, sy)
	anim_sprite.rotation = hurt_dir_x * hurt_squash * 0.18
	LPC.sync_weapon_sprite(weapon_sprite, anim_sprite, current_anim_name)


func _physics_process(delta: float) -> void:
	if not alive:
		return

	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 5.2)
	if stagger_cd > 0.0:
		stagger_cd = maxf(0.0, stagger_cd - delta)
	if phase_invuln_timer > 0.0:
		phase_invuln_timer = maxf(0.0, phase_invuln_timer - delta)
	if hitstun_timer > 0.0:
		hitstun_timer = maxf(0.0, hitstun_timer - delta)
		velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
		move_and_slide()
		queue_redraw()
		if overhead_bar != null:
			overhead_bar.queue_redraw()
		return
	if aggro_hero_timer > 0.0:
		aggro_hero_timer -= delta
	if invisible_timer > 0.0:
		invisible_timer -= delta
	if ring_cooldown > 0.0:
		ring_cooldown -= delta
	if attack_vis_timer > 0.0:
		attack_vis_timer = maxf(0.0, attack_vis_timer - delta)
		if attack_vis_timer <= 0.0 and boromir_bow_mode:
			boromir_bow_mode = false
			if weapon_sprite != null and primary_weapon_frames != null:
				weapon_sprite.sprite_frames = primary_weapon_frames

	# Live continuous hitbox during Boromir's charging sword lunge!
	if charge_active_timer > 0.0:
		charge_active_timer -= delta
		var dmg_c: float = (22.0 + float(phase) * 4.0) * 1.15
		for cand in _all_valid_targets():
			var cid: int = cand.get_instance_id()
			if not charge_hit_ids.has(cid) and global_position.distance_to(cand.global_position) <= boss_radius + 64.0:
				charge_hit_ids[cid] = true
				_hit_target(cand, dmg_c)
				if vfx_layer != null:
					vfx_layer.spawn_slash_arc(global_position + aim_dir * 32.0, aim_dir.angle(), 118.0, 1.8, glow_color)
		if charge_active_timer <= 0.0 and vfx_layer != null:
			vfx_layer.spawn_slash_arc(global_position + aim_dir * 34.0, aim_dir.angle(), 126.0, 2.0, glow_color)

	# Second strike of Boromir's Gondorian Twin-Slash Combo!
	if combo_followup_timer > 0.0:
		combo_followup_timer -= delta
		if combo_followup_timer <= 0.0:
			var t2: Node2D = combo_target if is_instance_valid(combo_target) else _pick_target()
			if t2 != null:
				aim_dir = (t2.global_position - global_position).normalized()
			velocity = aim_dir * 420.0
			attack_vis_mode = "slash"
			attack_vis_timer = 0.34
			AudioManager.play_sfx("heavy_slash", 0.08, -4.0)
			if vfx_layer != null:
				vfx_layer.spawn_slash_arc(global_position + aim_dir * 26.0, aim_dir.angle(), 146.0, 2.35, Color("#fef08a"))
			var dmg2: float = (22.0 + float(phase) * 4.0) * 1.15
			for cand in _all_valid_targets():
				if global_position.distance_to(cand.global_position) <= 152.0:
					_hit_target(cand, dmg2)

	# Phase escalations (earlier & more intense across Acts II-IV!)
	var hp_ratio := hp / maxf(1.0, max_hp)
	if not is_clone:
		var p2_thresh: float = 0.72 if boss_id in ["nazgul", "sauron"] else 0.68
		var p3_thresh: float = 0.42 if boss_id in ["nazgul", "sauron"] else 0.36
		if hp_ratio < p2_thresh and phase == 1:
			phase = 2
			_on_phase_change(2)
		elif hp_ratio < p3_thresh and phase == 2:
			phase = 3
			_on_phase_change(3)

		# Boss-specific periodic mechanics
		if boss_id == "boromir":
			summon_cd -= delta
			if summon_cd <= 0.0:
				summon_cd = 7.4 if phase == 1 else 5.8
				minions_requested.emit(["orc", "orc", "uruk_hai"] if phase >= 2 else ["orc", "orc"], true)
		elif boss_id == "sauron" and phase >= 2 and ring_cooldown <= 0.0 and invisible_timer <= 0.0:
			invisible_timer = 3.2
			ring_cooldown = 9.5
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
			var decel: float = 340.0 if charge_active_timer > 0.0 else 900.0
			velocity = velocity.move_toward(Vector2.ZERO, decel * delta)
			move_and_slide()
			global_position.x = clampf(global_position.x, -arena_half.x + 60.0, arena_half.x - 60.0)
			global_position.y = clampf(global_position.y, -arena_half.y + 60.0, arena_half.y - 60.0)
			state_timer -= delta
			if state_timer <= 0.0:
				state = "move"

	queue_redraw()
	if overhead_bar != null:
		overhead_bar.queue_redraw()


func _on_phase_change(new_phase: int) -> void:
	AudioManager.play_sfx("boss_roar", 0.05, -3.0)
	if vfx_layer != null:
		vfx_layer.spawn_ring(global_position, 190.0, glow_color, 7.0, 0.55)

	if boss_id == "nazgul" and split_count < 2:
		split_count += 1
		phase_invuln_timer = 0.85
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
		phase_invuln_timer = 1.0
		GameEvents.toast_requested.emit("* SAURON PHASE %d — THE EYE OF MORDOR BLAZES!" % new_phase, Color("#ff491c"))


func _all_valid_targets() -> Array:
	var out: Array = []
	if is_instance_valid(hero_ref) and float(hero_ref.get("hp")) > 0.0:
		out.append(hero_ref)
	for a in allies_ref:
		if is_instance_valid(a) and bool(a.get("alive")):
			out.append(a)
	return out


func _pick_target() -> Node2D:
	# Boromir actively fights the Hero when aggroed or nearby, otherwise pressures Frodo & Sam!
	if boss_id == "boromir":
		var hero_valid: bool = is_instance_valid(hero_ref) and float(hero_ref.get("hp")) > 0.0
		if hero_valid and (aggro_hero_timer > 0.0 or global_position.distance_to(hero_ref.global_position) < 290.0):
			return hero_ref
		for a in allies_ref:
			if is_instance_valid(a) and bool(a.get("alive")):
				return a
		if hero_valid:
			return hero_ref
		return null
	if is_instance_valid(hero_ref) and float(hero_ref.get("hp")) > 0.0:
		return hero_ref
	return null


func _begin_boss_attack(target: Node2D, dir: Vector2, dist: float) -> void:
	aim_dir = dir
	telegraph_pos = target.global_position
	var pool: Array[String] = []
	match boss_id:
		"boromir":
			if dist < 165.0:
				pool = ["sword_combo", "whirlwind_cleave", "horn_wave", "sword_combo"]
			else:
				pool = ["boromir_bow_shot", "boromir_bow_shot", "shield_charge", "horn_wave"]
		"nazgul":
			pool = ["morgul_blink", "wraith_nova", "shadow_spiral"]
		"saruman":
			pool = ["orthanc_storm", "fire_fan", "shadow_spiral"]
		"sauron":
			pool = ["mace_quake", "lidless_eye", "mordor_spiral", "shadow_ambush"]
	current_attack = pool[randi() % pool.size()]
	telegraph_radius = 158.0 if current_attack in ["horn_wave", "whirlwind_cleave", "mace_quake", "orthanc_storm", "lidless_eye"] else 108.0
	if boss_id == "boromir":
		boromir_bow_mode = (current_attack == "boromir_bow_shot")
		if weapon_sprite != null:
			weapon_sprite.sprite_frames = bow_weapon_frames if (boromir_bow_mode and bow_weapon_frames != null) else primary_weapon_frames
		attack_vis_mode = "shoot" if boromir_bow_mode else "slash"
	else:
		attack_vis_mode = "cast" if boss_id in ["saruman", "nazgul"] else "slash"
	state = "windup"
	state_timer = 0.40 if phase == 1 else 0.32
	attack_cd = maxf(0.80, 1.42 - float(phase - 1) * 0.22)


func _execute_boss_attack(target: Node2D) -> void:
	if not is_instance_valid(target):
		return
	aim_dir = (target.global_position - global_position).normalized()
	var dmg: float = 19.0 + float(phase) * 3.5
	if boss_id == "sauron":
		dmg += 10.0
	elif boss_id == "saruman":
		dmg += 6.0
	elif boss_id == "nazgul":
		dmg += 3.0
	if is_clone:
		dmg *= 0.55
	attack_vis_timer = 0.36

	match current_attack:
		"sword_combo":
			velocity = aim_dir * 450.0
			AudioManager.play_sfx("slash", 0.08, -4.0)
			if vfx_layer != null:
				vfx_layer.spawn_slash_arc(global_position + aim_dir * 28.0, aim_dir.angle(), 138.0, 2.1, glow_color)
			for cand in _all_valid_targets():
				if global_position.distance_to(cand.global_position) <= 148.0:
					_hit_target(cand, dmg)
			combo_target = target
			combo_followup_timer = 0.24
		"whirlwind_cleave":
			AudioManager.play_sfx("heavy_slash", 0.06, -3.0)
			var rad := 162.0
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, rad, glow_color, 7.0, 0.42)
				vfx_layer.spawn_slash_arc(global_position, aim_dir.angle(), rad, TAU * 0.94, Color("#fef08a"))
			for cand in _all_valid_targets():
				if global_position.distance_to(cand.global_position) <= rad:
					_hit_target(cand, dmg * 1.2)
		"boromir_bow_shot":
			AudioManager.play_sfx("arrow", 0.06, -3.0)
			var cnt := 5 if phase >= 2 else 3
			var spread := 0.56 if phase >= 2 else 0.42
			for i in range(cnt):
				var frac := float(i) / float(maxi(1, cnt - 1)) - 0.5
				_fire_arrow(aim_dir.rotated(frac * spread), 610.0, dmg * 0.85)
		"shield_charge":
			velocity = aim_dir * 700.0
			charge_active_timer = 0.42
			charge_hit_ids.clear()
			state_timer = 0.46
			AudioManager.play_sfx("heavy_slash", 0.08, -4.0)
			if vfx_layer != null:
				vfx_layer.spawn_slash_arc(global_position + aim_dir * 32.0, aim_dir.angle(), 118.0, 1.7, glow_color)
		"royal_cleave", "mace_quake":
			var rad := 148.0 if current_attack == "mace_quake" else 132.0
			for cand in _all_valid_targets():
				if global_position.distance_to(cand.global_position) <= rad:
					_hit_target(cand, dmg * 1.25)
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, rad, glow_color, 7.0, 0.45)
			if current_attack == "mace_quake":
				AudioManager.play_sfx("slam", 0.05, -4.0)
				for i in range(8):
					_fire_proj(Vector2.from_angle(TAU * float(i) / 8.0), 400.0, dmg * 0.85, false)
		"horn_wave":
			AudioManager.play_sfx("boss_roar", 0.05, -5.0)
			if vfx_layer != null:
				vfx_layer.spawn_ring(global_position, 178.0, Color("#fde047"), 6.0, 0.48)
			for cand in _all_valid_targets():
				if global_position.distance_to(cand.global_position) <= 178.0:
					_hit_target(cand, dmg)
			for i in range(8):
				_fire_proj(Vector2.from_angle(TAU * float(i) / 8.0), 410.0, dmg * 0.78, false)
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


func _fire_arrow(dir: Vector2, spd: float, dmg: float) -> void:
	if projectile_mgr == null:
		return
	projectile_mgr.spawn_projectile({
		"pos": global_position + dir * (boss_radius + 10.0),
		"vel": dir.normalized() * spd,
		"damage": dmg,
		"radius": 9.0,
		"color": Color("#fbbf24"),
		"accent": Color("#fef3c7"),
		"shape": "enemy_arrow",
		"kind": "enemy_arrow",
		"from_enemy": true,
		"homing": false,
		"life": 2.4,
	})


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


func receive_combat_hit(payload: Dictionary) -> void:
	if not alive:
		return
	var raw_dmg: float = float(payload.get("damage", 20.0))
	var is_crit: bool = bool(payload.get("force_crit", false))
	var color: Color = payload.get("color", Color.WHITE)
	var source: String = String(payload.get("source", "attack"))
	var dir_v: Vector2 = payload.get("dir", Vector2.RIGHT)
	var poise_d: float = float(payload.get("poise_dmg", 32.0))
	var crit_mult: float = float(payload.get("crit_mult", 1.68))

	aggro_hero_timer = 6.0 # Player hitting Boromir peels him from Frodo & Sam!
	if shield_immune or (phase_invuln_timer > 0.0 and source != "qa"):
		hit_shake_timer = 0.08
		if vfx_layer != null:
			vfx_layer.spawn_damage_number(global_position + Vector2(0.0, -boss_radius - 16.0), 0, false, Color("#94a3b8"))
		return

	var boss_mult := 1.0
	if is_instance_valid(hero_ref) and hero_ref.get("mods") is Dictionary:
		boss_mult = float(hero_ref.mods.get("boss_dmg_mult", 1.0))
	# Bosses resist Summon/Cast Power burst by 52% so epic boss fights stay tense and interactive!
	var summon_resist: float = 0.48 if source in ["troll_ally", "great_eagles", "oathbreakers", "rohirrim", "cast_power", "horn_of_helm"] else 1.0

	var final_dmg := maxf(1.0, raw_dmg * boss_mult * summon_resist * (crit_mult if is_crit and source != "burn" else 1.0))
	if invisible_timer > 0.0:
		invisible_timer = 0.0 # Striking Sauron breaks his Ring stealth!
	hp -= final_dmg

	if source != "burn":
		hit_flash = 1.0
		hit_shake_timer = 0.14
		hurt_squash = 0.85
		hurt_dir_x = 1.0 if dir_v.x >= 0.0 else -1.0
		if vfx_layer != null:
			vfx_layer.spawn_burst(global_position + Vector2(0.0, -boss_radius * 0.7), color, 8 if is_crit else 5, 190.0, 3.8, 0.24)
		# Accumulate Boss Poise -> triggers dramatic Stagger & interrupts windup without infinite stunlock!
		if stagger_cd <= 0.0:
			poise_meter += poise_d
			if poise_meter >= poise_threshold:
				poise_meter = 0.0
				stagger_cd = 4.2
				hitstun_timer = 0.48
				charge_active_timer = 0.0
				combo_followup_timer = 0.0
				state = "move"
				attack_cd = maxf(attack_cd, 0.65)
				velocity = dir_v.normalized() * 190.0
				GameEvents.hitstop_requested.emit(0.072, 10.0, true)
				if vfx_layer != null:
					vfx_layer.spawn_shockwave(global_position, boss_radius * 3.8, Color("#fde047"), 0.44, 7.0)
					vfx_layer.spawn_text(global_position + Vector2(0.0, -boss_radius - 38.0), "STAGGERED!", Color("#fde047"), 17, true)
		update_sprite_animation()

	if vfx_layer != null:
		vfx_layer.spawn_damage_number(global_position + Vector2(randf_range(-20.0, 20.0), -boss_radius - 14.0), int(round(final_dmg)), is_crit, color)

	if hp <= 0.0:
		alive = false
		GameEvents.hitstop_requested.emit(0.095, 12.0, true)
		if vfx_layer != null:
			vfx_layer.spawn_ring(global_position, 180.0, glow_color, 8.0, 0.65)
		boss_defeated.emit(boss_id, self)
		queue_free()


func take_hit(raw_dmg: float, is_crit: bool, color: Color, source: String, dir_x: float = 0.0) -> void:
	receive_combat_hit({
		"damage": raw_dmg,
		"force_crit": is_crit,
		"color": color,
		"source": source,
		"dir": Vector2(dir_x if absf(dir_x) > 0.01 else 1.0, 0.0),
		"poise_dmg": 28.0 if source != "burn" else 0.0,
		"crit_mult": 1.0,
	})


func apply_burn(dps: float, _dur: float = 3.0) -> void:
	take_hit(dps * 0.4, false, Color("#ff7024"), "burn", 0.0)


func apply_chill(_dur: float = 2.0) -> void:
	pass


func apply_stun(_dur: float = 0.4) -> void:
	pass


func apply_knockback(_imp: Vector2) -> void:
	pass


func update_sprite_animation() -> void:
	if anim_sprite == null:
		return
	var alpha := 0.22 if invisible_timer > 0.0 else 1.0
	var look_ang := aim_dir.angle() if (state == "windup" or attack_vis_timer > 0.0) else (velocity.angle() if velocity.length() > 10.0 else aim_dir.angle())
	var dir_str := LPC.angle_to_dir(look_ang)
	var want_a := "idle_" + dir_str
	if hitstun_timer > 0.0:
		want_a = "hurt"
	elif state == "windup" or attack_vis_timer > 0.0:
		want_a = attack_vis_mode + "_" + dir_str
	elif velocity.length() > 10.0:
		want_a = "walk_" + dir_str
	if current_anim_name != want_a or not anim_sprite.is_playing():
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(want_a):
			current_anim_name = want_a
			anim_sprite.play(want_a)
	if want_a == "hurt" and anim_sprite.frame > 2:
		anim_sprite.frame = 2
		anim_sprite.pause()
	if hit_flash > 0.45:
		anim_sprite.modulate = Color(2.8, 2.5, 2.3, alpha)
	elif hit_flash > 0.08:
		anim_sprite.modulate = Color(1.9, 0.55, 0.55, alpha)
	else:
		anim_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
	if weapon_sprite != null:
		weapon_sprite.visible = (want_a != "hurt")
	_apply_boss_hurt_transform()


func _draw() -> void:
	var alpha := 0.22 if invisible_timer > 0.0 else 1.0
	var bob := absf(sin(anim_phase)) * 4.0
	var r := boss_radius

	if state == "windup":
		var frac := 1.0 - clampf(state_timer / 0.40, 0.0, 1.0)
		if current_attack in ["orthanc_storm", "lidless_eye"]:
			var tp := telegraph_pos - global_position
			draw_circle(tp, telegraph_radius * frac, Color(glow_color.r, glow_color.g, glow_color.b, 0.22))
			draw_arc(tp, telegraph_radius, 0.0, TAU, 36, Color("#ff491c", 0.92), 3.0, true)
		elif current_attack in ["boromir_bow_shot", "shield_charge"]:
			draw_line(Vector2.ZERO, aim_dir * (260.0 if current_attack == "boromir_bow_shot" else 210.0), Color("#ff491c", 0.50 + frac * 0.45), 3.5, true)
		else:
			draw_circle(Vector2.ZERO, telegraph_radius * frac, Color(glow_color.r, glow_color.g, glow_color.b, 0.22))
			draw_arc(Vector2.ZERO, telegraph_radius, 0.0, TAU, 36, glow_color, 3.0, true)

	# Boss ground aura & shadow
	draw_circle(Vector2(0.0, r * 0.55), r * 1.15, Color(0.0, 0.0, 0.0, 0.45 * alpha))
	draw_arc(Vector2(0.0, 4.0), r + 10.0, 0.0, TAU, 36, Color(glow_color.r, glow_color.g, glow_color.b, 0.65 * alpha), 3.0, true)

	if shield_immune:
		draw_circle(Vector2.ZERO, r + 18.0, Color(1.0, 0.72, 0.28, 0.22))
		draw_arc(Vector2.ZERO, r + 18.0, 0.0, TAU, 36, Color("#ffe082", 0.95), 4.0, true)

	update_sprite_animation()
