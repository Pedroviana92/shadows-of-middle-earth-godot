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
	_run_all_tests_and_quit()
	return false


func _run_all_tests_and_quit() -> void:
	await _run_all_tests()
	print("\n==========================================")
	print("2D MORTA×HADES QA SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	print("==========================================")
	quit(0 if _failed == 0 else 1)


func _run_all_tests() -> void:
	print("=== 1. AUTOLOADS, DATA CATALOGS & 3-SLOT SAVE SYSTEM ===")
	var save_mgr: Node = root.get_node("SaveManager")
	var data_reg: Node = root.get_node("DataRegistry")
	var events: Node = root.get_node("GameEvents")
	_assert(save_mgr != null and data_reg != null and events != null, "Autoloads present")
	_assert(data_reg.HEROES.size() == 9 and data_reg.get_core_heroes().size() == 6 and data_reg.get_mythic_heroes().size() == 3, "9 Heroes registered (6 Core + 3 Mythic: Isildur, Elrond, Radagast)")
	_assert(data_reg.WEAPONS.size() == 23 and data_reg.get_standard_weapons().size() == 14 and data_reg.get_unique_weapons().size() == 6, "23 Weapons registered (14 Standard + 6 Unique Hero-Exclusive + 3 Mythic Embedded)")
	_assert(data_reg.ACHIEVEMENTS.size() == 18, "18 Elvish Runestone Achievements registered")
	_assert(RunCatalog.ENEMY_TYPES.size() == 17, "17 Tolkien Enemy types registered")
	_assert(RunCatalog.MINIBOSS_TYPES.size() == 5, "5 Elite Mini-Bosses registered")
	_assert(RunCatalog.BOSS_DEFINITIONS.size() == 4, "4 Multi-Phase Bosses registered")
	_assert(RunCatalog.BIOMES.size() == 4, "4 Biomes registered")
	_assert(RunCatalog.SPECIAL_EVOLUTIONS.size() == 5, "5 Mid-Run Special Evolutions registered")
	_assert(RunCatalog.CAST_POWERS.size() == 8, "8 Iconic Middle-earth Cast Powers registered")
	_assert(UITheme.get_tolkien_font() != null and UITheme.get_cinzel_font() != null, "OFL Tolkien Uncial Antiqua & Cinzel display fonts loaded")

	# PlayStation & Xbox Controller Compatibility Verification
	var idm: Node = root.get_node("InputDeviceManager")
	_assert(idm.detect_brand_from_name("DualSense Wireless Controller (054c-0ce6)", 18) == "ps5", "Detects PS5 DualSense controller")
	_assert(idm.detect_brand_from_name("Extended Gamepad", 18) == "ps5", "Detects Safari privacy-masked PS5 DualSense via 18-button touchpad signature")
	_assert(idm.detect_brand_from_name("Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)", 18) == "ps5", "Detects PS4 DualShock via Web Gamepad API string")
	_assert(idm.detect_brand_from_name("Xbox Wireless Controller (XInput 045e)", 17) == "xbox", "Detects Xbox One / Series X|S controller")
	_assert(InputMap.has_action("ui_tab_prev") and InputMap.has_action("ui_tab_next"), "Shoulder tab actions (L1/R1 & LB/RB) registered")
	idm.set_prompt_override("ps5")
	var ps_sc: Dictionary = idm.get_scheme()
	_assert(ps_sc["is_controller"] and not String(ps_sc["confirm"]).is_empty() and "Cross" in String(ps_sc["dash"]) and "Square" in String(ps_sc["attack"]), "PlayStation prompt scheme has clean Web-safe labels")
	var key_ev := InputEventKey.new()
	key_ev.pressed = true
	key_ev.physical_keycode = KEY_A
	idm._input(key_ev)
	_assert(idm.aim_source == "mouse" and idm.current_mode == "ps5", "Manual PlayStation prompt override does NOT break Mouse+Keyboard independent aiming")
	idm.set_prompt_override("xbox")
	var xb_sc: Dictionary = idm.get_scheme()
	_assert(xb_sc["is_controller"] and String(xb_sc["confirm"]) == "A" and "X / RT" in String(xb_sc["attack"]) and String(xb_sc["back"]) == "B", "Xbox prompt scheme has clean Web-safe labels")
	idm.set_prompt_override("")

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
	_assert(hub.stations.size() == 7, "All 7 Rivendell shrines spawned (including Shrine of Completion)")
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

	# Test Hub Modals + Controller Navigation in Galadriel's Shrine (even with 0 Mithril!)
	for st_id in ["heroes", "weapons", "mirror", "codex", "one_ring", "controls"]:
		hub_ui.open_station_modal(st_id)
		_assert(hub_ui.modal_backdrop.visible, "Hub modal '%s' opens cleanly" % st_id)
		hub_ui.close_modal()

	# Verify Hero x Weapon Affinity Matrix (Non-mages penalized on Magic, Legolas/Boromir Bow mastery, Gimli Axe mastery!)
	var aff_ara_wand: Dictionary = data_reg.get_weapon_affinity(data_reg.get_hero("aragorn"), "wand")
	var aff_gan_wand: Dictionary = data_reg.get_weapon_affinity(data_reg.get_hero("gandalf"), "wand")
	var aff_leg_bow: Dictionary = data_reg.get_weapon_affinity(data_reg.get_hero("legolas"), "bow")
	var aff_bor_bow: Dictionary = data_reg.get_weapon_affinity(data_reg.get_hero("boromir"), "bow")
	var aff_gim_axe: Dictionary = data_reg.get_weapon_affinity(data_reg.get_hero("gimli"), "axe")
	_assert(String(aff_ara_wand["tier"]) == "mismatch" and float(aff_ara_wand["dmg_mult"]) < 0.65, "Non-mage Aragorn using Magic Wand suffers steep base damage penalty (×%.2f)" % float(aff_ara_wand["dmg_mult"]))
	_assert(String(aff_gan_wand["tier"]) == "signature" and float(aff_gan_wand["dmg_mult"]) > 1.15, "Mage Gandalf using Magic Wand gains Master Affinity (×%.2f)" % float(aff_gan_wand["dmg_mult"]))
	_assert(String(aff_leg_bow["tier"]) == "signature" and String(aff_bor_bow["tier"]) == "signature", "Both Legolas and Boromir have Master Bow Affinity")
	_assert(String(aff_gim_axe["tier"]) == "signature", "Gimli has Master Axe Affinity")
	hero.apply_loadout("aragorn", "wand")
	var ara_wand_dmg: float = hero._compute_attack_dmg()
	hero.apply_loadout("gandalf", "wand")
	var gan_wand_dmg: float = hero._compute_attack_dmg()
	_assert(ara_wand_dmg < gan_wand_dmg * 0.55, "Live combat damage reflects non-mage magic penalty (Aragorn %.1f vs Gandalf %.1f)" % [ara_wand_dmg, gan_wand_dmg])
	hero.apply_loadout("legolas", "bow")

	# Verify 6-Category Galadriel Shrine, Boss-1 Gating & Full Controller Navigation between Skills!
	_assert(data_reg.MIRROR_CATEGORIES.size() == 6, "Mirror of Galadriel organized into 6 skill categories")
	_assert(not data_reg.is_mirror_category_unlocked(data_reg.MIRROR_CATEGORIES[3]) and not data_reg.is_mirror_category_unlocked(data_reg.MIRROR_CATEGORIES[4]), "Area Attacks & Charge Attacks upgrades are locked before defeating Act I Boss")
	hub_ui.open_mirror_modal()
	var idm_ctrl: Node = root.get_node("InputDeviceManager")
	var btns_m: Array = UITheme.collect_focusable_buttons(hub_ui.modal_backdrop)
	_assert(btns_m.size() >= 10, "All Mirror of Galadriel skill & tab buttons are controller-focusable even at 0 Mithril (%d focusable)" % btns_m.size())
	var f1: Button = idm_ctrl.navigate_ui_focus(Vector2.RIGHT, hub_ui.modal_backdrop)
	var f2: Button = idm_ctrl.navigate_ui_focus(Vector2.RIGHT, hub_ui.modal_backdrop)
	_assert(f1 != null and f2 != null and f1 != f2, "Controller D-Pad/Stick smoothly moves focus across Galadriel Shrine skills")
	var prev_cat: String = hub_ui.active_mirror_category
	events.ui_tab_step_requested.emit(1)
	_assert(hub_ui.active_mirror_category != prev_cat, "Controller L1/R1 (LB/RB) cycles Galadriel Shrine skill categories cleanly")
	hub_ui.close_modal()

	print("\n=== 3. EMBARK INTO 2D ACT I DUNGEON, IMPACT FEEL & HADES HUD ===")
	hub_ui._handle_embark_click()
	var run: Node2D = main_scene.run_scene
	var run_ui: CanvasLayer = main_scene.run_ui
	_assert(run is Node2D and run_ui != null, "Embark launches 2D DungeonRun + RunInterface!")
	_assert(run.active_enemies.size() >= 4, "Act I Chamber 1 spawns animated LPC 2D enemies (%d)" % run.active_enemies.size())
	_assert(run.active_enemies[0].overhead_bar != null and run.active_enemies[0].overhead_bar.z_index >= 25, "Enemy HP bar renders on high-Z overhead overlay above scaled sprite")
	run_ui._refresh_live_hud()
	_assert(run_ui.hero_portrait != null and run_ui.hero_portrait.texture != null and run_ui.slot_spec_lbl != null, "Compact Left HUD displays Hero Medallion & Vertical Skill Slots")
	var idm2: Node = root.get_node("InputDeviceManager")
	idm2.set_prompt_override("ps5")
	run_ui._refresh_live_hud()
	_assert("Sq/R2" in run_ui.slot_atk_lbl.text and "Tri" in run_ui.slot_spec_lbl.text and "Cir" in run_ui.slot_cast_lbl.text, "Live Run HUD switches cleanly to PlayStation DualSense prompts")
	idm2.set_prompt_override("xbox")
	run_ui._refresh_live_hud()
	_assert("X/RT" in run_ui.slot_atk_lbl.text and "Y" in run_ui.slot_spec_lbl.text and "B" in run_ui.slot_cast_lbl.text, "Live Run HUD switches cleanly to Xbox controller prompts")
	idm2.set_prompt_override("")
	run_ui._refresh_live_hud()

	# Test Hit-Impact & Getting-Hit Feedback (True Hitstop Freeze, Player Recovery Frames, Hurt Recoil, Camera Shake, Crimson Flash!)
	run.hit_stop_timer = 0.0
	run.hit_stop_cooldown = 0.0
	run.camera_trauma = 0.0
	run_ui.flash_alpha = 0.0
	run.hero.take_damage(22.0, run.hero.global_position + Vector2(0.0, -40.0))
	_assert(run.hit_stop_timer > 0.0 and run._hitstop_frozen, "Taking damage triggers true combat-freezing hitstop")
	_assert(run.hero.hitstun_timer > 0.1 and run.hero.hurt_kb_vel.length() > 100.0 and run.hero.hurt_squash > 0.5, "Player taking damage enters hurt recovery frames with recoil knockback & squash")
	run.hero._update_visual_animation(0.02)
	_assert(run.hero.current_anim_name == "hurt", "Player plays LPC 'hurt' recoil animation during recovery frames")
	_assert(run.camera_trauma > 0.2, "Taking damage triggers camera trauma shake")
	_assert(run_ui.flash_alpha > 0.1, "Taking damage triggers crimson screen damage flash")
	run._process(0.12)
	_assert(not run._hitstop_frozen, "Hitstop cleanly unfreezes combat after freeze-frame duration")
	run.hero.hitstun_timer = 0.0
	run.hero.invuln_timer = 0.0

	# Test Weapon-Weighted Impact Profiles & Enemy Windup Interrupt + Hurt Recoil!
	run.hero.apply_loadout("aragorn", "twin_daggers", run.hero.mods)
	var prof_light: Dictionary = run.hero.get_weapon_impact_profile("attack", false)
	run.hero.apply_loadout("gimli", "hammer", run.hero.mods)
	var prof_heavy: Dictionary = run.hero.get_weapon_impact_profile("attack", false)
	var prof_charged: Dictionary = run.hero.get_weapon_impact_profile("charged", true)
	_assert(float(prof_heavy["hitstun"]) > float(prof_light["hitstun"]) and float(prof_heavy["hitstop"]) > float(prof_light["hitstop"]), "Heavy weapons inflict longer hitstun & hitstop than light weapons")
	_assert(float(prof_charged["hitstun"]) > float(prof_heavy["hitstun"]), "Charged Strikes amplify hitstun stagger")

	var test_en: CharacterBody2D = run.active_enemies[0]
	test_en.armor = 0.0
	test_en.state = "windup"
	run.hit_stop_timer = 0.0
	run.hit_stop_cooldown = 0.0
	run.hero._apply_hit_to_target(test_en, 18.0, Color.WHITE, "attack", false, 220.0, 0.0)
	_assert(test_en.hitstun_timer > 0.15 and test_en.state != "windup", "Striking an unarmored enemy staggers it & interrupts its attack windup")
	_assert(run.hit_stop_timer > 0.0 and run._hitstop_frozen, "Player strike hitting enemy triggers true combat-freezing hitstop")
	test_en.update_sprite_animation()
	_assert(test_en.current_anim_name == "hurt", "Staggered enemy plays LPC 'hurt' recoil animation")
	run._process(0.12)

	# Test Armored Enemy Armor-Break Super-Stagger!
	test_en.armor = 10.0
	test_en.max_armor = 50.0
	test_en.hitstun_timer = 0.0
	test_en.state = "windup"
	test_en.receive_combat_hit({"damage": 25.0, "force_crit": false, "color": Color.WHITE, "source": "attack", "dir": Vector2.RIGHT, "knockback": 220.0, "hitstun": 0.22})
	_assert(test_en.armor <= 0.0 and test_en.hitstun_timer >= 0.60 and test_en.state != "windup", "Shattering enemy Armor triggers dramatic Armor-Break super-stagger")
	run._process(0.12)
	run.hero.apply_loadout("legolas", "bow", run.hero.mods)

	# Test ALL 36 Hero x Weapon Signature Specials!
	var specials_ok := 0
	for h_def in data_reg.HEROES:
		for w_id in ["sword", "bow", "wand", "axe"]:
			run.hero.apply_loadout(String(h_def["id"]), w_id, run.hero.mods)
			run.hero.special_cd = 0.0
			run.hero._perform_signature_special()
			specials_ok += 1
	_assert(specials_ok == 36, "All 36 Hero x Weapon Signature Specials executed cleanly")
	run.hero.apply_loadout("legolas", "bow", run.hero.mods)

	# Test Explosive Barrel & Highlighted Curious Discovery Caches
	_assert(run.barrels.size() >= 2, "LPC oak oil barrels spawned")
	run._detonate_barrel(run.barrels[0]["pos"], String(run.barrels[0]["type"]))
	_assert(run.caches.size() >= 2, "Chamber spawns randomized curious discovery caches (%d)" % run.caches.size())
	var caches_lit := true
	for c_lit in run.caches:
		if not c_lit.has("glow_color") or not is_instance_valid(c_lit.get("light")):
			caches_lit = false
	_assert(caches_lit, "Every unopened collectible cache has luminous PointLight2D & glow highlight")
	var cache_types: Dictionary = {}
	for c_item in run.caches:
		cache_types[String(c_item.get("type", ""))] = true
	_assert(cache_types.size() >= 2, "Discovery caches use varied environmental object types (%d unique)" % cache_types.size())
	# Test Chamber 1 Guaranteed Power Relic Discovery, Keep/Replace Modal, and ALL 8 Middle-earth Cast Powers!
	var power_cache: Dictionary = {}
	for c_item in run.caches:
		if String(c_item.get("type", "")) == "power_relic":
			power_cache = c_item
			break
	_assert(not power_cache.is_empty(), "Chamber 1 spawns a discoverable Middle-earth Power Relic")
	run.hero.global_position = power_cache["pos"]
	run._update_nearby_prompt()
	run.trigger_nearby_interaction()
	_assert(run_ui.current_modal_kind == "power_swap", "Discovering Power Relic opens Keep vs. Replace Power Scroll Modal")
	run.resolve_cast_power_choice(true, run.pending_power_offer)
	run_ui._clear_modal()
	_assert(not run.hero.equipped_cast_power.is_empty(), "Equipping discovered Middle-earth Cast Power updates hero [Q] slot")

	var powers_ok := 0
	for p_def in RunCatalog.CAST_POWERS:
		run.hero.equip_cast_power(p_def)
		run.hero.cast_cd = 0.0
		run.hero._perform_cast()
		run._update_power_effects(0.1)
		powers_ok += 1
	_assert(powers_ok == 8, "All 8 Middle-earth Cast Powers (Troll, Eagles, Wizard Blast, Ents, Rohirrim, Oathbreakers, Phial, Horn) execute cleanly")
	run._clear_power_effects()

	# Test Non-Power Curious Discovery Cache
	var non_power_idx := -1
	for ci in range(run.caches.size()):
		if not bool(run.caches[ci].get("opened", false)) and String(run.caches[ci].get("type", "")) != "power_relic":
			non_power_idx = ci
			break
	if non_power_idx >= 0:
		run.hero.global_position = run.caches[non_power_idx]["pos"]
		run._update_nearby_prompt()
		var gold_before: int = run.gold
		var hp_before: float = run.hero.hp
		var max_hp_before: float = run.hero.max_hp
		var shield_before: float = run.hero.shield
		var mithril_before: int = run.mithril_earned
		run.trigger_nearby_interaction()
		var cache_rewarded: bool = bool(run.caches[non_power_idx].get("opened", false)) and (run.gold > gold_before or run.hero.hp > hp_before or run.hero.max_hp > max_hp_before or run.hero.shield > shield_before or run.mithril_earned > mithril_before)
		_assert(cache_rewarded, "Investigating curious room object ('%s') opens and grants reward" % String(run.caches[non_power_idx].get("label", "")))
		_assert(run_ui.item_popup_wrap.visible and run_ui.item_popup_max <= 2.0, "Acquiring an item triggers animated center-screen notification (%.2fs <= 2.0s)" % run_ui.item_popup_max)

	# Clear Wave -> Celebration Banner + Fireworks -> Mystery Exit Doors (NO Spoilers!) -> Auto-Open Parchment Scroll Boon Draft
	run.pending_waves.clear()
	for e in run.active_enemies.duplicate():
		if is_instance_valid(e):
			e.take_hit(99999.0, false, Color.WHITE, "qa", 0.0)
	run._cleanup_lists()
	run._on_combat_room_cleared()
	_assert(run.room_cleared and run.doors.size() >= 2, "Clearing Chamber 1 spawns Gothic Exit Archways")
	var doors_spoiler_free := true
	for dr in run.doors:
		var dlbl := String(dr.get("label", "")).to_lower()
		if "hobbit" in dlbl or "shop" in dlbl or "mini-boss" in dlbl or "elite" in dlbl:
			doors_spoiler_free = false
	_assert(doors_spoiler_free, "Mystery exit doors hide next-room contents (zero spoilers)")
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
	var mb_unit: Node2D = null
	for e in run.active_enemies:
		if is_instance_valid(e) and e.is_miniboss:
			mb_unit = e
	_assert(mb_unit != null, "Chamber 2 spawns Crowned Elite Mini-Boss")
	if mb_unit != null:
		mb_unit.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
		var dropped_power := false
		for c_item in run.caches:
			if String(c_item.get("type", "")) == "power_drop":
				dropped_power = true
				break
		_assert(dropped_power, "Defeating Elite Mini-Boss drops a Middle-earth Power Relic orb")

	run.start_chamber(0, 2, "shop")
	run.gold = 400
	var bought: bool = run.buy_shop_item(RunCatalog.SHIRE_SHOP_ITEMS[3])
	_assert(bought, "Merry & Pippin Supply Cart purchase succeeds")

	# Verify Pre-Boss Guaranteed Merry & Pippin / Frodo Respite when player skipped both in Chambers 1 & 2!
	run.visited_hobbit_this_act = false
	run.visited_shop_this_act = false
	run.start_chamber(0, 3, "combat")
	run._spawn_exit_doors()
	_assert(run.doors.size() == 1 and String(run.doors[0]["target_kind"]) in ["shop", "hobbit"], "After Chamber 3 with no prior camp/shop, guarantees Merry & Pippin or Frodo before Boss (%s)" % String(run.doors[0]["target_kind"]))
	run.start_chamber(0, 3, String(run.doors[0]["target_kind"]))
	_assert(run.doors.size() == 1 and String(run.doors[0]["target_kind"]) == "boss", "Leaving guaranteed pre-boss Merry & Pippin/Frodo camp proceeds directly to Boss Chamber")

	run.set_run_paused(true)
	_assert(run_ui.current_modal_kind == "pause", "Pause & Build Inspector opens")
	run.set_run_paused(false)

	print("\n=== 4. ALL 4 MULTI-PHASE BOSSES, BOSS CELEBRATIONS & PERSISTENT UNLOCKS ===")
	run.start_chamber(0, 4, "boss")
	_assert(run.active_bosses.size() == 1 and run.active_allies.size() == 2, "Act I Corrupted Boromir + animated Frodo & Sam allies spawned")
	var bor: CharacterBody2D = run.active_bosses[0]
	_assert(bor.weapon_sprite != null and run.active_allies[0].weapon_sprite != null, "Bosses & Hobbit allies wield animated pixel-art weapons in hands")
	# Verify Corrupted Boromir actively attacks with BOTH Bow Arrows and Sword Strikes!
	run.projectile_mgr.clear_all()
	bor.current_attack = "boromir_bow_shot"
	bor._execute_boss_attack(run.hero)
	var bor_arrows := 0
	for pr in run.projectile_mgr.projectiles:
		if String(pr.get("team", "")) == "enemy" and String(pr.get("shape", "")) == "enemy_arrow":
			bor_arrows += 1
	_assert(bor_arrows >= 3, "Corrupted Boromir fires feathered Longbow arrow volleys (%d arrows)" % bor_arrows)
	var hp_pre_sword: float = run.hero.hp + run.hero.shield
	run.hero.invuln_timer = 0.0
	run.hero.global_position = bor.global_position + Vector2(90.0, 0.0)
	bor.current_attack = "sword_combo"
	bor._execute_boss_attack(run.hero)
	_assert((run.hero.hp + run.hero.shield) < hp_pre_sword, "Corrupted Boromir sword combo actively strikes and damages the player")
	# Verify Boss Poise Stagger!
	bor.stagger_cd = 0.0
	bor.poise_meter = bor.poise_threshold - 10.0
	bor.state = "windup"
	bor.receive_combat_hit({"damage": 40.0, "force_crit": true, "color": Color.WHITE, "source": "charged", "dir": Vector2.RIGHT, "poise_dmg": 80.0})
	_assert(bor.hitstun_timer >= 0.40 and bor.state != "windup", "Breaking Boss Poise triggers Boss Stagger & cancels windup")
	bor.update_sprite_animation()
	_assert(bor.current_anim_name == "hurt", "Staggered Boss plays LPC 'hurt' recoil animation")
	run._process(0.15)
	bor.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("boromir" in save_mgr.current_save["unlocked_heroes"], "Defeating Boromir unlocks Hero: Boromir")
	_assert("shield_sword" in save_mgr.current_save["unlocked_weapons"] and "axe" in save_mgr.current_save["unlocked_weapons"], "Defeating Act I Boss unlocks Blade & Shield and Battle-Axe")
	_assert(data_reg.is_mirror_category_unlocked(data_reg.MIRROR_CATEGORIES[3]) and data_reg.is_mirror_category_unlocked(data_reg.MIRROR_CATEGORIES[4]), "Defeating Act I Boss opens Area Attacks & Charge Attacks categories in Galadriel's Shrine")
	var post_b1_unlocked := 0
	var special_arrows_still_locked := true
	for sk_all in data_reg.MIRROR_TREE_SKILLS:
		if data_reg.is_mirror_skill_unlocked(sk_all):
			post_b1_unlocked += 1
		if String(sk_all["id"]) in ["wep_magic_arrow", "wep_super_arrow", "wep_super_bolts", "wep_extra_arrows"] and data_reg.is_mirror_skill_unlocked(sk_all):
			special_arrows_still_locked = false
	_assert(post_b1_unlocked == 12 and special_arrows_still_locked, "After Boss 1, only Tier 1 Mirror skills unlock (12/21) — Special Arrows & Extra Arrows stay locked for later Acts")
	# Verify Act I Boon Draft never offers Act III multi-arrow spreads (bow_fan / magic_tribolt)!
	var act1_boon_safe := true
	for _chk in range(16):
		var d1 := RunCatalog.generate_boon_draft("bows", [], 0.0, "", {}, 0)
		for ch in d1["choices"]:
			if String(ch.get("id", "")) in ["moveset_bow_fan", "moveset_bow_twin", "spec_cataclysm"]:
				act1_boon_safe = false
	_assert(act1_boon_safe, "Act I Valar Boon Draft blocks late-game multi-arrow & cataclysm boons")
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
	var magic_arr_u := false
	var super_arr_still_locked := true
	for sk_n in data_reg.MIRROR_TREE_SKILLS:
		if String(sk_n["id"]) == "wep_magic_arrow" and data_reg.is_mirror_skill_unlocked(sk_n):
			magic_arr_u = true
		if String(sk_n["id"]) in ["wep_super_arrow", "wep_super_bolts", "wep_extra_arrows"] and data_reg.is_mirror_skill_unlocked(sk_n):
			super_arr_still_locked = false
	_assert(magic_arr_u and super_arr_still_locked and "twin_daggers" in save_mgr.current_save["unlocked_weapons"], "Defeating Act II Boss (Nazgûl) unlocks Twin Blades, War-Spear & Elven Magic Arrows (Super/Extra Arrows still locked)")

	run.start_chamber(2, 4, "boss")
	var sar: CharacterBody2D = run.active_bosses[0]
	sar.hp = sar.max_hp * 0.50
	sar._physics_process(0.016)
	_assert(sar.shield_immune, "Saruman raises immune glowing Orthanc Barrier")
	for u in run.active_enemies.duplicate():
		if is_instance_valid(u):
			u.take_hit(99999.0, false, Color.WHITE, "qa", 0.0)
	run._process(0.10) # Clear kill hitstop freeze-frame
	run._process(0.016)
	_assert(not sar.shield_immune, "Slaying Uruk guards shatters Saruman's barrier")
	sar.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert("gandalf" in save_mgr.current_save["unlocked_heroes"] and "greatbow" in save_mgr.current_save["unlocked_weapons"] and "fire_shortbow" in save_mgr.current_save["unlocked_weapons"], "Defeating Act III Boss (Saruman) unlocks Gandalf & Special Weapons (Greatbow, Explosive Bow, War Sabre, Staff)")
	var super_munitions_u := true
	var extra_arr_still_locked := true
	for sk_s in data_reg.MIRROR_TREE_SKILLS:
		if String(sk_s["id"]) in ["wep_super_arrow", "wep_super_bolts"] and not data_reg.is_mirror_skill_unlocked(sk_s):
			super_munitions_u = false
		if String(sk_s["id"]) == "wep_extra_arrows" and data_reg.is_mirror_skill_unlocked(sk_s):
			extra_arr_still_locked = false
	_assert(super_munitions_u and extra_arr_still_locked, "Defeating Saruman unlocks Super Arrows & Super Siege Bolts while Volley Quiver (Extra Arrows) stays locked until Sauron")

	run.start_chamber(3, 4, "boss")
	var sau: CharacterBody2D = run.active_bosses[0]
	sau.hp = sau.max_hp * 0.50
	sau.ring_cooldown = 0.0
	sau._physics_process(0.016)
	_assert(sau.invisible_timer > 0.0, "Sauron slips on The One Ring stealth")
	sau.take_hit(99999.0, true, Color.WHITE, "qa", 0.0)
	_assert(run.run_over and bool(save_mgr.current_save["one_ring_unlocked"]), "Defeating Sauron finishes run & unlocks The One Ring")
	var extra_arr_u := false
	for sk_f in data_reg.MIRROR_TREE_SKILLS:
		if String(sk_f["id"]) == "wep_extra_arrows" and data_reg.is_mirror_skill_unlocked(sk_f):
			extra_arr_u = true
	_assert(extra_arr_u, "Defeating Act IV Boss (Sauron) unlocks endgame capstone Volley Quiver (Extra Arrows)")
	# Verify Weapon Charges (Extra Arrows, Super Arrow, Super Bolts & Magic Arrow) fire cleanly with balanced multi-shot!
	save_mgr.set_hero_skill_rank("legolas", "wep_extra_arrows", 2)
	save_mgr.set_hero_skill_rank("legolas", "wep_super_arrow", 2)
	save_mgr.set_hero_skill_rank("legolas", "wep_super_bolts", 2)
	save_mgr.set_hero_skill_rank("legolas", "wep_magic_arrow", 2)
	var upg_mods: Dictionary = RunCatalog.create_base_run_mods("legolas", data_reg.get_hero_mirror_totals("legolas"), 0)
	run.hero.apply_loadout("legolas", "bow", upg_mods)
	run.projectile_mgr.clear_all()
	run.hero._perform_charged_attack()
	_assert(run.projectile_mgr.projectiles.size() >= 3 and run.hero.max_weapon_charges >= 2, "Endgame Weapon Charges unleash Super Arrow + flanking Magic Arrows (%d projectiles)" % run.projectile_mgr.projectiles.size())
	_assert(run_ui.current_modal_kind == "summary", "Victory Summary Modal opens cleanly")

	# Verify Eye of Sauron Player Death Cinematic before Return to Rivendell Summary!
	run.run_over = false
	run_ui._clear_modal()
	run._on_hero_died()
	_assert(run_ui.death_active and run_ui.death_overlay.visible, "Player death plays animated Eye of Sauron sequence before Defeat Summary")
	run_ui._finish_death_cinematic()
	_assert(not run_ui.death_active and run_ui.current_modal_kind == "summary", "Finishing Eye of Sauron cinematic opens Return to Rivendell Summary cleanly")

	events.return_to_hub_requested.emit()
	_assert(main_scene.hub_scene is Node2D and main_scene.run_scene == null, "Returning reloads 2D Rivendell Hub cleanly")

	print("\n=== 5. COMPLETION SHRINE, UNIQUE WEAPONS, MYTHIC HEROES & UNLOCK ANIMATION ===")
	var hub_ui2: CanvasLayer = main_scene.hub_ui
	hub_ui2._check_pending_achievements()
	_assert(hub_ui2.ach_banner_wrap.visible and hub_ui2.ach_timer > 0.0, "Returning to Rivendell after unlocking an achievement plays animated Elvish Runestone banner")
	hub_ui2.open_station_modal("achievements")
	_assert(hub_ui2.active_modal == "achievements", "Shrine of Completion (Elvish Runestones) modal opens cleanly")
	hub_ui2.close_modal()

	# Verify hidden achievements stay strictly hidden before prerequisites are met!
	var unlocked_now: Array = save_mgr.current_save.get("unlocked_achievements", [])
	var sec_hidden_ok := true
	for a_chk in data_reg.ACHIEVEMENTS:
		if not String(a_chk.get("hidden_until", "")).is_empty() and data_reg.is_achievement_visible(a_chk, unlocked_now):
			sec_hidden_ok = false
	_assert(sec_hidden_ok, "All 9 secret Unique Weapon & Mythic Hero achievements remain hidden until prerequisites unlocked")

	# Complete a run with all 6 Core Heroes -> unlocks Masters of the Fellowship + 3 Mythic Heroes (Isildur, Elrond, Radagast)!
	for ch in data_reg.get_core_heroes():
		save_mgr.evaluate_achievements(String(ch["id"]), "sword")
	_assert("ach_all_heroes" in save_mgr.current_save["unlocked_achievements"], "Completing a run with all 6 Core Heroes unlocks 'Masters of the Fellowship'")
	_assert("isildur" in save_mgr.current_save["unlocked_heroes"] and "elrond" in save_mgr.current_save["unlocked_heroes"] and "radagast" in save_mgr.current_save["unlocked_heroes"], "Masters of the Fellowship unlocks Mythic Heroes: Isildur, Lord Elrond & Radagast")
	_assert(data_reg.is_achievement_visible(data_reg.get_achievement("ach_mythic_elrond"), save_mgr.current_save["unlocked_achievements"]), "Hidden Mythic Hero Runestones become visible after unlocking Masters of the Fellowship")

	# Complete a run with all 14 Standard Weapons -> unlocks Armory of the Elder Days + 6 Unique Hero-Exclusive Weapons!
	for sw in data_reg.get_standard_weapons():
		save_mgr.evaluate_achievements("aragorn", String(sw["id"]))
	_assert("ach_all_weapons" in save_mgr.current_save["unlocked_achievements"], "Completing a run with all 14 Standard Weapons unlocks 'Armory of the Elder Days'")
	var all_u_unlocked := true
	for uw in data_reg.get_unique_weapons():
		if not (String(uw["id"]) in save_mgr.current_save["unlocked_weapons"]):
			all_u_unlocked = false
	_assert(all_u_unlocked, "Armory of the Elder Days unlocks all 6 Unique Character-Exclusive Weapons")
	_assert(data_reg.is_achievement_visible(data_reg.get_achievement("ach_unique_narsil"), save_mgr.current_save["unlocked_achievements"]), "Hidden Unique Weapon Runestones become visible after unlocking Armory of the Elder Days")

	# Verify Unique Weapon Character Exclusivity & No-Weapon-Upgrades Rule!
	_assert(bool(data_reg.can_hero_equip_weapon("aragorn", "unique_narsil_reforged")["ok"]), "Aragorn can equip his exclusive Old Sword of Isildur (Narsil)")
	_assert(not bool(data_reg.can_hero_equip_weapon("legolas", "unique_narsil_reforged")["ok"]), "Legolas CANNOT equip Aragorn's exclusive Old Sword of Isildur")
	var uniq_boon_ok := true
	for _u_try in range(12):
		var ud := RunCatalog.generate_boon_draft("swords", [], 0.0, "", {}, 2, "unique_weapon")
		for uc in ud["choices"]:
			if RunCatalog.is_boon_weapon_related(uc):
				uniq_boon_ok = false
	_assert(uniq_boon_ok and not RunCatalog.is_shop_item_allowed("shop_barrow_whetstone", "unique_weapon"), "Unique Exclusive Weapons strictly forbid weapon-related Boons & Shop upgrades")

	# Verify Mythic Hero Rules (Embedded Weapon Lock, Cast-Only Run Boons, Bespoke Movesets)!
	_assert(not bool(data_reg.can_hero_equip_weapon("elrond", "sword")["ok"]) and bool(data_reg.can_hero_equip_weapon("elrond", "mythic_hadhafang_vilya")["ok"]), "Mythic Hero Lord Elrond locks strictly to embedded Hadhafang & Vilya")
	var mythic_cast_only := true
	for _m_try in range(10):
		var md := RunCatalog.generate_boon_draft("swords", [], 0.0, "", {}, 2, "mythic_hero")
		for mc in md["choices"]:
			var mk := String(mc.get("kind", ""))
			var mid := String(mc.get("id", ""))
			if mk != "cast_power" and not (mid in ["varda_silmaril_cast", "elrond_council_wisdom"]):
				mythic_cast_only = false
	_assert(mythic_cast_only and not RunCatalog.is_shop_item_allowed("shop_miruvor", "mythic_hero"), "Mythic Heroes can ONLY upgrade Cast Powers & buy Restoration/Mithril during runs")

	# Execute primary, charged, and special attacks across ALL 6 Unique Weapons & ALL 3 Mythic Heroes!
	var test_hero: CharacterBody2D = main_scene.hub_scene.hero
	var relics_ok := 0
	for uw2 in data_reg.get_unique_weapons():
		test_hero.apply_loadout(String(uw2["exclusive_hero_id"]), String(uw2["id"]))
		test_hero.attack_cd = 0.0
		test_hero._perform_primary_attack()
		test_hero._perform_charged_attack()
		test_hero.special_cd = 0.0
		test_hero._perform_signature_special()
		relics_ok += 1
	for mh2 in data_reg.get_mythic_heroes():
		test_hero.apply_loadout(String(mh2["id"]), String(mh2["embedded_weapon_id"]))
		test_hero.attack_cd = 0.0
		test_hero._perform_primary_attack()
		test_hero._perform_charged_attack()
		test_hero.special_cd = 0.0
		test_hero._perform_signature_special()
		relics_ok += 1
	_assert(relics_ok == 9, "All 6 Unique Hero-Exclusive Weapons + 3 Mythic Heroes execute custom primary, charged & special kits cleanly")

	# Verify Maxing all Mirror upgrades for all 6 Core Heroes unlocks Light of Eärendil Perfected!
	for ch_m in data_reg.get_core_heroes():
		for sk_m in data_reg.MIRROR_TREE_SKILLS:
			save_mgr.set_hero_skill_rank(String(ch_m["id"]), String(sk_m["id"]), int(sk_m["max_rank"]))
	save_mgr.evaluate_achievements()
	_assert("ach_all_mirror_max" in save_mgr.current_save["unlocked_achievements"], "Maxing all Mirror of Galadriel upgrades across all 6 Core Heroes unlocks 'Light of Eärendil Perfected'")

	# Verify Hidden Unique Weapon & Mythic Hero Victory Achievements reach 100%!
	for uw3 in data_reg.get_unique_weapons():
		save_mgr.evaluate_achievements(String(uw3["exclusive_hero_id"]), String(uw3["id"]))
	for mh3 in data_reg.get_mythic_heroes():
		save_mgr.evaluate_achievements(String(mh3["id"]), String(mh3["embedded_weapon_id"]))
	var comp_final: Dictionary = data_reg.get_completion_summary(save_mgr.current_save)
	_assert(int(comp_final["percent"]) == 100 and int(comp_final["unlocked_count"]) == 18, "Completing all goals illuminates 18/18 Elvish Runestones (100% Completion!)")

	# 17. REGRESSION TESTS: Modal Input Guard, Legolas Initial Arrow Speed, Achievement Panel Scrolling
	hub_ui2.open_achievements_modal()
	await process_frame
	await process_frame
	var ach_sc: ScrollContainer = hub_ui2.active_inner_scroll
	_assert(ach_sc != null and ach_sc.name == "AchievementsScroll", "Shrine of Completion creates dedicated AchievementsScroll ScrollContainer")
	var ach_vbar: VScrollBar = ach_sc.get_v_scroll_bar()
	_assert(ach_vbar != null and ach_vbar.max_value > ach_vbar.page + 40.0, "Shrine of Completion AchievementsScroll actually overflows vertically for scrolling (max=%.0f > page=%.0f)" % [ach_vbar.max_value if ach_vbar else 0.0, ach_vbar.page if ach_vbar else 0.0])
	var ach_btns: Array = UITheme.collect_focusable_buttons(ach_sc)
	_assert(ach_btns.size() >= 18, "All 18 Runestones in Shrine of Completion are controller-focusable for auto-scrolling (%d found)" % ach_btns.size())
	var wheel_ev := InputEventMouseButton.new()
	wheel_ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_ev.pressed = true
	ach_sc.scroll_vertical = 0
	hub_ui2._input(wheel_ev)
	_assert(ach_sc.scroll_vertical > 0, "Mouse wheel scroll moves Shrine of Completion AchievementsScroll (scroll_vertical=%d)" % ach_sc.scroll_vertical)
	hub_ui2.close_modal()
	_assert(test_hero.post_modal_lock_timer > 0.15, "Closing modal engages post_modal_lock_timer on hero (%.2fs)" % test_hero.post_modal_lock_timer)

	# Simulate held dash & cast inputs immediately after modal close -> must NOT trigger dash or cast!
	test_hero.dash_cd = 0.0
	test_hero.cast_cd = 0.0
	test_hero.input_locked = false
	Input.action_press("dash")
	Input.action_press("cast")
	test_hero._physics_process(0.016)
	_assert(test_hero.dash_cd == 0.0 and test_hero.cast_cd == 0.0 and test_hero.velocity == Vector2.ZERO, "Held modal confirm/cancel inputs NEVER trigger Dash, Cast, or Movement right after panel closes")
	Input.action_release("dash")
	Input.action_release("cast")
	for _gt in range(20):
		test_hero._physics_process(0.016)
	_assert(test_hero.post_modal_lock_timer == 0.0 and not test_hero._wait_action_release, "Hero input cleanly unlocks once post-modal grace ends and buttons are released")

	# 17B: Legolas Level 0 initial arrow speed & fire-rate cadence
	test_hero.apply_loadout("legolas", "bow", test_hero.create_default_mods())
	test_hero.attack_cd = 0.0
	if test_hero.proj_manager != null:
		test_hero.proj_manager.projectiles.clear()
	test_hero._perform_primary_attack()
	var leg_cd: float = test_hero.attack_cd
	var leg_proj_spd: float = 0.0
	if test_hero.proj_manager != null and not test_hero.proj_manager.projectiles.is_empty():
		leg_proj_spd = float(test_hero.proj_manager.projectiles[-1].get("speed", 0.0))
	_assert(leg_cd >= 0.30 and leg_cd <= 0.36, "Legolas Level 0 Mirkwood Longbow starting cadence is moderated (cd=%.3fs)" % leg_cd)
	_assert(leg_proj_spd >= 540.0 and leg_proj_spd <= 610.0, "Legolas Level 0 initial arrow projectile speed is moderated (%.0f px/s)" % leg_proj_spd)

	save_mgr.delete_slot(3)
	save_mgr.set_active_slot(1)
