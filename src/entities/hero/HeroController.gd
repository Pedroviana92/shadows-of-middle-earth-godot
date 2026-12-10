extends CharacterBody2D
## Playable Animated Painted 2D Hero Controller for both Rivendell Courtyard & Full Dungeon Combat!
## Features:
## - Real running/walking stride shader (hero_anim.gdshader) + footstep dust puffs + dash afterimages
## - Visible animated weapon swing / bow draw overlay + real physical flying projectiles (Arrows, Bolts, Knives, Crescents!)
## - Full Combat Stats (HP, Shield, Death Defiances, One Ring, Perfect Dash, Run Modifiers, 28 Hero x Weapon Specials, 5 Special Evolutions!)

const LPC := preload("res://src/world/LPCSpriteHelper.gd")

signal hero_died()
signal hero_damaged(amount: int)
signal ring_toggled(active: bool)
signal cast_power_triggered(power: Dictionary, origin: Vector2, aim_ang: float)

var equipped_cast_power: Dictionary = {}

var hero_data: Dictionary = {}
var weapon_data: Dictionary = {}
var affinity_data: Dictionary = {}
var special_data: Dictionary = {}

# Live Run Vitals & Combat Modifiers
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
var mods: Dictionary = {}

var anim_sprite: AnimatedSprite2D
var weapon_sprite: AnimatedSprite2D
var current_anim_name: String = "idle_down"
var shadow_poly: Polygon2D
var aura_light: PointLight2D
var vfx_layer: Node = null
var proj_manager: Node = null
var enemies_provider: Callable
var camera_shake_cb: Callable

var aim_angle: float = 0.0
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
var dash_dir: Vector2 = Vector2.RIGHT

var is_charging: bool = false
var charge_time: float = 0.0
var charge_required: float = 0.50
var charge_ready: bool = false
var charge_pinged: bool = false
var weapon_charges: int = 0
var max_weapon_charges: int = 0
var weapon_charge_regen: float = 0.0
var shot_counter: int = 0

var special_anim: Dictionary = {}
var pending_specials: Array[Dictionary] = []
var walk_phase: float = 0.0
var footstep_timer: float = 0.0
var flash_timer: float = 0.0
var hitstun_timer: float = 0.0
var hit_shake_timer: float = 0.0
var hurt_squash: float = 0.0
var hurt_kb_vel: Vector2 = Vector2.ZERO
var hurt_dir_x: float = 1.0
var input_locked: bool = false
var post_modal_lock_timer: float = 0.0
var _post_modal_move_timer: float = 0.0
var _wait_action_release: bool = false
var _wait_release_elapsed: float = 0.0
var is_hub_mode: bool = true
var r_stick_hold_timer: float = 0.0
var _prev_pad_r2: bool = false
var _prev_pad_l2: bool = false
var _prev_pad_sq: bool = false
var _prev_pad_tri: bool = false
var _prev_pad_cir: bool = false
var _prev_pad_dash: bool = false


func _sync_pad_prev_states() -> void:
	_prev_pad_r2 = InputDeviceManager.get_trigger_right() > 0.35
	_prev_pad_l2 = InputDeviceManager.get_trigger_left() > 0.35
	_prev_pad_sq = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_X)
	_prev_pad_tri = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_Y)
	_prev_pad_cir = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_B)
	_prev_pad_dash = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_A) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_LEFT_SHOULDER)


func _is_any_modal_overlapping_action_held() -> bool:
	if Input.is_action_pressed("dash") or Input.is_action_pressed("cast") or Input.is_action_pressed("attack") or Input.is_action_pressed("special") or Input.is_action_pressed("one_ring") or Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") or Input.is_action_pressed("interact"):
		return true
	if InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_A) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_B) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_X) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_Y) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_LEFT_SHOULDER) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_RIGHT_SHOULDER):
		return true
	if InputDeviceManager.get_trigger_right() > 0.35 or InputDeviceManager.get_trigger_left() > 0.35:
		return true
	return false


func absorb_post_modal_input(duration: float = 0.24) -> void:
	# Prevents panel confirm/cancel/nav buttons (Cross/A/Space, Circle/B/Esc, Click) from firing Dash/Cast/Attack when a modal closes!
	post_modal_lock_timer = maxf(post_modal_lock_timer, duration)
	_post_modal_move_timer = maxf(_post_modal_move_timer, minf(duration, 0.14))
	_wait_action_release = true
	_wait_release_elapsed = 0.0
	velocity = Vector2.ZERO
	dash_timer = 0.0
	is_charging = false
	charge_time = 0.0
	charge_ready = false
	charge_pinged = false
	_sync_pad_prev_states()
	Input.flush_buffered_events()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	col.shape = shape
	add_child(col)

	shadow_poly = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(20):
		var a := (float(i) / 20.0) * TAU
		pts.append(Vector2(cos(a) * 28.0, sin(a) * 13.0 + 4.0))
	shadow_poly.polygon = pts
	shadow_poly.color = Color(0.0, 0.0, 0.0, 0.48)
	add_child(shadow_poly)

	# Handcrafted 64x64 4-Directional Children-of-Morta / LPC Animated Pixel Sprite + Synchronized Hand-Wielded Weapon!
	anim_sprite = LPC.make_animated_sprite("aragorn", 1.72, -26.0)
	add_child(anim_sprite)
	weapon_sprite = LPC.make_weapon_sprite("sword", 1.72, -26.0)
	add_child(weapon_sprite)

	aura_light = PointLight2D.new()
	if ResourceLoader.exists("res://assets/sprites/vfx/light_radial.png"):
		aura_light.texture = load("res://assets/sprites/vfx/light_radial.png")
	aura_light.energy = 0.72
	aura_light.texture_scale = 1.75
	aura_light.position = Vector2(0, -24)
	add_child(aura_light)

	mods = create_default_mods()
	apply_loadout(SaveManager.current_save["selected_hero_id"], SaveManager.current_save["selected_weapon_id"])


static func create_default_mods() -> Dictionary:
	return {
		"attack_dmg_mult": 1.0,
		"special_dmg_mult": 1.0,
		"cast_dmg_mult": 1.0,
		"boss_dmg_mult": 1.0,
		"charge_dmg_mult": 1.0,
		"charge_speed_mult": 1.0,
		"attack_speed_mult": 1.0,
		"move_speed_mult": 1.0,
		"dash_cd_mult": 1.0,
		"cast_cd_mult": 1.0,
		"special_cd_mult": 1.0,
		"special_area_mult": 1.0,
		"crit_chance": 0.0,
		"crit_mult": 1.68,
		"damage_reduction": 0.0,
		"incoming_dmg_mult": 1.0,
		"knockback_mult": 1.0,
		"armor_shred": 0.0,
		"burn_dps": 0.0,
		"chain_lightning_dmg": 0.0,
		"chill_duration": 0.0,
		"dash_nova_dmg": 0.0,
		"dash_strike_bonus": 0.0,
		"room_heal": 0.0,
		"room_shield": 0.0,
		"kill_heal": 0.0,
		"thorns_dmg": 0.0,
		"bonus_projectiles": 0,
		"super_arrow_charges": 0,
		"super_arrow_dmg_mult": 1.0,
		"super_bolt_radius": 0.0,
		"super_bolt_dmg_mult": 1.0,
		"magic_arrow_dmg": 0.0,
		"weapon_moveset": "",
		"special_moveset": "",
	}


func apply_loadout(hero_id: String, weapon_id: String, run_mods: Dictionary = {}) -> void:
	hero_data = DataRegistry.get_hero(hero_id)
	var is_mythic: bool = bool(hero_data.get("is_mythic", false))
	var eff_weapon_id: String = String(hero_data.get("embedded_weapon_id", weapon_id)) if is_mythic else weapon_id
	if not is_mythic:
		var eq_check := DataRegistry.can_hero_equip_weapon(hero_id, eff_weapon_id)
		if not bool(eq_check.get("ok", true)):
			eff_weapon_id = String(hero_data.get("default_weapon_id", "sword"))
	weapon_data = DataRegistry.get_weapon(eff_weapon_id)
	affinity_data = DataRegistry.get_weapon_affinity(hero_data, eff_weapon_id)
	special_data = DataRegistry.get_hero_weapon_special(hero_id, eff_weapon_id)
	mods = run_mods if not run_mods.is_empty() else create_default_mods()

	var is_non_upgradeable: bool = bool(weapon_data.get("no_weapon_upgrades", false))
	if is_mythic:
		# Mythic Heroes operate at innate perfection (no Mirror shrine upgrades needed!)
		max_hp = float(int(hero_data["max_hp"]))
		death_defiances = 1
		if hero_id == "elrond":
			mods["room_shield"] = maxf(float(mods.get("room_shield", 0.0)), 18.0)
			mods["room_heal"] = maxf(float(mods.get("room_heal", 0.0)), 8.0)
		elif hero_id == "isildur":
			mods["room_shield"] = maxf(float(mods.get("room_shield", 0.0)), 14.0)
		elif hero_id == "radagast":
			mods["room_shield"] = maxf(float(mods.get("room_shield", 0.0)), 12.0)
			mods["room_heal"] = maxf(float(mods.get("room_heal", 0.0)), 6.0)
	else:
		var totals := DataRegistry.get_hero_mirror_totals(hero_id)
		max_hp = float(int(hero_data["max_hp"]) + int(totals["bonus_hp"]))
		death_defiances = int(totals["extra_lives"])

	if is_non_upgradeable:
		# Keep Unique & Mythic Embedded weapons pure — ignore weapon-charge shrine overrides!
		mods["bonus_projectiles"] = 0
		mods["extra_proj"] = 0
		mods["super_arrow_charges"] = 0
		mods["super_bolt_radius"] = 0.0
		mods["magic_arrow_dmg"] = 0.0
		if eff_weapon_id == "unique_tower_guard_blade":
			mods["damage_reduction"] = minf(0.45, float(mods.get("damage_reduction", 0.0)) + 0.18)

	hp = max_hp
	shield = float(mods.get("room_shield", 0.0))
	has_one_ring = bool(SaveManager.current_save.get("one_ring_unlocked", false) and SaveManager.current_save.get("equip_one_ring", false))

	if anim_sprite != null:
		anim_sprite.sprite_frames = LPC.get_character_frames(hero_id)
		var base_s := 1.56 if hero_id == "gimli" else 1.72
		anim_sprite.scale = Vector2(base_s, base_s)
		anim_sprite.play("idle_down")
		current_anim_name = "idle_down"
	if weapon_sprite != null:
		var wep_sheet := LPC.weapon_id_to_sheet(eff_weapon_id)
		weapon_sprite.sprite_frames = LPC.get_weapon_frames(wep_sheet)
		LPC.sync_weapon_sprite(weapon_sprite, anim_sprite, current_anim_name)
	aura_light.color = hero_data["color"]
	special_cd = 0.0
	special_max_cd = float(weapon_data["special_cd"])
	cast_max_cd = float(weapon_data["cast_cd"])
	dash_max_cd = float(hero_data["dash_cd"])
	special_anim = {}
	pending_specials.clear()
	max_weapon_charges = int(mods.get("super_arrow_charges", 0))
	if float(mods.get("super_bolt_radius", 0.0)) > 0.0:
		max_weapon_charges = maxi(max_weapon_charges, 2)
	if float(mods.get("magic_arrow_dmg", 0.0)) > 0.0:
		max_weapon_charges = maxi(max_weapon_charges, 2)
	weapon_charges = max_weapon_charges
	weapon_charge_regen = 0.0
	shot_counter = 0

	if vfx_layer != null:
		vfx_layer.spawn_shockwave(global_position, 82.0, hero_data["color"], 0.36, 5.0)
		vfx_layer.spawn_burst(global_position + Vector2(0, -26), hero_data["color"], 16, 150.0, 3.8)


func _process(delta: float) -> void:
	# Keep hurt shudder & elastic squash-stretch animating smoothly at 60fps EVEN during hitstop freeze-frames!
	if hit_shake_timer > 0.0 or hurt_squash > 0.0:
		hit_shake_timer = maxf(0.0, hit_shake_timer - delta)
		hurt_squash = maxf(0.0, hurt_squash - delta * 6.5)
		_apply_hurt_visual_offset()


func _apply_hurt_visual_offset() -> void:
	if anim_sprite == null:
		return
	var base_s := 1.56 if String(hero_data.get("id", "")) == "gimli" else 1.72
	var jx: float = sin(float(Time.get_ticks_msec()) * 0.14) * 6.0 * clampf(hit_shake_timer / 0.16, 0.0, 1.0) if hit_shake_timer > 0.0 else 0.0
	var sx: float = base_s * (1.0 + hurt_squash * 0.24)
	var sy: float = base_s * (1.0 - hurt_squash * 0.20)
	anim_sprite.position = Vector2(jx, -26.0)
	anim_sprite.scale = Vector2(sx, sy)
	anim_sprite.rotation = -hurt_dir_x * hurt_squash * 0.22
	LPC.sync_weapon_sprite(weapon_sprite, anim_sprite, current_anim_name)


func _physics_process(delta: float) -> void:
	attack_cd = maxf(0.0, attack_cd - delta)
	attack_anim = maxf(0.0, attack_anim - delta)
	special_cd = maxf(0.0, special_cd - delta)
	cast_cd = maxf(0.0, cast_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	fury_timer = maxf(0.0, fury_timer - delta)
	dash_strike_window = maxf(0.0, dash_strike_window - delta)
	perfect_dash_window = maxf(0.0, perfect_dash_window - delta)
	ring_cd = maxf(0.0, ring_cd - delta)
	flash_timer = maxf(0.0, flash_timer - delta)
	r_stick_hold_timer = maxf(0.0, r_stick_hold_timer - delta)
	if max_weapon_charges > 0 and weapon_charges < max_weapon_charges:
		weapon_charge_regen += delta
		if weapon_charge_regen >= 2.8:
			weapon_charge_regen = 0.0
			weapon_charges += 1
	if hitstun_timer > 0.0:
		hitstun_timer = maxf(0.0, hitstun_timer - delta)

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

	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0

	_update_pending_specials(delta)

	if input_locked:
		velocity = Vector2.ZERO
		is_charging = false
		_sync_pad_prev_states()
		_update_visual_animation(delta)
		queue_redraw()
		return

	if post_modal_lock_timer > 0.0:
		post_modal_lock_timer = maxf(0.0, post_modal_lock_timer - delta)
	if _post_modal_move_timer > 0.0:
		_post_modal_move_timer = maxf(0.0, _post_modal_move_timer - delta)
	if _wait_action_release:
		_wait_release_elapsed += delta
		if post_modal_lock_timer <= 0.0 and (not _is_any_modal_overlapping_action_held() or _wait_release_elapsed >= 0.60):
			_wait_action_release = false
	var actions_suppressed: bool = (post_modal_lock_timer > 0.0) or _wait_action_release

	# Player Hitstun / Recovery Frames: recoil backward & briefly stagger before next move (dash-cancel allowed in final 0.06s!)
	if hitstun_timer > 0.0:
		velocity = hurt_kb_vel
		hurt_kb_vel = hurt_kb_vel.move_toward(Vector2.ZERO, 1450.0 * delta)
		move_and_slide()
		var dash_cancel_pad: bool = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_A) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_LEFT_SHOULDER)
		if not actions_suppressed and hitstun_timer <= 0.06 and dash_cd <= 0.0 and (Input.is_action_just_pressed("dash") or (dash_cancel_pad and not _prev_pad_dash)):
			hitstun_timer = 0.0
			hurt_kb_vel = Vector2.ZERO
			_perform_dash(Input.get_vector("move_left", "move_right", "move_up", "move_down"))
		_sync_pad_prev_states()
		_update_visual_animation(delta)
		queue_redraw()
		return

	# Movement (WASD / Arrows / D-Pad / Left Stick across all connected pads)
	var move_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_vec.length() < 0.2:
		var ls := InputDeviceManager.get_best_left_stick()
		if ls.length() >= 0.22:
			move_vec = ls.limit_length(1.0)
	if _post_modal_move_timer > 0.0:
		move_vec = Vector2.ZERO

	# Aiming: Decoupled from visual prompt style!
	# - Mouse+Keyboard ALWAYS aims toward the cursor independently of WASD movement (even if PS5/Xbox prompts are locked!).
	# - Controller Right Stick aims 360° independently of Left Stick movement (with 0.45s hold so kiting & shooting never snaps back!).
	var r_stick := InputDeviceManager.get_best_right_stick()
	if r_stick.length() >= 0.22:
		InputDeviceManager.aim_source = "gamepad"
		aim_angle = _apply_controller_aim_assist(r_stick.angle())
		r_stick_hold_timer = 0.45
	elif InputDeviceManager.aim_source == "mouse":
		aim_angle = (get_global_mouse_position() - global_position).angle()
	elif r_stick_hold_timer <= 0.0 and move_vec.length() >= 0.24 and attack_anim <= 0.0 and not is_charging:
		aim_angle = _apply_controller_aim_assist(move_vec.angle())

	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_dir * (float(hero_data["dash_dist"]) / 0.16)
	else:
		var spd := float(hero_data["move_speed"]) * float(mods.get("move_speed_mult", 1.0)) * (1.28 if ring_active else 1.0)
		if is_charging:
			spd *= 0.72
		velocity = move_vec * spd

	move_and_slide()

	# Direct hardware rising-edge trigger/button polling alongside InputMap (guarantees PS5 DualSense & Xbox work across all Web browsers!)
	var r2_now: bool = InputDeviceManager.get_trigger_right() > 0.35
	var l2_now: bool = InputDeviceManager.get_trigger_left() > 0.35
	var sq_now: bool = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_X)
	var tri_now: bool = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_Y)
	var cir_now: bool = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_B)
	var dash_pad_now: bool = InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_A) or InputDeviceManager.is_any_joy_button_pressed(JOY_BUTTON_LEFT_SHOULDER)

	var attack_just: bool = (not actions_suppressed) and (Input.is_action_just_pressed("attack") or (r2_now and not _prev_pad_r2) or (sq_now and not _prev_pad_sq))
	var attack_held: bool = (not actions_suppressed) and (Input.is_action_pressed("attack") or r2_now or sq_now)
	var special_just: bool = (not actions_suppressed) and (Input.is_action_just_pressed("special") or (tri_now and not _prev_pad_tri))
	var cast_just: bool = (not actions_suppressed) and (Input.is_action_just_pressed("cast") or (cir_now and not _prev_pad_cir))
	var dash_just: bool = (not actions_suppressed) and (Input.is_action_just_pressed("dash") or (dash_pad_now and not _prev_pad_dash))
	var ring_just: bool = (not actions_suppressed) and (Input.is_action_just_pressed("one_ring") or (l2_now and not _prev_pad_l2))

	_prev_pad_r2 = r2_now
	_prev_pad_l2 = l2_now
	_prev_pad_sq = sq_now
	_prev_pad_tri = tri_now
	_prev_pad_cir = cir_now
	_prev_pad_dash = dash_pad_now

	if actions_suppressed:
		is_charging = false
		charge_time = 0.0
		charge_ready = false

	# Actions
	if dash_just and dash_cd <= 0.0:
		_perform_dash(move_vec)

	if ring_just and has_one_ring and not ring_active and ring_cd <= 0.0:
		ring_active = true
		ring_timer = 6.0
		AudioManager.play_sfx("boon", 0.03, -2.0)
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 150.0, Color("#fbbf24"), 0.45, 7.0)
			vfx_layer.spawn_text(global_position + Vector2(0, -64), "THE UNSEEN WORLD!", Color("#fde047"), 18, true)

	if attack_just:
		_perform_primary_attack()
		is_charging = true
		charge_time = 0.0
		charge_ready = false
		charge_pinged = false

	if is_charging and attack_held:
		charge_time += delta * float(mods.get("charge_speed_mult", 1.0))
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

	if special_just and special_cd <= 0.0:
		_perform_signature_special()

	if cast_just and cast_cd <= 0.0:
		_perform_cast()

	_update_visual_animation(delta)
	queue_redraw()


func _update_visual_animation(delta: float) -> void:
	var spd_ratio := clampf(velocity.length() / 280.0, 0.0, 1.35)
	if spd_ratio > 0.08:
		walk_phase += delta * (13.5 + spd_ratio * 3.5)
		footstep_timer -= delta
		if footstep_timer <= 0.0:
			footstep_timer = 0.20 if dash_timer <= 0.0 else 0.05
			if vfx_layer != null:
				# Crisp running footstep dust / dash trail particles!
				var dust_col := Color(hero_data["color"]) if dash_timer > 0.0 else Color("#cbd5e1", 0.65)
				vfx_layer.spawn_burst(global_position + Vector2(0, 4), dust_col, 4 if dash_timer > 0.0 else 2, 65.0, 3.8 if dash_timer > 0.0 else 2.6, 0.25)

	var lift := 0.0
	var extra_rot := 0.0
	var scale_boost := 1.0
	var facing_left := cos(aim_angle) < 0.0

	if not special_anim.is_empty():
		special_anim["timer"] -= delta
		if float(special_anim["timer"]) <= 0.0:
			special_anim.clear()
		else:
			var prog: float = 1.0 - (float(special_anim["timer"]) / maxf(0.01, float(special_anim["max_timer"])))
			var t := String(special_anim["type"])
			if t == "leap_slam":
				lift = sin(prog * PI) * 62.0
				extra_rot = (-0.16 if prog < 0.5 else 0.22) * (-1.0 if facing_left else 1.0)
			elif t == "magic_dome":
				lift = sin(minf(1.0, prog * 1.35) * PI) * 24.0
				scale_boost = 1.0 + sin(prog * PI) * 0.14
			elif t == "spin":
				scale_boost = 1.0 + sin(prog * PI) * 0.14
			elif t == "bow_charge":
				extra_rot = -0.10 * (-1.0 if facing_left else 1.0)
			elif t == "rush":
				extra_rot = 0.22 * (-1.0 if facing_left else 1.0)

	# Choose real 4-directional LPC pixel-art animation clip!
	var dir_str := LPC.angle_to_dir(aim_angle)
	if spd_ratio > 0.12 and attack_anim <= 0.0 and special_anim.is_empty() and not is_charging:
		dir_str = LPC.angle_to_dir(velocity.angle())
	var w_grp := String(weapon_data.get("group", "swords"))
	var want_anim := "idle_" + dir_str
	if hitstun_timer > 0.0:
		want_anim = "hurt"
	elif not special_anim.is_empty():
		var st := String(special_anim.get("type", ""))
		if st == "bow_charge":
			want_anim = "shoot_" + dir_str
		elif st == "magic_dome":
			want_anim = "cast_" + dir_str
		elif st == "spin":
			var spin_dirs := ["down", "left", "up", "right"]
			var s_idx := int(floor(walk_phase * 2.5 + float(Time.get_ticks_msec()) * 0.02)) % 4
			want_anim = "slash_" + spin_dirs[s_idx]
		else:
			want_anim = "slash_" + dir_str
	elif attack_anim > 0.0:
		if w_grp == "bows":
			want_anim = "shoot_" + dir_str
		elif w_grp == "magic":
			want_anim = "cast_" + dir_str
		else:
			want_anim = "slash_" + dir_str
	elif is_charging:
		want_anim = ("shoot_" if w_grp == "bows" else ("cast_" if w_grp == "magic" else "slash_")) + dir_str
	elif spd_ratio > 0.08:
		want_anim = "walk_" + dir_str

	if anim_sprite != null:
		var base_s := 1.56 if String(hero_data.get("id", "")) == "gimli" else 1.72
		var jx: float = sin(float(Time.get_ticks_msec()) * 0.14) * 6.0 * clampf(hit_shake_timer / 0.16, 0.0, 1.0) if hit_shake_timer > 0.0 else 0.0
		var sx: float = base_s * scale_boost * (1.0 + hurt_squash * 0.24)
		var sy: float = base_s * scale_boost * (1.0 - hurt_squash * 0.20)
		anim_sprite.position = Vector2(jx, -26.0 - lift)
		anim_sprite.rotation = extra_rot + (-hurt_dir_x * hurt_squash * 0.22)
		anim_sprite.scale = Vector2(sx, sy)
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(want_anim):
			if current_anim_name != want_anim or not anim_sprite.is_playing():
				current_anim_name = want_anim
				anim_sprite.play(want_anim)
			if want_anim == "hurt" and anim_sprite.frame > 2:
				anim_sprite.frame = 2
				anim_sprite.pause()
			anim_sprite.speed_scale = clampf(0.85 + spd_ratio * 0.45, 0.85, 1.5) if want_anim.begins_with("walk_") else 1.0
		var alpha := 0.48 if ring_active else (0.72 if invuln_timer > 0.0 else 1.0)
		if flash_timer > 0.10:
			anim_sprite.modulate = Color(2.6, 2.3, 2.1, alpha)
		elif flash_timer > 0.02:
			anim_sprite.modulate = Color(1.9, 0.55, 0.55, alpha)
		elif ring_active:
			anim_sprite.modulate = Color(1.1, 0.96, 0.55, alpha)
		else:
			anim_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
		if weapon_sprite != null:
			weapon_sprite.visible = (want_anim != "hurt")
		LPC.sync_weapon_sprite(weapon_sprite, anim_sprite, current_anim_name)

	var shadow_scale := maxf(0.42, 1.0 - lift * 0.01)
	shadow_poly.scale = Vector2(shadow_scale, shadow_scale)


func take_damage(raw_amount: float, attacker_pos: Vector2 = Vector2.ZERO, _attacker: Node = null) -> void:
	if is_hub_mode or hp <= 0.0:
		return
	# Perfect Dash ("Elven Shadow-Step") detection!
	if perfect_dash_window > 0.0:
		perfect_dash_window = 0.0
		dash_cd = minf(dash_cd, 0.15)
		dash_strike_window = 2.0
		AudioManager.play_sfx("crit", 0.04, -3.0)
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 92.0, Color("#7dd3fc"), 0.3, 5.0)
			vfx_layer.spawn_text(global_position + Vector2(0, -68), "* PERFECT DASH!", Color("#7dd3fc"), 16, true)
		return
	if invuln_timer > 0.0 or ring_active:
		return

	var dr := clampf(float(hero_data["armor"]) + float(mods.get("damage_reduction", 0.0)), 0.0, 0.52)
	var dmg := maxf(1.0, raw_amount * (1.0 - dr) * float(mods.get("incoming_dmg_mult", 1.0)))
	invuln_timer = 0.46
	flash_timer = 0.22
	# Player Hitstun / Recovery Frames & Directional Recoil scaled by incoming strike weight!
	var is_heavy_hit: bool = raw_amount >= 26.0
	var is_light_hit: bool = raw_amount < 16.0
	hitstun_timer = 0.22 if is_heavy_hit else (0.12 if is_light_hit else 0.16)
	hit_shake_timer = 0.17
	hurt_squash = 1.0
	is_charging = false
	charge_time = 0.0
	charge_ready = false
	if attacker_pos != Vector2.ZERO:
		var away: Vector2 = (global_position - attacker_pos).normalized()
		if away.length() < 0.01:
			away = Vector2.LEFT
		hurt_dir_x = 1.0 if away.x >= 0.0 else -1.0
		hurt_kb_vel = away * (330.0 if is_heavy_hit else (195.0 if is_light_hit else 255.0))
	GameEvents.hitstop_requested.emit(0.060 if is_heavy_hit else (0.038 if is_light_hit else 0.048), 9.0 if is_heavy_hit else 6.5, true)
	InputDeviceManager.rumble(0.55, 0.85 if is_heavy_hit else 0.6, 0.16)
	_update_visual_animation(0.0)

	# Shield absorbs first
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed

	if dmg > 0.0:
		hp = maxf(0.0, hp - dmg)
		hero_damaged.emit(int(round(dmg)))
		AudioManager.play_sfx("hit", 0.08, -3.0)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(7.0)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -56), "-%d" % int(round(dmg)), Color("#f87171"), 17, false)

	# Thorns retaliation
	if float(mods.get("thorns_dmg", 0.0)) > 0.0 and attacker_pos != Vector2.ZERO:
		_hit_enemies_area(global_position, 110.0, float(mods["thorns_dmg"]), Color("#86efac"), "thorns")

	if hp <= 0.0:
		if death_defiances > 0:
			death_defiances -= 1
			hp = round(max_hp * 0.42)
			invuln_timer = 1.6
			AudioManager.play_sfx("boon", 0.03, -1.0)
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(global_position, 220.0, Color("#fde047"), 0.6, 9.0)
				vfx_layer.spawn_text(global_position + Vector2(0, -76), "* DEATH DEFIANCE!", Color("#fde047"), 20, true)
			_hit_enemies_area(global_position, 220.0, 55.0, Color("#fde047"), "special", false, 320.0, 1.0)
		else:
			hero_died.emit()


func _perform_dash(move_vec: Vector2) -> void:
	dash_max_cd = float(hero_data["dash_cd"]) * float(mods.get("dash_cd_mult", 1.0))
	dash_cd = dash_max_cd
	dash_timer = 0.16
	invuln_timer = maxf(invuln_timer, 0.24)
	perfect_dash_window = 0.15
	dash_strike_window = 1.1
	dash_dir = move_vec.normalized() if move_vec.length() > 0.1 else Vector2.from_angle(aim_angle)
	AudioManager.play_sfx("dash", 0.08, -7.0)
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(global_position, 58.0, hero_data["color"], 0.26, 4.0)
		vfx_layer.spawn_burst(global_position + Vector2(0, -18), hero_data["color"], 12, 165.0, 3.8, 0.3)
	if float(mods.get("dash_nova_dmg", 0.0)) > 0.0:
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 125.0, Color("#7dd3fc"), 0.34, 6.0)
		_hit_enemies_area(global_position, 125.0, float(mods["dash_nova_dmg"]), Color("#7dd3fc"), "dash")


func _compute_attack_dmg(mult: float = 1.0) -> float:
	var ring_b := 2.2 if ring_active else 1.0
	var fury_b := 1.35 if fury_timer > 0.0 else 1.0
	var ds_b := 1.0 + (float(mods.get("dash_strike_bonus", 0.0)) if dash_strike_window > 0.0 else 0.0)
	return float(weapon_data["attack_dmg"]) * float(affinity_data["dmg_mult"]) * float(mods.get("attack_dmg_mult", 1.0)) * ring_b * fury_b * ds_b * mult


func _perform_primary_attack() -> void:
	if attack_cd > 0.0:
		return
	var spd := float(weapon_data["attack_spd"]) * float(affinity_data["spd_mult"]) * float(mods.get("attack_speed_mult", 1.0))
	attack_cd = 0.34 / maxf(0.5, spd)
	attack_anim = 0.22
	combo_step = (combo_step + 1) % 3
	combo_reset_timer = 0.9
	var dmg := _compute_attack_dmg(1.28 if combo_step == 2 else 1.0)
	dash_strike_window = 0.0
	var col: Color = weapon_data["color"]
	var wid := String(weapon_data["id"])
	var grp := String(weapon_data["group"])
	var w_move := String(mods.get("weapon_moveset", ""))

	if wid == "unique_mirkwood_starbow":
		# Legolas Unique Eldar Star-Bow: Piercing 3-arrow Starlight Fan + Homing Moon-Arrow every 3rd draw!
		AudioManager.play_sfx("bow", 0.08)
		shot_counter += 1
		for i in range(3):
			var off := (float(i) - 1.0) * 0.13
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + off, "speed": 900.0, "damage": dmg * 0.56,
					"color": col, "accent": Color.WHITE, "shape": "arrow", "pierce": 3, "radius": 12.0, "life": 1.1,
					"hitstun": 0.18, "hitstop": 0.026, "knockback": 135.0, "poise_dmg": 30.0, "shake": 3.0,
				})
		if shot_counter % 3 == 0 and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 26.0,
				"angle": aim_angle, "speed": 820.0, "damage": dmg * 0.95,
				"color": Color("#7dd3fc"), "accent": Color.WHITE, "shape": "arrow", "homing": true, "pierce": 3,
				"radius": 13.0, "life": 1.2, "chill": 2.2, "force_crit": true, "hitstun": 0.24, "hitstop": 0.036, "knockback": 180.0, "poise_dmg": 42.0, "shake": 4.2,
			})
		return

	if wid == "unique_staff_secret_fire":
		# Gandalf Unique Staff of the Secret Fire: Twin explosive homing Anor orbs + wide Glamdring arcane slashes!
		AudioManager.play_sfx("magic", 0.08, -6.0)
		for i in [-1, 1]:
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + float(i) * 0.14, "speed": 680.0, "damage": dmg * 0.68,
					"color": col, "accent": Color.WHITE, "shape": "orb", "homing": true, "pierce": 2,
					"explosive_radius": 82.0, "radius": 13.0, "life": 1.1, "burn_dps": 18.0,
					"hitstun": 0.22, "hitstop": 0.032, "knockback": 190.0, "poise_dmg": 36.0, "shake": 4.0,
				})
		if combo_step == 2:
			if vfx_layer != null:
				vfx_layer.spawn_grand_slash(global_position, aim_angle, 146.0, 2.5, col, Color.WHITE, 0.24, 1.0)
			_hit_enemies_arc(global_position, aim_angle, 152.0, 2.5, dmg * 0.9, col, "attack")
		return

	if wid == "unique_nenya_star_scepter":
		# Galadriel Unique Scepter of Nenya: 3 piercing frost-starlight prisms + heals +2 HP on combo finisher!
		AudioManager.play_sfx("magic", 0.08, -7.0)
		for i in range(3):
			var off := (float(i) - 1.0) * 0.16
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + off, "speed": 740.0, "damage": dmg * 0.54,
					"color": col, "accent": Color.WHITE, "shape": "orb", "homing": true, "pierce": 3,
					"radius": 12.0, "life": 1.1, "chill": 2.8,
					"hitstun": 0.18, "hitstop": 0.026, "knockback": 140.0, "poise_dmg": 28.0, "shake": 2.8,
				})
		if combo_step == 2:
			hp = minf(max_hp, hp + 2.0)
		return

	if wid == "mythic_rhosgobel_staff":
		# Radagast Mythic Embedded Staff: Twin homing woodland orbs + swooping woodland hawk duo every 2nd cast!
		AudioManager.play_sfx("magic", 0.08, -7.0)
		shot_counter += 1
		for i in [-1, 1]:
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + float(i) * 0.14, "speed": 720.0, "damage": dmg * 0.66,
					"color": col, "accent": Color("#fde047"), "shape": "orb", "homing": true, "pierce": 2,
					"radius": 12.0, "life": 1.15, "chill": 1.6,
					"hitstun": 0.18, "hitstop": 0.026, "knockback": 150.0, "poise_dmg": 30.0, "shake": 3.0,
				})
		if shot_counter % 2 == 0 and proj_manager != null:
			for h_side in [-0.36, 0.36]:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle + h_side) * 30.0,
					"angle": aim_angle + h_side * 0.5, "speed": 880.0, "damage": dmg * 0.55,
					"color": Color("#fde047"), "accent": Color("#86efac"), "shape": "arrow", "homing": true, "pierce": 3,
					"radius": 13.0, "life": 1.25, "hitstun": 0.22, "hitstop": 0.030, "knockback": 180.0, "poise_dmg": 34.0, "shake": 3.4,
				})
		return

	if wid in ["unique_narsil_reforged", "unique_khazad_twin_axes", "unique_tower_guard_blade", "mythic_narsil_king", "mythic_hadhafang_vilya"]:
		# Bespoke Melee Movesets for Unique Hero Relics & Mythic Embedded Blades!
		AudioManager.play_sfx("heavy_slash" if combo_step == 2 else "slash", 0.08)
		var rng := float(weapon_data["attack_range"])
		var is_full_spin := (combo_step == 2) or (wid == "unique_khazad_twin_axes")
		var spread := TAU * 0.96 if is_full_spin else 2.25
		if vfx_layer != null:
			vfx_layer.spawn_grand_slash(global_position, aim_angle, rng, spread, col, Color.WHITE, 0.24, 1.0 if combo_step % 2 == 0 else -1.0)
			if wid == "unique_khazad_twin_axes":
				vfx_layer.spawn_grand_slash(global_position, aim_angle + PI, rng * 0.92, spread, Color("#fde047"), col, 0.22, -1.0)
		_hit_enemies_arc(global_position, aim_angle, rng + 32.0, spread, dmg, col, "attack")

		if wid == "unique_narsil_reforged" and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 28.0,
				"angle": aim_angle, "speed": 800.0, "damage": dmg * 0.72, "color": col, "accent": Color.WHITE,
				"shape": "crescent", "pierce": 4, "radius": 16.0, "life": 0.72, "burn_dps": 14.0,
			})
		elif wid == "unique_khazad_twin_axes" and combo_step % 2 == 0 and proj_manager != null:
			for side in [-0.24, 0.24]:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + side, "speed": 680.0, "damage": dmg * 0.65,
					"color": col, "accent": Color("#fde047"), "shape": "axe", "boomerang": true, "pierce": 6, "radius": 16.0, "life": 1.1,
				})
		elif wid == "unique_tower_guard_blade" and combo_step == 2:
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(global_position, 180.0, Color("#fde047"), 0.36, 7.0)
			_hit_enemies_area(global_position, 180.0, dmg * 0.65, Color("#fde047"), "attack", false, 280.0, 0.7)
		elif wid == "mythic_narsil_king":
			if combo_step == 2 and proj_manager != null:
				for wi in [-0.22, 0.0, 0.22]:
					proj_manager.spawn_projectile({
						"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 28.0,
						"angle": aim_angle + wi, "speed": 780.0, "damage": dmg * 0.62,
						"color": col, "accent": Color("#f5dca4"), "shape": "crescent", "pierce": 4, "radius": 15.0, "life": 0.75,
					})
		elif wid == "mythic_hadhafang_vilya":
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 26.0,
					"angle": aim_angle, "speed": 760.0, "damage": dmg * 0.58,
					"color": col, "accent": Color("#fde047"), "shape": "crescent", "pierce": 3, "radius": 14.0, "life": 0.68, "chill": 1.8,
				})
			if combo_step == 2:
				hp = minf(max_hp, hp + 5.0)
				if vfx_layer != null:
					vfx_layer.spawn_shockwave(global_position, 195.0, Color("#60a5fa"), 0.38, 7.0)
				_hit_enemies_area(global_position, 195.0, dmg * 0.55, Color("#60a5fa"), "attack", false, 290.0, 0.4)
		return

	if grp == "bows":
		AudioManager.play_sfx("bow", 0.08)
		shot_counter += 1
		var count := 3 if w_move == "bow_fan" else (2 if wid == "fire_shortbow" or w_move == "bow_twin" else 1)
		count += maxi(int(mods.get("bonus_projectiles", 0)), int(mods.get("extra_proj", 0)))
		var per_arrow_mult: float = 1.0 if count <= 1 else (0.62 if count == 2 else (0.48 if count == 3 else maxf(0.34, 1.55 / float(count))))
		var fire_super_arrow: bool = int(mods.get("super_arrow_charges", 0)) > 0 and weapon_charges > 0 and (shot_counter % 4 == 0)
		var fire_super_bolt: bool = float(mods.get("super_bolt_radius", 0.0)) > 0.0 and weapon_charges > 0 and (shot_counter % 4 == 2)
		var fire_magic_arrow: bool = float(mods.get("magic_arrow_dmg", 0.0)) > 0.0 and (shot_counter % 3 == 0)
		if fire_super_arrow or fire_super_bolt:
			weapon_charges = maxi(0, weapon_charges - 1)
		for i in range(count):
			var off := (float(i) - float(count - 1) * 0.5) * 0.14
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player",
					"pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + off,
					"speed": 860.0 if (wid == "greatbow" or w_move == "bow_rail") else (580.0 * clampf(lerpf(1.0, float(mods.get("attack_speed_mult", 1.0)), 0.5), 1.0, 1.35)),
					"damage": dmg * per_arrow_mult,
					"color": col,
					"accent": Color("#fef08a"),
					"shape": "arrow",
					"pierce": 4 if (wid == "greatbow" or w_move == "bow_rail") else 1,
					"explosive_radius": 72.0 if wid == "fire_shortbow" else 0.0,
					"radius": 11.0,
					"life": 1.05,
					"hitstun": 0.26 if wid == "greatbow" else 0.14,
					"hitstop": 0.046 if wid == "greatbow" else 0.022,
					"knockback": 215.0 if wid == "greatbow" else 95.0,
					"poise_dmg": 52.0 if wid == "greatbow" else 20.0,
					"shake": 5.0 if wid == "greatbow" else 2.2,
					"chill": float(mods.get("chill_duration", 0.0)),
					"burn_dps": float(mods.get("burn_dps", 0.0)),
				})
		if fire_super_arrow and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 26.0,
				"angle": aim_angle, "speed": 1060.0, "damage": dmg * 1.45 * float(mods.get("super_arrow_dmg_mult", 1.0)),
				"color": Color("#fde047"), "accent": Color.WHITE, "shape": "arrow", "pierce": 6,
				"radius": 15.0, "life": 1.15, "force_crit": true, "hitstun": 0.34, "hitstop": 0.052, "knockback": 265.0, "poise_dmg": 70.0, "shake": 6.5,
			})
			if vfx_layer != null:
				vfx_layer.spawn_text(global_position + Vector2(0, -58), "SUPER ARROW!", Color("#fde047"), 13, true)
		elif fire_super_bolt and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 26.0,
				"angle": aim_angle, "speed": 840.0, "damage": dmg * 1.38 * float(mods.get("super_bolt_dmg_mult", 1.0)),
				"color": Color("#fb923c"), "accent": Color("#fef08a"), "shape": "arrow", "pierce": 2,
				"explosive_radius": 62.0 + float(mods.get("super_bolt_radius", 0.0)), "radius": 14.0, "life": 1.05,
				"hitstun": 0.30, "hitstop": 0.048, "knockback": 245.0, "poise_dmg": 62.0, "shake": 6.0, "burn_dps": 14.0,
			})
			if vfx_layer != null:
				vfx_layer.spawn_text(global_position + Vector2(0, -58), "SUPER BOLT!", Color("#fb923c"), 13, true)
		if fire_magic_arrow and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
				"angle": aim_angle + 0.08, "speed": 720.0, "damage": dmg * 0.72 + float(mods.get("magic_arrow_dmg", 0.0)),
				"color": Color("#7dd3fc"), "accent": Color.WHITE, "shape": "arrow", "homing": true, "pierce": 2,
				"radius": 12.0, "life": 1.1, "chill": maxf(1.8, float(mods.get("chill_duration", 0.0))),
				"hitstun": 0.18, "hitstop": 0.028, "knockback": 135.0, "poise_dmg": 28.0, "shake": 3.0,
			})
	elif grp == "magic":
		AudioManager.play_sfx("magic", 0.1, -8.0)
		shot_counter += 1
		var count := 3 if w_move == "magic_tribolt" else 1
		count += maxi(int(mods.get("bonus_projectiles", 0)), int(mods.get("extra_proj", 0)))
		var per_bolt_mult: float = 1.0 if count <= 1 else (0.62 if count == 2 else (0.48 if count == 3 else maxf(0.34, 1.55 / float(count))))
		var fire_super_bolt_m: bool = float(mods.get("super_bolt_radius", 0.0)) > 0.0 and weapon_charges > 0 and (shot_counter % 4 == 0)
		if fire_super_bolt_m:
			weapon_charges = maxi(0, weapon_charges - 1)
		for i in range(count):
			var off := (float(i) - float(count - 1) * 0.5) * 0.18
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player",
					"pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
					"angle": aim_angle + off,
					"speed": 620.0,
					"damage": dmg * per_bolt_mult * (float(mods.get("super_bolt_dmg_mult", 1.0)) if fire_super_bolt_m else 1.0),
					"color": Color("#fb923c") if fire_super_bolt_m else col,
					"accent": Color.WHITE,
					"shape": "orb",
					"homing": true,
					"pierce": 2 if wid == "starlight" else 1,
					"explosive_radius": (72.0 + float(mods.get("super_bolt_radius", 0.0))) if fire_super_bolt_m else (76.0 if w_move == "magic_nova" else 0.0),
					"radius": 13.0 if fire_super_bolt_m else 11.0,
					"life": 1.0,
					"hitstun": 0.24 if fire_super_bolt_m else 0.15,
					"hitstop": 0.040 if fire_super_bolt_m else 0.022,
					"knockback": 220.0 if fire_super_bolt_m else 135.0,
					"poise_dmg": 46.0 if fire_super_bolt_m else 22.0,
					"shake": 4.8 if fire_super_bolt_m else 2.4,
					"chill": maxf(2.0 if wid == "starlight" else 0.0, float(mods.get("chill_duration", 0.0))),
					"burn_dps": float(mods.get("burn_dps", 0.0)),
				})
		if wid == "staff_sword" and combo_step % 2 == 0:
			if vfx_layer != null:
				vfx_layer.spawn_grand_slash(global_position, aim_angle, 112.0, 2.0, col, Color.WHITE, 0.2, 1.0)
			_hit_enemies_arc(global_position, aim_angle, 118.0, 2.0, dmg, col, "attack")
	else:
		AudioManager.play_sfx("slash", 0.1)
		var area_b: float = float(mods.get("special_area_mult", 1.0))
		var rng := float(weapon_data["attack_range"]) * (1.22 if w_move == "sword_whirlwind" else 1.0) * lerpf(1.0, area_b, 0.55)
		var spread := TAU * 0.96 if w_move == "sword_whirlwind" else (2.25 if combo_step == 2 else 1.85)
		if vfx_layer != null:
			vfx_layer.spawn_grand_slash(global_position, aim_angle, rng, spread, col, Color.WHITE, 0.22, 1.0 if combo_step % 2 == 0 else -1.0)
		_hit_enemies_arc(global_position, aim_angle, rng + 30.0, spread, dmg, col, "attack")
		# Extra Arrows/Waves upgrade also unleashes crescent waves on melee combo finishers!
		var extra_w := maxi(int(mods.get("bonus_projectiles", 0)), int(mods.get("extra_proj", 0)))
		if (wid == "scimitar" or w_move == "sword_waves" or (extra_w > 0 and combo_step == 2)) and proj_manager != null:
			var w_cnt := 1 + (extra_w if (wid == "scimitar" or w_move == "sword_waves") else maxi(0, extra_w - 1))
			for wi in range(w_cnt):
				var w_off := (float(wi) - float(w_cnt - 1) * 0.5) * 0.18
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 28.0,
					"angle": aim_angle + w_off, "speed": 690.0, "damage": dmg * 0.65,
					"color": col, "accent": Color.WHITE, "shape": "crescent", "pierce": 3, "radius": 14.0, "life": 0.62,
				})
		if w_move == "heavy_boomerang" and combo_step % 2 == 0 and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
				"angle": aim_angle, "speed": 620.0, "damage": dmg * 0.85,
				"color": col, "accent": Color.WHITE, "shape": "axe", "boomerang": true, "pierce": 6, "radius": 16.0, "life": 1.1,
			})


func _perform_charged_attack() -> void:
	attack_anim = 0.28
	var dmg := _compute_attack_dmg(2.15 * float(mods.get("charge_dmg_mult", 1.0)))
	var col := Color("#fde047")
	AudioManager.play_sfx("heavy_slash", 0.05, -4.0)
	InputDeviceManager.rumble(0.35, 0.65, 0.12)
	if camera_shake_cb.is_valid():
		camera_shake_cb.call(8.0)

	var grp := String(weapon_data["group"])
	var wid_c := String(weapon_data["id"])
	var has_sa: bool = int(mods.get("super_arrow_charges", 0)) > 0
	var has_sb: bool = float(mods.get("super_bolt_radius", 0.0)) > 0.0
	var has_ma: bool = float(mods.get("magic_arrow_dmg", 0.0)) > 0.0
	var callout := "CHARGED STRIKE!"

	# Bespoke Charged Strikes for Unique Hero Relics & Mythic Embedded Weapons!
	if wid_c == "unique_narsil_reforged":
		callout = "SUN-SHATTER NOVA!"
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 220.0, Color("#fde047"), 0.45, 9.0)
			vfx_layer.spawn_grand_slash(global_position, aim_angle, 200.0, TAU * 0.96, Color("#fde047"), Color.WHITE, 0.36, 1.0)
		_hit_enemies_area(global_position, 220.0, dmg * 1.15, Color("#fde047"), "charged", true, 320.0, 0.75)
		if proj_manager != null:
			for si in range(6):
				proj_manager.spawn_projectile({"team": "player", "pos": global_position, "angle": aim_angle + float(si) * TAU / 6.0, "speed": 780.0, "damage": dmg * 0.48, "color": Color("#fde047"), "accent": Color.WHITE, "shape": "crescent", "pierce": 4, "radius": 15.0, "life": 0.75})
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, col, 15, true)
		return
	elif wid_c == "unique_mirkwood_starbow":
		callout = "ELDAR STAR-LANCE!"
		if proj_manager != null:
			proj_manager.spawn_projectile({"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 26.0, "angle": aim_angle, "speed": 1180.0, "damage": dmg * 1.35, "color": Color("#86efac"), "accent": Color.WHITE, "shape": "arrow", "pierce": 10, "explosive_radius": 92.0, "radius": 18.0, "life": 1.2, "force_crit": true, "chill": 2.6, "hitstun": 0.40, "hitstop": 0.062, "knockback": 320.0, "poise_dmg": 88.0, "shake": 8.0})
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#86efac"), 15, true)
		return
	elif wid_c == "unique_khazad_twin_axes":
		callout = "KHAZÂD FISSURE SLAM!"
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 210.0, Color("#fb923c"), 0.44, 9.0)
			for fi in range(5):
				vfx_layer.spawn_fissure(global_position, aim_angle + float(fi) * TAU / 5.0, 215.0, Color("#fb923c"), Color("#fde047"), 0.58)
		_hit_enemies_area(global_position, 215.0, dmg * 1.2, Color("#fb923c"), "charged", true, 340.0, 1.0)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#fb923c"), 15, true)
		return
	elif wid_c == "unique_staff_secret_fire":
		callout = "ISTARI SKY-STORM!"
		var center_c := global_position + Vector2.from_angle(aim_angle) * 185.0
		if vfx_layer != null:
			for pi in range(5):
				var pt := center_c + (Vector2.ZERO if pi == 0 else Vector2.from_angle(float(pi) * TAU / 4.0) * 85.0)
				vfx_layer.spawn_sky_strike(pt, 95.0, Color("#ffe082"), Color.WHITE, 0.50)
				vfx_layer.spawn_shockwave(pt, 95.0, Color("#ffe082"), 0.42, 6.0)
		_hit_enemies_area(center_c, 210.0, dmg * 1.25, Color("#ffe082"), "charged", true, 260.0, 0.85)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#ffe082"), 15, true)
		return
	elif wid_c == "unique_tower_guard_blade":
		callout = "PHALANX CHARGE!"
		global_position += Vector2.from_angle(aim_angle) * 140.0
		invuln_timer = maxf(invuln_timer, 0.35)
		shield += 24.0
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 200.0, Color("#f2c76e"), 0.42, 8.0)
		_hit_enemies_area(global_position, 200.0, dmg * 1.1, Color("#f2c76e"), "charged", true, 320.0, 1.0)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#f2c76e"), 15, true)
		return
	elif wid_c == "unique_nenya_star_scepter":
		callout = "FROST MANDALA!"
		if vfx_layer != null:
			vfx_layer.spawn_rune_dome(global_position, 225.0, Color("#bae6fd"), Color.WHITE, 8, 0.58)
		_hit_enemies_area(global_position, 225.0, dmg * 1.15, Color("#bae6fd"), "charged", true, 240.0, 1.0)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#bae6fd"), 15, true)
		return
	elif wid_c == "mythic_narsil_king":
		callout = "DUNHARROW BLADES!"
		_hit_enemies_area(global_position, 190.0, dmg * 1.1, Color("#62f2b0"), "charged", true, 280.0, 0.7)
		if proj_manager != null:
			for di in range(5):
				var da := aim_angle + (float(di) - 2.0) * 0.22
				proj_manager.spawn_projectile({"team": "player", "pos": global_position + Vector2.from_angle(da) * 26.0, "angle": da, "speed": 760.0, "damage": dmg * 0.55, "color": Color("#62f2b0"), "accent": Color("#f5dca4"), "shape": "crescent", "homing": true, "pierce": 3, "radius": 14.0, "life": 1.1})
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#62f2b0"), 15, true)
		return
	elif wid_c == "mythic_hadhafang_vilya":
		callout = "FLOOD OF BRUINEN!"
		hp = minf(max_hp, hp + 8.0)
		if vfx_layer != null:
			vfx_layer.spawn_rune_dome(global_position, 235.0, Color("#60a5fa"), Color("#fde047"), 6, 0.62)
			vfx_layer.spawn_shockwave(global_position, 235.0, Color("#60a5fa"), 0.45, 9.0)
		_hit_enemies_area(global_position, 235.0, dmg * 1.15, Color("#60a5fa"), "charged", true, 360.0, 0.9)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#60a5fa"), 15, true)
		return
	elif wid_c == "mythic_rhosgobel_staff":
		callout = "FANGORN BRAMBLES!"
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(global_position, 230.0, Color("#86efac"), 0.48, 8.0)
		_hit_enemies_area(global_position, 230.0, dmg * 1.1, Color("#86efac"), "charged", true, 220.0, 2.2)
		if vfx_layer != null:
			vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, Color("#86efac"), 15, true)
		return
	if grp == "bows" or grp == "magic":
		if proj_manager != null:
			var sa_mult: float = float(mods.get("super_arrow_dmg_mult", 1.0)) if has_sa else 1.0
			var sb_mult: float = float(mods.get("super_bolt_dmg_mult", 1.0)) if has_sb else 1.0
			var exp_r: float = 95.0 + float(mods.get("super_bolt_radius", 0.0))
			if has_sa:
				callout = "SUPER ARROW!"
			elif has_sb:
				callout = "SUPER BOLT!"
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
				"angle": aim_angle, "speed": 1060.0 if has_sa else 960.0, "damage": dmg * sa_mult * sb_mult,
				"color": col, "accent": Color.WHITE, "shape": "arrow" if grp == "bows" else "orb",
				"pierce": 8 if has_sa else 5, "explosive_radius": exp_r, "radius": 16.0 if has_sa else 14.0, "life": 1.15, "force_crit": true,
				"hitstun": 0.36, "hitstop": 0.058, "knockback": 320.0, "poise_dmg": 78.0, "shake": 7.5,
			})
			if has_ma:
				callout = "MAGIC SUPER ARROW!" if has_sa else "MAGIC ARROW!"
				for mi in [-0.22, 0.22]:
					proj_manager.spawn_projectile({
						"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 24.0,
						"angle": aim_angle + mi, "speed": 760.0, "damage": dmg * 0.55 + float(mods.get("magic_arrow_dmg", 0.0)),
						"color": Color("#7dd3fc"), "accent": Color.WHITE, "shape": "arrow", "homing": true, "pierce": 3,
						"radius": 12.0, "life": 1.15, "chill": maxf(2.2, float(mods.get("chill_duration", 0.0))),
					})
	else:
		var c_rad := 152.0 * float(mods.get("special_area_mult", 1.0))
		if vfx_layer != null:
			vfx_layer.spawn_grand_slash(global_position, aim_angle, c_rad, TAU * 0.95, col, Color.WHITE, 0.34, 1.0)
			vfx_layer.spawn_shockwave(global_position, c_rad, col, 0.36, 6.0)
		_hit_enemies_area(global_position, c_rad + 16.0, dmg, col, "charged", true, 260.0, 0.5)
		if (has_sa or has_sb or has_ma) and proj_manager != null:
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position + Vector2.from_angle(aim_angle) * 28.0,
				"angle": aim_angle, "speed": 840.0, "damage": dmg * 0.72,
				"color": Color("#7dd3fc") if has_ma else col, "accent": Color.WHITE, "shape": "crescent",
				"pierce": 5, "explosive_radius": float(mods.get("super_bolt_radius", 0.0)), "radius": 16.0, "life": 0.85,
			})

	if vfx_layer != null:
		vfx_layer.spawn_text(global_position + Vector2(0, -60), callout, col, 15, true)


func equip_cast_power(power: Dictionary) -> void:
	equipped_cast_power = power.duplicate(true)
	cast_cd = 0.0
	cast_max_cd = maxf(4.0, float(equipped_cast_power.get("cd", 12.0)) * float(mods.get("cast_cd_mult", 1.0)))
	GameEvents.cast_power_changed.emit(equipped_cast_power)


func _perform_cast() -> void:
	if equipped_cast_power.is_empty():
		if is_hub_mode:
			cast_max_cd = 4.0
			cast_cd = 4.0
			AudioManager.play_sfx("magic", 0.06, -5.0)
			if vfx_layer != null:
				vfx_layer.spawn_shockwave(global_position, 140.0, Color("#7dd3fc"), 0.35, 6.0)
				vfx_layer.spawn_text(global_position + Vector2(0, -64), "FIND MIDDLE-EARTH POWERS IN ROOMS!", Color("#7dd3fc"), 14, true)
			_hit_enemies_area(global_position, 150.0, 55.0, Color("#7dd3fc"), "cast", false, 180.0, 0.3)
		else:
			cast_cd = 0.45
			GameEvents.toast_requested.emit("No Middle-earth Power equipped yet! Search rooms or slay Mini-Bosses to find one.", Color("#7dd3fc"))
		return

	var base_cd: float = float(equipped_cast_power.get("cd", 12.0))
	cast_max_cd = maxf(4.5, base_cd * float(mods.get("cast_cd_mult", 1.0)) * (0.86 if String(hero_data.get("id", "")) == "gandalf" else 1.0))
	cast_cd = cast_max_cd
	attack_anim = 0.30
	AudioManager.play_sfx("boon", 0.05, -3.0)
	var col: Color = equipped_cast_power.get("color", Color("#7dd3fc"))
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(global_position, 118.0, col, 0.32, 5.5)
		vfx_layer.spawn_text(global_position + Vector2(0, -72), "%s!" % String(equipped_cast_power.get("name", "POWER")).to_upper(), col, 16, true)
	cast_power_triggered.emit(equipped_cast_power, global_position, aim_angle)


func _perform_signature_special() -> void:
	var spec := special_data
	special_max_cd = maxf(0.85, float(weapon_data["special_cd"]) * float(mods.get("special_cd_mult", 1.0)))
	special_cd = special_max_cd
	var ring_b := 2.2 if ring_active else 1.0
	var fury_b := 1.35 if fury_timer > 0.0 else 1.0
	var dmg := float(weapon_data["special_dmg"]) * float(affinity_data["dmg_mult"]) * float(mods.get("special_dmg_mult", 1.0)) * float(spec["dmg_mult"]) * ring_b * fury_b
	var area_mult := float(mods.get("special_area_mult", 1.0))
	var evo := String(mods.get("special_moveset", ""))

	GameEvents.special_cast.emit(String(hero_data["id"]), String(weapon_data["id"]), spec)
	if vfx_layer != null:
		vfx_layer.spawn_text(global_position + Vector2(0, -78), String(spec["shout"]), spec["color"], 17, true)

	# Mid-Run Special Evolutions!
	if evo == "shadow_flash":
		var ox := global_position
		global_position += Vector2.from_angle(aim_angle) * 140.0
		invuln_timer = maxf(invuln_timer, 0.36)
		if vfx_layer != null:
			vfx_layer.spawn_shockwave(ox, 118.0, Color("#c084fc"), 0.34, 6.0)
		_hit_enemies_area(ox, 118.0, dmg * 0.5, Color("#c084fc"), "special")
	elif evo == "vortex_pull":
		_pull_enemies_inward(global_position, 260.0 * area_mult)
	elif evo == "star_barrage" and proj_manager != null:
		for i in range(8):
			proj_manager.spawn_projectile({
				"team": "player", "pos": global_position, "angle": aim_angle + float(i) * TAU / 8.0,
				"speed": 680.0, "damage": dmg * 0.44, "color": spec["accent"], "accent": Color.WHITE,
				"shape": "crescent", "pierce": 2, "radius": 11.0, "life": 0.65, "source": "special",
			})

	_launch_special_archetype(spec, dmg, area_mult, false)
	# Signature bonus effects for Unique Relics & Mythic Heroes!
	var wid_sp := String(weapon_data.get("id", ""))
	if wid_sp == "unique_narsil_reforged" and proj_manager != null:
		for si in range(8):
			proj_manager.spawn_projectile({"team": "player", "pos": global_position, "angle": aim_angle + float(si) * TAU / 8.0, "speed": 740.0, "damage": dmg * 0.42, "color": Color("#fde047"), "accent": Color.WHITE, "shape": "crescent", "pierce": 3, "radius": 14.0, "life": 0.72, "source": "special"})
	elif wid_sp == "unique_mirkwood_starbow":
		pending_specials.append({"kind": "bow_beam", "timer": 0.42, "dmg": dmg * 0.72, "area_mult": area_mult, "spec": spec})
	elif wid_sp == "unique_tower_guard_blade":
		shield += 32.0
		fury_timer = maxf(fury_timer, 4.5)
	elif wid_sp == "unique_nenya_star_scepter":
		hp = minf(max_hp, hp + 16.0)
		if proj_manager != null:
			for gi in range(8):
				proj_manager.spawn_projectile({"team": "player", "pos": global_position, "angle": aim_angle + float(gi) * TAU / 8.0, "speed": 680.0, "damage": dmg * 0.38, "color": Color("#bae6fd"), "accent": Color.WHITE, "shape": "orb", "homing": true, "pierce": 2, "radius": 12.0, "life": 0.95, "chill": 3.0, "source": "special"})
	elif wid_sp == "mythic_narsil_king" and proj_manager != null:
		for ii in range(6):
			proj_manager.spawn_projectile({"team": "player", "pos": global_position, "angle": aim_angle + float(ii) * TAU / 6.0, "speed": 740.0, "damage": dmg * 0.45, "color": Color("#62f2b0"), "accent": Color("#f5dca4"), "shape": "crescent", "homing": true, "pierce": 3, "radius": 14.0, "life": 0.85, "source": "special"})
	elif wid_sp == "mythic_hadhafang_vilya":
		hp = minf(max_hp, hp + 18.0)
		if proj_manager != null:
			for ei in range(8):
				proj_manager.spawn_projectile({"team": "player", "pos": global_position, "angle": aim_angle + float(ei) * TAU / 8.0, "speed": 720.0, "damage": dmg * 0.40, "color": Color("#60a5fa"), "accent": Color("#fde047"), "shape": "crescent", "pierce": 3, "radius": 13.0, "life": 0.80, "chill": 2.8, "source": "special"})
	elif wid_sp == "mythic_rhosgobel_staff":
		hp = minf(max_hp, hp + 16.0)
		if proj_manager != null:
			for ri in range(6):
				proj_manager.spawn_projectile({"team": "player", "pos": global_position, "angle": aim_angle + float(ri) * TAU / 6.0, "speed": 840.0, "damage": dmg * 0.42, "color": Color("#fde047"), "accent": Color("#86efac"), "shape": "arrow", "homing": true, "pierce": 3, "radius": 13.0, "life": 1.15, "source": "special"})

	if evo == "twin_echo":
		pending_specials.append({
			"kind": "twin_echo", "timer": 0.42, "dmg": dmg * 0.65, "area_mult": area_mult,
			"spec": spec, "origin": global_position, "angle": aim_angle,
		})


func _launch_special_archetype(spec: Dictionary, dmg: float, area_mult: float, is_echo: bool) -> void:
	var col: Color = Color("#fde047") if is_echo else spec["color"]
	var acc: Color = Color.WHITE if is_echo else spec["accent"]
	var arch := String(spec["archetype"])

	if arch == "charged_super_bow":
		if not is_echo:
			special_anim = {"type": "bow_charge", "timer": 0.28, "max_timer": 0.28, "color": col, "accent": acc}
			AudioManager.play_sfx("charge_ready", 0.04, -5.0)
			pending_specials.append({"kind": "bow_beam", "timer": 0.28, "dmg": dmg, "area_mult": area_mult, "spec": spec})
		else:
			_fire_super_beam(spec, dmg, area_mult, col, acc, true)
	elif arch == "leap_slam":
		if not is_echo:
			var target := global_position + Vector2.from_angle(aim_angle) * 145.0
			invuln_timer = maxf(invuln_timer, 0.36)
			special_anim = {"type": "leap_slam", "timer": 0.36, "max_timer": 0.36, "color": col, "accent": acc}
			AudioManager.play_sfx("dash", 0.05, -4.0)
			pending_specials.append({"kind": "leap_land", "timer": 0.24, "total": 0.24, "start": global_position, "target": target, "dmg": dmg, "area_mult": area_mult, "spec": spec})
		else:
			_fire_leap_slam(spec, dmg, area_mult, col, acc, true)
	elif arch == "magic_dome":
		if not is_echo:
			invuln_timer = maxf(invuln_timer, 0.26)
			special_anim = {"type": "magic_dome", "timer": 0.48, "max_timer": 0.48, "color": col, "accent": acc}
		AudioManager.play_sfx("slam", 0.04, -3.0)
		AudioManager.play_sfx("magic", 0.05, -4.0)
		InputDeviceManager.rumble(0.55, 0.88, 0.18)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(14.0)
		var rad := float(spec["radius"]) * area_mult
		if vfx_layer != null:
			vfx_layer.spawn_rune_dome(global_position, rad, col, acc, 6, 0.72)
			vfx_layer.spawn_shockwave(global_position, rad, col, 0.5, 9.0)
			vfx_layer.spawn_burst(global_position + Vector2(0, -16), col, 32, 290.0, 5.2, 0.56)
		_hit_enemies_area(global_position, rad, dmg, col, "special", false, 340.0, 0.95)
	elif arch == "sky_barrage":
		if not is_echo:
			special_anim = {"type": "magic_dome", "timer": 0.4, "max_timer": 0.4, "color": col, "accent": acc}
		AudioManager.play_sfx("bow", 0.05)
		AudioManager.play_sfx("magic", 0.05)
		var center := global_position + Vector2.from_angle(aim_angle) * 205.0
		if vfx_layer != null:
			vfx_layer.spawn_rune_dome(center, 155.0 * area_mult, col, acc, 6, 0.55)
			for i in range(6):
				var p := center + (Vector2.ZERO if i == 0 else Vector2.from_angle(float(i) * TAU / 5.0) * 78.0)
				vfx_layer.spawn_sky_strike(p, 85.0 * area_mult, col, acc, 0.48)
				vfx_layer.spawn_shockwave(p, 85.0 * area_mult, col, 0.4, 5.0)
		_hit_enemies_area(center, 185.0 * area_mult, dmg * 1.35, col, "special", false, 180.0, 0.5)
	elif arch == "phantom_dash_slash":
		var start := global_position
		if not is_echo:
			global_position += Vector2.from_angle(aim_angle) * 185.0
			invuln_timer = maxf(invuln_timer, 0.34)
			special_anim = {"type": "rush", "timer": 0.32, "max_timer": 0.32, "color": col, "accent": acc}
		AudioManager.play_sfx("heavy_slash", 0.05, -3.0)
		InputDeviceManager.rumble(0.4, 0.7, 0.14)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(10.0)
		var rad := float(spec["radius"]) * area_mult
		if vfx_layer != null:
			vfx_layer.spawn_beam(start, aim_angle, 185.0, 22.0, col, acc, 0.28)
			vfx_layer.spawn_grand_slash(global_position, aim_angle, rad, TAU * 0.9, col, acc, 0.38, -1.0)
			vfx_layer.spawn_shockwave(global_position, rad, col, 0.36, 7.0)
		_hit_enemies_area(global_position, rad + 20.0, dmg, col, "special", true, 240.0, 0.75)
	elif arch == "ranger_double_fan":
		AudioManager.play_sfx("bow", 0.05)
		if not is_echo:
			global_position -= Vector2.from_angle(aim_angle) * 62.0
			invuln_timer = maxf(invuln_timer, 0.24)
		for i in range(-3, 4):
			if proj_manager != null:
				proj_manager.spawn_projectile({
					"team": "player", "pos": global_position, "angle": aim_angle + float(i) * 0.13,
					"speed": 790.0, "damage": dmg, "color": col, "accent": acc,
					"shape": "arrow", "pierce": 2, "radius": 11.0, "life": 0.95, "source": "special",
				})
	else:
		if not is_echo:
			global_position += Vector2.from_angle(aim_angle) * 65.0
			invuln_timer = maxf(invuln_timer, 0.28)
			special_anim = {"type": "spin", "timer": 0.38, "max_timer": 0.38, "color": col, "accent": acc}
		AudioManager.play_sfx("heavy_slash", 0.05, -3.0)
		InputDeviceManager.rumble(0.45, 0.75, 0.14)
		if camera_shake_cb.is_valid():
			camera_shake_cb.call(11.0)
		var rad := float(spec["radius"]) * area_mult
		if vfx_layer != null:
			vfx_layer.spawn_grand_slash(global_position, aim_angle, rad, TAU * 0.96, col, acc, 0.4, 1.0)
			vfx_layer.spawn_grand_slash(global_position, aim_angle + 0.5, rad * 0.82, TAU * 0.85, acc, col, 0.32, -1.0)
			vfx_layer.spawn_shockwave(global_position, rad, col, 0.42, 7.0)
			vfx_layer.spawn_burst(global_position + Vector2(0, -14), col, 26, 260.0, 4.5, 0.46)
		_hit_enemies_area(global_position, rad, dmg, col, "special", false, 260.0, 0.4)


func _fire_super_beam(spec: Dictionary, dmg: float, area_mult: float, col: Color, acc: Color, is_echo: bool) -> void:
	AudioManager.play_sfx("beam", 0.04, -2.0)
	InputDeviceManager.rumble(0.6, 0.9, 0.18)
	if camera_shake_cb.is_valid():
		camera_shake_cb.call(14.0)
	var beam_len := float(spec["radius"]) * minf(1.22, 0.88 + area_mult * 0.14)
	if vfx_layer != null:
		vfx_layer.spawn_beam(global_position, aim_angle, beam_len, 46.0 * area_mult, col, acc, 0.52)
		vfx_layer.spawn_shockwave(global_position, 96.0, acc, 0.34, 6.0)
		vfx_layer.spawn_burst(global_position + Vector2.from_angle(aim_angle) * 28.0, col, 24, 280.0, 4.6)
	if not is_echo:
		global_position -= Vector2.from_angle(aim_angle) * 36.0
	_hit_enemies_beam(beam_len, 52.0 * area_mult, dmg, col, "special", true)


func _fire_leap_slam(spec: Dictionary, dmg: float, area_mult: float, col: Color, acc: Color, _is_echo: bool) -> void:
	AudioManager.play_sfx("slam", 0.04, -2.0)
	InputDeviceManager.rumble(0.6, 0.92, 0.18)
	if camera_shake_cb.is_valid():
		camera_shake_cb.call(15.0)
	var rad := float(spec["radius"]) * area_mult
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(global_position, rad, col, 0.48, 10.0)
		vfx_layer.spawn_grand_slash(global_position, aim_angle, rad * 0.9, TAU * 0.95, col, acc, 0.36, 1.0)
		vfx_layer.spawn_burst(global_position, col, 30, 290.0, 5.2, 0.52)
		for k in range(5):
			vfx_layer.spawn_fissure(global_position, aim_angle + float(k) * TAU / 5.0, rad * 1.1, col, acc, 0.68)
	_hit_enemies_area(global_position, rad, dmg, col, "special", true, 320.0, 1.2)


func _update_pending_specials(delta: float) -> void:
	for i in range(pending_specials.size() - 1, -1, -1):
		var ps := pending_specials[i]
		ps["timer"] -= delta
		if ps["kind"] == "leap_land":
			var prog := clampf(1.0 - float(ps["timer"]) / float(ps["total"]), 0.0, 1.0)
			global_position = (ps["start"] as Vector2).lerp(ps["target"] as Vector2, prog)
		if float(ps["timer"]) <= 0.0:
			pending_specials.remove_at(i)
			var spec: Dictionary = ps["spec"]
			if ps["kind"] == "bow_beam":
				_fire_super_beam(spec, float(ps["dmg"]), float(ps["area_mult"]), spec["color"], spec["accent"], false)
			elif ps["kind"] == "leap_land":
				_fire_leap_slam(spec, float(ps["dmg"]), float(ps["area_mult"]), spec["color"], spec["accent"], false)
			elif ps["kind"] == "twin_echo":
				if vfx_layer != null:
					vfx_layer.spawn_text(global_position + Vector2(0, -56), "* PHANTOM ECHO!", Color("#fde047"), 15, true)
				_launch_special_archetype(spec, float(ps["dmg"]), float(ps["area_mult"]), true)


func _get_targets() -> Array:
	return enemies_provider.call() if enemies_provider.is_valid() else []


func _pull_enemies_inward(center: Vector2, rad: float) -> void:
	if vfx_layer != null:
		vfx_layer.spawn_shockwave(center, rad, Color("#c084fc"), 0.36, 5.0)
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("dead") == true or en.get("is_dummy") == true:
			continue
		var d := center.distance_to(en.global_position)
		if d > 36.0 and d <= rad:
			en.global_position = en.global_position.lerp(center, 0.45)


func get_weapon_impact_profile(source: String, is_crit: bool) -> Dictionary:
	var wid := String(weapon_data.get("id", "sword"))
	var grp := String(weapon_data.get("group", "swords"))
	var hitstun := 0.21
	var hitstop := 0.036
	var kb := 220.0
	var shake := 4.2
	var poise := 36.0
	if wid in ["twin_daggers", "bow", "fire_shortbow", "wand", "starlight"]:
		hitstun = 0.14
		hitstop = 0.024
		kb = 145.0
		shake = 2.6
		poise = 22.0
	elif wid in ["axe", "greatsword", "hammer", "greatbow"] or grp == "heavy":
		hitstun = 0.32
		hitstop = 0.052
		kb = 320.0
		shake = 6.4
		poise = 62.0

	if source == "attack" and combo_step == 2:
		hitstun *= 1.25
		hitstop += 0.010
		kb *= 1.30
		shake += 1.4
		poise *= 1.30
	elif source == "charged":
		hitstun *= 1.55
		hitstop = maxf(hitstop + 0.018, 0.060)
		kb *= 1.55
		shake += 3.2
		poise *= 1.85
	elif source == "special":
		hitstun *= 1.45
		hitstop = maxf(hitstop + 0.014, 0.054)
		kb *= 1.40
		shake += 2.6
		poise *= 1.70

	if is_crit:
		hitstun *= 1.20
		hitstop += 0.012
		shake += 2.0
		poise *= 1.25

	return {
		"hitstun": clampf(hitstun, 0.11, 0.55),
		"hitstop": clampf(hitstop, 0.020, 0.075),
		"knockback": kb,
		"shake": shake,
		"poise_dmg": poise,
	}


func _apply_hit_to_target(en: Node, dmg: float, col: Color, source: String, force_crit: bool, kb: float, stun: float) -> void:
	var crit_chance := clampf(float(hero_data["crit_chance"]) + float(weapon_data["crit_chance"]) + float(affinity_data.get("crit_bonus", 0.0)) + float(mods.get("crit_chance", 0.0)), 0.02, 0.95)
	var is_crit := force_crit or ring_active or randf() < crit_chance
	var prof := get_weapon_impact_profile(source, is_crit)
	var is_priority := is_crit or source in ["charged", "special"] or combo_step == 2
	GameEvents.hitstop_requested.emit(float(prof["hitstop"]), float(prof["shake"]), is_priority)
	if is_priority:
		InputDeviceManager.rumble(0.32, 0.58, 0.09)
	var dir: Vector2 = (en.global_position - global_position).normalized()
	if dir.length() < 0.01:
		dir = Vector2.from_angle(aim_angle)
	var final_kb: float = maxf(kb, float(prof["knockback"])) * float(mods.get("knockback_mult", 1.0))
	var final_dmg: float = dmg
	if String(weapon_data.get("id", "")) == "mythic_narsil_king":
		var e_hp_val = en.get("hp")
		var e_max_val = en.get("max_hp")
		if e_hp_val != null and e_max_val != null and float(e_max_val) > 0.0 and (float(e_hp_val) / float(e_max_val)) <= 0.50:
			final_dmg *= 1.60
	if en.has_method("receive_combat_hit"):
		en.receive_combat_hit({
			"damage": final_dmg, "color": col, "source": source, "force_crit": is_crit,
			"knockback": final_kb, "dir": dir,
			"hitstun": float(prof["hitstun"]),
			"hitstop": float(prof["hitstop"]),
			"poise_dmg": float(prof["poise_dmg"]),
			"stun": stun, "chill": float(mods.get("chill_duration", 0.0)),
			"burn_dps": float(mods.get("burn_dps", 0.0)),
			"armor_shred": float(mods.get("armor_shred", 0.0)),
			"boss_mult": float(mods.get("boss_dmg_mult", 1.0)),
			"crit_mult": float(mods.get("crit_mult", 1.68)),
		})
	elif en.has_method("take_hit"):
		en.take_hit(dmg, is_crit, col, source, dir.x)


func _hit_enemies_area(center: Vector2, rad: float, dmg: float, col: Color, source: String, force_crit: bool = false, kb: float = 200.0, stun: float = 0.0) -> void:
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("dead") == true:
			continue
		var e_rad := float(en.get("hit_radius")) if en.get("hit_radius") != null else 30.0
		if center.distance_to(en.global_position) <= rad + e_rad:
			_apply_hit_to_target(en, dmg, col, source, force_crit, kb, stun)


func _hit_enemies_arc(center: Vector2, ang: float, rad: float, spread: float, dmg: float, col: Color, source: String) -> void:
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("dead") == true:
			continue
		var e_rad := float(en.get("hit_radius")) if en.get("hit_radius") != null else 30.0
		if center.distance_to(en.global_position) <= rad + e_rad:
			var to_e: float = (en.global_position - center).angle()
			if spread >= TAU * 0.9 or absf(angle_difference(ang, to_e)) <= spread * 0.56:
				_apply_hit_to_target(en, dmg, col, source, false, 180.0, 0.0)


func _hit_enemies_beam(length: float, width: float, dmg: float, col: Color, source: String, force_crit: bool = false) -> void:
	var dir := Vector2.from_angle(aim_angle)
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("dead") == true:
			continue
		var e_rad := float(en.get("hit_radius")) if en.get("hit_radius") != null else 30.0
		var rel: Vector2 = en.global_position - global_position
		var proj := rel.dot(dir)
		var perp := absf(rel.x * -dir.y + rel.y * dir.x)
		if proj >= -24.0 and proj <= length + e_rad and perp <= width * 0.6 + e_rad:
			_apply_hit_to_target(en, dmg, col, source, force_crit, 260.0, 0.35)


func _apply_controller_aim_assist(raw_ang: float) -> float:
	var best_ang: float = raw_ang
	var best_score: float = 99999.0
	for en in _get_targets():
		if not is_instance_valid(en) or en.get("dead") == true:
			continue
		var rel: Vector2 = en.global_position - global_position
		var dist: float = rel.length()
		if dist < 24.0 or dist > 520.0:
			continue
		var diff: float = absf(angle_difference(raw_ang, rel.angle()))
		if diff <= 0.28: # ~16 degree soft magnetism cone
			var score: float = diff * 500.0 + dist * 0.35
			if score < best_score:
				best_score = score
				best_ang = lerp_angle(raw_ang, rel.angle(), 0.58)
	return best_ang


func _draw() -> void:
	var col: Color = hero_data.get("color", Color("#ffd27d"))
	# Crisp subtle ground aim arc + directional chevron when playing on PlayStation / Xbox controller!
	draw_arc(Vector2(0, 4), 38.0, aim_angle - 0.36, aim_angle + 0.36, 18, Color(col.r, col.g, col.b, 0.78), 2.8, true)
	if InputDeviceManager.aim_source == "gamepad":
		var tip := Vector2(0, 4) + Vector2.from_angle(aim_angle) * 52.0
		var perp := Vector2(-sin(aim_angle), cos(aim_angle))
		var back := Vector2(0, 4) + Vector2.from_angle(aim_angle) * 41.0
		draw_colored_polygon(PackedVector2Array([tip, back + perp * 6.5, back - perp * 6.5]), Color(col.r, col.g, col.b, 0.92))

	# Hold-to-Charge Golden Ring
	if is_charging and charge_time > 0.12:
		var pct := clampf(charge_time / charge_required, 0.0, 1.0)
		draw_arc(Vector2(0, 4), 46.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 32, Color.WHITE if charge_ready else Color("#fde047"), 5.0 if charge_ready else 3.4, true)

	# Super-Bow Charge Converging Laser Sightline!
	if not special_anim.is_empty() and special_anim["type"] == "bow_charge":
		var prog: float = 1.0 - (float(special_anim["timer"]) / maxf(0.01, float(special_anim["max_timer"])))
		var sc: Color = special_anim["color"]
		var ac: Color = special_anim["accent"]
		var start := Vector2(0, -26) + Vector2.from_angle(aim_angle) * 26.0
		var end_pt := start + Vector2.from_angle(aim_angle) * 820.0
		draw_line(start, end_pt, Color(sc.r, sc.g, sc.b, 0.38 + prog * 0.5), maxf(3.0, (1.0 - prog) * 32.0), true)
		draw_line(start, end_pt, Color(ac.r, ac.g, ac.b, 0.85), 2.5 + prog * 4.0, true)
		draw_arc(start, maxf(6.0, (1.0 - prog) * 42.0), 0.0, TAU, 24, ac, 3.0, true)
