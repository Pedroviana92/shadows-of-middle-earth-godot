extends RefCounted
## Unified Children-of-Morta Style 2D Pixel-Art Sprite & Tileset Helper!
## Loads our 19 bespoke 512x1344 (8x21 grid of 64x64) LPC Tolkien animated character sheets
## into cached SpriteFrames, and provides crisp AtlasTexture crops of LPC medieval dungeon,
## castle, lava, brazier, barrel, chest, tree, and vendor table tilesets!

const SHEET_DIR := "res://assets/lpc/sheets/"
const WEAPON_DIR := "res://assets/lpc/weapons/"
const TILE_DIR := "res://assets/lpc/tiles/"
const CELL := 64
const WEP_CELL := 192

static var _frames_cache: Dictionary = {}
static var _weapon_frames_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _atlas_cache: Dictionary = {}


static func _load_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		if ResourceLoader.exists(path):
			_tex_cache[path] = load(path)
		else:
			_tex_cache[path] = null
	return _tex_cache[path] as Texture2D


static func get_tile_atlas(file_name: String, region: Rect2) -> AtlasTexture:
	var key := "%s_%d_%d_%d_%d" % [file_name, int(region.position.x), int(region.position.y), int(region.size.x), int(region.size.y)]
	if _atlas_cache.has(key):
		return _atlas_cache[key] as AtlasTexture
	var tex := _load_tex(TILE_DIR + file_name)
	if tex == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = region
	_atlas_cache[key] = at
	return at


static func get_character_frames(char_id: String) -> SpriteFrames:
	if _frames_cache.has(char_id):
		return _frames_cache[char_id] as SpriteFrames

	var path := SHEET_DIR + char_id + ".png"
	var sheet := _load_tex(path)
	if sheet == null:
		sheet = _load_tex(SHEET_DIR + "orc.png")
	if sheet == null:
		return null

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var dirs := ["up", "left", "down", "right"]
	# Rows 0-3: idle (2 frames), Rows 4-7: walk (8 frames), Rows 8-11: slash (6 frames),
	# Rows 12-15: shoot (8 frames), Rows 16-19: cast (7 frames), Row 20: hurt (6 frames)
	var specs := [
		["idle", 0, 2, 4.5, true],
		["walk", 4, 8, 13.5, true],
		["slash", 8, 6, 18.0, false],
		["shoot", 12, 8, 19.0, false],
		["cast", 16, 7, 16.0, false],
	]

	for sp in specs:
		var base_name: String = String(sp[0])
		var row_start: int = int(sp[1])
		var count: int = int(sp[2])
		var fps: float = float(sp[3])
		var do_loop: bool = bool(sp[4])
		for d_idx in range(4):
			var anim_name := "%s_%s" % [base_name, dirs[d_idx]]
			sf.add_animation(anim_name)
			sf.set_animation_speed(anim_name, fps)
			sf.set_animation_loop(anim_name, do_loop)
			for fi in range(count):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(float(fi * CELL), float((row_start + d_idx) * CELL), float(CELL), float(CELL))
				sf.add_frame(anim_name, at)

	# Row 20: hurt / collapse (6 frames)
	sf.add_animation("hurt")
	sf.set_animation_speed("hurt", 13.0)
	sf.set_animation_loop("hurt", false)
	for fi in range(6):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(float(fi * CELL), float(20 * CELL), float(CELL), float(CELL))
		sf.add_frame("hurt", at)

	_frames_cache[char_id] = sf
	return sf


static func make_animated_sprite(char_id: String, scale_val: float = 1.65, y_offset: float = -22.0) -> AnimatedSprite2D:
	var asp := AnimatedSprite2D.new()
	asp.sprite_frames = get_character_frames(char_id)
	asp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	asp.scale = Vector2(scale_val, scale_val)
	asp.position = Vector2(0.0, y_offset)
	if asp.sprite_frames != null and asp.sprite_frames.has_animation("idle_down"):
		asp.play("idle_down")
	return asp


static func angle_to_dir(angle: float) -> String:
	var a := wrapf(angle, -PI, PI)
	if a >= -PI * 0.25 and a < PI * 0.25:
		return "right"
	elif a >= PI * 0.25 and a < PI * 0.75:
		return "down"
	elif a >= -PI * 0.75 and a < -PI * 0.25:
		return "up"
	return "left"


static func enemy_kind_to_sheet(visual_kind: String) -> String:
	match visual_kind:
		"goblin_archer", "uruk_crossbow":
			return "goblin_archer"
		"uruk_hai", "black_uruk", "uruk_pikeman", "haradrim_lancer":
			return "uruk_hai"
		"olog_hai":
			return "olog_hai"
		"barrow_wight", "morgul_stalker":
			return "barrow_wight"
		"dunland_pyromancer", "haradrim_sorcerer", "moria_drummer":
			return "pyromancer"
		"boromir":
			return "boromir_boss"
		"nazgul":
			return "nazgul"
		"saruman":
			return "saruman"
		"sauron":
			return "sauron"
		"frodo":
			return "frodo"
		"sam":
			return "sam"
		_:
			return "orc"


static func make_pixel_sprite(file_name: String, region: Rect2, scale_val: Vector2 = Vector2(2.0, 2.0), tint: Color = Color.WHITE) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = get_tile_atlas(file_name, region)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = scale_val
	sp.modulate = tint
	return sp


static func weapon_id_to_sheet(weapon_id: String) -> String:
	match weapon_id:
		"bow", "greatbow", "fire_shortbow", "unique_mirkwood_starbow":
			return "bow"
		"axe", "unique_khazad_twin_axes":
			return "axe"
		"hammer":
			return "hammer"
		"spear":
			return "spear"
		"wand", "starlight", "staff_sword", "unique_staff_secret_fire", "unique_nenya_star_scepter", "mythic_rhosgobel_staff":
			return "staff"
		"greatsword", "unique_narsil_reforged", "mythic_narsil_king":
			return "greatsword"
		"sabre", "scimitar", "mythic_hadhafang_vilya":
			return "sabre"
		"twin_daggers":
			return "daggers"
		"shield_sword", "unique_tower_guard_blade":
			return "shield_sword"
		_:
			return "sword"


static func enemy_kind_to_weapon(visual_kind: String) -> String:
	match visual_kind:
		"goblin_archer", "uruk_crossbow":
			return "bow"
		"uruk_pikeman", "haradrim_lancer":
			return "spear"
		"uruk_hai", "black_uruk":
			return "axe"
		"olog_hai", "sauron":
			return "hammer"
		"dunland_pyromancer", "haradrim_sorcerer", "moria_drummer", "saruman":
			return "staff"
		"boromir":
			return "shield_sword"
		"nazgul", "barrow_wight", "morgul_stalker":
			return "greatsword"
		"frodo":
			return "daggers"
		"sam":
			return "hammer"
		_:
			return "sabre"


static func get_weapon_frames(wep_sheet_id: String) -> SpriteFrames:
	if _weapon_frames_cache.has(wep_sheet_id):
		return _weapon_frames_cache[wep_sheet_id] as SpriteFrames
	var path := WEAPON_DIR + wep_sheet_id + ".png"
	var sheet := _load_tex(path)
	if sheet == null:
		return null

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var dirs := ["up", "left", "down", "right"]
	var specs := [
		["idle", 0, 2, 4.5, true],
		["walk", 4, 8, 13.5, true],
		["slash", 8, 6, 18.0, false],
		["shoot", 12, 8, 19.0, false],
		["cast", 16, 7, 16.0, false],
	]
	for sp in specs:
		var base_name: String = String(sp[0])
		var row_start: int = int(sp[1])
		var count: int = int(sp[2])
		var fps: float = float(sp[3])
		var do_loop: bool = bool(sp[4])
		for d_idx in range(4):
			var anim_name := "%s_%s" % [base_name, dirs[d_idx]]
			sf.add_animation(anim_name)
			sf.set_animation_speed(anim_name, fps)
			sf.set_animation_loop(anim_name, do_loop)
			for fi in range(count):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(float(fi * WEP_CELL), float((row_start + d_idx) * WEP_CELL), float(WEP_CELL), float(WEP_CELL))
				sf.add_frame(anim_name, at)

	_weapon_frames_cache[wep_sheet_id] = sf
	return sf


static func make_weapon_sprite(wep_sheet_id: String, scale_val: float = 1.65, y_offset: float = -22.0) -> AnimatedSprite2D:
	var wsp := AnimatedSprite2D.new()
	wsp.sprite_frames = get_weapon_frames(wep_sheet_id)
	wsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wsp.scale = Vector2(scale_val, scale_val)
	wsp.position = Vector2(0.0, y_offset)
	wsp.z_index = 1
	if wsp.sprite_frames != null and wsp.sprite_frames.has_animation("idle_down"):
		wsp.play("idle_down")
	return wsp


static func sync_weapon_sprite(wsp: AnimatedSprite2D, body_sp: AnimatedSprite2D, anim_name: String) -> void:
	if wsp == null or body_sp == null or wsp.sprite_frames == null:
		return
	wsp.position = body_sp.position
	wsp.scale = body_sp.scale
	wsp.rotation = body_sp.rotation
	wsp.modulate = body_sp.modulate
	# Render weapon slightly behind body only when facing away ("up") and not mid-slash!
	wsp.z_index = -1 if (anim_name.ends_with("_up") and not anim_name.begins_with("slash_")) else 1
	if wsp.sprite_frames.has_animation(anim_name):
		if wsp.animation != anim_name:
			wsp.animation = anim_name
		var max_f := wsp.sprite_frames.get_frame_count(anim_name)
		wsp.frame = clampi(body_sp.frame, 0, maxi(0, max_f - 1))
		wsp.frame_progress = body_sp.frame_progress
		if body_sp.is_playing():
			if not wsp.is_playing():
				wsp.play(anim_name)
			wsp.speed_scale = body_sp.speed_scale
		else:
			wsp.pause()
