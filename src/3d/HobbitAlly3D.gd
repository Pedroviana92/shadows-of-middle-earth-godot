extends CharacterBody3D
## Articulated 2.5D Protected Hobbit Ally (Frodo Baggins or Samwise Gamgee) for Amon Hen!
## Evades Corrupted Boromir & Orc hunters while fighting back lightly with Sting / Frying Pan.

const RigScript := preload("res://src/3d/TolkienCharacterRig3D.gd")
const Props := preload("res://src/3d/MedievalProps3D.gd")

signal ally_fell(ally_id: String, ally_name: String)

var ally_id: String = "frodo"
var display_name: String = "Frodo"
var max_hp: float = 200.0
var hp: float = 200.0
var alive: bool = true
var accent_color: Color = Color("#7dd3fc")
var attack_cd: float = 0.0
var shout_timer: float = 0.0
var enemies_provider: Callable
var vfx: Node3D = null
var arena_half: Vector2 = Vector2(22.0, 14.0)

var rig: Node3D
var hp_fill: MeshInstance3D
var aim_yaw: float = 0.0


func setup_hobbit(id: String, start_pos: Vector3) -> void:
	ally_id = id
	position = start_pos
	var cloak_col := Color("#2f6f5e")
	if id == "frodo":
		display_name = "Frodo"
		max_hp = 200.0
		accent_color = Color("#7dd3fc")
	else:
		display_name = "Sam"
		max_hp = 235.0
		cloak_col = Color("#6b5a3e")
		accent_color = Color("#fbbf24")
	hp = max_hp
	alive = true

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.25
	col.shape = cap
	col.position = Vector3(0.0, 0.62, 0.0)
	add_child(col)
	collision_layer = 8
	collision_mask = 1

	rig = RigScript.new()
	rig.build_enemy(id, cloak_col, accent_color, 0.78, false)
	add_child(rig)

	var bar := Node3D.new()
	bar.position = Vector3(0.0, 1.85, 0.0)
	add_child(bar)
	var bg_m := Props.mat(Color(0.04, 0.06, 0.08, 0.88), 0.9, 0.0, Color.BLACK, 0.0, 0.88)
	bg_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var f_m := Props.mat(Color("#4ade80"), 0.5, 0.0, Color("#4ade80"), 0.8)
	f_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	Props.add_mesh(bar, Props.box(Vector3(1.25, 0.12, 0.02)), bg_m, Vector3.ZERO, Vector3.ZERO, false)
	hp_fill = Props.add_mesh(bar, Props.box(Vector3(1.18, 0.08, 0.03)), f_m, Vector3(0.0, 0.0, 0.01), Vector3.ZERO, false)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if vfx != null and vfx.hit_stop_timer > 0.0:
		return
	if attack_cd > 0.0:
		attack_cd -= delta
	if shout_timer > 0.0:
		shout_timer -= delta

	var enemies: Array = enemies_provider.call() if enemies_provider.is_valid() else []
	var nearest: Node3D = null
	var nearest_d := 9999.0
	for e in enemies:
		if is_instance_valid(e) and e.get("alive"):
			var d := Vector2(global_position.x - e.global_position.x, global_position.z - e.global_position.z).length()
			if d < nearest_d:
				nearest_d = d
				nearest = e

	if nearest != null:
		var away := Vector3(global_position.x - nearest.global_position.x, 0.0, global_position.z - nearest.global_position.z)
		away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
		if nearest_d < 6.5:
			var center_pull := Vector3(-global_position.x, 0.0, -global_position.z).normalized() * 0.35
			velocity = (away + center_pull).normalized() * 4.5
		else:
			velocity = Vector3(-away.z, 0.0, away.x) * 1.8
		move_and_slide()
		global_position.y = 0.0
		global_position.x = clampf(global_position.x, -arena_half.x + 2.2, arena_half.x - 2.2)
		global_position.z = clampf(global_position.z, -arena_half.y + 2.2, arena_half.y - 2.2)
		aim_yaw = atan2(-away.x, -away.z)

		# Low-power self-defense counter (Sting / Cast-Iron Pan)
		if nearest_d <= 2.4 and attack_cd <= 0.0:
			attack_cd = 1.15
			rig.trigger_attack(0, 0.25)
			if nearest.has_method("take_hit"):
				nearest.take_hit(9.0 if ally_id == "frodo" else 8.0, false, accent_color, "hobbit_counter", -away * 3.0)
			if vfx != null:
				vfx.spawn_slash_arc(global_position, aim_yaw, 1.8, accent_color, 0.2)
	else:
		velocity = Vector3.ZERO

	var spd_r := clampf(Vector2(velocity.x, velocity.z).length() / 4.5, 0.0, 1.2)
	rig.update_animation(delta, spd_r, aim_yaw)


func take_damage(raw_dmg: float, src_pos: Vector3 = Vector3.ZERO, _attacker: Node = null) -> void:
	if not alive:
		return
	var dmg := maxf(1.0, raw_dmg * 0.72)
	hp = maxf(0.0, hp - dmg)
	rig.trigger_hit_recoil(global_position - src_pos)
	if hp_fill != null:
		hp_fill.scale.x = clampf(hp / maxf(1.0, max_hp), 0.01, 1.0)
	if shout_timer <= 0.0:
		shout_timer = 3.5
		GameEvents.toast_requested.emit("(!) %s is under attack! Peel the foes away!" % display_name, Color("#f87171"))
	if vfx != null:
		vfx.spawn_floating_text(global_position, "-%d" % int(round(dmg)), Color("#fca5a5"), false)
	if hp <= 0.0:
		alive = false
		rig.is_dead = true
		ally_fell.emit(ally_id, display_name)
