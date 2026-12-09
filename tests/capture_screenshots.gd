extends SceneTree
## Renders 1280x720 Metal screenshots verifying ALL 7 new visual & gameplay upgrades:
## 1) First-game-style Armory of Rivendell (7-col grid + 3 stat chips + gold-border kit list)
## 2) First-game-style Mirror of Galadriel (Hero switcher + banner + 4x2 all 8 rich cards w/ rank pips)
## 3) Compact Vertical Left HUD + Big Enemy / Mini-Boss Overhead HP Bar + Friendly Mountain Troll & Great Eagles!
## 4) Corrupted Boromir Boss Battle firing feathered Longbow arrows + swinging sword!
## 5) LOTR Illuminated Parchment Scrolls Boon Draft with Tolkien Uncial lettering!
## 6) Middle-earth Cast Power Keep vs. Replace Scroll Modal!

const RunCatalog := preload("res://src/data/RunCatalog.gd")
const OUT_DIR := "/Users/pedroviana/.gemini/antigravity/brain/e1b6e7ea-53e5-4e8d-a31a-4d5988c4e78e/scratch"
var _step: int = 0
var _wait: int = 0
var _main: Node2D = null


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 18:
		return false
	_wait = 0

	match _step:
		0:
			var save_mgr: Node = root.get_node("SaveManager")
			save_mgr.create_new_slot(3)
			save_mgr.current_save["selected_hero_id"] = "aragorn"
			save_mgr.current_save["selected_weapon_id"] = "sword"
			save_mgr.current_save["mithril"] = 280
			save_mgr.current_save["onboarding"]["intro_seen"] = true
			save_mgr.current_save["onboarding"]["picked_hero"] = true
			save_mgr.current_save["onboarding"]["picked_weapon"] = true
			save_mgr.set_hero_skill_rank("aragorn", "athelas_lore", 2)
			save_mgr.set_hero_skill_rank("aragorn", "line_of_elendil", 1)
			save_mgr.persist()
			_main = load("res://src/Main.gd").new()
			root.add_child(_main)
			_main._on_slot_selected(3, false)
			_main.hub_ui.close_modal()
			_main.hub_ui.open_weapons_modal()
			_step = 1
		1:
			_save_shot("v3_01_armory_first_game.png")
			_main.hub_ui.open_mirror_modal()
			_step = 2
		2:
			_save_shot("v3_02_mirror_first_game.png")
			_main.hub_ui.close_modal()
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.current_save["selected_hero_id"] = "legolas"
			save_mgr2.current_save["selected_weapon_id"] = "bow"
			_main.hub_ui._handle_embark_click()
			_step = 3
		3:
			var run: Node2D = _main.run_scene
			run.start_chamber(0, 2, "combat") # Includes Crowned Mini-Boss (big enemy HP bar!)
			run.hero.global_position = Vector2(-40.0, -140.0)
			run.hero.aim_angle = -PI * 0.5
			run.hero.equip_cast_power(RunCatalog.get_cast_power("troll_ally"))
			run.hero._perform_cast()
			run._execute_cast_power(RunCatalog.get_cast_power("great_eagles"), run.hero.global_position, 0.0)
			run._update_power_effects(0.25)
			_step = 4
		4:
			_save_shot("v3_03_compact_hud_troll_eagles.png")
			var run2: Node2D = _main.run_scene
			run2.start_chamber(0, 4, "boss")
			run2.hero.global_position = Vector2(0.0, 90.0)
			_step = 5
		5:
			var run_b: Node2D = _main.run_scene
			if not run_b.active_bosses.is_empty():
				var bor: CharacterBody2D = run_b.active_bosses[0]
				bor.global_position = Vector2(-120.0, -80.0)
				bor.aim_dir = (run_b.hero.global_position - bor.global_position).normalized()
				bor.boromir_bow_mode = true
				if bor.weapon_sprite != null and bor.bow_weapon_frames != null:
					bor.weapon_sprite.sprite_frames = bor.bow_weapon_frames
				bor.attack_vis_mode = "shoot"
				bor.attack_vis_timer = 0.4
				bor.current_attack = "boromir_bow_shot"
				bor._execute_boss_attack(run_b.hero)
				run_b.projectile_mgr._physics_process(0.14)
				bor.queue_redraw()
			_save_shot("v3_04_boromir_arrows.png")
			run_b.open_boon_draft()
			_step = 6
		6:
			_save_shot("v3_05_boon_scrolls.png")
			var run_p: Node2D = _main.run_scene
			run_p.hero.equip_cast_power(RunCatalog.get_cast_power("troll_ally"))
			run_p.offer_cast_power(RunCatalog.get_cast_power("great_eagles"), "MINI-BOSS RELIC DROP")
			_step = 7
		7:
			_save_shot("v3_06_power_swap_scroll.png")
			var save_mgr3: Node = root.get_node("SaveManager")
			save_mgr3.delete_slot(3)
			save_mgr3.set_active_slot(1)
			print("V3_SCREENSHOTS_DONE")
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
