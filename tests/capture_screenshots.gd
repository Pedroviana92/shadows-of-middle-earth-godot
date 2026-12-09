extends SceneTree
## Renders real 1280x720 Metal 2.5D screenshots of Rivendell Courtyard 3D,
## Legolas firing 3D feathered arrows, Act I Moria 3D Combat, and Corrupted Boromir 3D Boss Fight!

const OUT_DIR := "/Users/pedroviana/.gemini/antigravity/brain/e1b6e7ea-53e5-4e8d-a31a-4d5988c4e78e/scratch"
var _step: int = 0
var _wait: int = 0
var _main: Node2D = null


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 8:
		return false
	_wait = 0

	match _step:
		0:
			var save_mgr: Node = root.get_node("SaveManager")
			save_mgr.create_new_slot(3)
			save_mgr.current_save["selected_hero_id"] = "legolas"
			save_mgr.current_save["selected_weapon_id"] = "bow"
			save_mgr.current_save["onboarding"]["intro_seen"] = true
			save_mgr.current_save["onboarding"]["picked_hero"] = false
			save_mgr.current_save["onboarding"]["picked_weapon"] = false
			save_mgr.persist()
			_main = load("res://src/Main.gd").new()
			root.add_child(_main)
			_main._on_slot_selected(3, false)
			_main.hub_ui.close_modal()
			_step = 1
		1:
			_save_shot("v25d_01_rivendell_hub.png")
			var hub: Node3D = _main.hub_scene
			hub.hero.global_position = Vector3(-1.5, 0.0, 1.5)
			hub.hero.aim_dir = Vector3(1.0, 0.0, -0.1).normalized()
			hub.hero.aim_yaw = atan2(hub.hero.aim_dir.x, hub.hero.aim_dir.z)
			hub.hero.rig.update_animation(0.15, 1.0, hub.hero.aim_yaw, false, 0.0)
			hub.hero._perform_primary_attack()
			hub.vfx._physics_process(0.06)
			hub.hero.attack_cd = 0.0
			hub.hero._perform_primary_attack()
			hub.vfx._physics_process(0.06)
			hub.hero.attack_cd = 0.0
			hub.hero._perform_primary_attack()
			hub.vfx._physics_process(0.03)
			_step = 2
		2:
			_save_shot("v25d_02_legolas_arrows.png")
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.current_save["onboarding"]["picked_hero"] = true
			save_mgr2.current_save["onboarding"]["picked_weapon"] = true
			_main.hub_ui._handle_embark_click()
			_step = 3
		3:
			var run: Node3D = _main.run_scene
			run.hero.global_position = Vector3(0.0, 0.0, 7.5)
			run.hero.aim_dir = Vector3.FORWARD
			run.hero.aim_yaw = atan2(0.0, -1.0)
			run.hero._perform_primary_attack()
			run.vfx._physics_process(0.07)
			run.hero._perform_signature_special()
			_step = 4
		4:
			_save_shot("v25d_03_moria_combat.png")
			_main.run_scene.start_chamber(0, 4, "boss")
			_step = 5
		5:
			_save_shot("v25d_04_boromir_boss.png")
			var save_mgr3: Node = root.get_node("SaveManager")
			save_mgr3.delete_slot(3)
			save_mgr3.set_active_slot(1)
			print("25D_SCREENSHOTS_DONE")
			quit(0)
			return true
	return false


func _save_shot(fname: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		var p := "%s/%s" % [OUT_DIR, fname]
		img.save_png(p)
		print("SAVED: %s (%dx%d)" % [p, img.get_width(), img.get_height()])
