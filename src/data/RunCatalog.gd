extends RefCounted
## Complete Dungeon Run Catalog for Shadows of Middle-earth (Godot 4.7 Edition):
## - 17 Tolkien Enemy Types + 5 Elite Mini-Bosses + 4 Multi-Phase Bosses
## - 4 Biomes (Moria/Amon Hen -> Weathertop -> Isengard -> Mordor) with escalating waves & layouts
## - 6 Valar Boon Givers + 12 Noldor Weapon Movesets + 5 Mid-Run Special Evolutions + Rarity scaling
## - 3 Hobbit Camps (Frodo, Sam, Bilbo) + Act-Scaled Merry & Pippin Shire Supply Cart

# ==============================================================================
# 17 ENEMY TYPES
# ==============================================================================
const ENEMY_TYPES: Dictionary = {
	"orc": {"id": "orc", "name": "Moria Orc Raider", "hp": 94, "armor": 0, "speed": 168.0, "damage": 17, "radius": 20.0, "attacks": ["melee", "lunge"], "range": 140.0, "windup": 0.34, "cd": 0.96, "proj_speed": 0.0, "color": Color("#4e5d3e"), "accent": Color("#8a3a2b"), "gold": 4},
	"goblin_archer": {"id": "goblin_archer", "name": "Moria Goblin Skirmisher", "hp": 72, "armor": 0, "speed": 150.0, "damage": 15, "radius": 17.0, "attacks": ["ranged_lead", "ranged_fan"], "pref_dist": 270.0, "range": 470.0, "windup": 0.44, "cd": 1.35, "proj_speed": 430.0, "color": Color("#5f6b47"), "accent": Color("#c9a059"), "gold": 4},
	"corrupted_man": {"id": "corrupted_man", "name": "Corrupted Dunlending", "hp": 130, "armor": 52, "speed": 168.0, "damage": 20, "radius": 21.0, "attacks": ["charge", "cleave_aoe"], "range": 230.0, "windup": 0.44, "cd": 1.40, "proj_speed": 0.0, "color": Color("#6b3e35"), "accent": Color("#c98849"), "gold": 5},
	"warg": {"id": "warg", "name": "Fell Warg", "hp": 104, "armor": 0, "speed": 232.0, "damage": 19, "radius": 21.0, "attacks": ["charge", "leap_aoe"], "range": 260.0, "windup": 0.36, "cd": 1.24, "proj_speed": 0.0, "color": Color("#4a4542"), "accent": Color("#d9534f"), "gold": 5},
	"barrow_wight": {"id": "barrow_wight", "name": "Barrow-Wight", "hp": 120, "armor": 48, "speed": 144.0, "damage": 20, "radius": 21.0, "attacks": ["ground_aoe", "homing_wisp", "blink_slash"], "pref_dist": 240.0, "range": 430.0, "windup": 0.46, "cd": 1.48, "proj_speed": 330.0, "color": Color("#2d454c"), "accent": Color("#5eead4"), "gold": 6},
	"moria_drummer": {"id": "moria_drummer", "name": "Goblin War-Drummer", "hp": 142, "armor": 60, "speed": 124.0, "damage": 21, "radius": 24.0, "attacks": ["shockwave_ring", "lob_fire_aoe"], "pref_dist": 215.0, "range": 390.0, "windup": 0.50, "cd": 1.58, "proj_speed": 340.0, "color": Color("#5a3d31"), "accent": Color("#fbbf24"), "gold": 6},
	"uruk_hai": {"id": "uruk_hai", "name": "Uruk-hai Berserker", "hp": 185, "armor": 95, "speed": 176.0, "damage": 25, "radius": 25.0, "attacks": ["cleave_aoe", "leap_aoe", "lunge"], "range": 185.0, "windup": 0.38, "cd": 1.06, "proj_speed": 0.0, "color": Color("#3a2b2c"), "accent": Color("#e8e8e8"), "gold": 7},
	"uruk_crossbow": {"id": "uruk_crossbow", "name": "Uruk-hai Arbalest", "hp": 136, "armor": 58, "speed": 134.0, "damage": 23, "radius": 22.0, "attacks": ["ranged_lead", "ranged_fan"], "pref_dist": 320.0, "range": 510.0, "windup": 0.46, "cd": 1.45, "proj_speed": 520.0, "color": Color("#2e292b"), "accent": Color("#d6d6d6"), "gold": 6},
	"fire_runner": {"id": "fire_runner", "name": "Isengard Torch-Runner", "hp": 96, "armor": 0, "speed": 242.0, "damage": 32, "radius": 19.0, "attacks": ["bomber"], "range": 96.0, "windup": 0.36, "cd": 1.4, "proj_speed": 0.0, "color": Color("#52291c"), "accent": Color("#ff7722"), "gold": 5},
	"uruk_pikeman": {"id": "uruk_pikeman", "name": "Isengard Pike Phalanx", "hp": 168, "armor": 102, "speed": 148.0, "damage": 25, "radius": 23.0, "attacks": ["line_thrust", "charge"], "range": 215.0, "windup": 0.42, "cd": 1.24, "proj_speed": 0.0, "color": Color("#2a2d36"), "accent": Color("#cbd5e1"), "gold": 7},
	"dunland_pyromancer": {"id": "dunland_pyromancer", "name": "Orthanc Fire-Caller", "hp": 144, "armor": 54, "speed": 138.0, "damage": 24, "radius": 21.0, "attacks": ["ground_aoe", "ranged_fan", "volcanic_cascade"], "pref_dist": 295.0, "range": 480.0, "windup": 0.46, "cd": 1.48, "proj_speed": 405.0, "color": Color("#4a221c"), "accent": Color("#ff6a1a"), "gold": 8},
	"crebain_swarm": {"id": "crebain_swarm", "name": "Crebain Shadow Flock", "hp": 90, "armor": 0, "speed": 248.0, "damage": 18, "radius": 18.0, "attacks": ["charge", "nova_burst"], "range": 235.0, "windup": 0.34, "cd": 1.12, "proj_speed": 390.0, "color": Color("#1b1b24"), "accent": Color("#94a3b8"), "gold": 5},
	"black_uruk": {"id": "black_uruk", "name": "Black Uruk Captain", "hp": 240, "armor": 130, "speed": 184.0, "damage": 29, "radius": 26.0, "attacks": ["cleave_aoe", "lunge", "mordor_barrage"], "range": 245.0, "windup": 0.36, "cd": 1.0, "proj_speed": 490.0, "color": Color("#231e24"), "accent": Color("#d93829"), "gold": 9},
	"haradrim_sorcerer": {"id": "haradrim_sorcerer", "name": "Black Númenórean", "hp": 192, "armor": 82, "speed": 150.0, "damage": 27, "radius": 22.0, "attacks": ["ranged_fan", "ground_aoe", "shadow_spiral", "nova_burst"], "pref_dist": 295.0, "range": 490.0, "windup": 0.44, "cd": 1.38, "proj_speed": 415.0, "color": Color("#301d3b"), "accent": Color("#c04cff"), "gold": 10},
	"olog_hai": {"id": "olog_hai", "name": "Olog-hai War Troll", "hp": 390, "armor": 190, "speed": 120.0, "damage": 38, "radius": 36.0, "attacks": ["shockwave_ring", "volcanic_cascade", "charge"], "range": 265.0, "windup": 0.56, "cd": 1.55, "proj_speed": 380.0, "color": Color("#4f544f"), "accent": Color("#a84432"), "gold": 13},
	"haradrim_lancer": {"id": "haradrim_lancer", "name": "Haradrim Raider", "hp": 175, "armor": 70, "speed": 212.0, "damage": 27, "radius": 21.0, "attacks": ["charge", "mordor_barrage", "line_thrust"], "range": 295.0, "windup": 0.38, "cd": 1.18, "proj_speed": 485.0, "color": Color("#6e2228"), "accent": Color("#fbbf24"), "gold": 8},
	"morgul_stalker": {"id": "morgul_stalker", "name": "Morgul Shadow-Wraith", "hp": 168, "armor": 65, "speed": 204.0, "damage": 28, "radius": 21.0, "attacks": ["blink_slash", "homing_wisp", "shadow_spiral", "nova_burst"], "range": 345.0, "windup": 0.38, "cd": 1.22, "proj_speed": 380.0, "color": Color("#171a26"), "accent": Color("#2dd4bf"), "gold": 9},
}

# ==============================================================================
# 5 ELITE MINI-BOSSES
# ==============================================================================
const MINIBOSS_TYPES: Dictionary = {
	"miniboss_cave_troll": {"id": "miniboss_cave_troll", "visual": "olog_hai", "name": "Cave Troll of Moria", "subtitle": "Mini-Boss • Chained Behemoth of Khazad-dûm", "acts": [0], "hp": 540, "armor": 150, "speed": 135.0, "damage": 22, "radius": 38.0, "attacks": ["shockwave_ring", "volcanic_cascade", "charge", "cleave_aoe"], "range": 270.0, "windup": 0.52, "cd": 1.28, "proj_speed": 380.0, "color": Color("#5a6359"), "accent": Color("#f59e0b"), "gold": 16, "mithril": 5},
	"miniboss_warg_alpha": {"id": "miniboss_warg_alpha", "visual": "warg", "name": "Sharku's Warg Chieftain", "subtitle": "Mini-Boss • Alpha of the Fell Pack", "acts": [0, 1], "hp": 490, "armor": 120, "speed": 236.0, "damage": 21, "radius": 31.0, "attacks": ["charge", "leap_aoe", "nova_burst", "lunge"], "range": 295.0, "windup": 0.38, "cd": 1.12, "proj_speed": 410.0, "color": Color("#2b2626"), "accent": Color("#ef4444"), "gold": 18, "mithril": 6},
	"miniboss_barrow_lord": {"id": "miniboss_barrow_lord", "visual": "barrow_wight", "name": "Barrow-Lord of Angmar", "subtitle": "Mini-Boss • Crowned Wraith of the Downs", "acts": [1], "hp": 920, "armor": 260, "speed": 164.0, "damage": 31, "radius": 30.0, "attacks": ["blink_slash", "ground_aoe", "homing_wisp", "nova_burst"], "pref_dist": 230.0, "range": 440.0, "windup": 0.42, "cd": 1.14, "proj_speed": 380.0, "color": Color("#1a363d"), "accent": Color("#2dd4bf"), "gold": 22, "mithril": 8},
	"miniboss_uruk_captain": {"id": "miniboss_uruk_captain", "visual": "uruk_hai", "name": "Lurtz's Siege Captain", "subtitle": "Mini-Boss • Champion of the White Hand", "acts": [2], "hp": 1350, "armor": 380, "speed": 188.0, "damage": 36, "radius": 32.0, "attacks": ["cleave_aoe", "charge", "ranged_fan", "leap_aoe"], "range": 300.0, "windup": 0.38, "cd": 1.02, "proj_speed": 510.0, "color": Color("#2b1e21"), "accent": Color("#f8fafc"), "gold": 28, "mithril": 10},
	"miniboss_olog_warlord": {"id": "miniboss_olog_warlord", "visual": "olog_hai", "name": "Fell Olog-hai Warlord", "subtitle": "Mini-Boss • Iron Juggernaut of Barad-dûr", "acts": [3], "hp": 2150, "armor": 560, "speed": 146.0, "damage": 44, "radius": 41.0, "attacks": ["shockwave_ring", "volcanic_cascade", "charge", "ground_aoe"], "range": 290.0, "windup": 0.46, "cd": 1.12, "proj_speed": 420.0, "color": Color("#342c2f"), "accent": Color("#ff491c"), "gold": 36, "mithril": 13},
}

# ==============================================================================
# 4 MULTI-PHASE BOSSES
# ==============================================================================
const BOSS_DEFINITIONS: Dictionary = {
	"boromir": {
		"id": "boromir",
		"name": "BOROMIR, CORRUPTED",
		"subtitle": "Betrayal at Amon Hen • Protect Frodo & Sam!",
		"max_hp": 2400,
		"radius": 30.0,
		"speed": 198.0,
		"color": Color("#242934"),
		"accent": Color("#e0c068"),
		"glow": Color("#fbbf24"),
		"mithril": 12,
		"gold": 30,
		"quote": "“It is a gift! Why not use this Ring?! Give it to me, Halfling!”",
		"unlock_heroes": ["boromir"],
		"unlock_weapons": ["shield_sword", "axe"],
	},
	"nazgul": {
		"id": "nazgul",
		"name": "THE NAZGÛL",
		"subtitle": "Servants of the Nine • Amon Sûl",
		"max_hp": 3950,
		"radius": 29.0,
		"speed": 212.0,
		"color": Color("#14131c"),
		"accent": Color("#63d8c4"),
		"glow": Color("#42f5d1"),
		"mithril": 18,
		"gold": 45,
		"quote": "“Give up the Halfling... the Nine have come to Weathertop!”",
		"unlock_heroes": [],
		"unlock_weapons": ["twin_daggers", "spear"],
	},
	"saruman": {
		"id": "saruman",
		"name": "SARUMAN THE WHITE",
		"subtitle": "Lord of Isengard • Tower of Orthanc",
		"max_hp": 6100,
		"radius": 31.0,
		"speed": 182.0,
		"color": Color("#e6e8ed"),
		"accent": Color("#ff8c38"),
		"glow": Color("#ffae52"),
		"mithril": 25,
		"gold": 60,
		"quote": "“Against the power of Mordor and Isengard there can be no victory!”",
		"unlock_heroes": ["gandalf"],
		"unlock_weapons": ["greatbow", "fire_shortbow", "scimitar", "staff_sword"],
	},
	"sauron": {
		"id": "sauron",
		"name": "SAURON, THE DARK LORD",
		"subtitle": "Lord of the Rings • Barad-dûr, Mordor",
		"max_hp": 10200,
		"radius": 40.0,
		"speed": 178.0,
		"color": Color("#19141a"),
		"accent": Color("#ff491c"),
		"glow": Color("#ff6a1a"),
		"mithril": 42,
		"gold": 80,
		"quote": "“I SEE YOU... There is no life in the void. Only death!”",
		"unlock_heroes": ["galadriel"],
		"unlock_weapons": ["greatsword", "starlight", "hammer"],
		"unlock_one_ring": true,
	},
}

# ==============================================================================
# 4 BIOMES & ESCALATING WAVES
# ==============================================================================
const BIOMES: Array[Dictionary] = [
	{
		"id": "amon_hen",
		"act_number": 1,
		"name": "Mines of Moria -> Amon Hen",
		"short_name": "Moria & Amon Hen",
		"boss_id": "boromir",
		"music": "amon_hen",
		"floor_a": Color("#233228"),
		"floor_b": Color("#1b2720"),
		"wall_top": Color("#384d3f"),
		"wall_side": Color("#16221b"),
		"trim": Color("#6d9174"),
		"brazier": Color("#ffaa44"),
		"ambient": Color("#a9c4b4"),
		"room_names": ["Mines of Moria — Winding Deep Galleries", "Chamber of Mazarbul — Balin's Tomb", "Chasm of Khazad-dûm — Narrow Bridge"],
		"boss_room_name": "Amon Hen — Breaking of the Fellowship",
		"waves": [
			[["orc", "orc", "goblin_archer", "goblin_archer", "warg"], ["orc", "corrupted_man", "goblin_archer", "warg"]],
			[["corrupted_man", "orc", "goblin_archer", "warg", "moria_drummer", "orc"], ["corrupted_man", "uruk_hai", "warg", "goblin_archer", "orc"]],
			[["uruk_hai", "uruk_crossbow", "corrupted_man", "warg", "moria_drummer", "goblin_archer"], ["uruk_hai", "corrupted_man", "warg", "goblin_archer", "moria_drummer"]],
		],
	},
	{
		"id": "weathertop",
		"act_number": 2,
		"name": "Amon Sûl — Weathertop",
		"short_name": "Weathertop",
		"boss_id": "nazgul",
		"music": "weathertop",
		"floor_a": Color("#252e3c"),
		"floor_b": Color("#1d2532"),
		"wall_top": Color("#384459"),
		"wall_side": Color("#171e2b"),
		"trim": Color("#5b7296"),
		"brazier": Color("#ff9638"),
		"ambient": Color("#9db3d4"),
		"room_names": ["Amon Sûl — Ruined Watchtower Corridors", "Barrow-Downs — Deep Mist Catacombs", "Bree-Lands — Ambush Ravine"],
		"boss_room_name": "Summit of Amon Sûl — The Nine Arrive",
		"waves": [
			[["orc", "barrow_wight", "goblin_archer", "warg", "corrupted_man", "moria_drummer"], ["barrow_wight", "corrupted_man", "goblin_archer", "warg", "barrow_wight"]],
			[["corrupted_man", "warg", "goblin_archer", "barrow_wight", "barrow_wight", "moria_drummer"], ["barrow_wight", "warg", "goblin_archer", "moria_drummer", "barrow_wight"], ["barrow_wight", "warg", "goblin_archer", "moria_drummer"]],
			[["moria_drummer", "barrow_wight", "barrow_wight", "corrupted_man", "warg", "uruk_hai"], ["barrow_wight", "moria_drummer", "warg", "goblin_archer", "barrow_wight"], ["uruk_hai", "barrow_wight", "moria_drummer", "goblin_archer", "warg"]],
		],
	},
	{
		"id": "isengard",
		"act_number": 3,
		"name": "The Ring of Isengard",
		"short_name": "Isengard",
		"boss_id": "saruman",
		"music": "isengard",
		"floor_a": Color("#26252c"),
		"floor_b": Color("#1d1c22"),
		"wall_top": Color("#3f3c48"),
		"wall_side": Color("#17161d"),
		"trim": Color("#8b8396"),
		"brazier": Color("#ff7024"),
		"ambient": Color("#bfb2c2"),
		"room_names": ["Orthanc — Deep Smelting Tunnels", "Isengard — Uruk-hai Garrison Maze", "Isengard — Deep Sluice Corridors"],
		"boss_room_name": "Pinnacle of Orthanc — Saruman's Spire",
		"waves": [
			[["uruk_hai", "uruk_pikeman", "uruk_crossbow", "dunland_pyromancer", "crebain_swarm", "fire_runner"], ["dunland_pyromancer", "uruk_hai", "uruk_crossbow", "fire_runner", "uruk_pikeman"], ["uruk_hai", "dunland_pyromancer", "uruk_crossbow", "fire_runner", "crebain_swarm"]],
			[["uruk_hai", "dunland_pyromancer", "uruk_crossbow", "uruk_pikeman", "fire_runner", "crebain_swarm", "dunland_pyromancer"], ["dunland_pyromancer", "uruk_pikeman", "uruk_crossbow", "fire_runner", "uruk_hai"], ["uruk_hai", "uruk_pikeman", "dunland_pyromancer", "uruk_crossbow", "fire_runner"]],
			[["uruk_hai", "dunland_pyromancer", "dunland_pyromancer", "uruk_pikeman", "uruk_crossbow", "fire_runner", "crebain_swarm"], ["uruk_hai", "dunland_pyromancer", "uruk_pikeman", "uruk_crossbow", "fire_runner"], ["dunland_pyromancer", "uruk_hai", "uruk_hai", "uruk_crossbow", "fire_runner", "uruk_pikeman"]],
		],
	},
	{
		"id": "mordor",
		"act_number": 4,
		"name": "Mordor — Plateau of Gorgoroth",
		"short_name": "Mordor",
		"boss_id": "sauron",
		"music": "mordor",
		"floor_a": Color("#2a1a1c"),
		"floor_b": Color("#1e1214"),
		"wall_top": Color("#442428"),
		"wall_side": Color("#1c0d0f"),
		"trim": Color("#a3382a"),
		"brazier": Color("#ff3b14"),
		"ambient": Color("#cfa6a0"),
		"room_names": ["Gorgoroth — Obsidian Fortress Ramparts", "Barad-dûr — Volcanic Causeway", "Minas Morgul — Citadel Corridors"],
		"boss_room_name": "Mount Doom — The Dark Lord's Throne",
		"waves": [
			[["black_uruk", "haradrim_lancer", "haradrim_sorcerer", "haradrim_sorcerer", "morgul_stalker", "fire_runner", "dunland_pyromancer"], ["olog_hai", "morgul_stalker", "haradrim_sorcerer", "haradrim_lancer", "black_uruk"], ["haradrim_sorcerer", "morgul_stalker", "haradrim_lancer", "dunland_pyromancer", "black_uruk"]],
			[["olog_hai", "black_uruk", "haradrim_sorcerer", "haradrim_sorcerer", "haradrim_lancer", "morgul_stalker", "dunland_pyromancer"], ["olog_hai", "haradrim_sorcerer", "morgul_stalker", "haradrim_lancer", "black_uruk", "dunland_pyromancer"], ["haradrim_sorcerer", "dunland_pyromancer", "morgul_stalker", "haradrim_lancer", "black_uruk", "olog_hai"]],
			[["olog_hai", "black_uruk", "haradrim_sorcerer", "haradrim_sorcerer", "morgul_stalker", "haradrim_lancer", "dunland_pyromancer"], ["olog_hai", "morgul_stalker", "haradrim_lancer", "haradrim_sorcerer", "black_uruk", "fire_runner"], ["haradrim_sorcerer", "morgul_stalker", "haradrim_lancer", "dunland_pyromancer", "black_uruk"], ["olog_hai", "haradrim_sorcerer", "haradrim_sorcerer", "morgul_stalker", "dunland_pyromancer", "black_uruk"]],
		],
	},
]

# ==============================================================================
# 6 VALAR BOON GIVERS + SPECIAL EVOLUTIONS + WEAPON MOVESETS + BOON CATALOG
# ==============================================================================
const RARITIES: Array[Dictionary] = [
	{"id": "common", "name": "Common", "scale": 1.0, "color": Color("#cbd5e1"), "weight": 55.0},
	{"id": "rare", "name": "Rare", "scale": 1.18, "color": Color("#60a5fa"), "weight": 28.0},
	{"id": "epic", "name": "Epic", "scale": 1.36, "color": Color("#c084fc"), "weight": 13.0},
	{"id": "heroic", "name": "Heroic", "scale": 1.56, "color": Color("#fbbf24"), "weight": 4.0},
]

const BOON_GIVERS: Array[Dictionary] = [
	{"id": "varda", "name": "Varda, Queen of the Stars", "title": "Starlight & Critical Precision", "color": Color("#7dd3fc"), "icon": "*"},
	{"id": "aule", "name": "Aulë, Smith of the Valar", "title": "Forge-Fire, Armor Shred & Movesets", "color": Color("#fb923c"), "icon": "*"},
	{"id": "elrond", "name": "Lord Elrond of Rivendell", "title": "Wisdom, Healing & Wards", "color": Color("#4ade80"), "icon": "+"},
	{"id": "orome", "name": "Oromë, Great Huntsman", "title": "Swiftness, Tempo & Lightning", "color": Color("#fde047"), "icon": "!"},
	{"id": "ulmo", "name": "Ulmo, Lord of Waters", "title": "Frost, Tidal Surge & Shields", "color": Color("#38bdf8"), "icon": "*"},
	{"id": "treebeard", "name": "Treebeard, Eldest of Ents", "title": "Ancient Might, Vitality & Thorns", "color": Color("#a3e635"), "icon": "*"},
]

const SPECIAL_EVOLUTIONS: Array[Dictionary] = [
	{"id": "spec_twin_echo", "kind": "special_evolution", "special_key": "twin_echo", "min_act": 2, "giver": "varda", "name": "Twin Phantom Echo", "slot": "Special Evolution", "exclusive": "special_moveset", "max_rank": 1, "effects": [{"key": "special_dmg_mult", "val": 0.14, "label": "Special DMG", "unit": "%", "pct": true}], "desc": "Your Signature Special fires a delayed golden Phantom Echo 0.42s later (65% DMG) and gains +14% Special Damage!"},
	{"id": "spec_vortex_pull", "kind": "special_evolution", "special_key": "vortex_pull", "min_act": 1, "giver": "ulmo", "name": "Vortex Singularity", "slot": "Special Evolution", "exclusive": "special_moveset", "max_rank": 1, "effects": [{"key": "special_area_mult", "val": 0.24, "label": "Special Area", "unit": "%", "pct": true}], "desc": "Your Special conjures a swirling gravity vortex that yanks foes inward (260px) and expands Special Area by +24%!"},
	{"id": "spec_star_barrage", "kind": "special_evolution", "special_key": "star_barrage", "min_act": 1, "giver": "varda", "name": "Starlight Nova Barrage", "slot": "Special Evolution", "exclusive": "special_moveset", "max_rank": 1, "effects": [{"key": "special_cd_mult", "val": -0.15, "label": "Special Cooldown", "unit": "%", "pct": true}], "desc": "Executing your Special bursts 8 piercing starlight blades in a 360° ring and reduces Special Cooldown by 15%!"},
	{"id": "spec_cataclysm", "kind": "special_evolution", "special_key": "cataclysm", "min_act": 2, "giver": "aule", "name": "Cataclysmic Overcharge", "slot": "Special Evolution", "exclusive": "special_moveset", "max_rank": 1, "effects": [{"key": "special_dmg_mult", "val": 0.26, "label": "Special DMG", "unit": "%", "pct": true}, {"key": "special_area_mult", "val": 0.22, "label": "Special Area", "unit": "%", "pct": true}, {"key": "armor_shred", "val": 0.25, "label": "Armor Shred", "unit": "%", "pct": true}], "desc": "Overcharges your Special with +26% DMG, +22% Area/Beam Width, +25% Armor Shred & scorching fire!"},
	{"id": "spec_shadow_flash", "kind": "special_evolution", "special_key": "shadow_flash", "min_act": 1, "giver": "orome", "name": "Shadow-Step Flash", "slot": "Special Evolution", "exclusive": "special_moveset", "max_rank": 1, "effects": [{"key": "special_cd_mult", "val": -0.18, "label": "Special Cooldown", "unit": "%", "pct": true}], "desc": "Your Special blinks you swiftly forward invulnerably, leaving a shock-blast behind and reducing Cooldown by 18%!"},
]

const WEAPON_MOVESETS: Dictionary = {
	"swords": [
		{"id": "moveset_sword_lunge", "kind": "weapon_moveset", "moveset_key": "sword_lunge", "min_act": 0, "giver": "aule", "name": "Executioner's Lunge", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "armor_shred", "val": 0.28, "label": "Armor Shred", "unit": "%", "pct": true}, {"key": "crit_chance", "val": 0.06, "label": "Crit Chance", "unit": "%", "pct": true}], "desc": "Combo finishers & Charged Strikes cleave with +28% Armor Shred and +6% Critical Chance!"},
		{"id": "moveset_sword_whirlwind", "kind": "weapon_moveset", "moveset_key": "sword_whirlwind", "min_act": 1, "giver": "orome", "name": "360° Blade Tempest", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.12, "label": "Attack DMG", "unit": "%", "pct": true}], "desc": "Transforms primary sword swings into full 360° whirlwind slashes with +18% reach!"},
		{"id": "moveset_sword_waves", "kind": "weapon_moveset", "moveset_key": "sword_waves", "min_act": 2, "giver": "aule", "name": "Andúril Crescent Waves", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.08, "label": "Attack DMG", "unit": "%", "pct": true}], "desc": "Every sword swing launches a piercing energy crescent wave forward (60% Attack DMG)!"},
	],
	"bows": [
		{"id": "moveset_bow_rail", "kind": "weapon_moveset", "moveset_key": "bow_rail", "min_act": 1, "giver": "aule", "name": "Piercing Star-Rail", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.14, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "armor_shred", "val": 0.24, "label": "Armor Shred", "unit": "%", "pct": true}], "desc": "Arrows fly 30% faster, pierce up to 4 foes in a line, and deal +14% Attack DMG!"},
		{"id": "moveset_bow_twin", "kind": "weapon_moveset", "moveset_key": "bow_twin", "min_act": 1, "giver": "orome", "name": "Twin-String Rapid Fire", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_speed_mult", "val": 0.10, "label": "Attack Speed", "unit": "%", "pct": true}], "desc": "Fires twin arrows per draw (62% DMG each) with +10% Attack Speed!"},
		{"id": "moveset_bow_fan", "kind": "weapon_moveset", "moveset_key": "bow_fan", "min_act": 2, "giver": "varda", "name": "Galadhrim Split-Volley", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "crit_chance", "val": 0.05, "label": "Crit Chance", "unit": "%", "pct": true}], "desc": "Primary bow shots fire a wide 3-arrow fan spread (48% DMG each) with +5% Crit Chance!"},
	],
	"magic": [
		{"id": "moveset_magic_barrage", "kind": "weapon_moveset", "moveset_key": "magic_barrage", "min_act": 0, "giver": "orome", "name": "Istari Conduit Barrage", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "cast_dmg_mult", "val": 0.22, "label": "Cast DMG", "unit": "%", "pct": true}, {"key": "charge_speed_mult", "val": 0.20, "label": "Charge Speed", "unit": "%", "pct": true}], "desc": "Supercharges your spells with +22% Cast DMG and +20% faster Charge speed!"},
		{"id": "moveset_magic_nova", "kind": "weapon_moveset", "moveset_key": "magic_nova", "min_act": 1, "giver": "aule", "name": "Starfire Detonation", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.14, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "burn_dps", "val": 14, "label": "Burn DPS", "unit": "/s", "pct": false}], "desc": "Every primary spell bolt explodes on impact in an AoE fiery shockwave!"},
		{"id": "moveset_magic_tribolt", "kind": "weapon_moveset", "moveset_key": "magic_tribolt", "min_act": 2, "giver": "varda", "name": "Arcane Prism Tri-Bolt", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "crit_chance", "val": 0.05, "label": "Crit Chance", "unit": "%", "pct": true}], "desc": "Primary wand & staff casts unleash a 3-bolt homing arcane spread (48% DMG each)!"},
	],
	"heavy": [
		{"id": "moveset_heavy_vortex", "kind": "weapon_moveset", "moveset_key": "heavy_vortex", "min_act": 0, "giver": "treebeard", "name": "Titan Pull-Cleave", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.16, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "knockback_mult", "val": 0.22, "label": "Impact Force", "unit": "%", "pct": true}], "desc": "Heavy strikes gain wide reach and crush foes with +16% Attack DMG!"},
		{"id": "moveset_heavy_tremor", "kind": "weapon_moveset", "moveset_key": "heavy_tremor", "min_act": 1, "giver": "aule", "name": "Khazâd Seismic Tremor", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.14, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "armor_shred", "val": 0.25, "label": "Armor Shred", "unit": "%", "pct": true}], "desc": "Every heavy blow triggers a shockwave burst dealing +14% Attack DMG and +25% Armor Shred!"},
		{"id": "moveset_heavy_boomerang", "kind": "weapon_moveset", "moveset_key": "heavy_boomerang", "min_act": 1, "giver": "orome", "name": "Returning War-Throw", "slot": "Weapon Moveset", "exclusive": "weapon_moveset", "max_rank": 1, "effects": [{"key": "attack_dmg_mult", "val": 0.12, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "special_dmg_mult", "val": 0.14, "label": "Special DMG", "unit": "%", "pct": true}], "desc": "Every 2nd heavy swing hurls a spinning piercing boomerang axe that returns to you!"},
	],
}

const CORE_BOONS: Array[Dictionary] = [
	# Varda (Starlight / Crit / Special)
	{"id": "varda_starlight_edge", "giver": "varda", "name": "Starlight Precision", "slot": "Attack Skill", "max_rank": 3, "effects": [{"key": "crit_chance", "val": 0.09, "label": "Crit Chance", "unit": "%", "pct": true}, {"key": "crit_mult", "val": 0.24, "label": "Crit DMG", "unit": "%", "pct": true}], "desc": "Empowers all strikes with keen Elven critical precision."},
	{"id": "varda_earendil_radiance", "giver": "varda", "name": "Radiance of Eärendil", "slot": "Special Skill", "max_rank": 3, "effects": [{"key": "special_dmg_mult", "val": 0.24, "label": "Special DMG", "unit": "%", "pct": true}, {"key": "boss_dmg_mult", "val": 0.14, "label": "Boss DMG", "unit": "%", "pct": true}], "desc": "Significantly amplifies your Hero × Weapon Signature Special and Boss damage."},
	{"id": "varda_silmaril_cast", "giver": "varda", "name": "Silmaril Starburst", "slot": "Cast Skill", "max_rank": 3, "effects": [{"key": "cast_dmg_mult", "val": 0.28, "label": "Cast DMG", "unit": "%", "pct": true}, {"key": "cast_cd_mult", "val": -0.10, "label": "Cast Cooldown", "unit": "%", "pct": true}], "desc": "Supercharges your Cast ability with radiant starlight damage and quicker recharge."},
	# Aulë (Forge-Fire / Armor Shred / Charged)
	{"id": "aule_secret_flame", "giver": "aule", "name": "Infusion of Secret Fire", "slot": "Elemental Infusion", "exclusive": "element_infusion", "max_rank": 3, "effects": [{"key": "burn_dps", "val": 18, "label": "Burn DPS", "unit": "/s", "pct": false}, {"key": "attack_dmg_mult", "val": 0.14, "label": "Attack DMG", "unit": "%", "pct": true}], "desc": "Ignites every struck enemy in roaring Forge-Fire, searing them over time."},
	{"id": "aule_khazad_shred", "giver": "aule", "name": "Khazâd Armor-Breaker", "slot": "Attack Skill", "max_rank": 3, "effects": [{"key": "attack_dmg_mult", "val": 0.16, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "armor_shred", "val": 0.30, "label": "Armor Shred", "unit": "%", "pct": true}], "desc": "Shatters Orc, Uruk-hai, and Troll armor plates while boosting base Attack Damage."},
	{"id": "aule_anvil_charge", "giver": "aule", "name": "Anvil of the Valar", "slot": "Charged Strike", "max_rank": 3, "effects": [{"key": "charge_dmg_mult", "val": 0.30, "label": "Charged Strike DMG", "unit": "%", "pct": true}, {"key": "charge_speed_mult", "val": 0.22, "label": "Charge Speed", "unit": "%", "pct": true}], "desc": "Hold-Attack Charged Strikes charge faster and hit with devastating power."},
	# Elrond (Healing / Vitality / Ward)
	{"id": "elrond_athelas_renewal", "giver": "elrond", "name": "Athelas Renewal", "slot": "Vitality Skill", "max_rank": 3, "effects": [{"key": "room_heal", "val": 14, "label": "Heal Per Room", "unit": " HP", "pct": false}, {"key": "bonus_max_hp", "val": 24, "label": "Max HP", "unit": " HP", "pct": false}], "desc": "Expands Max HP immediately and mends your wounds at the end of every chamber."},
	{"id": "elrond_vilya_ward", "giver": "elrond", "name": "Sanctuary of Vilya", "slot": "Defense Skill", "max_rank": 3, "effects": [{"key": "room_shield", "val": 22, "label": "Chamber Shield", "unit": "", "pct": false}, {"key": "damage_reduction", "val": 0.08, "label": "Damage Reduction", "unit": "%", "pct": true}], "desc": "Wraps you in a regenerating Elven shield every chamber and lowers damage taken."},
	{"id": "elrond_council_wisdom", "giver": "elrond", "name": "Wisdom of Rivendell", "slot": "Special & Cast", "max_rank": 3, "effects": [{"key": "special_cd_mult", "val": -0.14, "label": "Special Cooldown", "unit": "%", "pct": true}, {"key": "cast_cd_mult", "val": -0.14, "label": "Cast Cooldown", "unit": "%", "pct": true}], "desc": "Dramatically accelerates both Special and Cast cooldowns for fluid combos."},
	# Oromë (Speed / Lightning / Dash)
	{"id": "orome_storm_infusion", "giver": "orome", "name": "Storm of Nahar", "slot": "Elemental Infusion", "exclusive": "element_infusion", "max_rank": 3, "effects": [{"key": "chain_lightning", "val": 20, "label": "Chain Lightning", "unit": " DMG", "pct": false}, {"key": "attack_speed_mult", "val": 0.14, "label": "Attack Speed", "unit": "%", "pct": true}], "desc": "Attacks crackle with golden-blue lightning arcing to nearby enemies."},
	{"id": "orome_huntsman_tempo", "giver": "orome", "name": "Huntsman's Tempo", "slot": "Tempo Skill", "max_rank": 3, "effects": [{"key": "attack_speed_mult", "val": 0.18, "label": "Attack Speed", "unit": "%", "pct": true}, {"key": "move_speed_mult", "val": 0.10, "label": "Move Speed", "unit": "%", "pct": true}], "desc": "Heightens your attack cadence and sprint agility across the battlefield."},
	{"id": "orome_blazing_dash", "giver": "orome", "name": "Comet Dash Aspect", "slot": "Dash Aspect", "exclusive": "dash_aspect", "max_rank": 3, "effects": [{"key": "dash_nova_dmg", "val": 32, "label": "Dash Nova DMG", "unit": "", "pct": false}, {"key": "dash_cd_mult", "val": -0.12, "label": "Dash Cooldown", "unit": "%", "pct": true}], "desc": "Every Dash erupts in a golden shockwave blasting nearby enemies!"},
	# Ulmo (Frost / Tidal Dash / Shield)
	{"id": "ulmo_frost_infusion", "giver": "ulmo", "name": "Frost of the Helcaraxë", "slot": "Elemental Infusion", "exclusive": "element_infusion", "max_rank": 3, "effects": [{"key": "chill_sec", "val": 2.4, "label": "Frost Slow", "unit": "s", "pct": false}, {"key": "attack_dmg_mult", "val": 0.14, "label": "Attack DMG", "unit": "%", "pct": true}], "desc": "Your attacks deeply chill enemies, slowing their movement and windups by 35%."},
	{"id": "ulmo_rushing_ford", "giver": "ulmo", "name": "Bruinen Flood Dash", "slot": "Dash Aspect", "exclusive": "dash_aspect", "max_rank": 3, "effects": [{"key": "dash_nova_dmg", "val": 26, "label": "Tidal Wave DMG", "unit": "", "pct": false}, {"key": "room_shield", "val": 16, "label": "Chamber Shield", "unit": "", "pct": false}], "desc": "Dashing unleashes a foaming tidal burst that pushes foes back and bolsters your Ward."},
	{"id": "ulmo_anduin_tide", "giver": "ulmo", "name": "Tide of the Anduin", "slot": "Special Skill", "max_rank": 3, "effects": [{"key": "special_dmg_mult", "val": 0.22, "label": "Special DMG", "unit": "%", "pct": true}, {"key": "special_area_mult", "val": 0.16, "label": "Special Area", "unit": "%", "pct": true}], "desc": "Expands the radius and surging force of your Hero × Weapon Signature Special."},
	# Treebeard (HP / Stance / Thorns / Lifesteal)
	{"id": "treebeard_ent_vitality", "giver": "treebeard", "name": "Draught of Fangorn", "slot": "Vitality Skill", "max_rank": 3, "effects": [{"key": "bonus_max_hp", "val": 34, "label": "Max HP", "unit": " HP", "pct": false}, {"key": "kill_heal", "val": 3, "label": "Heal Per Kill", "unit": " HP", "pct": false}], "desc": "Surges your vitality with towering Entish strength and restores HP on every slain foe."},
	{"id": "treebeard_bulwark_stance", "giver": "treebeard", "name": "Oak-Bark Bulwark Stance", "slot": "Combat Stance", "exclusive": "combat_stance", "max_rank": 3, "effects": [{"key": "damage_reduction", "val": 0.12, "label": "Damage Reduction", "unit": "%", "pct": true}, {"key": "thorns_dmg", "val": 34, "label": "Thorns Reflect", "unit": " DMG", "pct": false}], "desc": "Sturdy defensive stance reducing incoming damage and punishing attackers with splinters."},
	{"id": "treebeard_berserker_stance", "giver": "treebeard", "name": "Entmoot Wrath Stance", "slot": "Combat Stance", "exclusive": "combat_stance", "max_rank": 3, "effects": [{"key": "attack_dmg_mult", "val": 0.24, "label": "Attack DMG", "unit": "%", "pct": true}, {"key": "boss_dmg_mult", "val": 0.20, "label": "Boss DMG", "unit": "%", "pct": true}], "desc": "Ferocious offensive stance pouring devastating power into every melee & ranged hit."},
]

# ==============================================================================
# 8 EQUIPPABLE MIDDLE-EARTH CAST POWERS (Q) — FOUND IN ROOMS, MINI-BOSSES & BOONS
# ==============================================================================
const CAST_POWERS: Array[Dictionary] = [
	{
		"id": "troll_ally", "icon": "[T]", "name": "Mountain Troll Ally", "short_name": "Troll Ally",
		"epithet": "SUMMON • 5.0s ALLIED STONE-TROLL", "cd": 19.0, "duration": 5.0, "base_dmg": 68.0,
		"color": Color("#86efac"), "giver": "treebeard",
		"summary": "Summons a friendly Mountain Troll for 5.0s to smash enemies with seismic hammer blows.",
		"desc": "Calls an armored friendly Mountain Troll onto the battlefield for 5.0 seconds. It charges enemies and slams the floor for heavy AoE damage, shockwaves, and stun!"
	},
	{
		"id": "great_eagles", "icon": "[E]", "name": "Great Eagles of Manwë", "short_name": "Great Eagles",
		"epithet": "SUMMON • SWOOP OF GWAIHIR", "cd": 17.0, "duration": 4.2, "base_dmg": 46.0,
		"color": Color("#fde047"), "giver": "varda",
		"summary": "Summons 3 Great Eagles (like Gandalf calls) that dive-bomb foes for 4.2s & shield you.",
		"desc": "Three Great Eagles of the Misty Mountains swoop across the chamber for 4.2s, raking enemies with razor talons, knocking foes back, and granting +14 Shield!"
	},
	{
		"id": "wizard_blast", "icon": "[*]", "name": "White Council Arcane Blast", "short_name": "Wizard Blast", "min_act": 1,
		"epithet": "ARCANE • WRATH OF THE ISTARI", "cd": 16.5, "duration": 1.2, "base_dmg": 110.0,
		"color": Color("#7dd3fc"), "giver": "elrond",
		"summary": "Spectral wizard allies unleash a massive converging arcane detonation burning all nearby foes.",
		"desc": "Spectral forms of Gandalf & Radagast appear beside you and channel twin rays into a colossal 255px star-fire blast, shattering armor and igniting every foe caught inside!"
	},
	{
		"id": "ent_roots", "icon": "[F]", "name": "Awakening of Fangorn", "short_name": "Ent Roots",
		"epithet": "NATURE • MARCH OF THE ENTS", "cd": 17.5, "duration": 2.4, "base_dmg": 78.0,
		"color": Color("#4ade80"), "giver": "treebeard",
		"summary": "Massive Fangorn roots erupt beneath enemies, rooting them for 2.4s & healing you +12 HP.",
		"desc": "Ancient Entish roots burst from the stone beneath nearby foes, crushing them with Fangorn boulders, stunning them for 2.4 seconds, and restoring +12 HP!"
	},
	{
		"id": "rohirrim_charge", "icon": "[R]", "name": "Charge of the Rohirrim", "short_name": "Rohirrim",
		"epithet": "VANGUARD • EORLINGAS STAMPEDE", "cd": 16.0, "duration": 1.6, "base_dmg": 94.0,
		"color": Color("#fbbf24"), "giver": "orome",
		"summary": "5 golden spectral Riders of Rohan thunder straight across the room trampling every enemy.",
		"desc": "Sound the Horns of the Mark! A phalanx of 5 golden phantom Riders charges along your aim direction, trampling every foe in a wide lane with heavy knockback & flame!"
	},
	{
		"id": "oathbreakers", "icon": "[G]", "name": "Oathbreakers of Dunharrow", "short_name": "Dead Army", "min_act": 1,
		"epithet": "SUMMON • ARMY OF THE DEAD", "cd": 19.5, "duration": 4.5, "base_dmg": 34.0,
		"color": Color("#5eead4"), "giver": "ulmo",
		"summary": "Summons 4 spectral warriors for 4.5s that hunt enemies and siphon up to +18 HP back to you.",
		"desc": "Four ghostly warriors of Dunharrow answer the King's call for 4.5 seconds, pursuing enemies across the chamber and siphoning up to +18 HP back to you!"
	},
	{
		"id": "phial_starlight", "icon": "[P]", "name": "Phial of Galadriel", "short_name": "Phial Light", "min_act": 1,
		"epithet": "RELIC • LIGHT OF EÄRENDIL", "cd": 21.0, "duration": 1.0, "base_dmg": 84.0,
		"color": Color("#bae6fd"), "giver": "varda",
		"summary": "320px starlight nova erasing ALL enemy projectiles, chilling foes & restoring +14 HP/+22 Shield.",
		"desc": "Hold aloft the Star-Glass of Lórien! Vaporizes every enemy projectile in the room, chills and sears shadow foes across 320px, and grants +14 HP & +22 Shield!"
	},
	{
		"id": "horn_of_helm", "icon": "[H]", "name": "Horn of Helm Hammerhand", "short_name": "Horn of Helm",
		"epithet": "WAR-CRY • THUNDER OF THE DEEP", "cd": 16.0, "duration": 5.0, "base_dmg": 68.0,
		"color": Color("#fb923c"), "giver": "aule",
		"summary": "3 golden shockwaves stun nearby enemies for 2s & surge you with +35% Fury for 5 seconds.",
		"desc": "Blow the Great Horn of Helm's Deep! Unleashes triple expanding shockwaves (260px) that stun foes for 2.0s, shred armor, and grant +35% Attack Speed & Crit Fury for 5s!"
	},
]


static func get_cast_power(pid: String) -> Dictionary:
	for p in CAST_POWERS:
		if String(p["id"]) == pid:
			return p.duplicate(true)
	return CAST_POWERS[0].duplicate(true)


static func pick_random_cast_power(exclude_id: String = "", act_index: int = 3) -> Dictionary:
	var pool: Array[Dictionary] = []
	for p in CAST_POWERS:
		if String(p["id"]) != exclude_id and int(p.get("min_act", 0)) <= act_index:
			pool.append(p)
	if pool.is_empty():
		for p in CAST_POWERS:
			if int(p.get("min_act", 0)) <= act_index:
				pool.append(p)
	if pool.is_empty():
		pool = CAST_POWERS.duplicate()
	var chosen: Dictionary = pool[randi() % pool.size()].duplicate(true)
	chosen["rank"] = 1
	return chosen


# ==============================================================================
# 3 HOBBIT CAMPS & ACT-SCALED MERRY & PIPPIN SHIRE SHOP
# ==============================================================================
const HOBBIT_ENCOUNTERS: Array[Dictionary] = [
	{
		"id": "frodo", "name": "Frodo Baggins", "title": "Ring-bearer of the Shire", "color": Color("#88d4ff"),
		"quote": "“The road goes ever on, friend. Take what aid I can share before the dark grows deeper.”",
		"offers": [
			{"id": "phial_galadriel", "name": "Phial of Galadriel", "tag": "STARLIGHT RELIC", "desc": "Restore +45 HP and empower your Cast with +40% damage for the rest of the run."},
			{"id": "sting_warning", "name": "Sting's Blue Gleam", "tag": "ELVEN BLADE", "desc": "Gain +15% Critical Chance and +20% Attack Speed against servants of the Enemy."},
			{"id": "elven_cloak", "name": "Cloak of Lórien", "tag": "PROTECTION", "desc": "Gain +12% Damage Reduction and +25 Shield immediately."},
		],
	},
	{
		"id": "sam", "name": "Samwise Gamgee", "title": "Steadfast Companion", "color": Color("#93db70"),
		"quote": "“There's some good in this world, and it's worth fighting for! Here — eat up before the next fight.”",
		"offers": [
			{"id": "lembas_feast", "name": "Lembas Bread & Coney Stew", "tag": "RESTORATION", "desc": "Restore 75% of your Max HP and permanently gain +25 Max HP."},
			{"id": "sam_loyalty", "name": "Sam's Unyielding Heart", "tag": "SECOND WIND", "desc": "Gain +1 Death Defiance (revive from a fatal blow) and restore +30 HP."},
			{"id": "shire_salt", "name": "Box of Shire Earth & Salt", "tag": "BLESSING", "desc": "Gain +20% Attack & Special Damage and +25 Silver Pennies."},
		],
	},
	{
		"id": "bilbo", "name": "Bilbo Baggins", "title": "Burglar of Erebor", "color": Color("#f2c15a"),
		"quote": "“I'm quite ready for another adventure — or at least to lend you a few treasures from Bag End!”",
		"offers": [
			{"id": "mithril_shirt", "name": "Mithril Mail Coat", "tag": "DWARVEN TREASURE", "desc": "Gain +30 regenerating Chamber Shield, +45 immediate Shield, and +10% Armor."},
			{"id": "erebor_purse", "name": "Smaug's Hoard Pouch", "tag": "TREASURE", "desc": "Gain +65 Silver Pennies and +16 Mithril Shards for the Mirror of Galadriel."},
			{"id": "old_toby", "name": "Finest Old Toby Pipe-Weed", "tag": "SWIFTNESS", "desc": "Restore +40 HP, +18% Move Speed, and -18% Dash Cooldown."},
		],
	},
]

const SHOP_ACT_PRICE_MULTS: Array[float] = [1.0, 1.55, 2.25, 3.15]

const SHIRE_SHOP_ITEMS: Array[Dictionary] = [
	{"id": "shop_lembas", "name": "Lembas Waybread", "tag": "HEALING", "cost": 75, "desc": "Immediately restore +50 HP (cannot exceed Max HP)."},
	{"id": "shop_pipeweed", "name": "Longbottom Leaf", "tag": "SPEED & WARD", "cost": 110, "desc": "Gain +12% Attack Speed, +10% Move Speed, and +25 immediate Shield."},
	{"id": "shop_mithril", "name": "Mithril Satchel", "tag": "META CURRENCY", "cost": 125, "desc": "Gain +10 Mithril Shards to permanently empower your Hero at Rivendell."},
	{"id": "shop_miruvor", "name": "Draught of Miruvor", "tag": "HP & POWER", "cost": 135, "desc": "Permanently gain +20 Max HP (+20 HP now) and +12% Attack & Special Damage."},
	{"id": "shop_barrow_whetstone", "name": "Westernesse Whetstone", "tag": "CRIT & BOSS", "cost": 155, "desc": "Gain +10% Critical Hit Chance and +20% Bonus Damage against Bosses & Mini-Bosses."},
]


static func get_shop_item_cost(item: Dictionary, act_index: int) -> int:
	var idx := clampi(act_index, 0, SHOP_ACT_PRICE_MULTS.size() - 1)
	var raw: float = float(item.get("cost", 80)) * SHOP_ACT_PRICE_MULTS[idx]
	return maxi(25, int(round(raw / 5.0)) * 5)


static func pick_miniboss_for_act(act_index: int) -> Dictionary:
	var pool: Array[Dictionary] = []
	for mb in MINIBOSS_TYPES.values():
		var acts: Array = mb.get("acts", [])
		if act_index in acts:
			pool.append(mb)
	if pool.is_empty():
		return MINIBOSS_TYPES["miniboss_cave_troll"]
	return pool[randi() % pool.size()]


static func create_base_run_mods(hero_id: String, mirror_totals: Dictionary, star_arrows_rank: int = 0) -> Dictionary:
	var mods: Dictionary = {
		"attack_dmg_mult": 1.0,
		"attack_speed_mult": 1.0,
		"special_dmg_mult": 1.0,
		"special_cd_mult": 1.0,
		"special_area_mult": 1.0,
		"cast_dmg_mult": 1.0,
		"cast_cd_mult": 1.0,
		"move_speed_mult": 1.0,
		"dash_cd_mult": 1.0,
		"dash_nova_dmg": 0.0,
		"charge_speed_mult": 1.0,
		"charge_dmg_mult": 1.0,
		"crit_chance": 0.0,
		"crit_mult": 1.75,
		"armor_shred": 0.0,
		"boss_dmg_mult": 1.0,
		"damage_reduction": 0.0,
		"room_shield": 0,
		"room_heal": 0,
		"kill_heal": 0,
		"burn_dps": 0.0,
		"chill_sec": 0.0,
		"chill_duration": 0.0,
		"chain_lightning": 0.0,
		"chain_lightning_dmg": 0.0,
		"thorns_dmg": 0.0,
		"knockback_mult": 1.0,
		"dash_strike_bonus": 0.0,
		"extra_proj": 0,
		"bonus_projectiles": 0,
		"super_arrow_charges": 0,
		"super_arrow_dmg_mult": 1.0,
		"super_bolt_radius": 0.0,
		"super_bolt_dmg_mult": 1.0,
		"magic_arrow_dmg": 0.0,
		"rarity_bonus": 0.0,
		"weapon_moveset": "",
		"special_moveset": "",
		"bonus_max_hp": 0,
		"extra_lives": 0,
		"start_gold": 15,
	}

	# Apply Mirror of Galadriel Permanent Skills for this Hero!
	var totals: Dictionary = mirror_totals
	mods["bonus_max_hp"] = int(totals.get("bonus_hp", 0))
	mods["extra_lives"] = int(totals.get("extra_lives", 0))
	mods["start_gold"] = int(totals.get("start_gold", 15))
	var summary: Dictionary = totals.get("summary", {})
	for lbl in summary.keys():
		var val: float = float(summary[lbl]["val"])
		match String(lbl):
			"Heal Per Room":
				mods["room_heal"] = int(mods["room_heal"]) + int(val)
			"Heal Per Kill":
				mods["kill_heal"] = int(mods["kill_heal"]) + int(val)
			"Move Speed":
				mods["move_speed_mult"] = float(mods["move_speed_mult"]) + val / 100.0
			"Attack & Special DMG":
				mods["attack_dmg_mult"] = float(mods["attack_dmg_mult"]) + val / 100.0
				mods["special_dmg_mult"] = float(mods["special_dmg_mult"]) + val / 100.0
			"Attack & Cast DMG":
				mods["attack_dmg_mult"] = float(mods["attack_dmg_mult"]) + val / 100.0
				mods["cast_dmg_mult"] = float(mods["cast_dmg_mult"]) + val / 100.0
			"Special & Cast DMG":
				mods["special_dmg_mult"] = float(mods["special_dmg_mult"]) + val / 100.0
				mods["cast_dmg_mult"] = float(mods["cast_dmg_mult"]) + val / 100.0
			"Attack Damage":
				mods["attack_dmg_mult"] = float(mods["attack_dmg_mult"]) + val / 100.0
			"Special Damage":
				mods["special_dmg_mult"] = float(mods["special_dmg_mult"]) + val / 100.0
			"Boss Damage":
				mods["boss_dmg_mult"] = float(mods["boss_dmg_mult"]) + val / 100.0
			"Charge Fill Speed":
				mods["charge_speed_mult"] = float(mods["charge_speed_mult"]) + val / 100.0
			"Charged Strike DMG":
				mods["charge_dmg_mult"] = float(mods["charge_dmg_mult"]) + val / 100.0
			"Shield Each Room":
				mods["room_shield"] = int(mods["room_shield"]) + int(val)
			"Damage Taken Reduced":
				mods["damage_reduction"] = minf(0.58, float(mods["damage_reduction"]) + val / 100.0)
			"Critical Chance":
				mods["crit_chance"] = float(mods["crit_chance"]) + val / 100.0
			"Critical Damage":
				mods["crit_mult"] = float(mods["crit_mult"]) + val / 100.0
			"Attack Speed":
				mods["attack_speed_mult"] = float(mods["attack_speed_mult"]) + val / 100.0
			"Area Attack Radius":
				mods["special_area_mult"] = float(mods["special_area_mult"]) + val / 100.0
			"Dash-Strike DMG":
				mods["dash_strike_bonus"] = float(mods["dash_strike_bonus"]) + val / 100.0
			"Enemy Pushback":
				mods["knockback_mult"] = float(mods["knockback_mult"]) + val / 100.0
			"Special Recharge Speed":
				mods["special_cd_mult"] = maxf(0.50, float(mods["special_cd_mult"]) * (1.0 - val / 100.0))
			"Cast Power DMG":
				mods["cast_dmg_mult"] = float(mods["cast_dmg_mult"]) + val / 100.0
			"Extra Arrows & Bolts":
				mods["extra_proj"] = int(mods["extra_proj"]) + int(val)
				mods["bonus_projectiles"] = int(mods["bonus_projectiles"]) + int(val)
			"Super Arrow Charges":
				mods["super_arrow_charges"] = int(mods["super_arrow_charges"]) + int(val)
			"Super Arrow DMG":
				mods["super_arrow_dmg_mult"] = float(mods["super_arrow_dmg_mult"]) + val / 100.0
			"Super Bolt Blast":
				mods["super_bolt_radius"] = float(mods["super_bolt_radius"]) + val
			"Super Bolt DMG":
				mods["super_bolt_dmg_mult"] = float(mods["super_bolt_dmg_mult"]) + val / 100.0
			"Magic Arrow Lightning":
				mods["magic_arrow_dmg"] = float(mods["magic_arrow_dmg"]) + val
				mods["chain_lightning"] = float(mods["chain_lightning"]) + val
				mods["chain_lightning_dmg"] = float(mods["chain_lightning_dmg"]) + val
			"Rare Boon Luck":
				mods["rarity_bonus"] = float(mods["rarity_bonus"]) + val / 100.0
			"Armor Shred":
				mods["armor_shred"] = float(mods["armor_shred"]) + val / 100.0
			"Fire Burn DPS":
				mods["burn_dps"] = float(mods["burn_dps"]) + val
			"Frost Slow Duration":
				mods["chill_sec"] = float(mods["chill_sec"]) + val
				mods["chill_duration"] = float(mods["chill_duration"]) + val
			"Chain Lightning DMG":
				mods["chain_lightning"] = float(mods["chain_lightning"]) + val
			"Thorns Reflect DMG":
				mods["thorns_dmg"] = float(mods["thorns_dmg"]) + val
			"Dash Explosion DMG", "Dash Starlight Nova", "Spectral Dash Nova":
				mods["dash_nova_dmg"] = float(mods["dash_nova_dmg"]) + val
			"Dash Recharge Speed":
				mods["dash_cd_mult"] = maxf(0.5, float(mods["dash_cd_mult"]) * (1.0 - val / 100.0))
			"Cast Recharge Speed":
				mods["cast_cd_mult"] = maxf(0.5, float(mods["cast_cd_mult"]) * (1.0 - val / 100.0))
			"Dash & Cast Recharge":
				mods["dash_cd_mult"] = maxf(0.5, float(mods["dash_cd_mult"]) * (1.0 - val / 100.0))
				mods["cast_cd_mult"] = maxf(0.5, float(mods["cast_cd_mult"]) * (1.0 - val / 100.0))

	# Legacy Legolas Rank 3 Star Arrows milestone (+1 projectile)
	if hero_id == "legolas" and star_arrows_rank >= 3:
		mods["extra_proj"] = int(mods["extra_proj"]) + 1
		mods["bonus_projectiles"] = int(mods["bonus_projectiles"]) + 1

	return mods


static func roll_rarity(rarity_bonus: float = 0.0, act_index: int = 0) -> Dictionary:
	var epic_base: float = 5.0 if act_index == 0 else (11.0 if act_index == 1 else 15.0)
	var heroic_base: float = 0.0 if act_index == 0 else (2.0 if act_index == 1 else (4.5 if act_index == 2 else 7.5))
	var weights: Array[float] = [
		64.0 if act_index == 0 else 52.0,
		28.0 * (1.0 + rarity_bonus * 0.45),
		epic_base * (1.0 + rarity_bonus * 0.70),
		heroic_base * (1.0 + rarity_bonus * 1.10),
	]
	var total := 0.0
	for w in weights:
		total += w
	var roll := randf() * total
	var acc := 0.0
	for i in range(RARITIES.size()):
		acc += weights[i]
		if roll <= acc:
			return RARITIES[i]
	return RARITIES[0]


const WEAPON_MOD_KEYS: Array[String] = [
	"attack_dmg_mult", "attack_speed_mult", "charge_dmg_mult", "charge_speed_mult",
	"armor_shred", "crit_chance", "crit_mult", "burn_dps", "chill_sec",
	"chain_lightning", "extra_proj", "boss_dmg_mult",
]


static func is_boon_weapon_related(boon: Dictionary) -> bool:
	if String(boon.get("kind", "")) == "weapon_moveset":
		return true
	for eff in boon.get("effects", []):
		if String(eff.get("key", "")) in WEAPON_MOD_KEYS:
			return true
	return false


static func is_hobbit_offer_allowed(offer_id: String, upgrade_mode: String) -> bool:
	if upgrade_mode == "mythic_hero":
		return offer_id in ["phial_galadriel", "lembas_feast", "erebor_purse"]
	if upgrade_mode == "unique_weapon":
		return not (offer_id in ["sting_warning", "shire_salt"])
	return true


static func is_shop_item_allowed(item_id: String, upgrade_mode: String) -> bool:
	if upgrade_mode == "mythic_hero":
		return item_id in ["shop_lembas", "shop_mithril"]
	if upgrade_mode == "unique_weapon":
		return item_id in ["shop_lembas", "shop_mithril"]
	return true


static func generate_boon_draft(weapon_group: String, active_boons: Array[Dictionary], rarity_bonus: float, force_giver_id: String = "", equipped_power: Dictionary = {}, act_index: int = 0, upgrade_mode: String = "normal") -> Dictionary:
	var giver: Dictionary = BOON_GIVERS[randi() % BOON_GIVERS.size()]
	if not force_giver_id.is_empty():
		for g in BOON_GIVERS:
			if String(g["id"]) == force_giver_id:
				giver = g
				break

	var owned_ranks: Dictionary = {}
	var active_exclusives: Dictionary = {}
	for ab in active_boons:
		var bid := String(ab["id"])
		owned_ranks[bid] = int(ab.get("rank", 1))
		var ex := String(ab.get("exclusive", ""))
		if not ex.is_empty():
			active_exclusives[ex] = String(ab["name"])

	var picked: Array[Dictionary] = []
	var picked_ids: Dictionary = {}

	# MYTHIC HERO MODE: Can ONLY upgrade Cast Powers [Q] & Cast-specific boons during runs!
	if upgrade_mode == "mythic_hero":
		# 1) Offer upgrade to currently equipped Cast Power (if below Lv.3) or a new Middle-earth Cast Power
		var cast_used_ids: Dictionary = {}
		if not equipped_power.is_empty() and int(equipped_power.get("rank", 1)) < 3:
			var cur_pdef: Dictionary = get_cast_power(String(equipped_power.get("id", "")))
			var cur_pr: int = int(equipped_power.get("rank", 1))
			cast_used_ids[String(cur_pdef["id"])] = true
			picked.append({
				"id": "cast_power_" + String(cur_pdef["id"]), "kind": "cast_power", "cast_power_id": String(cur_pdef["id"]),
				"giver": String(cur_pdef.get("giver", giver["id"])), "name": String(cur_pdef["name"]),
				"slot": "Middle-earth Cast Power (Q)", "exclusive": "cast_power", "max_rank": 3, "effects": [],
				"desc": String(cur_pdef["desc"]), "power_def": cur_pdef, "power_cur_rank": cur_pr, "power_next_rank": cur_pr + 1, "power_replaces": "",
			})
			picked_ids["cast_power_" + String(cur_pdef["id"])] = true
		# 2) Offer a Cast-only Valar Boon (Cast DMG / Cast Cooldown) if not maxed
		for cb_id in ["varda_silmaril_cast", "elrond_council_wisdom"]:
			if picked.size() >= 3:
				break
			for b in CORE_BOONS:
				if String(b["id"]) == cb_id and int(owned_ranks.get(cb_id, 0)) < int(b.get("max_rank", 3)):
					picked.append(b)
					picked_ids[cb_id] = true
					break
		# 3) Fill remaining slots up to 3 with distinct Middle-earth Cast Powers!
		var p_candidates: Array[Dictionary] = CAST_POWERS.duplicate()
		p_candidates.shuffle()
		for pc in p_candidates:
			if picked.size() >= 3:
				break
			var pcid := String(pc["id"])
			if cast_used_ids.has(pcid) or pcid == String(equipped_power.get("id", "")):
				continue
			cast_used_ids[pcid] = true
			var pc_copy := pc.duplicate(true)
			pc_copy["rank"] = 1
			picked.append({
				"id": "cast_power_" + pcid, "kind": "cast_power", "cast_power_id": pcid,
				"giver": String(pc.get("giver", giver["id"])), "name": String(pc["name"]),
				"slot": "Middle-earth Cast Power (Q)", "exclusive": "cast_power", "max_rank": 3, "effects": [],
				"desc": String(pc["desc"]), "power_def": pc_copy, "power_cur_rank": 0, "power_next_rank": 1,
				"power_replaces": String(equipped_power.get("name", "")) if not equipped_power.is_empty() else "",
			})
	else:
		var pool: Array[Dictionary] = []
		for b in CORE_BOONS:
			if upgrade_mode == "unique_weapon" and is_boon_weapon_related(b):
				continue
			var cur_r: int = int(owned_ranks.get(String(b["id"]), 0))
			if cur_r < int(b.get("max_rank", 3)):
				pool.append(b)

		# Mix in Act-appropriate Weapon Movesets (NEVER for unique weapons!) & Special Evolutions!
		if upgrade_mode != "unique_weapon":
			var grp_movesets: Array = WEAPON_MOVESETS.get(weapon_group, WEAPON_MOVESETS["swords"])
			for m in grp_movesets:
				if int(owned_ranks.get(String(m["id"]), 0)) == 0 and int(m.get("min_act", 0)) <= act_index:
					pool.append(m)
		for sp in SPECIAL_EVOLUTIONS:
			if upgrade_mode == "unique_weapon" and String(sp["id"]) == "spec_cataclysm":
				continue
			if int(owned_ranks.get(String(sp["id"]), 0)) == 0 and int(sp.get("min_act", 1)) <= act_index:
				pool.append(sp)

		pool.shuffle()

		# 1) Try to pick at least 1 giver-aligned boon
		for item in pool:
			if String(item.get("giver", "")) == String(giver["id"]) and not picked_ids.has(String(item["id"])):
				picked.append(item)
				picked_ids[String(item["id"])] = true
				break

		# 2) Progressive chance to include a Special Evolution or Weapon Moveset (higher in Acts II-IV!)
		var evo_chance: float = 0.35 if act_index == 0 else (0.62 if act_index == 1 else 0.78)
		if picked.size() < 3 and randf() < evo_chance:
			for item in pool:
				var k := String(item.get("kind", ""))
				if (k == "special_evolution" or k == "weapon_moveset") and not picked_ids.has(String(item["id"])):
					picked.append(item)
					picked_ids[String(item["id"])] = true
					break

		# 2b) Chance to offer an Act-appropriate Middle-earth Cast Power Scroll (new power or upgrade!)
		if picked.size() < 3 and randf() < (0.30 if act_index == 0 else 0.42):
			var offer_upgrade: bool = (not equipped_power.is_empty()) and int(equipped_power.get("rank", 1)) < 3 and randf() < 0.45
			var p_def: Dictionary = get_cast_power(String(equipped_power.get("id", ""))) if offer_upgrade else pick_random_cast_power(String(equipped_power.get("id", "")), act_index)
			var cur_pr: int = int(equipped_power.get("rank", 1)) if offer_upgrade else 0
			var next_pr: int = cur_pr + 1
			var p_boon: Dictionary = {
				"id": "cast_power_" + String(p_def["id"]),
				"kind": "cast_power",
				"cast_power_id": String(p_def["id"]),
				"giver": String(p_def.get("giver", giver["id"])),
				"name": String(p_def["name"]),
				"slot": "Middle-earth Cast Power (Q)",
				"exclusive": "cast_power",
				"max_rank": 3,
				"effects": [],
				"desc": String(p_def["desc"]),
				"power_def": p_def,
				"power_cur_rank": cur_pr,
				"power_next_rank": next_pr,
				"power_replaces": String(equipped_power.get("name", "")) if (not offer_upgrade and not equipped_power.is_empty()) else "",
			}
			picked.append(p_boon)
			picked_ids[String(p_boon["id"])] = true

		# 3) Fill remaining slots up to 3
		for item in pool:
			if picked.size() >= 3:
				break
			if not picked_ids.has(String(item["id"])):
				picked.append(item)
				picked_ids[String(item["id"])] = true

	var choices: Array[Dictionary] = []
	for raw in picked:
		var rarity: Dictionary = roll_rarity(rarity_bonus, act_index)
		if String(raw.get("kind", "")) == "special_evolution":
			rarity = RARITIES[2] if act_index >= 2 else RARITIES[1]
		elif String(raw.get("kind", "")) == "weapon_moveset":
			rarity = RARITIES[2] if act_index >= 2 else RARITIES[1]
		var cur_r: int = int(owned_ranks.get(String(raw["id"]), 0))
		var next_r: int = cur_r + 1
		var ex_group: String = String(raw.get("exclusive", ""))
		var replaces_name: String = ""
		if String(raw.get("kind", "")) == "cast_power":
			rarity = RARITIES[2] if int(raw.get("power_cur_rank", 0)) == 0 else RARITIES[3]
			cur_r = int(raw.get("power_cur_rank", 0))
			next_r = int(raw.get("power_next_rank", 1))
			replaces_name = String(raw.get("power_replaces", ""))
		elif not ex_group.is_empty() and active_exclusives.has(ex_group) and cur_r == 0:
			replaces_name = String(active_exclusives[ex_group])
		var scale: float = float(rarity["scale"])
		var rows: Array[Dictionary] = []
		if String(raw.get("kind", "")) == "cast_power":
			var pdef: Dictionary = raw.get("power_def", {})
			var base_d: float = float(pdef.get("base_dmg", 80.0))
			var curr_d: int = int(round(base_d * (1.0 + float(cur_r - 1) * 0.28))) if cur_r > 0 else 0
			var next_d: int = int(round(base_d * (1.0 + float(next_r - 1) * 0.28)))
			rows.append({"label": "Power Potency", "curr": ("%d DMG" % curr_d) if cur_r > 0 else "None", "next": "%d DMG" % next_d, "delta": "+28% Rank" if cur_r > 0 else "Lv.1 Power"})
			rows.append({"label": "Cooldown (Q)", "curr": "%.1fs" % float(pdef.get("cd", 12.0)), "next": "%.1fs" % float(pdef.get("cd", 12.0)), "delta": String(pdef.get("epithet", ""))})
		for eff in raw.get("effects", []):
			var base_v: float = float(eff["val"]) * scale
			var is_pct: bool = bool(eff.get("pct", false))
			var unit: String = String(eff.get("unit", ""))
			var curr_v: float = base_v * float(cur_r)
			var next_v: float = base_v * float(next_r)
			var sign_str := "+" if base_v >= 0.0 else ""
			var curr_str := "None"
			var next_str := ""
			var delta_str := ""
			if is_pct:
				if cur_r > 0:
					curr_str = "%s%d%%" % [sign_str, int(round(curr_v * 100.0))]
				next_str = "%s%d%%" % [sign_str, int(round(next_v * 100.0))]
				delta_str = "%s%d%%" % [sign_str, int(round(base_v * 100.0))]
			else:
				if cur_r > 0:
					curr_str = "%s%s%s" % [sign_str, _fmt_num(curr_v), unit]
				next_str = "%s%s%s" % [sign_str, _fmt_num(next_v), unit]
				delta_str = "%s%s%s" % [sign_str, _fmt_num(base_v), unit]
			rows.append({
				"label": String(eff["label"]),
				"curr": curr_str,
				"next": next_str,
				"delta": delta_str,
			})
		var c: Dictionary = raw.duplicate(true)
		c["rarity"] = rarity
		c["current_rank"] = cur_r
		c["next_rank"] = next_r
		c["is_upgrade"] = cur_r > 0
		c["replaces"] = replaces_name
		c["stat_rows"] = rows
		choices.append(c)

	return {"giver": giver, "choices": choices}


static func _fmt_num(v: float) -> String:
	if absf(v - round(v)) < 0.05:
		return str(int(round(v)))
	return "%.1f" % v


static func apply_boon_choice(choice: Dictionary, hero: Node, active_boons: Array[Dictionary]) -> void:
	var bid := String(choice["id"])
	var ex_group := String(choice.get("exclusive", ""))
	var rarity: Dictionary = choice.get("rarity", RARITIES[0])
	var scale: float = float(rarity.get("scale", 1.0))

	# Remove replaced exclusive boon record if any
	if not ex_group.is_empty():
		for i in range(active_boons.size() - 1, -1, -1):
			if String(active_boons[i].get("exclusive", "")) == ex_group and String(active_boons[i]["id"]) != bid:
				active_boons.remove_at(i)

	# Update or append active boon record
	var found := false
	for ab in active_boons:
		if String(ab["id"]) == bid:
			ab["rank"] = int(ab.get("rank", 1)) + 1
			ab["rarity"] = rarity
			ab["stat_rows"] = choice.get("stat_rows", [])
			found = true
			break
	if not found:
		active_boons.append({
			"id": bid,
			"name": String(choice["name"]),
			"slot": String(choice.get("slot", "Valar Boon")),
			"exclusive": ex_group,
			"kind": String(choice.get("kind", "boon")),
			"rank": 1,
			"max_rank": int(choice.get("max_rank", 3)),
			"rarity": rarity,
			"desc": String(choice.get("desc", "")),
			"stat_rows": choice.get("stat_rows", []),
		})

	# Apply stat deltas directly to hero.mods
	var mods: Dictionary = hero.mods
	if choice.has("special_key"):
		mods["special_moveset"] = String(choice["special_key"])
	if choice.has("moveset_key"):
		mods["weapon_moveset"] = String(choice["moveset_key"])

	for eff in choice.get("effects", []):
		var k := String(eff["key"])
		var v: float = float(eff["val"]) * scale
		match k:
			"bonus_max_hp":
				var add_hp := float(int(round(v)))
				hero.max_hp += add_hp
				hero.hp = minf(hero.max_hp, hero.hp + add_hp)
			"room_shield":
				var add_sh := int(round(v))
				mods["room_shield"] = int(mods.get("room_shield", 0)) + add_sh
				hero.shield += float(add_sh)
			"room_heal", "kill_heal", "extra_proj":
				mods[k] = int(mods.get(k, 0)) + int(round(v))
			"special_cd_mult", "cast_cd_mult", "dash_cd_mult":
				mods[k] = maxf(0.45, float(mods.get(k, 1.0)) * (1.0 + v))
			"damage_reduction":
				mods["damage_reduction"] = minf(0.45, float(mods.get("damage_reduction", 0.0)) + v)
			_:
				mods[k] = float(mods.get(k, 0.0)) + v
