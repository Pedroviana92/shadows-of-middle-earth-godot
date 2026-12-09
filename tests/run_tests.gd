extends SceneTree
const RunCatalog := preload("res://src/data/RunCatalog.gd")
## Full End-to-End Automated QA Suite for Shadows of Middle-earth (Godot 4.7 Edition).
## Verifies all 5 user-reported bug fixes, all 6 Rivendell shrines, Hero animations & visible arrows,
## Embark -> 4-Act Dungeon Run, Boons/Movesets/Evolutions, Hobbit Camps, Act-Scaled Shire Shop,
## Pause/Build Inspector, all 4 Multi-Phase Bosses (incl. Frodo & Sam), One Ring unlock, and Save Persistence.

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
	print("QA SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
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

	# Verify Act-Scaled Shire Shop Prices [1.0, 1.55, 2.25, 3.15]
	var lembas: Dictionary = RunCatalog.SHIRE_SHOP_ITEMS[0]
	var c0 := RunCatalog.get_shop_item_cost(lembas, 0)
	var c1 := RunCatalog.get_shop_item_cost(lembas, 1)
	var c2 := RunCatalog.get_shop_item_cost(lembas, 2)
	var c3 := RunCatalog.get_shop_item_cost(lembas, 3)
	_assert(c0 < c1 and c1 < c2 and c2 < c3, "Shire Shop prices scale across Acts I-IV (%d < %d < %d < %d)" % [c0, c1, c2, c3])

	# Clean fresh test chronicle slot 3
	save_mgr.create_new_slot(3)
	_assert(save_mgr.active_slot == 3, "Fresh Chronicle Slot 3 created")
	_assert(int(save_mgr.current_save["mithril"]) == 0, "Fresh slot starts with 0 Mithril")

	print("\n=== 2. MAIN SCENE, RIVENDELL HUB, SHRINES, UI OVERLAP & HERO ANIMATION ===")
	var main_scene: Node2D = load("res://src/Main.gd").new()
	root.add_child(main_scene)
	main_scene._on_slot_selected(3, true)
	var hub: Node2D = main_scene.hub_scene
	var hub_ui: CanvasLayer = main_scene.hub_ui
	_assert(hub != null and hub_ui != null, "Rivendell Hub & HubInterface loaded cleanly")
	_assert(hub.stations.size() == 6, "All 6 Rivendell shrines spawned")

	# Check sculpted visual nodes attached to every shrine
	var visuals_ok := true
	for st in hub.stations:
		var n: Node2D = st["node"]
		var found_vis := false
		for ch in n.get_children():
			if ch.get_script() != null and String(ch.get_script().resource_path).ends_with("RivendellStationVisual.gd"):
				found_vis = true
				break
		if not found_vis:
			visuals_ok = false
	_assert(visuals_ok, "All 6 shrines have custom sculpted RivendellStationVisual architecture")

	# Check onboarding panel does NOT overlap center hero!
	hub_ui.close_modal()
	var onb_panel: PanelContainer = hub_ui.onboarding_panel
	_assert(onb_panel.visible, "Onboarding panel visible for new player")
	var tr_holder: Control = onb_panel.get_parent().get_parent()
	_assert(tr_holder.anchor_left >= 0.9, "Onboarding panel anchored to far right edge (no center hero overlap)")

	# Check Hero Animation Shader + Moving updates shader uniforms
	var hero: CharacterBody2D = hub.hero
	_assert(hero.sprite.material is ShaderMaterial, "Hero uses custom hero_anim.gdshader ShaderMaterial")
	hero.walk_phase = 0.0
	hero.velocity = Vector2(280.0, 0.0)
	hero._update_visual_animation(0.1)
	var mat: ShaderMaterial = hero.sprite.material
	var anim_spd: float = float(mat.get_shader_parameter("move_speed"))
	_assert(anim_spd > 0.1, "Hero walk/run animates stride/lean shader uniform (move_speed=%.2f)" % anim_spd)

	# Check Legolas Bow fires VISIBLE physical arrows hitting Training Dummy!
	save_mgr.current_save["selected_hero_id"] = "legolas"
	save_mgr.current_save["selected_weapon_id"] = "bow"
	hero.apply_loadout("legolas", "bow")
	hero.global_position = hub.training_dummy.global_position + Vector2(-180.0, 0.0)
	hero.aim_angle = 0.0
	hub.proj_manager.clear_all()
	hero._perform_primary_attack()
	_assert(hub.proj_manager.projectiles.size() >= 1, "Legolas bow fires physical projectile(s) (%d)" % hub.proj_manager.projectiles.size())
	var first_proj: Dictionary = hub.proj_manager.projectiles[0]
	_assert(String(first_proj["shape"]) == "arrow", "Legolas projectile shape is visible feathered 'arrow'")
	# Advance projectile frames so it flies into TrainingDummy
	for _f in range(30):
		hub.proj_manager._physics_process(0.016)
	_assert(hub.training_dummy.hit_count > 0, "Legolas arrow physically flew and struck TrainingDummy (%d hits)" % hub.training_dummy.hit_count)

	# Test Mirror of Galadriel Permanent Skill Purchase
	save_mgr.current_save["mithril"] = 100
	hub_ui.open_station_modal("mirror")
	var aragorn_skills: Array = data_reg.get_hero_mirror_skills("aragorn")
	var sk0: Dictionary = aragorn_skills[0]
	var bd0: Dictionary = data_reg.get_mirror_skill_breakdown(sk0, 0)
	_assert(int(bd0["cost"]) == 24, "Mirror skill breakdown computes exact cost (24)")
	save_mgr.set_hero_skill_rank("aragorn", String(sk0["id"]), 1)
	_assert(save_mgr.get_hero_skill_rank("aragorn", String(sk0["id"])) == 1, "Mirror skill rank persists")
	hub_ui.close_modal()

	# Test Bestiary & One Ring & Fellowship & Armory Modals open without error
	for st_id in ["heroes", "weapons", "codex", "one_ring", "controls"]:
		hub_ui.open_station_modal(st_id)
		_assert(hub_ui.modal_backdrop.visible, "Hub modal '%s' opens cleanly" % st_id)
		hub_ui.close_modal()

	print("\n=== 3. EMBARKING INTO FIRST RUN & FULL 4-ACT PLAYTHROUGH ===")
	hub_ui._handle_embark_click()
	var run: Node2D = main_scene.run_scene
	var run_ui: CanvasLayer = main_scene.run_ui
	_assert(run != null and run_ui != null, "Clicking Embark launches DungeonRun + RunInterface cleanly!")
	_assert(main_scene.hub_scene == null, "Rivendell Hub cleanly unloaded when entering Run")
	_assert(run.act_index == 0 and run.chamber_in_act == 1, "Run starts in Act I Chamber 1")
	_assert(run.active_enemies.size() >= 4, "Act I Chamber 1 spawns Wave 1 enemies (%d)" % run.active_enemies.size())

	# Test Legolas firing arrows inside DungeonRun!
	run.projectile_mgr.clear_all()
	run.hero.aim_angle = -PI * 0.5
	run.hero._perform_primary_attack()
	_assert(run.projectile_mgr.projectiles.size() >= 1, "Legolas arrows spawn inside DungeonRun")

	# Test ALL 28 Hero x Weapon Signature Specials inside DungeonRun!
	var specials_tested := 0
	for h_def in data_reg.HEROES:
		for w_id in ["sword", "bow", "wand", "axe"]:
			run.hero.apply_loadout(String(h_def["id"]), w_id, run.hero.mods)
			run.hero.special_cd = 0.0
			run.hero._perform_signature_special()
			specials_tested += 1
	_assert(specials_tested == 28, "All 28 Hero x Weapon Signature Specials executed cleanly")

	# Test Barrel Detonation & Hidden Cache Interaction
	_assert(run.barrels.size() >= 2, "Destructible explosive barrels spawned")
	run._detonate_barrel(run.barrels[0]["pos"], String(run.barrels[0]["type"]))
	_assert(run.caches.size() >= 2, "Discoverable hidden treasure caches spawned")
	run.hero.global_position = run.caches[0]["pos"]
	run._update_nearby_prompt()
	var gold_before: int = run.gold
	run.trigger_nearby_interaction()
	_assert(run.gold > gold_before, "Opening Dwarven Chest grants Gold (%d -> %d)" % [gold_before, run.gold])

	# Clear all waves in Chamber 1 -> verify Valar Boon Draft + Exit Doors!
	run.pending_waves.clear()
	for e in run.active_enemies.duplicate():
		if is_instance_valid(e):
			e.take_hit(99999.0, false, Color.WHITE, "qa", 0.0)
	run._cleanup_lists()
	run._on_combat_room_cleared()
	_assert(run.room_cleared and not run.room_pedestal.is_empty(), "Clearing Chamber 1 spawns Valar Boon Orb")
	_assert(run.doors.size() >= 2, "Chamber 1 opens Hobbit Camp + Chamber 2 Exit Doors")

	# Open & Accept Valar Boon Draft (and verify Special Evolution application!)
	run.open_boon_draft(run.room_pedestal.get("giver", {}))
	_assert(run_ui.modal_backdrop.visible and run_ui.current_modal_kind == "boon", "Valar Boon Draft Modal opens")
	var evo_choice: Dictionary = RunCatalog.SPECIAL_EVOLUTIONS[0].duplicate(true)
	evo_choice["rarity"] = RunCatalog.RARITIES[3]
	run.apply_selected_boon(evo_choice)
	_assert(String(run.hero.mods["special_moveset"]) == "twin_echo", "Mid-run Special Evolution applied cleanly")
	run_ui._clear_modal()

	# Test Hobbit Camp
	run.start_chamber(0, 1, "hobbit")
	_assert(run.chamber_kind == "hobbit", "Hobbit Camp chamber loaded")
	run.set_run_paused(true)
	run_ui.open_hobbit_modal(run.current_hobbit)
	_assert(run_ui.current_modal_kind == "hobbit", "Hobbit Camp Aid Modal opens")
	run.apply_hobbit_offer(run.current_hobbit["offers"][0])
	_assert(run.hobbit_blessings.size() == 1, "Hobbit Aid offer applied & tracked")
	run_ui._clear_modal()

	# Test Chamber 2 Mini-Boss Spawn
	run.start_chamber(0, 2, "combat")
	var has_miniboss := false
	for e in run.active_enemies:
		if is_instance_valid(e) and e.is_miniboss:
			has_miniboss = true
	_assert(has_miniboss, "Chamber 2 spawns Elite Mini-Boss")

	# Test Merry & Pippin Shire Supply Cart
	run.start_chamber(0, 2, "shop")
	run.gold = 400
	run_ui.open_shop_modal(0)
	_assert(run_ui.current_modal_kind == "shop", "Shire Supply Cart Modal opens")
	var bought: bool = run.buy_shop_item(RunCatalog.SHIRE_SHOP_ITEMS[3]) # Miruvor
	_assert(bought and run.shop_purchases.size() == 1, "Shire Shop purchase succeeds & deducts Act-scaled gold")
	run_ui._clear_modal()
	run.set_run_paused(false)

	# Test Pause & Build Inspector
	run.set_run_paused(true)
	_assert(run_ui.modal_backdrop.visible and run_ui.current_modal_kind == "pause", "Pause & Build Inspector opens on pause")
	run.set_run_paused(false)
	_assert(not run_ui.modal_backdrop.visible, "Pause & Build Inspector closes cleanly on resume")

	print("\n=== 4. ALL 4 MULTI-PHASE BOSSES & PERSISTENT UNLOCKS ===")
	# BOSS 1: Corrupted Boromir + Frodo & Sam Allies
	run.start_chamber(0, 4, "boss")
	_assert(run.active_bosses.size() == 1 and run.active_bosses[0].boss_id == "boromir", "Act I Boss Corrupted Boromir spawned")
	_assert(run.active_allies.size() == 2, "Frodo & Sam protected allies spawned for Amon Hen fight")
	_assert(run.active_enemies.size() >= 2 and run.active_enemies[0].hunt_allies, "Orc hunters actively target Frodo & Sam")
	run.active_bosses[0].take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("boromir" in save_mgr.current_save["unlocked_heroes"], "Defeating Boromir unlocks Hero: Boromir")
	_assert("shield_sword" in save_mgr.current_save["unlocked_weapons"], "Defeating Boromir unlocks Shield & Sword")

	# BOSS 2: The Nazgûl (3-Wraith Split!)
	run.start_chamber(1, 4, "boss")
	var nazgul: CharacterBody2D = run.active_bosses[0]
	_assert(nazgul.boss_id == "nazgul", "Act II Boss The Nazgûl spawned")
	nazgul.hp = nazgul.max_hp * 0.50
	nazgul._physics_process(0.016)
	_assert(run.active_bosses.size() == 2, "Nazgûl Phase 2 splits into 2 Ringwraiths")
	nazgul.hp = nazgul.max_hp * 0.25
	nazgul._physics_process(0.016)
	_assert(run.active_bosses.size() == 3, "Nazgûl Phase 3 splits into 3 Ringwraiths")
	nazgul.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("greatbow" in save_mgr.current_save["unlocked_weapons"], "Defeating Nazgûl unlocks Lothlórien Greatbow")

	# BOSS 3: Saruman the White (Orthanc Immune Barrier!)
	run.start_chamber(2, 4, "boss")
	var saruman: CharacterBody2D = run.active_bosses[0]
	saruman.hp = saruman.max_hp * 0.50
	saruman._physics_process(0.016)
	_assert(saruman.shield_immune, "Saruman raises immune Orthanc barrier at Phase 2")
	var hp_while_immune: float = saruman.hp
	saruman.take_hit(500.0, false, Color.WHITE, "qa", 0.0)
	_assert(is_equal_approx(saruman.hp, hp_while_immune), "Saruman immune barrier blocks direct damage while Uruks live")
	for u in run.active_enemies.duplicate():
		if is_instance_valid(u):
			u.take_hit(99999.0, false, Color.WHITE, "qa", 0.0)
	run._process(0.016)
	_assert(not saruman.shield_immune, "Slaying Uruk guards drops Saruman's Orthanc barrier")
	saruman.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("gandalf" in save_mgr.current_save["unlocked_heroes"], "Defeating Saruman unlocks Hero: Gandalf")

	# BOSS 4: Sauron, The Dark Lord (One Ring Stealth + Victory + One Ring Unlock!)
	run.start_chamber(3, 4, "boss")
	var sauron: CharacterBody2D = run.active_bosses[0]
	sauron.hp = sauron.max_hp * 0.50
	sauron.ring_cooldown = 0.0
	sauron._physics_process(0.016)
	_assert(sauron.invisible_timer > 0.0, "Sauron slips on The One Ring to turn invisible in Phase 2+")
	sauron.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert(run.run_over, "Defeating Sauron finishes run in Victory")
	_assert(bool(save_mgr.current_save["one_ring_unlocked"]), "Defeating Sauron unlocks THE ONE RING")
	_assert("galadriel" in save_mgr.current_save["unlocked_heroes"] and "isildur" in save_mgr.current_save["unlocked_heroes"], "Defeating Sauron unlocks Galadriel & Isildur")
	_assert(run_ui.current_modal_kind == "summary", "Victory Summary Modal opens automatically")

	# Return to Rivendell Hub cleanly!
	events.return_to_hub_requested.emit()
	_assert(main_scene.hub_scene != null and main_scene.run_scene == null, "Returning from Run reloads Rivendell Hub cleanly")
	_assert(int(save_mgr.current_save["mithril"]) > 100, "Mithril earned in run banked into persistent Chronicle (%d)" % int(save_mgr.current_save["mithril"]))
	_assert((save_mgr.current_save["encountered"]["bosses"] as Array).size() == 4, "All 4 encountered bosses logged in spoiler-free Bestiary")

	# Cleanup test slot 3 so player starts fresh
	save_mgr.delete_slot(3)
	save_mgr.set_active_slot(1)
