extends CharacterBody2D
## Protected Hobbit Ally (Frodo Baggins or Samwise Gamgee) for the Amon Hen Corrupted Boromir boss fight!
## Evades nearby hunters and fights back with low-power Sting / Cast-Iron Pan strikes so the player
## must actively peel Boromir and Orc/Uruk raiders to keep both Hobbits alive.

const LPC := preload("res://src/world/LPCSpriteHelper.gd")

signal ally_fell(ally_id: String, ally_name: String)

var anim_sprite: AnimatedSprite2D = null
var weapon_sprite: AnimatedSprite2D = null
var overhead_bar: Node2D = null
var current_anim_name: String = ""


class AllyOverheadBar extends Node2D:
	var owner_ally: Node2D = null

	func _draw() -> void:
		if owner_ally == null or not is_instance_valid(owner_ally) or not bool(owner_ally.get("alive")):
			return
		var bw: float = 46.0
		var by: float = -58.0
		var hp_val: float = float(owner_ally.get("hp"))
		var max_val: float = maxf(1.0, float(owner_ally.get("max_hp")))
		draw_rect(Rect2(-bw * 0.5 - 1.5, by - 1.5, bw + 3.0, 8.0), Color(0.04, 0.06, 0.08, 0.92))
		draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp_val / max_val, 0.0, 1.0), 5.0), Color("#4ade80") if hp_val > max_val * 0.35 else Color("#ef4444"))

var ally_id: String = "frodo"
var display_name: String = "Frodo Baggins"
var max_hp: float = 210.0
var hp: float = 210.0
var alive: bool = true
var cloak_color: Color = Color("#3b6e52")
var accent_color: Color = Color("#67e8f9")
var anim_phase: float = 0.0
var hit_flash: float = 0.0
var attack_cd: float = 0.0
var shout_timer: float = 0.0
var enemies_provider: Callable
var vfx_layer: Node2D = null
var arena_half: Vector2 = Vector2(760.0, 460.0)


func setup_hobbit(id: String, start_pos: Vector2) -> void:
	ally_id = id
	global_position = start_pos
	if id == "frodo":
		display_name = "Frodo"
		max_hp = 200.0
		cloak_color = Color("#2f6f5e")
		accent_color = Color("#7dd3fc") # Sting's blue gleam
	else:
		display_name = "Sam"
		max_hp = 235.0
		cloak_color = Color("#6b5a3e")
		accent_color = Color("#fbbf24") # Cast-Iron Pan gleam
	hp = max_hp
	alive = true

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 15.0
	col.shape = shape
	add_child(col)
	collision_layer = 8
	collision_mask = 1

	anim_sprite = LPC.make_animated_sprite("frodo" if ally_id == "frodo" else "sam", 1.32, -18.0)
	add_child(anim_sprite)
	weapon_sprite = LPC.make_weapon_sprite(LPC.enemy_kind_to_weapon(ally_id), 1.32, -18.0)
	add_child(weapon_sprite)
	current_anim_name = "idle_down"

	overhead_bar = AllyOverheadBar.new()
	overhead_bar.owner_ally = self
	overhead_bar.z_index = 25
	add_child(overhead_bar)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 6.0)
	if attack_cd > 0.0:
		attack_cd -= delta
	if shout_timer > 0.0:
		shout_timer -= delta

	var enemies: Array = enemies_provider.call() if enemies_provider.is_valid() else []
	var nearest: Node2D = null
	var nearest_d := 99999.0
	for e in enemies:
		if is_instance_valid(e) and e.get("alive"):
			var d := global_position.distance_to(e.global_position)
			if d < nearest_d:
				nearest_d = d
				nearest = e

	if nearest != null:
		var away: Vector2 = (global_position - nearest.global_position).normalized()
		if nearest_d < 210.0:
			# Kite away from attackers while staying inside the glade
			var center_pull := (-global_position).normalized() * 0.35
			velocity = (away + center_pull).normalized() * 142.0
		else:
			velocity = Vector2(-away.y, away.x) * 48.0
		move_and_slide()
		global_position.x = clampf(global_position.x, -arena_half.x + 80.0, arena_half.x - 80.0)
		global_position.y = clampf(global_position.y, -arena_half.y + 80.0, arena_half.y - 80.0)
		anim_phase += delta * 7.5

		# Low-power self-defense counter with Sting or Frying Pan!
		if nearest_d <= 78.0 and attack_cd <= 0.0:
			attack_cd = 1.15
			var counter_dmg: float = 9.0 if ally_id == "frodo" else 8.0
			if nearest.has_method("take_hit"):
				nearest.take_hit(counter_dmg, false, accent_color, "hobbit_counter", 0.0)
			if vfx_layer != null:
				var dir := (nearest.global_position - global_position).angle()
				vfx_layer.spawn_slash_arc(global_position, dir, 48.0, 1.3, accent_color)
	else:
		velocity = Vector2.ZERO
	queue_redraw()


func take_damage(raw_dmg: float, _src_pos: Vector2 = Vector2.ZERO, _attacker: Node = null) -> void:
	if not alive:
		return
	var dmg := maxf(1.0, raw_dmg * 0.72)
	hp = maxf(0.0, hp - dmg)
	hit_flash = 1.0
	if shout_timer <= 0.0:
		shout_timer = 3.5
		GameEvents.toast_requested.emit("(!) %s is under attack! Peel the foes away!" % display_name, Color("#f87171"))
	if vfx_layer != null:
		vfx_layer.spawn_damage_number(global_position + Vector2(0.0, -28.0), int(round(dmg)), false, Color("#fca5a5"))
	if hp <= 0.0:
		alive = false
		ally_fell.emit(ally_id, display_name)


func _draw() -> void:
	if not alive:
		return
	draw_circle(Vector2(0.0, 10.0), 16.0, Color(0.0, 0.0, 0.0, 0.36))
	draw_arc(Vector2(0.0, 6.0), 22.0, 0.0, TAU, 24, Color(accent_color.r, accent_color.g, accent_color.b, 0.65), 2.0, true)

	if anim_sprite != null:
		var dir_str := LPC.angle_to_dir(velocity.angle()) if velocity.length() > 10.0 else "down"
		var want_a := ("walk_" if velocity.length() > 10.0 else "idle_") + dir_str
		if current_anim_name != want_a or not anim_sprite.is_playing():
			if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(want_a):
				current_anim_name = want_a
				anim_sprite.play(want_a)
		anim_sprite.modulate = Color(2.4, 2.1, 2.0, 1.0) if hit_flash > 0.2 else Color.WHITE
		LPC.sync_weapon_sprite(weapon_sprite, anim_sprite, current_anim_name)

	if overhead_bar != null:
		overhead_bar.queue_redraw()
