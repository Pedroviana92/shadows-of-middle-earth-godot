extends StaticBody2D
## Rivendell Courtyard Orc Training Dummy — wobbles with spring physics, flashes on impact,
## responds to Primary Combos, Charged Strikes, Casts, and all 28 Hero x Weapon Specials!

var sprite: Sprite2D
var wobble_vel: float = 0.0
var wobble_angle: float = 0.0
var flash_timer: float = 0.0
var hit_count: int = 0
var vfx_layer: Node = null


func _ready() -> void:
	collision_layer = 4 # Enemies layer so hero strikes hit it cleanly
	collision_mask = 0

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 28.0
	col.shape = shape
	add_child(col)

	sprite = Sprite2D.new()
	sprite.texture = DataRegistry.make_lit_canvas_texture(
		"res://assets/sprites/props/training_dummy.png",
		"res://assets/sprites/props/training_dummy_n.png"
	)
	sprite.scale = Vector2(0.46, 0.46)
	sprite.position = Vector2(0, -44)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/hit_flash.gdshader")
	sprite.material = mat
	add_child(sprite)

	var lbl := Label.new()
	lbl.text = "[+] Training Dummy"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-72, -112)
	lbl.custom_minimum_size = Vector2(144, 20)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#fde047"))
	lbl.add_theme_color_override("font_outline_color", Color("#09090d"))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)


func _process(delta: float) -> void:
	# Damped spring wobble
	wobble_vel += -wobble_angle * 160.0 * delta
	wobble_vel *= pow(0.015, delta)
	wobble_angle += wobble_vel * delta
	sprite.rotation = wobble_angle

	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - delta)
		(sprite.material as ShaderMaterial).set_shader_parameter("flash_amount", flash_timer / 0.14)


func take_hit(raw_dmg: float, is_crit: bool, color: Color, source: String = "attack", dir_x: float = 1.0) -> void:
	hit_count += 1
	var dmg := maxi(1, int(round(raw_dmg * (1.7 if is_crit else 1.0))))
	wobble_vel += (1.0 if dir_x >= 0.0 else -1.0) * (12.0 if is_crit else 7.5)
	flash_timer = 0.14
	AudioManager.play_sfx("crit" if is_crit else "hit", 0.08, -5.0)
	if vfx_layer != null:
		vfx_layer.spawn_burst(global_position + Vector2(0, -34), color, 14 if is_crit else 7, 190.0, 4.0)
		vfx_layer.spawn_text(
			global_position + Vector2(0, -68),
			"%d!" % dmg if is_crit else str(dmg),
			Color("#fde047") if is_crit else color,
			22 if is_crit else 17,
			is_crit
		)
		if hit_count % 5 == 0:
			var sc := InputDeviceManager.get_scheme()
			var tips: Array[String] = [
				"Try %s for Signature Special!" % sc["special"],
				"%s for Charged Strike!" % sc["charge"],
				"Swap weapons at the Armory (East)!",
				"Mighty strike!",
			]
			vfx_layer.spawn_text(global_position + Vector2(0, -104), tips[(hit_count / 5 - 1) % tips.size()], Color("#a7f3d0"), 14, false)
	GameEvents.dummy_struck.emit(dmg, is_crit, source)
