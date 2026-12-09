extends SceneTree
## Renders 1280x720 Metal screenshots of PlayStation & Xbox Controller Compatibility:
## 1) 3-Column Adaptive Controls Guide (Keyboard & Mouse | PlayStation PS5/PS4 | Xbox One/Series)
## 2) Live In-Run Combat with PlayStation DualSense prompts on Vertical Left HUD + Directional Aim Chevron!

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
			save_mgr.current_save["selected_hero_id"] = "legolas"
			save_mgr.current_save["selected_weapon_id"] = "bow"
			save_mgr.current_save["onboarding"]["intro_seen"] = true
			save_mgr.current_save["onboarding"]["picked_hero"] = true
			save_mgr.current_save["onboarding"]["picked_weapon"] = true
			save_mgr.persist()
			root.get_node("InputDeviceManager").set_prompt_override("ps5")
			_main = load("res://src/Main.gd").new()
			root.add_child(_main)
			_main._on_slot_selected(3, false)
			_main.hub_ui.open_controls_modal()
			_step = 1
		1:
			_save_shot("v4_01_controls_ps_xbox.png")
			_main.hub_ui.close_modal()
			_main.hub_ui._handle_embark_click()
			_step = 2
		2:
			var run: Node2D = _main.run_scene
			run.hero.equip_cast_power(RunCatalog.get_cast_power("great_eagles"))
			run.hero.aim_angle = -0.35
			run.hero.queue_redraw()
			_step = 3
		3:
			_save_shot("v4_02_ps5_hud_chevron.png")
			root.get_node("InputDeviceManager").set_prompt_override("")
			var save_mgr2: Node = root.get_node("SaveManager")
			save_mgr2.delete_slot(3)
			save_mgr2.set_active_slot(1)
			print("V4_SCREENSHOTS_DONE")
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
