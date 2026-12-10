extends SceneTree
## Renders 1280x720 Metal screenshots of all 5 major visual upgrades:
## 1) 6-Category Mirror of Galadriel (Special & Weapon Charges + Boss-1 Gating + Controller Focus)
## 2) Armory Hero x Weapon Affinity Mismatch Warning (Aragorn inspecting Ember Wand)
## 3) Merry & Pippin's Second Breakfast Supply Cart (ZERO overlap!)
## 4) Animated Center-Screen Item Acquisition Popup (<= 2.0s)
## 5) Animated Eye of Sauron Player Death Cinematic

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
			save_mgr.current_save["selected_weapon_id"] = "wand"
			save_mgr.current_save["mithril"] = 85
			save_mgr.current_save["onboarding"]["intro_seen"] = true
			save_mgr.current_save["onboarding"]["picked_hero"] = true
			save_mgr.current_save["onboarding"]["picked_weapon"] = true
			save_mgr.persist()
			_main = load("res://src/Main.gd").new()
			root.add_child(_main)
			_main._on_slot_selected(3, false)
			_main.hub_ui.active_mirror_category = "special_charges"
			_main.hub_ui.open_mirror_modal()
			_step = 1
		1:
			_save_shot("v6_01_galadriel_shrine.png")
			_main.hub_ui.open_weapons_modal()
			_step = 2
		2:
			_save_shot("v6_02_armory_affinity.png")
			_main.hub_ui.close_modal()
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.current_save["selected_weapon_id"] = "sword"
			save_mgr2.persist()
			_main.hub_ui._handle_embark_click()
			_step = 3
		3:
			var run: Node2D = _main.run_scene
			run.start_chamber(0, 2, "shop")
			run.hero.global_position = Vector2(0.0, 95.0)
			run.camera.global_position = Vector2(0.0, 10.0)
			run.camera.reset_smoothing()
			_step = 4
		4:
			_save_shot("v6_03_merry_pippin_shop.png")
			var run: Node2D = _main.run_scene
			run.start_chamber(0, 1, "combat")
			run.camera.global_position = run.hero.global_position
			run.camera.reset_smoothing()
			root.get_node("GameEvents").item_acquired.emit({
				"badge": "ELVEN BLESSING",
				"name": "Weathered Elven Runestone",
				"effect": "+10 Max HP  •  +7 Mithril Shards",
				"icon": "*",
				"color": Color("#c084fc"),
				"duration": 1.85,
			})
			_step = 5
			_wait = 10
		5:
			_save_shot("v6_04_center_item_popup.png")
			var run: Node2D = _main.run_scene
			run._on_hero_died()
			_main.run_ui.death_timer = 1.65
			_step = 6
			_wait = 12
		6:
			_save_shot("v6_05_eye_of_sauron_death.png")
			var save_mgr3: Node = root.get_node("SaveManager")
			save_mgr3.delete_slot(3)
			save_mgr3.set_active_slot(1)
			print("V6_SCREENSHOTS_DONE")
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
