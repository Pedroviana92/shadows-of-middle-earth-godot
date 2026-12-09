extends StaticBody3D
## Articulated 3D Medieval Orc Training Dummy — wobbles with spring physics when struck,
## responds to Primary Combos, Charged Strikes, Arrows, Casts, and all 28 Signature Specials!

const Props := preload("res://src/3d/MedievalProps3D.gd")

var is_dummy: bool = true
var alive: bool = true
var hit_radius: float = 0.88
var hit_count: int = 0
var vfx: Node3D = null

var visual_root: Node3D
var wobble_pivot: Node3D
var wobble_vel: Vector2 = Vector2.ZERO
var wobble_ang: Vector2 = Vector2.ZERO


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.65
	cap.height = 1.9
	col.shape = cap
	col.position = Vector3(0.0, 0.95, 0.0)
	add_child(col)

	visual_root = Props.build_training_dummy()
	add_child(visual_root)
	wobble_pivot = visual_root.get_node_or_null("WobblePivot")

	var lbl := Label3D.new()
	lbl.text = "Training Dummy"
	lbl.font_size = 34
	lbl.pixel_size = 0.015
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color("#fde047")
	lbl.outline_modulate = Color("#080a0f")
	lbl.outline_size = 8
	lbl.position = Vector3(0.0, 2.55, 0.0)
	add_child(lbl)


func _process(delta: float) -> void:
	wobble_vel += -wobble_ang * 150.0 * delta
	wobble_vel *= pow(0.015, delta)
	wobble_ang += wobble_vel * delta
	if wobble_pivot != null:
		wobble_pivot.rotation.x = wobble_ang.y
		wobble_pivot.rotation.z = -wobble_ang.x


func take_hit(raw_dmg: float, is_crit: bool, color: Color, source: String = "attack", kb_vec: Variant = Vector3.ZERO) -> void:
	hit_count += 1
	var dir_x := 1.0
	var dir_z := 0.0
	if kb_vec is Vector3 and (kb_vec as Vector3).length() > 0.01:
		var n := (kb_vec as Vector3).normalized()
		dir_x = n.x
		dir_z = n.z
	wobble_vel += Vector2(dir_x, dir_z) * (9.5 if is_crit else 6.0)
	var amt := int(round(raw_dmg))
	if vfx != null:
		vfx.spawn_floating_text(global_position, ("%d!" % amt) if is_crit else str(amt), color, is_crit)
	GameEvents.dummy_struck.emit(amt, is_crit, source)
