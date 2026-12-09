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
		},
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
