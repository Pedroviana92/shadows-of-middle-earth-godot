extends SceneTree
## Renders 1280x720 Metal screenshots of the redesigned Children-of-Morta × Hades 2D Edition:
## 1) Rivendell Courtyard Hub (LPC castle flagstones, golden Mallorn trees, flickering PointLight2D braziers, Aragorn)
## 2) Fellowship Council / Mirror of Galadriel Modal (painted hero medallions + Mirror switcher)
## 3) Act I Mines of Moria Combat (LPC dungeon walls/barrels/enemies + Legolas arrows + Hades bottom-left HUD)
## 4) Act I Corrupted Boromir Boss Fight (animated Boromir, Frodo, Sam & Orcs)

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
			_save_shot("morta_01_rivendell_hub.png")
			_main.hub_ui.open_heroes_modal()
			_step = 2
		2:
			_save_shot("morta_02_council_modal.png")
			_main.hub_ui.close_modal()
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.current_save["selected_hero_id"] = "legolas"
			save_mgr2.current_save["selected_weapon_id"] = "bow"
			save_mgr2.current_save["onboarding"]["picked_hero"] = true
			save_mgr2.current_save["onboarding"]["picked_weapon"] = true
			_main.hub_ui._handle_embark_click()
			_step = 3
		3:
			var run: Node2D = _main.run_scene
			run.hero.global_position = Vector2(0.0, 140.0)
			run.hero.aim_angle = -PI * 0.5
			run.hero._perform_primary_attack()
			run.projectile_mgr._physics_process(0.06)
			run.hero._perform_signature_special()
			_step = 4
		4:
			_save_shot("morta_03_moria_combat.png")
			_main.run_scene.start_chamber(0, 4, "boss")
			_main.run_scene.hero.global_position = Vector2(0.0, 210.0)
			_step = 5
		5:
			_save_shot("morta_04_boromir_boss.png")
			var save_mgr3: Node = root.get_node("SaveManager")
			save_mgr3.delete_slot(3)
			save_mgr3.set_active_slot(1)
			print("MORTA_SCREENSHOTS_DONE")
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
