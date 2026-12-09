extends SceneTree
## Renders 1280x720 Metal screenshots of Combat Feel (Hitstop, Hitstun/Recovery Frames, Hurt Animations & Armor Break):
## 1) Enemy Mid-Impact Hitstop + LPC Hurt Recoil + ARMOR BREAK! Shockwave
## 2) Hero Hurt Recovery Frames + Recoil Pose + Crimson Impact Flash

const RunCatalog := preload("res://src/data/RunCatalog.gd")
const OUT_DIR := "/Users/pedroviana/.gemini/antigravity/brain/e1b6e7ea-53e5-4e8d-a31a-4d5988c4e78e/scratch"
var _step: int = 0
var _wait: int = 0
var _main: Node2D = null


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 14:
		return false
	_wait = 0

	match _step:
		0:
			var save_mgr: Node = root.get_node("SaveManager")
			save_mgr.create_new_slot(3)
			save_mgr.current_save["selected_hero_id"] = "aragorn"
			save_mgr.current_save["selected_weapon_id"] = "sword"
			save_mgr.current_save["onboarding"]["intro_seen"] = true
			save_mgr.current_save["onboarding"]["picked_hero"] = true
			save_mgr.current_save["onboarding"]["picked_weapon"] = true
			save_mgr.persist()
			_main = load("res://src/Main.gd").new()
			root.add_child(_main)
			_main._on_slot_selected(3, false)
			_main.hub_ui._handle_embark_click()
			_step = 1
		1:
			var run: Node2D = _main.run_scene
			var hp_pos: Vector2 = run.hero.global_position
			run.camera.global_position = hp_pos
			run.camera.reset_smoothing()
			run.hero.aim_angle = 0.0
			# Pick 2 humanoid enemies and position them right in front of Aragorn for a cleave + Armor Break!
			var placed: Array = []
			for en in run.active_enemies:
				if is_instance_valid(en) and en.anim_sprite != null:
					placed.append(en)
					if placed.size() >= 2:
						break
			if placed.size() >= 1:
				var e0: CharacterBody2D = placed[0]
				e0.global_position = hp_pos + Vector2(68.0, -24.0)
				e0.max_armor = 40.0
				e0.armor = 12.0
				e0.hp = e0.max_hp
			if placed.size() >= 2:
				var e1: CharacterBody2D = placed[1]
				e1.global_position = hp_pos + Vector2(82.0, 26.0)
				e1.armor = 0.0
				e1.hp = e1.max_hp
			run.hero._perform_primary_attack()
			for e in placed:
				e.update_sprite_animation()
			_step = 2
			_wait = 13 # Capture on the very next rendered frame (inside active hitstop!)
		2:
			_save_shot("v5_01_enemy_hitstun_armor_break.png")
			var run: Node2D = _main.run_scene
			run.hit_stop_timer = 0.0
			run._set_combat_frozen(false)
			run.hero.invuln_timer = 0.0
			run.hero.take_damage(24.0, run.hero.global_position + Vector2(65.0, 0.0))
			run.hero._update_visual_animation(0.02)
			_step = 3
			_wait = 13
		3:
			_save_shot("v5_02_hero_hurt_recovery.png")
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.delete_slot(3)
			save_mgr2.set_active_slot(1)
			print("V5_SCREENSHOTS_DONE")
			quit(0)
			return true
	return false


func _save_shot(fname: String) -> void:
	RenderingServer.force_draw(true)
	var img: Image = root.get_texture().get_image()
	if img != null:
		var p := "%s/%s" % [OUT_DIR, fname]
		img.save_png(p)
		print("SAVED: %s (%dx%d)" % [p, img.get_width(), img.get_height()])
