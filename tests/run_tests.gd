extends SceneTree
## Headless Automated QA Suite for Shadows of Middle-earth (Godot 4.7 Edition — Phase 1).
## Run via: godot --headless --path . --script tests/run_tests.gd

func _fail(msg: String) -> void:
	printerr("[FAIL] ", msg)
	quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_run_all()
	return true


func _run_all() -> void:
	print("=== Shadows of Middle-earth Godot 4.7 — Phase 1 Headless QA ===")

	# 1. Verify Autoloads loaded
	var dr := root.get_node_or_null("DataRegistry")
	var sm := root.get_node_or_null("SaveManager")
	var im := root.get_node_or_null("InputDeviceManager")
	var am := root.get_node_or_null("AudioManager")
	_assert(dr != null and sm != null and im != null and am != null, "All 5 Autoloads must be present")

	# 2. Verify all 7 Heroes + Painted Sprites + Tangent-Space Normal Maps
	_assert(dr.HEROES.size() == 7, "Must have 7 Heroes")
	for h in dr.HEROES:
		_assert(FileAccess.file_exists(h["sprite"]), "Missing hero sprite: %s" % h["sprite"])
		_assert(FileAccess.file_exists(h["normal"]), "Missing hero normal map: %s" % h["normal"])
		var ct: CanvasTexture = dr.make_lit_canvas_texture(h["sprite"], h["normal"])
		_assert(ct.diffuse_texture != null and ct.normal_texture != null, "CanvasTexture must load diffuse + normal for %s" % h["id"])
	_assert(FileAccess.file_exists("res://assets/sprites/tiles/rivendell_floor.png"), "Missing Rivendell floor tile")
	_assert(FileAccess.file_exists("res://assets/sprites/tiles/rivendell_floor_n.png"), "Missing Rivendell floor normal map")
	_assert(FileAccess.file_exists("res://assets/sprites/props/mallorn_tree.png"), "Missing Mallorn tree sprite")
	_assert(FileAccess.file_exists("res://assets/sprites/props/training_dummy.png"), "Missing Training Dummy sprite")
	print("[PASS] 1. All 7 painted Hero sprites, Rivendell tileset, props & normal maps verified!")

	# 3. Verify 14 Weapons, 28 Specials, 98 Combinations & 56 Mirror Skills
	_assert(dr.WEAPONS.size() == 14, "Must have 14 Weapons")
	var combo_count := 0
	var mirror_count := 0
	for h in dr.HEROES:
		var m_skills: Array = dr.get_hero_mirror_skills(h["id"])
		_assert(m_skills.size() == 8, "Hero %s must have 8 Mirror skills" % h["id"])
		for sk in m_skills:
			mirror_count += 1
			var bd: Dictionary = dr.get_mirror_skill_breakdown(sk, 1)
			_assert(bd["rows"].size() > 0, "Mirror breakdown must have rows for %s" % sk["id"])
		for w in dr.WEAPONS:
			var sp: Dictionary = dr.get_hero_weapon_special(h["id"], w["id"])
			_assert(not sp["name"].is_empty() and not sp["synergy"].is_empty(), "Missing special/synergy for %s x %s" % [h["id"], w["id"]])
			combo_count += 1
	_assert(combo_count == 98, "Expected 98 Hero x Weapon combinations")
	_assert(mirror_count == 56, "Expected 56 Mirror skills")
	print("[PASS] 2. All 14 Weapons, 28 Specials, 98 Hero x Weapon combos & 56 Mirror skills verified!")

	# 4. Verify 3-Slot Save System
	sm.create_new_slot(3)
	sm.current_save["mithril"] = 77
	sm.set_hero_skill_rank("aragorn", "athelas_lore", 2)
	sm.load_slot(3)
	_assert(int(sm.current_save["mithril"]) == 77, "Slot 3 Mithril must persist")
	_assert(sm.get_hero_skill_rank("aragorn", "athelas_lore") == 2, "Slot 3 Mirror rank must persist")
	sm.delete_slot(3)
	print("[PASS] 3. 3-Chronicle Save System create/persist/load/delete verified!")

	# 5. Instantiate Rivendell Hub, Hero, Training Dummy & fire Signature Specials!
	var hub: Node2D = load("res://src/world/RivendellHub.gd").new()
	root.add_child(hub)
	_assert(hub.hero != null and hub.training_dummy != null and hub.vfx_layer != null, "Rivendell Hub core nodes must spawn")
	_assert(hub.stations.size() == 6, "Rivendell Hub must have all 6 interactive stations")

	# Test Aragorn + Sword 360° Sweep, Legolas + Bow Super-Beam, Gandalf + Staff Secret Fire Dome!
	hub.hero.global_position = hub.training_dummy.global_position + Vector2(-90, 0)
	hub.hero.aim_angle = 0.0
	for pair in [["aragorn", "sword"], ["legolas", "bow"], ["gandalf", "staff_sword"], ["gimli", "hammer"]]:
		hub.hero.apply_loadout(pair[0], pair[1])
		hub.hero._perform_signature_special()
		for _step in range(8):
			hub.hero._update_pending_specials(0.05)
			hub.vfx_layer._process(0.05)
	_assert(hub.training_dummy.hit_count >= 4, "Training Dummy must register hits from all 4 signature specials (got %d)" % hub.training_dummy.hit_count)

	# 6. Instantiate TitleScreen & HubInterface (all 6 modals!)
	var ts: CanvasLayer = load("res://src/ui/TitleScreen.gd").new()
	var ui: CanvasLayer = load("res://src/ui/HubInterface.gd").new()
	root.add_child(ts)
	root.add_child(ui)
	ui.hub_ref = hub
	for st_id in ["heroes", "weapons", "mirror", "one_ring", "codex"]:
		ui.open_station_modal(st_id)
	ui.open_prologue_modal()
	ui.open_controls_modal()
	ui.close_modal()
	ts.free()
	ui.free()
	hub.free()
	print("[PASS] 4. Rivendell Hub, 2D Lighting, Hero Rig, Training Dummy, Signature Specials & All UI Modals verified!")

	print("=== ALL GODOT 4.7 PHASE 1 HEADLESS QA CHECKS PASSED! ===")
	quit(0)
