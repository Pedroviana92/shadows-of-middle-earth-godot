extends Node2D
## Root Game Coordinator for Shadows of Middle-earth (Godot 4.7 — 2.5D HD-2D Edition).
## Manages Title Screen (3 Chronicles) <-> 2.5D Rivendell Courtyard <-> 2.5D 4-Act Dungeon Runs.

var title_screen: CanvasLayer
var hub_scene: Node
var hub_ui: CanvasLayer
var run_scene: Node
var run_ui: CanvasLayer


func _ready() -> void:
	title_screen = load("res://src/ui/TitleScreen.gd").new()
	title_screen.slot_selected.connect(_on_slot_selected)
	title_screen.open_controls_requested.connect(_on_title_controls)
	add_child(title_screen)

	hub_ui = load("res://src/ui/HubInterface.gd").new()
	hub_ui.visible = false
	add_child(hub_ui)

	run_ui = load("res://src/ui/RunInterface.gd").new()
	run_ui.visible = false
	add_child(run_ui)

	GameEvents.station_requested.connect(_on_station_requested)
	GameEvents.embark_requested.connect(_enter_dungeon_run)
	GameEvents.return_to_hub_requested.connect(_enter_rivendell_hub)
	GameEvents.return_to_title_requested.connect(_show_title_screen)
	GameEvents.modal_closed.connect(func():
		if title_screen.visible:
			hub_ui.visible = false
			UITheme.focus_first_button(title_screen.slots_row)
	)

	_show_title_screen()


func _show_title_screen() -> void:
	_clear_world_scenes()
	hub_ui.visible = false
	hub_ui.hub_ref = null
	run_ui.visible = false
	run_ui.run_ref = null
	title_screen.visible = true
	title_screen.refresh()
	AudioManager.set_theme("hub")


func _on_title_controls() -> void:
	hub_ui.visible = true
	hub_ui.hud_root.visible = false
	hub_ui.open_controls_modal()


func _on_slot_selected(slot_id: int, is_new: bool) -> void:
	if is_new:
		SaveManager.create_new_slot(slot_id)
	else:
		SaveManager.load_slot(slot_id)
	_enter_rivendell_hub()


func _enter_rivendell_hub() -> void:
	title_screen.visible = false
	_clear_world_scenes()
	run_ui.visible = false
	run_ui.run_ref = null

	hub_scene = load("res://src/world/RivendellHub.gd").new()
	add_child(hub_scene)

	hub_ui.hub_ref = hub_scene
	hub_ui.visible = true
	hub_ui.hud_root.visible = true
	hub_ui.refresh_hud()
	AudioManager.set_theme("hub")

	if not SaveManager.current_save.get("onboarding", {}).get("intro_seen", false):
		hub_ui.open_prologue_modal()


func _enter_dungeon_run() -> void:
	title_screen.visible = false
	hub_ui.visible = false
	hub_ui.hub_ref = null
	_clear_world_scenes()

	run_scene = load("res://src/world/DungeonRun.gd").new()
	add_child(run_scene)
	if run_scene.has_signal("screen_flash_requested"):
		run_scene.screen_flash_requested.connect(run_ui.trigger_damage_flash)

	run_ui.run_ref = run_scene
	run_ui.visible = true
	run_ui.hud_root.visible = true
	AudioManager.play_sfx("door_open", 0.04, -4.0)


func _clear_world_scenes() -> void:
	if hub_scene != null:
		hub_scene.queue_free()
		hub_scene = null
	if run_scene != null:
		run_scene.queue_free()
		run_scene = null


func _on_station_requested(station_id: String) -> void:
	if hub_scene == null:
		return
	hub_ui.open_station_modal(station_id)
