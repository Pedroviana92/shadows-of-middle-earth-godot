extends SceneTree
## Renders 1280x720 Metal screenshots verifying all 4 new gameplay & UI upgrades:
## 1) Zero-scroll Two-Column Armory Hover-Inspector Modal
## 2) Zero-scroll Two-Column Mirror of Galadriel Hover-Inspector Modal
## 3) Act I Moria Combat: Legolas drawing hand-wielded Bow + curious room discovery objects
## 4) Act I Moria Combat: Aragorn mid-slash gripping hand-wielded Longsword
## 5) Room-Cleared Celebration Banner + Golden Firework Bursts (right before auto Boon Draft)

const OUT_DIR := "/Users/pedroviana/.gemini/antigravity/brain/e1b6e7ea-53e5-4e8d-a31a-4d5988c4e78e/scratch"
var _step: int = 0
var _wait: int = 0
var _main: Node2D = null


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 20:
		return false
	_wait = 0

	match _step:
		0:
			var save_mgr: Node = root.get_node("SaveManager")
			save_mgr.create_new_slot(3)
			save_mgr.current_save["selected_hero_id"] = "aragorn"
			save_mgr.current_save["selected_weapon_id"] = "sword"
			save_mgr.current_save["mithril"] = 250
			save_mgr.current_save["onboarding"]["intro_seen"] = true
			save_mgr.current_save["onboarding"]["picked_hero"] = true
			save_mgr.current_save["onboarding"]["picked_weapon"] = true
			save_mgr.persist()
			_main = load("res://src/Main.gd").new()
			root.add_child(_main)
			_main._on_slot_selected(3, false)
			_main.hub_ui.close_modal()
			_main.hub_ui.open_weapons_modal()
			_step = 1
		1:
			_save_shot("v2_01_armory_hover.png")
			_main.hub_ui.open_mirror_modal()
			_step = 2
		2:
			_save_shot("v2_02_mirror_hover.png")
			_main.hub_ui.close_modal()
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.current_save["selected_hero_id"] = "legolas"
			save_mgr2.current_save["selected_weapon_id"] = "bow"
			_main.hub_ui._handle_embark_click()
			_step = 3
		3:
			var run: Node2D = _main.run_scene
			run.hero.global_position = Vector2(-60.0, 110.0)
			run.hero.aim_angle = 0.0
			_step = 4
		4:
			var run_b: Node2D = _main.run_scene
			run_b.hero.attack_anim = 0.30
			run_b.hero.aim_angle = 0.0
			run_b.hero._perform_primary_attack()
			run_b.hero._update_visual_animation(0.01)
			run_b.hero.anim_sprite.pause()
			run_b.hero.anim_sprite.frame = 6
			run_b.hero.weapon_sprite.pause()
			run_b.hero.weapon_sprite.frame = 6
			run_b.projectile_mgr._physics_process(0.05)
			_save_shot("v2_03_legolas_bow_hands.png")
			run_b.hero.apply_loadout("aragorn", "sword", run_b.hero.mods)
			run_b.hero.global_position = Vector2(20.0, 80.0)
			run_b.hero.aim_angle = 0.0
			_step = 5
		5:
			var run2: Node2D = _main.run_scene
			run2.hero.attack_anim = 0.30
			run2.hero.aim_angle = 0.0
			run2.hero._perform_primary_attack()
			run2.hero._update_visual_animation(0.01)
			run2.hero.anim_sprite.pause()
			run2.hero.anim_sprite.frame = 3
			run2.hero.weapon_sprite.pause()
			run2.hero.weapon_sprite.frame = 3
			_save_shot("v2_04_aragorn_sword_hands.png")
			var run3: Node2D = _main.run_scene
			run3.pending_waves.clear()
			for e in run3.active_enemies.duplicate():
				if is_instance_valid(e):
					e.take_hit(99999.0, false, Color.WHITE, "shot", 0.0)
			run3._cleanup_lists()
			run3._on_combat_room_cleared()
			_step = 6
		6:
			_save_shot("v2_05_room_celebration.png")
			var save_mgr3: Node = root.get_node("SaveManager")
			save_mgr3.delete_slot(3)
			save_mgr3.set_active_slot(1)
			print("V2_SCREENSHOTS_DONE")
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
