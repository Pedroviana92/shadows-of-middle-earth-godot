extends SceneTree
## Renders real viewport screenshots of Rivendell Hub, Legolas firing arrows,
## Act I Dungeon Combat, and Corrupted Boromir + Frodo/Sam Boss Fight for visual QA!

const OUT_DIR := "/Users/pedroviana/.gemini/antigravity/brain/e1b6e7ea-53e5-4e8d-a31a-4d5988c4e78e/scratch"
var _step: int = 0
var _wait: int = 0
var _main: Node2D = null


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 6:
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
			# Screenshot 1: Rivendell Hub showing sculpted shrines + onboarding panel NOT overlapping hero!
			_save_shot("qa_01_rivendell_hub.png")
			# Move Legolas and fire 3 arrows so trails & bow draw are visible!
			var hub: Node2D = _main.hub_scene
			hub.hero.global_position = Vector2(-120.0, 120.0)
			hub.hero.velocity = Vector2(240.0, -40.0)
			hub.hero.aim_angle = Vector2(1.0, -0.35).angle()
			hub.hero._update_visual_animation(0.12)
			hub.hero._perform_primary_attack()
			hub.proj_manager._physics_process(0.06)
			hub.hero.attack_cd = 0.0
			hub.hero._perform_primary_attack()
			hub.proj_manager._physics_process(0.06)
			hub.hero.attack_cd = 0.0
			hub.hero._perform_primary_attack()
			hub.proj_manager._physics_process(0.03)
			_step = 2
		2:
			# Screenshot 2: Legolas firing visible feathered arrows with glowing trails & stride animation!
			_save_shot("qa_02_legolas_arrows.png")
			# Complete onboarding steps & Embark into Act I Dungeon Run!
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.current_save["onboarding"]["picked_hero"] = true
			save_mgr2.current_save["onboarding"]["picked_weapon"] = true
			_main.hub_ui._handle_embark_click()
			_step = 3
		3:
			# Fire arrows at Moria enemies in Act I Chamber 1!
			var run: Node2D = _main.run_scene
			run.hero.global_position = Vector2(0.0, 260.0)
			run.hero.aim_angle = -PI * 0.5
			run.hero._perform_primary_attack()
			run.projectile_mgr._physics_process(0.08)
			run.hero.attack_cd = 0.0
			run.hero._perform_primary_attack()
			run.projectile_mgr._physics_process(0.05)
			run.hero._perform_signature_special()
			_step = 4
		4:
			# Screenshot 3: Act I Moria Dungeon Combat with enemies, arrows, HUD, Minimap!
			_save_shot("qa_03_dungeon_combat.png")
			# Jump to Act I Corrupted Boromir Boss Fight with Frodo & Sam!
			_main.run_scene.start_chamber(0, 4, "boss")
			_step = 5
		5:
			# Screenshot 4: Corrupted Boromir Boss Arena with Frodo & Sam + Boss/Ally HP bars!
			_save_shot("qa_04_boromir_boss.png")
			var save_mgr: Node = root.get_node("SaveManager")
			save_mgr.delete_slot(3)
			save_mgr.set_active_slot(1)
			print("SCREENSHOTS_DONE")
			quit(0)
			return true
	return false


func _save_shot(fname: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		var p := "%s/%s" % [OUT_DIR, fname]
		img.save_png(p)
		print("SAVED: %s (%dx%d)" % [p, img.get_width(), img.get_height()])
