extends Node
## Central Data Registry for Shadows of Middle-earth (Godot 4.7 Edition).
## Holds all 7 Heroes, 14 Weapons, 28 Hero x Weapon Specials + 14 Synergies (98 combinations),
## 56 Mirror of Galadriel Permanent Skills with exact Current -> Next breakdowns,
## 4 Bosses, 5 Mini-Bosses, 17 Enemies, and 5 Mid-Run Special Evolutions.

const HEROES: Array[Dictionary] = [
	{
		"id": "aragorn", "name": "Aragorn", "title": "Ranger of the North • Heir of Isildur",
		"unlocked_by_default": true, "unlock_hint": "Available from the beginning",
		"default_weapon_id": "sword",
		"signature_weapons": ["sword", "greatsword", "scimitar"],
		"good_weapons": ["bow", "fire_shortbow", "shield_sword", "twin_daggers", "spear"],
		"passive_name": "Blood of Númenor",
		"passive_desc": "Balanced ranger agility, +8% Armor, and supreme mastery of all swords.",
		"lore": "Chieftain of the Dúnedain and rightful King of Gondor. Master of Andúril, Rohirrim sabres, and ranger blades.",
		"max_hp": 115, "move_speed": 310.0, "dash_dist": 185.0, "dash_cd": 0.58, "armor": 0.08, "crit_chance": 0.04,
		"color": Color("#ffd27d"), "accent": Color("#4ade80"),
		"sprite": "res://assets/sprites/heroes/aragorn.png", "normal": "res://assets/sprites/heroes/aragorn_n.png",
	},
	{
		"id": "legolas", "name": "Legolas", "title": "Prince of Mirkwood",
		"unlocked_by_default": true, "unlock_hint": "Available from the beginning",
		"default_weapon_id": "bow",
		"signature_weapons": ["bow", "greatbow", "fire_shortbow", "twin_daggers"],
		"good_weapons": ["sword", "spear", "starlight"],
		"passive_name": "Elven Grace",
		"passive_desc": "Highest movement speed, rapid dash recovery, and +10% Crit Chance.",
		"lore": "Keen-eyed Elven prince of the Woodland Realm. Unmatched with every bow and blindingly fast with twin white knives.",
		"max_hp": 92, "move_speed": 350.0, "dash_dist": 210.0, "dash_cd": 0.48, "armor": 0.0, "crit_chance": 0.10,
		"color": Color("#9bf5b2"), "accent": Color("#fde047"),
		"sprite": "res://assets/sprites/heroes/legolas.png", "normal": "res://assets/sprites/heroes/legolas_n.png",
	},
	{
		"id": "gimli", "name": "Gimli", "title": "Son of Glóin • Lord of the Glittering Caves",
		"unlocked_by_default": true, "unlock_hint": "Available from the beginning",
		"default_weapon_id": "sword",
		"signature_weapons": ["axe", "hammer"],
		"good_weapons": ["sword", "shield_sword", "greatsword"],
		"passive_name": "Dwarven Endurance",
		"passive_desc": "High Max HP (148) and sturdy +18% Armor against all strikes.",
		"lore": "Stout-hearted Dwarf warrior of Erebor. Heavily armored and relentless with Battle-Axes and Forge War-Hammers.",
		"max_hp": 148, "move_speed": 280.0, "dash_dist": 165.0, "dash_cd": 0.68, "armor": 0.18, "crit_chance": 0.03,
		"color": Color("#ff9654"), "accent": Color("#dca147"),
		"sprite": "res://assets/sprites/heroes/gimli.png", "normal": "res://assets/sprites/heroes/gimli_n.png",
	},
	{
		"id": "gandalf", "name": "Gandalf", "title": "Mithrandir • Wielder of the Secret Fire",
		"unlocked_by_default": false, "unlock_hint": "Defeat Saruman in Isengard to unlock",
		"default_weapon_id": "staff_sword",
		"signature_weapons": ["wand", "staff_sword"],
		"good_weapons": ["sword", "starlight", "greatsword"],
		"passive_name": "Ring of Fire (Narya)",
		"passive_desc": "All Casts recharge 15% faster and magical arms deal heightened damage.",
		"lore": "Maiar wizard of the Istari bearing Narya, Ring of Fire. Channels arcane mastery through Wands, Staves, and Glamdring.",
		"max_hp": 112, "move_speed": 302.0, "dash_dist": 190.0, "dash_cd": 0.56, "armor": 0.10, "crit_chance": 0.05,
		"color": Color("#ffe082"), "accent": Color("#8ad4ff"),
		"sprite": "res://assets/sprites/heroes/gandalf.png", "normal": "res://assets/sprites/heroes/gandalf_n.png",
	},
	{
		"id": "galadriel", "name": "Galadriel", "title": "Lady of Lothlórien",
		"unlocked_by_default": false, "unlock_hint": "Defeat Sauron in Mordor to unlock",
		"default_weapon_id": "starlight",
		"signature_weapons": ["starlight", "wand", "spear"],
		"good_weapons": ["staff_sword", "greatbow", "bow"],
		"passive_name": "Radiance of Valinor",
		"passive_desc": "Swift gliding dash, +8% Crit Chance, and mastery over Starlight & Elven magic.",
		"lore": "Keeper of Nenya, Ring of Adamant, and eldest of the Noldor in Middle-earth.",
		"max_hp": 102, "move_speed": 332.0, "dash_dist": 215.0, "dash_cd": 0.48, "armor": 0.06, "crit_chance": 0.08,
		"color": Color("#b8f4ff"), "accent": Color("#fde047"),
		"sprite": "res://assets/sprites/heroes/galadriel.png", "normal": "res://assets/sprites/heroes/galadriel_n.png",
	},
	{
		"id": "boromir", "name": "Boromir", "title": "Captain of the White Tower",
		"unlocked_by_default": false, "unlock_hint": "Defeat Corrupted Boromir at Amon Hen to unlock",
		"default_weapon_id": "shield_sword",
		"signature_weapons": ["shield_sword", "sword", "scimitar"],
		"good_weapons": ["axe", "greatsword", "hammer", "spear"],
		"passive_name": "Bulwark of Gondor",
		"passive_desc": "Highest vitality (152 HP) and +20% Armor for fearless frontline brawling.",
		"lore": "Valiant son of Denethor and defender of Osgiliath. Unyielding with broadsword, Gondorian great shield, and war-horn.",
		"max_hp": 152, "move_speed": 292.0, "dash_dist": 175.0, "dash_cd": 0.62, "armor": 0.20, "crit_chance": 0.04,
		"color": Color("#f2c76e"), "accent": Color("#e2e8f0"),
		"sprite": "res://assets/sprites/heroes/boromir.png", "normal": "res://assets/sprites/heroes/boromir_n.png",
	},
	{
		"id": "isildur", "name": "Isildur", "title": "High King of Arnor & Gondor",
		"unlocked_by_default": false, "unlock_hint": "Defeat Sauron in Mordor to unlock",
		"default_weapon_id": "greatsword",
		"signature_weapons": ["greatsword", "sword", "spear"],
		"good_weapons": ["greatbow", "bow", "shield_sword", "scimitar"],
		"passive_name": "Sovereign Precision",
		"passive_desc": "High +10% innate Critical Strike Chance and swift royal footwork.",
		"lore": "Ancient Númenórean king who severed the One Ring from Sauron's hand with Narsil.",
		"max_hp": 122, "move_speed": 322.0, "dash_dist": 200.0, "dash_cd": 0.53, "armor": 0.12, "crit_chance": 0.10,
		"color": Color("#62f2b0"), "accent": Color("#f5dca4"),
		"sprite": "res://assets/sprites/heroes/isildur.png", "normal": "res://assets/sprites/heroes/isildur_n.png",
	},
]

const WEAPON_GROUPS: Array[Dictionary] = [
	{"id": "all", "label": "All Arms"},
	{"id": "swords", "label": "[+] Swords"},
	{"id": "bows", "label": "-> Bows"},
	{"id": "magic", "label": "* Magic"},
	{"id": "heavy", "label": "T Heavy"},
]

const WEAPONS: Array[Dictionary] = [
	# Swords (4)
	{"id": "sword", "group": "swords", "icon": "[+]", "name": "Westernesse Longsword", "short_name": "Longsword", "category": "Sword • Balanced", "unlocked_by_default": true, "unlock_hint": "Available from the beginning", "attack_name": "Swift Blade Combo", "attack_style": "Balanced 3-hit sweeping longsword combo with flame finisher.", "cast_name": "Dúnedain Knives", "cast_desc": "Hurl a keen 3-knife spread at medium range.", "attack_dmg": 24, "attack_spd": 1.05, "attack_range": 108.0, "special_dmg": 48, "special_cd": 2.2, "cast_dmg": 22, "cast_cd": 2.9, "crit_chance": 0.12, "color": Color("#ffd27d")},
	{"id": "twin_daggers", "group": "swords", "icon": "/", "name": "Twin Elven White Knives", "short_name": "Twin Blades", "category": "Sword • Rapid Flurry", "unlocked_by_default": false, "unlock_hint": "Defeat Corrupted Boromir at Amon Hen to unlock", "attack_name": "Flurry of Mirkwood", "attack_style": "Blistering rapid twin-blade slashes with high crit rate.", "cast_name": "Shadowstep Backstab", "cast_desc": "Blink behind nearest enemy for a guaranteed critical strike.", "attack_dmg": 17, "attack_spd": 1.56, "attack_range": 88.0, "special_dmg": 52, "special_cd": 2.0, "cast_dmg": 44, "cast_cd": 2.7, "crit_chance": 0.24, "color": Color("#6ee7b7")},
	{"id": "scimitar", "group": "swords", "icon": ")", "name": "Gúthwinë, Rohirrim Sabre", "short_name": "War Sabre", "category": "Sword • Crescent Wave", "unlocked_by_default": false, "unlock_hint": "Defeat Saruman in Isengard to unlock", "attack_name": "Golden Crescent Slash", "attack_style": "Curved sabre swings launching piercing wind-crescent waves!", "cast_name": "Eorlingas Javelin", "cast_desc": "Hurl a piercing golden spear in a straight line.", "attack_dmg": 26, "attack_spd": 1.15, "attack_range": 112.0, "special_dmg": 60, "special_cd": 2.3, "cast_dmg": 42, "cast_cd": 2.8, "crit_chance": 0.16, "color": Color("#fbbf24")},
	{"id": "greatsword", "group": "swords", "icon": "*", "name": "Narsil, Blade of the Sun", "short_name": "Greatsword", "category": "Sword • Executioner", "unlocked_by_default": false, "unlock_hint": "Defeat Sauron in Mordor to unlock", "attack_name": "Sovereign Cleave", "attack_style": "Colossal wide royal greatsword arcs with lethal critical power.", "cast_name": "Oathbreaker Volley", "cast_desc": "Summon 4 homing spectral blades of Dunharrow.", "attack_dmg": 36, "attack_spd": 1.0, "attack_range": 124.0, "special_dmg": 74, "special_cd": 2.15, "cast_dmg": 42, "cast_cd": 3.0, "crit_chance": 0.24, "color": Color("#62f2b0")},
	# Bows (3)
	{"id": "bow", "group": "bows", "icon": "->", "name": "Mirkwood Longbow", "short_name": "Longbow", "category": "Bow • Balanced Volley", "unlocked_by_default": true, "unlock_hint": "Available from the beginning", "attack_name": "Galadhrim Shot", "attack_style": "Fast piercing arrows with crisp critical precision.", "cast_name": "Twin White Knives", "cast_desc": "Whirling close-quarters slash storm knocking foes away.", "attack_dmg": 21, "attack_spd": 1.26, "attack_range": 480.0, "special_dmg": 24, "special_cd": 2.3, "cast_dmg": 32, "cast_cd": 2.8, "crit_chance": 0.22, "color": Color("#86efac")},
	{"id": "greatbow", "group": "bows", "icon": ">", "name": "Greatbow of Lothlórien", "short_name": "Greatbow", "category": "Bow • Sniper & Rain", "unlocked_by_default": false, "unlock_hint": "Defeat The Nazgûl at Weathertop to unlock", "attack_name": "Piercing Star-Shaft", "attack_style": "Heavy high-velocity rail-arrow piercing 4 foes.", "cast_name": "Gale-Force Shaft", "cast_desc": "Massive shock-arrow blasting foes far backward.", "attack_dmg": 38, "attack_spd": 0.78, "attack_range": 560.0, "special_dmg": 34, "special_cd": 2.75, "cast_dmg": 48, "cast_cd": 3.1, "crit_chance": 0.26, "color": Color("#fde047")},
	{"id": "fire_shortbow", "group": "bows", "icon": "*", "name": "Black Arrow Recurve of Dale", "short_name": "Explosive Bow", "category": "Bow • Twin & Blast", "unlocked_by_default": false, "unlock_hint": "Defeat Saruman in Isengard to unlock", "attack_name": "Twin-Nock Barrage", "attack_style": "Fires two swift blazing arrows side-by-side.", "cast_name": "Blazing Caltrop Snare", "cast_desc": "Ignite a fiery blast ring while vaulting back.", "attack_dmg": 16, "attack_spd": 1.32, "attack_range": 440.0, "special_dmg": 72, "special_cd": 2.6, "cast_dmg": 40, "cast_cd": 2.9, "crit_chance": 0.18, "color": Color("#ff7024")},
	# Magic (3)
	{"id": "wand", "group": "magic", "icon": "*", "name": "Istari Wand of Embers", "short_name": "Ember Wand", "category": "Magic • Homing Bolts", "unlocked_by_default": true, "unlock_hint": "Available from the beginning", "attack_name": "Ember Bolts", "attack_style": "Rapid arcane bolts of Secret Fire that home gently.", "cast_name": "Chain Lightning", "cast_desc": "Searing lightning arcing across up to 4 targets.", "attack_dmg": 22, "attack_spd": 1.15, "attack_range": 400.0, "special_dmg": 56, "special_cd": 2.6, "cast_dmg": 40, "cast_cd": 3.3, "crit_chance": 0.14, "color": Color("#ffae42")},
	{"id": "staff_sword", "group": "magic", "icon": "*", "name": "Glamdring & Staff of Anor", "short_name": "Wizard Staff", "category": "Magic • Hybrid Blade", "unlocked_by_default": false, "unlock_hint": "Defeat Saruman in Isengard to unlock", "attack_name": "Foe-Hammer & Secret Fire", "attack_style": "Alternates wide Glamdring slashes with blazing Anor bolts.", "cast_name": "Storm of the Istari", "cast_desc": "High-voltage lightning chaining across 5 foes.", "attack_dmg": 30, "attack_spd": 1.08, "attack_range": 340.0, "special_dmg": 72, "special_cd": 2.75, "cast_dmg": 48, "cast_cd": 3.3, "crit_chance": 0.16, "color": Color("#ffe082")},
	{"id": "starlight", "group": "magic", "icon": "*", "name": "Nenya & Star-Glass of Lórien", "short_name": "Star-Glass", "category": "Magic • Frost & Light", "unlocked_by_default": false, "unlock_hint": "Defeat Sauron in Mordor to unlock", "attack_name": "Orbs of Eärendil", "attack_style": "Piercing starlight orbs that automatically chill foes.", "cast_name": "Mirror of Lórien", "cast_desc": "Silver veil slowing foes and restoring 12 HP.", "attack_dmg": 28, "attack_spd": 1.2, "attack_range": 450.0, "special_dmg": 68, "special_cd": 2.55, "cast_dmg": 34, "cast_cd": 3.8, "crit_chance": 0.18, "color": Color("#b8f4ff")},
	# Heavy (4)
	{"id": "axe", "group": "heavy", "icon": "T", "name": "Khazâd Bearded Battle-Axe", "short_name": "Battle-Axe", "category": "Heavy • Wide Cleave", "unlocked_by_default": false, "unlock_hint": "Defeat The Nazgûl at Weathertop to unlock", "attack_name": "Dwarven Cleave", "attack_style": "Wide crushing battle-axe arcs with heavy stagger.", "cast_name": "Whirling Throwing Axe", "cast_desc": "Boomerang axe piercing foes out and back.", "attack_dmg": 35, "attack_spd": 0.84, "attack_range": 106.0, "special_dmg": 66, "special_cd": 2.9, "cast_dmg": 38, "cast_cd": 3.1, "crit_chance": 0.12, "color": Color("#ff9654")},
	{"id": "shield_sword", "group": "heavy", "icon": "[#]", "name": "Gondorian Blade & Shield", "short_name": "Sword & Shield", "category": "Heavy • Vanguard", "unlocked_by_default": false, "unlock_hint": "Defeat Corrupted Boromir at Amon Hen to unlock", "attack_name": "White Tower Strike", "attack_style": "Stalwart broadsword blows with +12% innate damage reduction.", "cast_name": "Horn of Gondor", "cast_desc": "Sound the war-horn to stun enemies and surge with Fury.", "attack_dmg": 27, "attack_spd": 0.98, "attack_range": 100.0, "special_dmg": 56, "special_cd": 2.35, "cast_dmg": 34, "cast_cd": 4.0, "crit_chance": 0.12, "color": Color("#f2c76e")},
	{"id": "spear", "group": "heavy", "icon": "Y", "name": "Aeglos, Elven War-Spear", "short_name": "War-Spear", "category": "Heavy • Long Thrust", "unlocked_by_default": false, "unlock_hint": "Defeat Saruman in Isengard to unlock", "attack_name": "Gil-galad Thrust", "attack_style": "Long-reach piercing thrusts hitting 155px ahead!", "cast_name": "Halberd Whirlwind", "cast_desc": "Sweep Aeglos in a 360° snow-bright ring.", "attack_dmg": 28, "attack_spd": 1.18, "attack_range": 156.0, "special_dmg": 62, "special_cd": 2.4, "cast_dmg": 42, "cast_cd": 2.9, "crit_chance": 0.18, "color": Color("#7dd3fc")},
	{"id": "hammer", "group": "heavy", "icon": "T", "name": "Durin's Forge War-Hammer", "short_name": "War-Hammer", "category": "Heavy • Quake Slam", "unlocked_by_default": false, "unlock_hint": "Defeat Sauron in Mordor to unlock", "attack_name": "Anvil Tremor", "attack_style": "Crushing war-hammer swings sending shockwaves forward.", "cast_name": "Molten Anvil Toss", "cast_desc": "Lob a blazing forge hammer creating a fiery crater.", "attack_dmg": 42, "attack_spd": 0.74, "attack_range": 116.0, "special_dmg": 78, "special_cd": 3.1, "cast_dmg": 56, "cast_cd": 3.4, "crit_chance": 0.14, "color": Color("#f97316")},
]

# 28 Hero x Weapon-Family Signature Specials
const HERO_WEAPON_SPECIALS: Dictionary = {
	"aragorn": {
		"swords": {"id": "aragorn_swords", "name": "Andúril Crown-Tempest", "archetype": "wide_sword_sweep", "style_tag": "360° ROYAL AREA SWEEP", "shout": "FOR GONDOR!", "color": Color("#ffd27d"), "accent": Color("#f8fafc"), "radius": 185.0, "dmg_mult": 1.24, "desc": "Aragorn swings his blade in a colossal 360° golden-silver area tempest, cleaving all nearby foes and shattering Armor."},
		"bows": {"id": "aragorn_bows", "name": "Dúnedain Ranger Barrage", "archetype": "ranger_double_fan", "style_tag": "TWO-WAVE RANGER VOLLEY", "shout": "RANGER VOLLEY!", "color": Color("#86efac"), "accent": Color("#ffd27d"), "radius": 320.0, "dmg_mult": 0.70, "desc": "Vault back while loosing a 7-arrow ranger fan followed by a second piercing golden volley."},
		"magic": {"id": "aragorn_magic", "name": "Athelas Starlight Surge", "archetype": "magic_dome", "style_tag": "RESTORATIVE AREA DOME", "shout": "ATHELAS LIGHT!", "color": Color("#6ee7b7"), "accent": Color("#fde047"), "radius": 210.0, "dmg_mult": 1.15, "desc": "Unleash a healing golden-emerald dome blasting foes back while restoring +10 HP & +16 Shield."},
		"heavy": {"id": "aragorn_heavy", "name": "King's Earth-Breaker", "archetype": "leap_slam", "style_tag": "LEAPING ROYAL SHOCK-SLAM", "shout": "ELENDIL!", "color": Color("#f59e0b"), "accent": Color("#fef08a"), "radius": 190.0, "dmg_mult": 1.32, "desc": "Leap airborne and slam down with royal force, tearing golden fissures and stunning nearby foes."},
	},
	"legolas": {
		"bows": {"id": "legolas_bows", "name": "Galadhrim Star-Piercer", "archetype": "charged_super_bow", "style_tag": "CHARGED SUPER-BOW BEAM", "shout": "STAR-PIERCER!", "color": Color("#86efac"), "accent": Color("#fef08a"), "radius": 880.0, "dmg_mult": 2.35, "desc": "Draw a laser-guided super-bow shaft for 0.28s, then loose a colossal 880px piercing starlight beam!"},
		"swords": {"id": "legolas_swords", "name": "Mirkwood Twin-Flash Waltz", "archetype": "phantom_dash_slash", "style_tag": "BLINK BLADE CYCLONE", "shout": "MIRKWOOD FLASH!", "color": Color("#6ee7b7"), "accent": Color("#e0f2fe"), "radius": 150.0, "dmg_mult": 1.28, "desc": "Flash forward in a blinding Elven dash unleashing twin overlapping emerald crit arcs."},
		"magic": {"id": "legolas_magic", "name": "Silvan Star-Volley", "archetype": "sky_barrage", "style_tag": "STARLIGHT METEOR RAIN", "shout": "STARS OF MIRKWOOD!", "color": Color("#67e8f9"), "accent": Color("#86efac"), "radius": 210.0, "dmg_mult": 0.78, "desc": "Call down 6 cascading starlight pillars across the aimed zone, chilling every shadow below."},
		"heavy": {"id": "legolas_heavy", "name": "Woodland Vault-Breaker", "archetype": "leap_slam", "style_tag": "ACROBATIC VORTEX SLAM", "shout": "WOODLAND STRIKE!", "color": Color("#4ade80"), "accent": Color("#d9f99d"), "radius": 180.0, "dmg_mult": 1.22, "desc": "Vault swiftly through the air and crash down with a gale vortex yanking enemies inward."},
	},
	"gimli": {
		"heavy": {"id": "gimli_heavy", "name": "Khazâd Earthquake Leap", "archetype": "leap_slam", "style_tag": "SEISMIC EARTHQUAKE SLAM", "shout": "KHAZÂD AI-MÊNU!", "color": Color("#f97316"), "accent": Color("#fde047"), "radius": 220.0, "dmg_mult": 1.38, "desc": "Launch high airborne and slam down with Dwarven fury, cracking the stone in 5 molten fissures!"},
		"swords": {"id": "gimli_swords", "name": "Erebor Whirling Cleaver", "archetype": "wide_sword_sweep", "style_tag": "DOUBLE DWARVEN CYCLONE", "shout": "FOR EREBOR!", "color": Color("#fb923c"), "accent": Color("#fef08a"), "radius": 180.0, "dmg_mult": 1.28, "desc": "Whirl in a ferocious double-rotation steel cyclone dragging foes close and shattering armor."},
		"bows": {"id": "gimli_bows", "name": "Dwarven Siege Ballista", "archetype": "charged_super_bow", "style_tag": "EXPLOSIVE SIEGE BOLTS", "shout": "SIEGE VOLLEY!", "color": Color("#f97316"), "accent": Color("#fde047"), "radius": 620.0, "dmg_mult": 1.85, "desc": "Brace and fire colossal iron-forged siege bolts that detonate in fiery craters on impact!"},
		"magic": {"id": "gimli_magic", "name": "Forge-Fire Cataclysm", "archetype": "magic_dome", "style_tag": "MOLTEN FORGE ERUPTION", "shout": "FIRES OF DURIN!", "color": Color("#ea580c"), "accent": Color("#fde047"), "radius": 220.0, "dmg_mult": 1.30, "desc": "Shatter the floor with molten Dwarven runes, igniting every foe in a blazing forge-dome."},
	},
	"gandalf": {
		"magic": {"id": "gandalf_magic", "name": "Wrath of the Secret Fire", "archetype": "magic_dome", "style_tag": "COLOSSAL ISTARI AREA BLAST", "shout": "YOU SHALL NOT PASS!", "color": Color("#ffe082"), "accent": Color("#ffffff"), "radius": 270.0, "dmg_mult": 1.42, "desc": "Levitate in radiant Secret Fire and slam down a colossal 270px runic dome with 6 pillars of light!"},
		"swords": {"id": "gandalf_swords", "name": "Glamdring Thunder-Cleave", "archetype": "wide_sword_sweep", "style_tag": "LIGHTNING FOE-HAMMER ARC", "shout": "FOE-HAMMER!", "color": Color("#7dd3fc"), "accent": Color("#ffe082"), "radius": 190.0, "dmg_mult": 1.24, "desc": "Sweep Glamdring in a blazing arcane arc calling down sky-lightning across every struck foe."},
		"bows": {"id": "gandalf_bows", "name": "Istari Solar Lance", "archetype": "charged_super_bow", "style_tag": "SOLAR FIRE SUPER-BEAM", "shout": "FLAME OF ANOR!", "color": Color("#fbbf24"), "accent": Color("#ffffff"), "radius": 860.0, "dmg_mult": 2.25, "desc": "Channel the Flame of Anor into your bowstring, unleashing a blinding solar piercing rail-beam!"},
		"heavy": {"id": "gandalf_heavy", "name": "Breaker of the Bridge", "archetype": "leap_slam", "style_tag": "TRIPLE FISSURE SHOCK-CONE", "shout": "FLAME OF UDÛN!", "color": Color("#ffe082"), "accent": Color("#7dd3fc"), "radius": 240.0, "dmg_mult": 1.35, "desc": "Smash the earth to tear 3 blazing Secret Fire fissures forward, shattering armor."},
	},
	"galadriel": {
		"magic": {"id": "galadriel_magic", "name": "Prism of Eärendil", "archetype": "magic_dome", "style_tag": "STAR-MANDALA FROST NOVA", "shout": "LIGHT OF VALINOR!", "color": Color("#7dd3fc"), "accent": Color("#f0f9ff"), "radius": 250.0, "dmg_mult": 1.32, "desc": "Unfurl a luminous 8-point Noldorin star-mandala freezing foes and scattering 7 homing shards!"},
		"bows": {"id": "galadriel_bows", "name": "Lórien Moonlight Rail", "archetype": "charged_super_bow", "style_tag": "FROST-STARLIGHT SUPER-BEAM", "shout": "STARLIGHT PIERCE!", "color": Color("#a6f0ff"), "accent": Color("#ffffff"), "radius": 860.0, "dmg_mult": 2.20, "desc": "Focus Nenya's starlight into a crystalline frost-beam that chills all pierced foes."},
		"swords": {"id": "galadriel_swords", "name": "Noldor Crescent Dance", "archetype": "wide_sword_sweep", "style_tag": "FROST BLADE + STAR SHARDS", "shout": "NENYA BLADE!", "color": Color("#a6f0ff"), "accent": Color("#e0f2fe"), "radius": 178.0, "dmg_mult": 1.18, "desc": "Spin in a 360° frost-steel dance chilling nearby foes and unleashing 6 homing star-daggers."},
		"heavy": {"id": "galadriel_heavy", "name": "Aegis of Lothlórien", "archetype": "magic_dome", "style_tag": "CRYSTAL SANCTUARY SLAM", "shout": "LORIEN SHIELD!", "color": Color("#9ee8ff"), "accent": Color("#fde047"), "radius": 220.0, "dmg_mult": 1.20, "desc": "Raise a crystalline Lórien sanctuary ring granting +26 Shield while freezing and blasting foes back."},
	},
	"boromir": {
		"heavy": {"id": "boromir_heavy", "name": "Vanguard Shield-Breaker", "archetype": "phantom_dash_slash", "style_tag": "INVULNERABLE BULL-RUSH SLAM", "shout": "FOR THE WHITE TOWER!", "color": Color("#f2c76e"), "accent": Color("#ffffff"), "radius": 175.0, "dmg_mult": 1.32, "desc": "Charge invulnerably behind Gondor's bulwark into a thunderous horn-slam granting Shield & Fury!"},
		"swords": {"id": "boromir_swords", "name": "White Tower Grand Sweep", "archetype": "wide_sword_sweep", "style_tag": "WAR-HORN GRAND CLEAVE", "shout": "HORN OF GONDOR!", "color": Color("#f2c76e"), "accent": Color("#e2e8f0"), "radius": 188.0, "dmg_mult": 1.26, "desc": "Sound a war-cry and unleash a wide Gondorian sweep stunning foes and igniting +35% Fury."},
		"bows": {"id": "boromir_bows", "name": "Osgiliath Volley of Gondor", "archetype": "sky_barrage", "style_tag": "WAR-HORN ARROW RAIN", "shout": "HOLD THE RIVER!", "color": Color("#f2c76e"), "accent": Color("#fde047"), "radius": 220.0, "dmg_mult": 0.80, "desc": "Call down 6 armor-shattering sky-strikes across the aimed kill-zone while rallying Fury."},
		"magic": {"id": "boromir_magic", "name": "Beacon of Minas Tirith", "archetype": "magic_dome", "style_tag": "RADIANT BEACON DOME", "shout": "THE BEACONS ARE LIT!", "color": Color("#fbbf24"), "accent": Color("#ff7024"), "radius": 230.0, "dmg_mult": 1.28, "desc": "Ignite a towering golden beacon blast stunning and burning foes while granting Shield & Fury."},
	},
	"isildur": {
		"swords": {"id": "isildur_swords", "name": "Narsil Ring-Severance", "archetype": "phantom_dash_slash", "style_tag": "PHANTOM EXECUTE DASH-SLASH", "shout": "SEVER THE SHADOW!", "color": Color("#62f2b0"), "accent": Color("#f5dca4"), "radius": 162.0, "dmg_mult": 1.36, "desc": "Blink-slash across the battlefield leaving spectral Oathbreaker echoes with +70% Execute DMG!"},
		"bows": {"id": "isildur_bows", "name": "Númenórean Rail-Shot", "archetype": "charged_super_bow", "style_tag": "SPECTRAL EXECUTE SUPER-BEAM", "shout": "ROYAL EXECUTION!", "color": Color("#62f2b0"), "accent": Color("#fde047"), "radius": 880.0, "dmg_mult": 2.28, "desc": "Draw a ghostly Númenórean shaft and loose a piercing spectral beam executing wounded foes!"},
		"magic": {"id": "isildur_magic", "name": "Wrath of Dunharrow", "archetype": "magic_dome", "style_tag": "SPECTRAL OATHBREAKER DOME", "shout": "FULFILL YOUR OATH!", "color": Color("#34d399"), "accent": Color("#f5dca4"), "radius": 240.0, "dmg_mult": 1.28, "desc": "Erupt an emerald-gold dome of the Dead Men summoning 6 homing spectral blades."},
		"heavy": {"id": "isildur_heavy", "name": "Sovereign War-Rupture", "archetype": "leap_slam", "style_tag": "SPECTRAL EXECUTE SLAM", "shout": "NÚMENOR STRIKES!", "color": Color("#62f2b0"), "accent": Color("#fbbf24"), "radius": 200.0, "dmg_mult": 1.34, "desc": "Leap in a spectral flash and shatter the ground with emerald fissures executing wounded foes."},
	},
}

const WEAPON_SYNERGIES: Dictionary = {
	"sword": {"tag": "Westernesse Edge", "note": "+15% Armor Shred & golden flame arc."},
	"twin_daggers": {"tag": "Twin-Blade Tempo", "note": "-15% Special Cooldown & +12% Crit bonus."},
	"scimitar": {"tag": "Rohirrim Wind-Crescent", "note": "Also launches 2 piercing wind-crescent waves!"},
	"greatsword": {"tag": "Narsil Executioner", "note": "+35% bonus Execute DMG below 45% HP."},
	"bow": {"tag": "Mirkwood Swift-Nock", "note": "-12% Special Cooldown & +10% Crit bonus."},
	"greatbow": {"tag": "Lórien Heavy Draw", "note": "+22% Special DMG & wider piercing beam."},
	"fire_shortbow": {"tag": "Smaug-Bane Blast", "note": "Triggers fiery AoE explosions & Burn!"},
	"wand": {"tag": "Ember Conduits", "note": "Ignites hit foes (+14 Burn DPS) & -10% Cooldown."},
	"staff_sword": {"tag": "Staff of Anor", "note": "+18% Area Radius & +18% Special Damage."},
	"starlight": {"tag": "Nenya Frostlight", "note": "Deeply Chills hit foes (+2.5s) & +2 homing shards."},
	"axe": {"tag": "Khazâd Cleaver", "note": "+25% Armor Shred & +15% Special Damage."},
	"shield_sword": {"tag": "Gondorian Bulwark", "note": "Grants +16 immediate Shield on every Special!"},
	"spear": {"tag": "Aeglos Lance", "note": "Also hurls a piercing starlight spear forward!"},
	"hammer": {"tag": "Durin's Anvil", "note": "+22% Area Radius, +0.35s Stun & +20% Special DMG."},
}

# 56 Permanent Mirror of Galadriel Skills (8 impactful skills per hero!)
# Each skill declares structured `effects` for 100% accurate Current -> Next Rank display & stat computation.
const MIRROR_SKILLS: Dictionary = {
	"aragorn": [
		{"id": "athelas_lore", "name": "Athelas Healing Lore", "cat": "* SURVIVAL", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Starting Max HP", "per_rank": 18, "unit": " HP"}, {"label": "Heal Per Room", "per_rank": 6, "unit": " HP"}]},
		{"id": "rangers_stride", "name": "Ranger's Stride", "cat": "! MOBILITY", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Move Speed", "per_rank": 7, "unit": "%"}, {"label": "Dash-Strike DMG", "per_rank": 25, "unit": "%"}]},
		{"id": "line_of_elendil", "name": "Line of Elendil", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 30, "cost_step": 28, "effects": [{"label": "Attack & Special DMG", "per_rank": 12, "unit": "%"}, {"label": "Boss Damage", "per_rank": 8, "unit": "%"}]},
		{"id": "anduril_charge", "name": "Flame of the West", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 30, "cost_step": 32, "effects": [{"label": "Charge Fill Speed", "per_rank": 20, "unit": "%"}, {"label": "Charged Strike DMG", "per_rank": 22, "unit": "%"}]},
		{"id": "dunedain_ward", "name": "Dúnedain Battle-Ward", "cat": "[#] DEFENSE", "max_rank": 3, "base_cost": 28, "cost_step": 30, "effects": [{"label": "Shield Each Room", "per_rank": 14, "unit": ""}, {"label": "Damage Taken Reduced", "per_rank": 4, "unit": "%"}]},
		{"id": "striders_precision", "name": "Strider's Precision", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 32, "cost_step": 34, "effects": [{"label": "Critical Chance", "per_rank": 5, "unit": "%"}, {"label": "Attack Speed", "per_rank": 8, "unit": "%"}]},
		{"id": "heir_fortune", "name": "Blessing of Arwen", "cat": "* UTILITY", "max_rank": 3, "base_cost": 24, "cost_step": 26, "effects": [{"label": "Starting Gold", "per_rank": 22, "unit": "g"}, {"label": "Rare Boon Luck", "per_rank": 35, "unit": "%"}]},
		{"id": "kings_resolve", "name": "King's Resolve", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}, {"label": "Starting Max HP", "per_rank": 18, "unit": " HP"}]},
	],
	"legolas": [
		{"id": "elven_sight", "name": "Keen Elven Sight", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Critical Chance", "per_rank": 6, "unit": "%"}, {"label": "Critical Damage", "per_rank": 22, "unit": "%"}]},
		{"id": "woodland_wind", "name": "Wind of the Woodland", "cat": "! MOBILITY", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Attack Speed", "per_rank": 10, "unit": "%"}, {"label": "Move Speed", "per_rank": 7, "unit": "%"}]},
		{"id": "galadhrim_grace", "name": "Grace of the Galadhrim", "cat": "! MOBILITY", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Dash & Cast Recharge", "per_rank": 10, "unit": "%"}, {"label": "Starting Max HP", "per_rank": 14, "unit": " HP"}]},
		{"id": "mirkwood_draw", "name": "Swift Mirkwood Draw", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 28, "cost_step": 30, "effects": [{"label": "Charge Fill Speed", "per_rank": 24, "unit": "%"}, {"label": "Charged Strike DMG", "per_rank": 22, "unit": "%"}]},
		{"id": "star_arrows", "name": "Arrows of the Stars", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 34, "cost_step": 38, "effects": [{"label": "Attack Damage", "per_rank": 12, "unit": "%"}, {"label": "Armor Shred", "per_rank": 18, "unit": "%"}], "milestone": "Rank 3 unlocks +1 Extra Projectile!"},
		{"id": "silvan_vanguard", "name": "Silvan Mist Cloak", "cat": "[#] DEFENSE", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Shield Each Room", "per_rank": 14, "unit": ""}, {"label": "Heal Per Room", "per_rank": 5, "unit": " HP"}]},
		{"id": "thranduil_treasury", "name": "Thranduil's Favor", "cat": "* UTILITY", "max_rank": 3, "base_cost": 24, "cost_step": 26, "effects": [{"label": "Starting Gold", "per_rank": 22, "unit": "g"}, {"label": "Rare Boon Luck", "per_rank": 35, "unit": "%"}]},
		{"id": "lethal_volley", "name": "Lethal Volley", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Special & Cast DMG", "per_rank": 15, "unit": "%"}, {"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}]},
	],
	"gimli": [
		{"id": "stone_heart", "name": "Stone-Heart of Erebor", "cat": "[#] DEFENSE", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Starting Max HP", "per_rank": 24, "unit": " HP"}, {"label": "Damage Taken Reduced", "per_rank": 5, "unit": "%"}]},
		{"id": "mithril_mail", "name": "Dwarven Mithril Mail", "cat": "[#] DEFENSE", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Shield Each Room", "per_rank": 16, "unit": ""}, {"label": "Starting Gold", "per_rank": 20, "unit": "g"}]},
		{"id": "mountain_breaker", "name": "Mountain Breaker", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 30, "cost_step": 28, "effects": [{"label": "Attack & Special DMG", "per_rank": 13, "unit": "%"}, {"label": "Armor Shred", "per_rank": 26, "unit": "%"}]},
		{"id": "durins_anvil", "name": "Durin's Anvil Strike", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 30, "cost_step": 32, "effects": [{"label": "Charged Strike DMG", "per_rank": 24, "unit": "%"}, {"label": "Enemy Pushback", "per_rank": 18, "unit": "%"}]},
		{"id": "khazad_rush", "name": "Dwarven Sprint", "cat": "! MOBILITY", "max_rank": 3, "base_cost": 28, "cost_step": 30, "effects": [{"label": "Move Speed", "per_rank": 8, "unit": "%"}, {"label": "Dash Explosion DMG", "per_rank": 18, "unit": ""}]},
		{"id": "ale_and_valor", "name": "Feast of Glittering Caves", "cat": "* SURVIVAL", "max_rank": 3, "base_cost": 28, "cost_step": 30, "effects": [{"label": "Heal Per Kill", "per_rank": 3, "unit": " HP"}, {"label": "Heal Per Room", "per_rank": 7, "unit": " HP"}]},
		{"id": "gloin_hoard", "name": "Glóin's Gold-Hoard", "cat": "* UTILITY", "max_rank": 3, "base_cost": 24, "cost_step": 26, "effects": [{"label": "Starting Gold", "per_rank": 25, "unit": "g"}, {"label": "Rare Boon Luck", "per_rank": 35, "unit": "%"}]},
		{"id": "unbreakable_khazad", "name": "Unbreakable Khazâd", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}, {"label": "Thorns Reflect DMG", "per_rank": 24, "unit": ""}]},
	],
	"gandalf": [
		{"id": "keeper_of_narya", "name": "Keeper of Narya", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Fire Burn DPS", "per_rank": 10, "unit": "/s"}, {"label": "Attack Damage", "per_rank": 11, "unit": "%"}]},
		{"id": "secret_fire", "name": "Secret Fire Mastery", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 28, "cost_step": 28, "effects": [{"label": "Special & Cast DMG", "per_rank": 15, "unit": "%"}]},
		{"id": "istari_wisdom", "name": "Wisdom of the Istari", "cat": "* UTILITY", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Cast Recharge Speed", "per_rank": 11, "unit": "%"}, {"label": "Rare Boon Luck", "per_rank": 40, "unit": "%"}]},
		{"id": "flame_of_udun_ward", "name": "Barrier of the Maiar", "cat": "[#] DEFENSE", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Shield Each Room", "per_rank": 16, "unit": ""}, {"label": "Starting Max HP", "per_rank": 16, "unit": " HP"}]},
		{"id": "lightning_of_anor", "name": "Lightning of Anor", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 34, "cost_step": 36, "effects": [{"label": "Chain Lightning DMG", "per_rank": 16, "unit": ""}, {"label": "Charged Strike DMG", "per_rank": 20, "unit": "%"}]},
		{"id": "shadowfax_haste", "name": "Haste of Shadowfax", "cat": "! MOBILITY", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Move Speed", "per_rank": 8, "unit": "%"}, {"label": "Dash Recharge Speed", "per_rank": 10, "unit": "%"}]},
		{"id": "fireworks_pouch", "name": "Shire Coin & Wonder", "cat": "* UTILITY", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Starting Gold", "per_rank": 22, "unit": "g"}, {"label": "Boss Damage", "per_rank": 10, "unit": "%"}]},
		{"id": "return_of_white", "name": "Return of the White", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}, {"label": "Starting Max HP", "per_rank": 22, "unit": " HP"}]},
	],
	"galadriel": [
		{"id": "mirrors_foresight", "name": "Mirror's Foresight", "cat": "* UTILITY", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Starting Gold", "per_rank": 25, "unit": "g"}, {"label": "Rare Boon Luck", "per_rank": 45, "unit": "%"}]},
		{"id": "nenya_frostlight", "name": "Nenya's Frostlight", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 28, "cost_step": 28, "effects": [{"label": "Attack & Cast DMG", "per_rank": 12, "unit": "%"}, {"label": "Frost Slow Duration", "per_rank": 1, "unit": "s"}]},
		{"id": "star_radiance", "name": "Star-Glass Radiance", "cat": "! MOBILITY", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Dash Starlight Nova", "per_rank": 24, "unit": " DMG"}, {"label": "Dash Recharge Speed", "per_rank": 9, "unit": "%"}]},
		{"id": "earendil_focus", "name": "Eärendil's Focus", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 30, "cost_step": 32, "effects": [{"label": "Charge Fill Speed", "per_rank": 22, "unit": "%"}, {"label": "Charged Strike DMG", "per_rank": 24, "unit": "%"}]},
		{"id": "lorien_aegis", "name": "Aegis of Lothlórien", "cat": "[#] DEFENSE", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Shield Each Room", "per_rank": 18, "unit": ""}, {"label": "Damage Taken Reduced", "per_rank": 4, "unit": "%"}]},
		{"id": "valinor_spark", "name": "Spark of Valinor", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 30, "cost_step": 32, "effects": [{"label": "Critical Chance", "per_rank": 5, "unit": "%"}, {"label": "Special Damage", "per_rank": 10, "unit": "%"}]},
		{"id": "golden_wood_grace", "name": "Grace of the Golden Wood", "cat": "! MOBILITY", "max_rank": 3, "base_cost": 24, "cost_step": 26, "effects": [{"label": "Move Speed", "per_rank": 7, "unit": "%"}, {"label": "Cast Recharge Speed", "per_rank": 10, "unit": "%"}]},
		{"id": "undying_light", "name": "Undying Light", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}, {"label": "Starting Max HP", "per_rank": 16, "unit": " HP"}]},
	],
	"boromir": [
		{"id": "shield_osgiliath", "name": "Shield of Osgiliath", "cat": "[#] DEFENSE", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Starting Max HP", "per_rank": 22, "unit": " HP"}, {"label": "Damage Taken Reduced", "per_rank": 5, "unit": "%"}]},
		{"id": "vanguard_bastion", "name": "Vanguard Bastion", "cat": "[#] DEFENSE", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Shield Each Room", "per_rank": 18, "unit": ""}, {"label": "Thorns Reflect DMG", "per_rank": 22, "unit": ""}]},
		{"id": "white_tower_valor", "name": "Valor of the White Tower", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 30, "cost_step": 28, "effects": [{"label": "Attack & Special DMG", "per_rank": 13, "unit": "%"}, {"label": "Enemy Pushback", "per_rank": 18, "unit": "%"}]},
		{"id": "horn_of_gondor_charge", "name": "Horn of Gondor", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 30, "cost_step": 32, "effects": [{"label": "Charged Strike DMG", "per_rank": 24, "unit": "%"}, {"label": "Armor Shred", "per_rank": 20, "unit": "%"}]},
		{"id": "captain_charge", "name": "Captain's Blitz", "cat": "! MOBILITY", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Move Speed", "per_rank": 7, "unit": "%"}, {"label": "Dash-Strike DMG", "per_rank": 22, "unit": "%"}]},
		{"id": "stewards_resolve", "name": "Steward's Recovery", "cat": "* SURVIVAL", "max_rank": 3, "base_cost": 28, "cost_step": 30, "effects": [{"label": "Heal Per Kill", "per_rank": 3, "unit": " HP"}, {"label": "Heal Per Room", "per_rank": 7, "unit": " HP"}]},
		{"id": "minas_tirith_supply", "name": "Gondor War-Chest", "cat": "* UTILITY", "max_rank": 3, "base_cost": 24, "cost_step": 26, "effects": [{"label": "Starting Gold", "per_rank": 22, "unit": "g"}, {"label": "Rare Boon Luck", "per_rank": 35, "unit": "%"}]},
		{"id": "last_stand", "name": "Last Stand of Gondor", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}, {"label": "Boss Damage", "per_rank": 14, "unit": "%"}]},
	],
	"isildur": [
		{"id": "heirs_ambition", "name": "Heir's Ambition", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 26, "cost_step": 26, "effects": [{"label": "Critical Chance", "per_rank": 6, "unit": "%"}, {"label": "Critical Damage", "per_rank": 24, "unit": "%"}]},
		{"id": "bane_of_shadow", "name": "Bane of the Shadow", "cat": "[+] OFFENSE", "max_rank": 4, "base_cost": 28, "cost_step": 28, "effects": [{"label": "Boss Damage", "per_rank": 14, "unit": "%"}, {"label": "Attack Speed", "per_rank": 10, "unit": "%"}]},
		{"id": "dunharrow_pact", "name": "Dunharrow Pact", "cat": "* SURVIVAL", "max_rank": 4, "base_cost": 24, "cost_step": 24, "effects": [{"label": "Heal Per Kill", "per_rank": 4, "unit": " HP"}, {"label": "Move Speed", "per_rank": 7, "unit": "%"}]},
		{"id": "narsil_sunder", "name": "Sunderer of Mordor", "cat": "[+] OFFENSE", "max_rank": 3, "base_cost": 30, "cost_step": 32, "effects": [{"label": "Charged Strike DMG", "per_rank": 24, "unit": "%"}, {"label": "Attack Damage", "per_rank": 12, "unit": "%"}]},
		{"id": "oathbreaker_dash", "name": "Phantom Stride", "cat": "! MOBILITY", "max_rank": 3, "base_cost": 28, "cost_step": 30, "effects": [{"label": "Dash Recharge Speed", "per_rank": 10, "unit": "%"}, {"label": "Spectral Dash Nova", "per_rank": 22, "unit": " DMG"}]},
		{"id": "numenor_plate", "name": "Númenórean Plate", "cat": "[#] DEFENSE", "max_rank": 3, "base_cost": 26, "cost_step": 28, "effects": [{"label": "Starting Max HP", "per_rank": 18, "unit": " HP"}, {"label": "Shield Each Room", "per_rank": 14, "unit": ""}]},
		{"id": "white_tree_boon", "name": "Sapling of the White Tree", "cat": "* UTILITY", "max_rank": 3, "base_cost": 24, "cost_step": 26, "effects": [{"label": "Starting Gold", "per_rank": 22, "unit": "g"}, {"label": "Rare Boon Luck", "per_rank": 40, "unit": "%"}]},
		{"id": "sovereign_defiance", "name": "Sovereign's Defiance", "cat": "* SURVIVAL", "max_rank": 2, "base_cost": 75, "cost_step": 85, "effects": [{"label": "Extra Lives (40% HP)", "per_rank": 1, "unit": ""}, {"label": "Special Damage", "per_rank": 16, "unit": "%"}]},
	],
}

const BOSS_CATALOG: Array[Dictionary] = [
	{"id": "boromir", "act": "Act I", "realm": "Mines of Moria & Amon Hen", "title": "Corrupted Boromir (Amon Hen)", "desc": "Ensnared by the Ring's temptation, Boromir hunts Frodo & Sam across Amon Hen! Protect both Hobbits at all costs.", "rewards": "Unlocks Boromir, Blade & Shield, and Twin Blades!"},
	{"id": "nazgul", "act": "Act II", "realm": "Weathertop (Amon Sûl)", "title": "The Nazgûl (Weathertop)", "desc": "Manifests up to 3 identical Ringwraiths with separate life bars — only ONE is real!", "rewards": "Unlocks Lothlórien Greatbow & Battle-Axe!"},
	{"id": "saruman", "act": "Act III", "realm": "Ring of Isengard (Orthanc)", "title": "Saruman the White (Isengard)", "desc": "Raises immune Orthanc barriers, summons Uruk-hai, and unleashes Storm Frenzy.", "rewards": "Unlocks Gandalf, Rohirrim Sabre, Explosive Bow, Wizard Staff & War-Spear!"},
	{"id": "sauron", "act": "Act IV", "realm": "Mordor (Mount Doom)", "title": "Sauron, The Dark Lord (Mordor)", "desc": "Wields the Great Mace, Lidless Eye, and slips on THE ONE RING to turn invisible!", "rewards": "Unlocks Galadriel, Isildur, Greatsword, Star-Glass, War-Hammer & The One Ring!"},
]


func get_hero(hero_id: String) -> Dictionary:
	for h in HEROES:
		if h["id"] == hero_id:
			return h
	return HEROES[0]


func get_weapon(weapon_id: String) -> Dictionary:
	for w in WEAPONS:
		if w["id"] == weapon_id:
			return w
	return WEAPONS[0]


func get_weapon_affinity(hero: Dictionary, weapon_id: String) -> Dictionary:
	if weapon_id in (hero.get("signature_weapons", []) as Array):
		return {"tier": "signature", "label": "* Signature Fit (+18% DMG, +10% SPD)", "dmg_mult": 1.18, "spd_mult": 1.10, "color": Color("#fde047")}
	if weapon_id in (hero.get("good_weapons", []) as Array):
		return {"tier": "good", "label": "* Strong Fit (+8% DMG)", "dmg_mult": 1.08, "spd_mult": 1.03, "color": Color("#86efac")}
	return {"tier": "neutral", "label": "Standard Fit", "dmg_mult": 1.0, "spd_mult": 1.0, "color": Color("#94a3b8")}


func get_hero_weapon_special(hero_id: String, weapon_id: String) -> Dictionary:
	var w := get_weapon(weapon_id)
	var grp := String(w.get("group", "swords"))
	var hero_map: Dictionary = HERO_WEAPON_SPECIALS.get(hero_id, HERO_WEAPON_SPECIALS["aragorn"])
	var base: Dictionary = (hero_map.get(grp, hero_map["swords"]) as Dictionary).duplicate(true)
	base["synergy"] = WEAPON_SYNERGIES.get(weapon_id, {})
	return base


func get_hero_mirror_skills(hero_id: String) -> Array:
	return MIRROR_SKILLS.get(hero_id, MIRROR_SKILLS["aragorn"])


func get_mirror_skill_breakdown(skill: Dictionary, current_rank: int) -> Dictionary:
	var max_r := int(skill.get("max_rank", 3))
	var r := clampi(current_rank, 0, max_r)
	var next_r := mini(max_r, r + 1)
	var rows: Array[Dictionary] = []
	for eff in skill.get("effects", []):
		var per := int(eff["per_rank"])
		var unit := String(eff["unit"])
		rows.append({
			"label": String(eff["label"]),
			"curr_text": "+%d%s" % [per * r, unit] if r > 0 else "None",
			"next_text": "+%d%s" % [per * next_r, unit],
			"delta_text": "+%d%s" % [per, unit],
		})
	return {
		"rank": r,
		"next_rank": next_r,
		"maxed": r >= max_r,
		"cost": int(skill["base_cost"]) + r * int(skill["cost_step"]),
		"rows": rows,
	}


func get_hero_mirror_totals(hero_id: String) -> Dictionary:
	var skills := get_hero_mirror_skills(hero_id)
	var total_ranks := 0
	var max_ranks := 0
	var bonus_hp := 0
	var extra_lives := 0
	var start_gold := 15
	var summary_map: Dictionary = {}

	for sk in skills:
		max_ranks += int(sk["max_rank"])
		var r := SaveManager.get_hero_skill_rank(hero_id, String(sk["id"]))
		if r > 0:
			total_ranks += r
			for eff in sk.get("effects", []):
				var lbl := String(eff["label"])
				var unit := String(eff["unit"])
				var val := int(eff["per_rank"]) * r
				if lbl == "Starting Max HP":
					bonus_hp += val
				elif lbl == "Extra Lives (40% HP)":
					extra_lives += val
				elif lbl == "Starting Gold":
					start_gold += val
				if not summary_map.has(lbl):
					summary_map[lbl] = {"val": 0, "unit": unit}
				summary_map[lbl]["val"] += val

	return {
		"total_ranks": total_ranks,
		"max_ranks": max_ranks,
		"bonus_hp": bonus_hp,
		"extra_lives": extra_lives,
		"start_gold": start_gold,
		"summary": summary_map,
	}


func make_lit_canvas_texture(diffuse_path: String, normal_path: String) -> CanvasTexture:
	var ct := CanvasTexture.new()
	if ResourceLoader.exists(diffuse_path):
		ct.diffuse_texture = load(diffuse_path)
	if ResourceLoader.exists(normal_path):
		ct.normal_texture = load(normal_path)
	return ct
