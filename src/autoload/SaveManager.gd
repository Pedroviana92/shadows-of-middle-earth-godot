extends Node
## Multi-Slot Save Manager (3 Independent Chronicles: I, II, III)
## Persists cleanly to user:// (native JSON files on Desktop, IndexedDB on Web exports).

const SAVE_SLOTS: Array[int] = [1, 2, 3]
const ACTIVE_SLOT_PATH := "user://active_slot.json"

var active_slot: int = 1
var current_save: Dictionary = {}


func _ready() -> void:
	active_slot = get_saved_active_slot()
	var existing := read_slot_raw(active_slot)
	if not existing.is_empty():
		current_save = _normalize_save(existing, active_slot)
	else:
		current_save = create_default_save(active_slot)


func get_slot_path(slot_id: int) -> String:
	var s := slot_id if slot_id in SAVE_SLOTS else 1
	return "user://chronicle_slot_%d.json" % s


func get_saved_active_slot() -> int:
	if not FileAccess.file_exists(ACTIVE_SLOT_PATH):
		return 1
	var f := FileAccess.open(ACTIVE_SLOT_PATH, FileAccess.READ)
	if f == null:
		return 1
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var s := int(parsed.get("slot_id", 1))
		if s in SAVE_SLOTS:
			return s
	return 1


func set_active_slot(slot_id: int) -> int:
	var s := slot_id if slot_id in SAVE_SLOTS else 1
	active_slot = s
	var f := FileAccess.open(ACTIVE_SLOT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"slot_id": s}))
		f.close()
	return s


func create_default_save(slot_id: int = 1) -> Dictionary:
	return {
		"slot_id": slot_id if slot_id in SAVE_SLOTS else 1,
		"last_played": int(Time.get_unix_time_from_system()),
		"selected_hero_id": "aragorn",
		"selected_weapon_id": "sword",
		"unlocked_heroes": ["aragorn", "legolas", "gimli"],
		"unlocked_weapons": ["sword", "wand", "bow"],
		"defeated_bosses": {
			"boromir": false,
			"nazgul": false,
			"saruman": false,
			"sauron": false,
		},
		"one_ring_unlocked": false,
		"equip_one_ring": false,
		"mithril": 0,
		"hero_mirror_ranks": {
			"aragorn": {},
			"legolas": {},
			"gimli": {},
			"gandalf": {},
			"galadriel": {},
			"boromir": {},
			"isildur": {},
			"elrond": {},
			"radagast": {},
		},
		"completed_heroes": [],
		"completed_weapons": [],
		"unlocked_achievements": [],
		"pending_achievement_popups": [],
		"encountered": {
			"bosses": [],
			"enemies": [],
			"mini_bosses": [],
		},
		"onboarding": {
			"intro_seen": false,
			"picked_hero": false,
			"picked_weapon": false,
			"completed": false,
			"mirror_guided": false,
		},
		"stats": {
			"runs_attempted": 0,
			"runs_cleared": 0,
			"total_kills": 0,
			"best_act_reached": 1,
		},
	}


func _normalize_save(raw: Dictionary, slot_id: int) -> Dictionary:
	var def := create_default_save(slot_id)
	for k in def.keys():
		if not raw.has(k):
			raw[k] = def[k]
	raw["slot_id"] = slot_id
	# Ensure nested dicts exist cleanly
	for nested in ["defeated_bosses", "hero_mirror_ranks", "encountered", "onboarding", "stats"]:
		if typeof(raw.get(nested)) != TYPE_DICTIONARY:
			raw[nested] = def[nested]
		else:
			for sub_k in def[nested].keys():
				if not raw[nested].has(sub_k):
					raw[nested][sub_k] = def[nested][sub_k]
	return raw


func read_slot_raw(slot_id: int) -> Dictionary:
	var path := get_slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func list_save_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in SAVE_SLOTS:
		var raw := read_slot_raw(s)
		if raw.is_empty():
			out.append({"slot_id": s, "empty": true, "summary": {}})
		else:
			var norm := _normalize_save(raw, s)
			var defeated_count := 0
			for v in norm["defeated_bosses"].values():
				if v:
					defeated_count += 1
			out.append({
				"slot_id": s,
				"empty": false,
				"summary": {
					"hero_id": String(norm["selected_hero_id"]),
					"weapon_id": String(norm["selected_weapon_id"]),
					"mithril": int(norm["mithril"]),
					"bosses_defeated": defeated_count,
					"heroes_count": (norm["unlocked_heroes"] as Array).size(),
					"weapons_count": (norm["unlocked_weapons"] as Array).size(),
					"last_played": int(norm["last_played"]),
				},
			})
	return out


func load_slot(slot_id: int) -> Dictionary:
	set_active_slot(slot_id)
	var raw := read_slot_raw(active_slot)
	if raw.is_empty():
		current_save = create_default_save(active_slot)
		persist()
	else:
		current_save = _normalize_save(raw, active_slot)
	GameEvents.save_loaded.emit(active_slot, current_save)
	return current_save


func create_new_slot(slot_id: int) -> Dictionary:
	set_active_slot(slot_id)
	current_save = create_default_save(active_slot)
	persist()
	GameEvents.save_loaded.emit(active_slot, current_save)
	return current_save


func delete_slot(slot_id: int) -> void:
	var path := get_slot_path(slot_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func persist() -> void:
	if current_save.is_empty():
		return
	current_save["last_played"] = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(get_slot_path(active_slot), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(current_save, "\t"))
		f.close()
	GameEvents.save_updated.emit(current_save)


func get_hero_skill_rank(hero_id: String, skill_id: String) -> int:
	var ranks: Dictionary = current_save.get("hero_mirror_ranks", {})
	var hero_map: Dictionary = ranks.get(hero_id, {})
	return int(hero_map.get(skill_id, 0))


func set_hero_skill_rank(hero_id: String, skill_id: String, rank: int) -> void:
	var ranks: Dictionary = current_save.get("hero_mirror_ranks", {})
	if not ranks.has(hero_id):
		ranks[hero_id] = {}
	ranks[hero_id][skill_id] = maxi(0, rank)
	current_save["hero_mirror_ranks"] = ranks
	persist()


func record_encounter(category: String, id: String) -> bool:
	var enc: Dictionary = current_save.get("encountered", {})
	if not enc.has(category):
		enc[category] = []
	var arr: Array = enc[category]
	if id in arr:
		return false
	arr.append(id)
	persist()
	return true


func evaluate_achievements(victory_hero_id: String = "", victory_weapon_id: String = "") -> Array[Dictionary]:
	var comp_h: Array = current_save.get("completed_heroes", [])
	var comp_w: Array = current_save.get("completed_weapons", [])
	var unlocked_a: Array = current_save.get("unlocked_achievements", [])
	var pending_q: Array = current_save.get("pending_achievement_popups", [])
	var unlocked_h: Array = current_save.get("unlocked_heroes", [])
	var unlocked_w: Array = current_save.get("unlocked_weapons", [])

	var dirty := false
	if not victory_hero_id.is_empty() and not (victory_hero_id in comp_h):
		comp_h.append(victory_hero_id)
		dirty = true
	if not victory_weapon_id.is_empty() and not (victory_weapon_id in comp_w):
		comp_w.append(victory_weapon_id)
		dirty = true

	var newly_unlocked: Array[Dictionary] = []
	for ach in DataRegistry.ACHIEVEMENTS:
		var aid := String(ach["id"])
		if aid in unlocked_a:
			continue
		var kind := String(ach.get("kind", ""))
		var tid := String(ach.get("target_id", ""))
		var met := false
		match kind:
			"hero_clear":
				met = (tid in comp_h)
			"weapon_clear":
				met = (tid in comp_w)
			"all_core_heroes":
				met = true
				for ch in DataRegistry.get_core_heroes():
					if not (String(ch["id"]) in comp_h):
						met = false
						break
			"all_standard_weapons":
				met = true
				for sw in DataRegistry.get_standard_weapons():
					if not (String(sw["id"]) in comp_w):
						met = false
						break
			"all_mirror_max":
				met = true
				for ch in DataRegistry.get_core_heroes():
					var ch_id := String(ch["id"])
					for sk in DataRegistry.MIRROR_TREE_SKILLS:
						if get_hero_skill_rank(ch_id, String(sk["id"])) < int(sk["max_rank"]):
							met = false
							break
					if not met:
						break
		if met:
			unlocked_a.append(aid)
			if not (aid in pending_q):
				pending_q.append(aid)
			newly_unlocked.append(ach)
			dirty = true
			# Apply Special Unlocks tied to Mastery Achievements!
			if aid == "ach_all_heroes":
				for mh in DataRegistry.get_mythic_heroes():
					var mhid := String(mh["id"])
					if not (mhid in unlocked_h):
						unlocked_h.append(mhid)
					var emb := String(mh.get("embedded_weapon_id", ""))
					if not emb.is_empty() and not (emb in unlocked_w):
						unlocked_w.append(emb)
			elif aid == "ach_all_weapons":
				for uw in DataRegistry.get_unique_weapons():
					var uwid := String(uw["id"])
					if not (uwid in unlocked_w):
						unlocked_w.append(uwid)

	if dirty:
		current_save["completed_heroes"] = comp_h
		current_save["completed_weapons"] = comp_w
		current_save["unlocked_achievements"] = unlocked_a
		current_save["pending_achievement_popups"] = pending_q
		current_save["unlocked_heroes"] = unlocked_h
		current_save["unlocked_weapons"] = unlocked_w
		persist()

	if not newly_unlocked.is_empty():
		GameEvents.achievements_unlocked.emit(newly_unlocked)
	return newly_unlocked


func pop_pending_achievement_popups() -> Array[String]:
	var q: Array = current_save.get("pending_achievement_popups", [])
	var out: Array[String] = []
	for aid in q:
		out.append(String(aid))
	if not out.is_empty():
		current_save["pending_achievement_popups"] = []
		persist()
	return out


func get_achievement_progress(ach: Dictionary) -> Dictionary:
	var comp_h: Array = current_save.get("completed_heroes", [])
	var comp_w: Array = current_save.get("completed_weapons", [])
	var kind := String(ach.get("kind", ""))
	var tid := String(ach.get("target_id", ""))
	match kind:
		"hero_clear":
			var d := 1 if (tid in comp_h) else 0
			return {"current": d, "target": 1, "text": "%d / 1 Victory" % d}
		"weapon_clear":
			var d := 1 if (tid in comp_w) else 0
			return {"current": d, "target": 1, "text": "%d / 1 Victory" % d}
		"all_core_heroes":
			var core := DataRegistry.get_core_heroes()
			var done := 0
			for ch in core:
				if String(ch["id"]) in comp_h:
					done += 1
			return {"current": done, "target": core.size(), "text": "%d / %d Core Heroes" % [done, core.size()]}
		"all_standard_weapons":
			var stds := DataRegistry.get_standard_weapons()
			var done := 0
			for sw in stds:
				if String(sw["id"]) in comp_w:
					done += 1
			return {"current": done, "target": stds.size(), "text": "%d / %d Weapons" % [done, stds.size()]}
		"all_mirror_max":
			var core := DataRegistry.get_core_heroes()
			var total_r := 0
			var cur_r := 0
			for ch in core:
				var ch_id := String(ch["id"])
				for sk in DataRegistry.MIRROR_TREE_SKILLS:
					var mr := int(sk["max_rank"])
					total_r += mr
					cur_r += mini(mr, get_hero_skill_rank(ch_id, String(sk["id"])))
			return {"current": cur_r, "target": total_r, "text": "%d / %d Mirror Ranks" % [cur_r, total_r]}
	return {"current": 0, "target": 1, "text": "0 / 1"}
