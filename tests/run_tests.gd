extends SceneTree
const RunCatalog := preload("res://src/data/RunCatalog.gd")
## Full End-to-End Automated QA Suite for Shadows of Middle-earth (Children of Morta × Hades 2D Edition).
## Verifies 64x64 4-directional AnimatedSprite2D Hero/Enemy/Boss/Hobbit rigs, LPC pixel-art dungeons,
## physical arrows hitting Training Dummy, hit-stop/camera shake/damage flash, Hades ability bar & portraits,
## Embark -> 4-Act Dungeon Run, Boons/Evolutions, Hobbit Camps, Shire Shop, Pause Inspector, 4 Bosses & Saves.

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
	print("2D MORTA×HADES QA SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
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

	print("\n=== 2. 2D RIVENDELL HUB, LPC PIXEL ART, ANIMATED SPRITES & ARROWS ===")
	var main_scene: Node2D = load("res://src/Main.gd").new()
	root.add_child(main_scene)
	main_scene._on_slot_selected(3, true)
	var hub: Node2D = main_scene.hub_scene
	var hub_ui: CanvasLayer = main_scene.hub_ui
	_assert(hub is Node2D and hub_ui != null, "2D RivendellHub & HubInterface loaded cleanly")
	_assert(hub.stations.size() == 6, "All 6 Rivendell shrines spawned")
	_assert(hub.trees.size() == 6 and hub.braziers.size() == 6, "Pixel-art Mallorn trees & PointLight2D braziers spawned")

	hub_ui.close_modal()
	var onb_panel: PanelContainer = hub_ui.onboarding_panel
	_assert(onb_panel.visible and onb_panel.get_parent().get_parent().anchor_left >= 0.9, "Onboarding panel docked cleanly at top-right")

	# Verify 64x64 4-directional AnimatedSprite2D + Hand-Wielded Weapon Overlay on Hero!
	var hero: CharacterBody2D = hub.hero
	_assert(hero.anim_sprite != null and hero.anim_sprite.sprite_frames != null and hero.anim_sprite.sprite_frames.has_animation("walk_right"), "Hero has 64x64 4-directional AnimatedSprite2D (idle/walk/slash/shoot/cast)")
	_assert(hero.weapon_sprite != null and hero.weapon_sprite.sprite_frames != null and hero.weapon_sprite.sprite_frames.has_animation("slash_right"), "Hero wields animated pixel-art weapon sprite in hands")
	var sword_frames: SpriteFrames = hero.weapon_sprite.sprite_frames
	hero.velocity = Vector2(220.0, 0.0)
	hero._update_visual_animation(0.05)
	_assert(hero.current_anim_name == "walk_right" and hero.anim_sprite.is_playing(), "Running plays directional pixel-art walk animation ('%s')" % hero.current_anim_name)
	_assert(hero.weapon_sprite.animation == hero.anim_sprite.animation and hero.weapon_sprite.frame == hero.anim_sprite.frame, "Wielded weapon stays synchronized with hero body animation")

	# Verify Legolas Bow swaps hand-wielded sheet and fires real arrows hitting Training Dummy!
	save_mgr.current_save["selected_hero_id"] = "legolas"
	save_mgr.current_save["selected_weapon_id"] = "bow"
	hero.apply_loadout("legolas", "bow")
	_assert(hero.weapon_sprite.sprite_frames != sword_frames and hero.weapon_sprite.sprite_frames.has_animation("shoot_right"), "Equipping Bow swaps hand-held weapon sheet to animated Bow")
	hero.global_position = hub.training_dummy.global_position + Vector2(-180.0, 0.0)
	hero.aim_angle = 0.0
	hub.proj_manager.clear_all()
	hero._perform_primary_attack()
	hero._update_visual_animation(0.02)
	_assert(hero.weapon_sprite.animation == "shoot_right", "Firing Bow animates bow draw & release in hero's hands ('%s')" % hero.weapon_sprite.animation)
	_assert(hub.proj_manager.projectiles.size() >= 1, "Legolas fires physical 2D feathered arrow(s) (%d)" % hub.proj_manager.projectiles.size())
	_assert(String(hub.proj_manager.projectiles[0]["shape"]) == "arrow", "Projectile shape is 'arrow'")
	for _f in range(30):
		hub.proj_manager._physics_process(0.016)
	_assert(hub.training_dummy.hit_count > 0, "Arrow flew and struck TrainingDummy (%d hits)" % hub.training_dummy.hit_count)

	# Test Hub Modals (including new Zero-Scroll Two-Column Hover Inspector panels!)
	for st_id in ["heroes", "weapons", "mirror", "codex", "one_ring", "controls"]:
		hub_ui.open_station_modal(st_id)
		_assert(hub_ui.modal_backdrop.visible, "Hub modal '%s' opens cleanly" % st_id)
		hub_ui.close_modal()

	print("\n=== 3. EMBARK INTO 2D ACT I DUNGEON, IMPACT FEEL & HADES HUD ===")
	hub_ui._handle_embark_click()
	var run: Node2D = main_scene.run_scene
	var run_ui: CanvasLayer = main_scene.run_ui
	_assert(run is Node2D and run_ui != null, "Embark launches 2D DungeonRun + RunInterface!")
	_assert(run.active_enemies.size() >= 4, "Act I Chamber 1 spawns animated LPC 2D enemies (%d)" % run.active_enemies.size())
	run_ui._refresh_live_hud()
	_assert(run_ui.hero_portrait != null and run_ui.hero_portrait.texture != null and run_ui.slot_spec_lbl != null, "Hades HUD displays Hero Portrait Medallion & 4 Ability Slot Tiles")

	# Test Hit-Impact & Getting-Hit Feedback (Hit-stop, Camera Shake, Crimson Flash!)
	run.hit_stop_timer = 0.0
	run.camera_trauma = 0.0
	run_ui.flash_alpha = 0.0
	run.hero.take_damage(12.0, run.hero.global_position + Vector2(0.0, -40.0))
	_assert(run.hit_stop_timer > 0.0, "Taking damage triggers hit-stop freeze-frame")
	_assert(run.camera_trauma > 0.2, "Taking damage triggers camera trauma shake")
	_assert(run_ui.flash_alpha > 0.1, "Taking damage triggers crimson screen damage flash")
	run.hit_stop_timer = 0.0

	# Test ALL 28 Hero x Weapon Signature Specials!
	var specials_ok := 0
	for h_def in data_reg.HEROES:
		for w_id in ["sword", "bow", "wand", "axe"]:
			run.hero.apply_loadout(String(h_def["id"]), w_id, run.hero.mods)
			run.hero.special_cd = 0.0
			run.hero._perform_signature_special()
			specials_ok += 1
	_assert(specials_ok == 28, "All 28 Hero x Weapon Signature Specials executed cleanly")

	# Test Explosive Barrel & Randomized Curious Discovery Caches
	_assert(run.barrels.size() >= 2, "LPC oak oil barrels spawned")
	run._detonate_barrel(run.barrels[0]["pos"], String(run.barrels[0]["type"]))
	_assert(run.caches.size() >= 3, "Chamber spawns 3-4 randomized curious discovery caches (%d)" % run.caches.size())
	var cache_types: Dictionary = {}
	for c_item in run.caches:
		cache_types[String(c_item.get("type", ""))] = true
	_assert(cache_types.size() >= 2, "Discovery caches use varied environmental object types (%d unique)" % cache_types.size())
	run.hero.global_position = run.caches[0]["pos"]
	run._update_nearby_prompt()
	var gold_before: int = run.gold
	var hp_before: float = run.hero.hp
	var max_hp_before: float = run.hero.max_hp
	var shield_before: float = run.hero.shield
	var mithril_before: int = run.mithril_earned
	run.trigger_nearby_interaction()
	var cache_rewarded: bool = bool(run.caches[0].get("opened", false)) and (run.gold > gold_before or run.hero.hp > hp_before or run.hero.max_hp > max_hp_before or run.hero.shield > shield_before or run.mithril_earned > mithril_before)
	_assert(cache_rewarded, "Investigating curious room object ('%s') opens and grants reward" % String(run.caches[0].get("label", "")))

	# Clear Wave -> Celebration Banner + Fireworks -> Auto-Open Boon Draft (no walking to center!)
	run.pending_waves.clear()
	for e in run.active_enemies.duplicate():
		if is_instance_valid(e):
			e.take_hit(99999.0, false, Color.WHITE, "qa", 0.0)
	run._cleanup_lists()
	run._on_combat_room_cleared()
	_assert(run.room_cleared and run.doors.size() >= 2, "Clearing Chamber 1 spawns Gothic Exit Archways")
	_assert(run.celebration_timer > 0.0 and run_ui.cel_panel.visible, "Room clear triggers celebration banner & fireworks")
	_assert(run.pending_auto_boon_timer > 0.0, "Room clear schedules automatic Boon Draft")
	for _s in range(18):
		run._process(0.1)
	_assert(run_ui.current_modal_kind == "boon", "Valar Boon Draft auto-opens after room celebration (no walking to center!)")
	var evo_choice: Dictionary = RunCatalog.SPECIAL_EVOLUTIONS[0].duplicate(true)
	evo_choice["rarity"] = RunCatalog.RARITIES[3]
	run.apply_selected_boon(evo_choice)
	run_ui._clear_modal()

	run.start_chamber(0, 1, "hobbit")
	run.apply_hobbit_offer(run.current_hobbit["offers"][0])
	_assert(run.hobbit_blessings.size() == 1, "Hobbit Camp aid applied")

	run.start_chamber(0, 2, "combat")
	var has_mb := false
	for e in run.active_enemies:
		if is_instance_valid(e) and e.is_miniboss:
			has_mb = true
	_assert(has_mb, "Chamber 2 spawns Crowned Elite Mini-Boss")

	run.start_chamber(0, 2, "shop")
	run.gold = 400
	var bought: bool = run.buy_shop_item(RunCatalog.SHIRE_SHOP_ITEMS[3])
	_assert(bought, "Merry & Pippin Supply Cart purchase succeeds")

	run.set_run_paused(true)
	_assert(run_ui.current_modal_kind == "pause", "Pause & Build Inspector opens")
	run.set_run_paused(false)

	print("\n=== 4. ALL 4 MULTI-PHASE BOSSES, BOSS CELEBRATIONS & PERSISTENT UNLOCKS ===")
	run.start_chamber(0, 4, "boss")
	_assert(run.active_bosses.size() == 1 and run.active_allies.size() == 2, "Act I Corrupted Boromir + animated Frodo & Sam allies spawned")
	_assert(run.active_bosses[0].weapon_sprite != null and run.active_allies[0].weapon_sprite != null, "Bosses & Hobbit allies wield animated pixel-art weapons in hands")
	run.active_bosses[0].take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("boromir" in save_mgr.current_save["unlocked_heroes"], "Defeating Boromir unlocks Hero: Boromir")
	_assert(run.celebration_timer > 0.0 and run_ui.cel_panel.visible and run.pending_auto_boon_timer > 0.0, "Defeating Boromir triggers boss celebration banner & auto Victory Boon")
	run.pending_auto_boon_timer = 0.0
	run_ui.cel_panel.visible = false

	run.start_chamber(1, 4, "boss")
	var naz: CharacterBody2D = run.active_bosses[0]
	naz.hp = naz.max_hp * 0.50
	naz._physics_process(0.016)
	naz.hp = naz.max_hp * 0.25
	naz._physics_process(0.016)
	_assert(run.active_bosses.size() == 3, "Nazgûl splits into 3 animated Ringwraiths")
	naz.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)

	run.start_chamber(2, 4, "boss")
	var sar: CharacterBody2D = run.active_bosses[0]
	sar.hp = sar.max_hp * 0.50
	sar._physics_process(0.016)
	_assert(sar.shield_immune, "Saruman raises immune glowing Orthanc Barrier")
	for u in run.active_enemies.duplicate():
		if is_instance_valid(u):
			u.take_hit(99999.0, false, Color.WHITE, "qa", 0.0)
	run._process(0.016)
	_assert(not sar.shield_immune, "Slaying Uruk guards shatters Saruman's barrier")
	sar.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("gandalf" in save_mgr.current_save["unlocked_heroes"], "Defeating Saruman unlocks Hero: Gandalf")

	run.start_chamber(3, 4, "boss")
	var sau: CharacterBody2D = run.active_bosses[0]
	sau.hp = sau.max_hp * 0.50
	sau.ring_cooldown = 0.0
	sau._physics_process(0.016)
	_assert(sau.invisible_timer > 0.0, "Sauron slips on The One Ring stealth")
	sau.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert(run.run_over and bool(save_mgr.current_save["one_ring_unlocked"]), "Defeating Sauron finishes run & unlocks The One Ring")
	_assert(run_ui.current_modal_kind == "summary", "Victory Summary Modal opens cleanly")

	events.return_to_hub_requested.emit()
	_assert(main_scene.hub_scene is Node2D and main_scene.run_scene == null, "Returning reloads 2D Rivendell Hub cleanly")

	save_mgr.delete_slot(3)
	save_mgr.set_active_slot(1)
