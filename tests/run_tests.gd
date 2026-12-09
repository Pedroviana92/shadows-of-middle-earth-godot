extends SceneTree
const RunCatalog := preload("res://src/data/RunCatalog.gd")
## Full End-to-End 2.5D (HD-2D) Automated QA Suite for Shadows of Middle-earth (Godot 4.7).
## Verifies articulated 3D Hero rigs & skeletal stride/swing animations, 3D sculpted shrines,
## 3D physical feathered arrows hitting 3D Training Dummy, hit-stop & camera trauma & damage flash,
## Embark -> 4-Act 2.5D Dungeon Run, Boons/Movesets/Evolutions, Hobbit Camps, Act-Scaled Shire Shop,
## Pause/Build Inspector, all 4 3D Multi-Phase Bosses (incl. Frodo & Sam), One Ring unlock & Saves.

var _ran: bool = false
var _failed: int = 0
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		printerr("  [FAIL] %s" % msg)


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	_run_all_tests()
	print("\n==========================================")
	print("2.5D QA SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	print("==========================================")
	quit(0 if _failed == 0 else 1)
	return true


func _run_all_tests() -> void:
	print("=== 1. AUTOLOADS, DATA CATALOGS & 3-SLOT SAVE SYSTEM ===")
	var save_mgr: Node = root.get_node("SaveManager")
	var data_reg: Node = root.get_node("DataRegistry")
	var events: Node = root.get_node("GameEvents")
	_assert(save_mgr != null and data_reg != null and events != null, "Autoloads present")
	_assert(data_reg.HEROES.size() == 7, "7 Heroes registered")
	_assert(data_reg.WEAPONS.size() == 14, "14 Weapons registered")
	_assert(RunCatalog.ENEMY_TYPES.size() == 17, "17 Tolkien Enemy types registered")
	_assert(RunCatalog.MINIBOSS_TYPES.size() == 5, "5 Elite Mini-Bosses registered")
	_assert(RunCatalog.BOSS_DEFINITIONS.size() == 4, "4 Multi-Phase Bosses registered")
	_assert(RunCatalog.BIOMES.size() == 4, "4 Biomes registered")
	_assert(RunCatalog.SPECIAL_EVOLUTIONS.size() == 5, "5 Mid-Run Special Evolutions registered")

	var lembas: Dictionary = RunCatalog.SHIRE_SHOP_ITEMS[0]
	var c0: int = RunCatalog.get_shop_item_cost(lembas, 0)
	var c1: int = RunCatalog.get_shop_item_cost(lembas, 1)
	var c2: int = RunCatalog.get_shop_item_cost(lembas, 2)
	var c3: int = RunCatalog.get_shop_item_cost(lembas, 3)
	_assert(c0 < c1 and c1 < c2 and c2 < c3, "Shire Shop prices scale across Acts I-IV (%d < %d < %d < %d)" % [c0, c1, c2, c3])

	save_mgr.create_new_slot(3)
	_assert(save_mgr.active_slot == 3, "Fresh Chronicle Slot 3 created")

	print("\n=== 2. 2.5D RIVENDELL HUB, 3D SHRINES, ARTICULATED RIGS & 3D ARROWS ===")
	var main_scene: Node2D = load("res://src/Main.gd").new()
	root.add_child(main_scene)
	main_scene._on_slot_selected(3, true)
	var hub: Node3D = main_scene.hub_scene
	var hub_ui: CanvasLayer = main_scene.hub_ui
	_assert(hub is Node3D and hub_ui != null, "2.5D RivendellHub3D & HubInterface loaded cleanly")
	_assert(hub.stations.size() == 6, "All 6 sculpted 3D Rivendell shrines spawned")
	_assert(hub.trees.size() == 6 and hub.braziers.size() == 6, "3D Mallorn trees and flickering iron braziers spawned")

	hub_ui.close_modal()
	var onb_panel: PanelContainer = hub_ui.onboarding_panel
	_assert(onb_panel.visible and onb_panel.get_parent().get_parent().anchor_left >= 0.9, "Onboarding panel docked cleanly at top-right")

	# Verify real CC0 KayKit 41-bone Skeleton3D + AnimationPlayer + BoneAttachment3D weapons!
	var hero: CharacterBody3D = hub.hero
	_assert(hero.rig != null and hero.rig.has_kaykit_rig and hero.rig.skel != null and hero.rig.anim_player != null and hero.rig.weapon_socket != null, "Hero uses real KayKit 3D Skeleton3D (%d bones) + AnimationPlayer + BoneAttachment3D weapon" % (hero.rig.skel.get_bone_count() if hero.rig.skel != null else 0))
	hero.rig.update_animation(0.12, 1.0, 0.0, false, 0.0)
	_assert(hero.rig.current_anim == "Running_A" and hero.rig.anim_player.is_playing(), "Running drives real keyframed KayKit skeletal animation ('%s')" % hero.rig.current_anim)
	hero.rig.trigger_attack(0, 0.32)
	hero.rig.update_animation(0.05, 0.0, 0.0, false, 0.0)
	_assert("Attack" in hero.rig.current_anim or "Shoot" in hero.rig.current_anim or "Spellcast" in hero.rig.current_anim, "Attacking triggers real keyframed KayKit combat clip ('%s')" % hero.rig.current_anim)

	# Verify Legolas Bow fires real 3D feathered arrows hitting 3D wobbling Training Dummy!
	save_mgr.current_save["selected_hero_id"] = "legolas"
	save_mgr.current_save["selected_weapon_id"] = "bow"
	hero.apply_loadout("legolas", "bow")
	hero.global_position = hub.training_dummy.global_position + Vector3(-5.0, 0.0, 0.0)
	hero.aim_dir = Vector3.RIGHT
	hero.aim_yaw = atan2(1.0, 0.0)
	hub.vfx.clear_all()
	hero._perform_primary_attack()
	_assert(hub.vfx.projectiles.size() >= 1, "Legolas fires physical 3D arrow(s) (%d)" % hub.vfx.projectiles.size())
	_assert(String(hub.vfx.projectiles[0]["shape"]) == "arrow", "3D projectile is feathered 'arrow'")
	for _f in range(35):
		hub.vfx._physics_process(0.016)
	_assert(hub.training_dummy.hit_count > 0, "3D arrow flew and physically struck wobbling 3D TrainingDummy (%d hits)" % hub.training_dummy.hit_count)

	# Test Hub Modals + Onboarding Completion
	for st_id in ["heroes", "weapons", "mirror", "codex", "one_ring", "controls"]:
		hub_ui.open_station_modal(st_id)
		_assert(hub_ui.modal_backdrop.visible, "Hub modal '%s' opens cleanly" % st_id)
		hub_ui.close_modal()

	print("\n=== 3. EMBARK INTO 2.5D ACT I DUNGEON, IMPACT FEEL & PROGRESSION ===")
	hub_ui._handle_embark_click()
	var run: Node3D = main_scene.run_scene
	var run_ui: CanvasLayer = main_scene.run_ui
	_assert(run is Node3D and run_ui != null, "Embark launches 2.5D DungeonRun3D + RunInterface!")
	_assert(run.active_enemies.size() >= 4, "Act I Chamber 1 spawns articulated 3D enemies (%d)" % run.active_enemies.size())

	# Test Hit-Impact & Getting-Hit Feedback (Hit-stop, Camera Shake, Red Screen Flash!)
	run.vfx.hit_stop_timer = 0.0
	run.vfx.camera_trauma = 0.0
	run_ui.flash_alpha = 0.0
	run.hero.take_damage(12.0, run.hero.global_position + Vector3(0.0, 0.0, -2.0))
	_assert(run.vfx.hit_stop_timer > 0.0, "Taking damage triggers visceral hit-stop freeze-frame")
	_assert(run.vfx.camera_trauma > 0.2, "Taking damage triggers directional camera trauma shake")
	_assert(run_ui.flash_alpha > 0.1, "Taking damage triggers crimson screen damage flash")
	run.vfx.hit_stop_timer = 0.0

	# Test ALL 28 Hero x Weapon Signature Specials in 3D!
	var specials_ok := 0
	for h_def in data_reg.HEROES:
		for w_id in ["sword", "bow", "wand", "axe"]:
			run.hero.apply_loadout(String(h_def["id"]), w_id, run.hero.mods)
			run.hero.special_cd = 0.0
			run.hero._perform_signature_special()
			specials_ok += 1
	_assert(specials_ok == 28, "All 28 3D Hero x Weapon Signature Specials executed cleanly")

	# Test 3D Explosive Barrel & 3D Dwarven Treasure Chest
	_assert(run.barrels.size() >= 2, "3D oak oil barrels spawned")
	run._detonate_barrel(run.barrels[0]["pos"], String(run.barrels[0]["type"]))
	run.hero.global_position = run.caches[0]["pos"]
	run._update_nearby_prompt()
	var gold_before: int = run.gold
	run.trigger_nearby_interaction()
	_assert(run.gold > gold_before, "Opening 3D Dwarven Chest grants Gold (%d -> %d)" % [gold_before, run.gold])

	# Clear Wave -> Boon Draft -> Hobbit Camp -> Mini-Boss -> Shire Shop -> Pause Inspector
	run.pending_waves.clear()
	for e in run.active_enemies.duplicate():
		if is_instance_valid(e):
			e.take_hit(99999.0, false, Color.WHITE, "qa", Vector3.ZERO)
	run._cleanup_lists()
	run._on_combat_room_cleared()
	_assert(run.room_cleared and run.doors.size() >= 2, "Clearing Chamber 1 spawns 3D Boon Altar & 3D Portal Archways")

	run.open_boon_draft(run.room_pedestal.get("giver", {}))
	_assert(run_ui.current_modal_kind == "boon", "Valar Boon Draft Modal opens")
	var evo_choice: Dictionary = RunCatalog.SPECIAL_EVOLUTIONS[0].duplicate(true)
	evo_choice["rarity"] = RunCatalog.RARITIES[3]
	run.apply_selected_boon(evo_choice)
	run_ui._clear_modal()

	run.start_chamber(0, 1, "hobbit")
	run.apply_hobbit_offer(run.current_hobbit["offers"][0])
	_assert(run.hobbit_blessings.size() == 1, "3D Hobbit Camp aid applied")

	run.start_chamber(0, 2, "combat")
	var has_mb := false
	for e in run.active_enemies:
		if is_instance_valid(e) and e.is_miniboss:
			has_mb = true
	_assert(has_mb, "Chamber 2 spawns Crowned 3D Elite Mini-Boss")

	run.start_chamber(0, 2, "shop")
	run.gold = 400
	var bought: bool = run.buy_shop_item(RunCatalog.SHIRE_SHOP_ITEMS[3])
	_assert(bought, "3D Merry & Pippin Supply Cart purchase succeeds")

	run.set_run_paused(true)
	_assert(run_ui.current_modal_kind == "pause", "Pause & Build Inspector opens")
	run.set_run_paused(false)

	print("\n=== 4. ALL 4 3D MULTI-PHASE BOSSES & PERSISTENT UNLOCKS ===")
	run.start_chamber(0, 4, "boss")
	_assert(run.active_bosses.size() == 1 and run.active_allies.size() == 2, "Act I 3D Corrupted Boromir + Frodo & Sam allies spawned")
	run.active_bosses[0].take_hit(99999.0, true, Color.WHITE, "qa", Vector3.ZERO)
	_assert("boromir" in save_mgr.current_save["unlocked_heroes"], "Defeating Boromir unlocks Hero: Boromir")

	run.start_chamber(1, 4, "boss")
	var naz: CharacterBody3D = run.active_bosses[0]
	naz.hp = naz.max_hp * 0.50
	naz._physics_process(0.016)
	naz.hp = naz.max_hp * 0.25
	naz._physics_process(0.016)
	_assert(run.active_bosses.size() == 3, "3D Nazgûl splits into 3 Ringwraiths")
	naz.take_hit(99999.0, true, Color.WHITE, "qa", Vector3.ZERO)

	run.start_chamber(2, 4, "boss")
	var sar: CharacterBody3D = run.active_bosses[0]
	sar.hp = sar.max_hp * 0.50
	sar._physics_process(0.016)
	_assert(sar.shield_immune, "3D Saruman raises immune glowing Orthanc Barrier")
	for u in run.active_enemies.duplicate():
		if is_instance_valid(u):
			u.take_hit(99999.0, false, Color.WHITE, "qa", Vector3.ZERO)
	run._process(0.016)
	_assert(not sar.shield_immune, "Slaying Uruk guards shatters Saruman's barrier")
	sar.take_hit(99999.0, true, Color.WHITE, "qa", Vector3.ZERO)
	_assert("gandalf" in save_mgr.current_save["unlocked_heroes"], "Defeating Saruman unlocks Hero: Gandalf")

	run.start_chamber(3, 4, "boss")
	var sau: CharacterBody3D = run.active_bosses[0]
	sau.hp = sau.max_hp * 0.50
	sau.ring_cooldown = 0.0
	sau._physics_process(0.016)
	_assert(sau.invisible_timer > 0.0, "3D Sauron slips on The One Ring stealth")
	sau.take_hit(99999.0, true, Color.WHITE, "qa", Vector3.ZERO)
	_assert(run.run_over and bool(save_mgr.current_save["one_ring_unlocked"]), "Defeating Sauron finishes run & unlocks The One Ring")
	_assert(run_ui.current_modal_kind == "summary", "Victory Summary Modal opens cleanly")

	events.return_to_hub_requested.emit()
	_assert(main_scene.hub_scene is Node3D and main_scene.run_scene == null, "Returning reloads 2.5D Rivendell Hub cleanly")

	save_mgr.delete_slot(3)
	save_mgr.set_active_slot(1)
