class_name ProgressionCatalog
extends RefCounted
## Central immutable definitions for Phase 5 progression:
## XP curve, 20 hero suits (5 per hero across Common/Rare/Epic/Legendary),
## 12 weapon skins, 8 balanced hero ability upgrades, 10 achievements,
## 6 cosmic Energy Crystals lore entries, and 8 city landmarks.

const RARITY_COLORS := {
	"Common": Color(0.68, 0.78, 0.88, 1.0),
	"Rare": Color(0.18, 0.78, 1.0, 1.0),
	"Epic": Color(0.84, 0.32, 1.0, 1.0),
	"Legendary": Color(1.0, 0.80, 0.22, 1.0),
}

const EXPLORER_LANDMARKS := [
	{"id": "plaza", "name": "Central Plaza", "district": "Infinity Central District", "pos": Vector3(0.0, 0.0, 0.0)},
	{"id": "nexus", "name": "Nexus Tower", "district": "Infinity Central District", "pos": Vector3(0.0, 0.0, -50.0)},
	{"id": "hub", "name": "Hero Hub", "district": "Infinity Central District", "pos": Vector3(0.0, 0.0, 44.0)},
	{"id": "park", "name": "Cyber Park", "district": "Infinity Central District", "pos": Vector3(-50.0, 0.0, 0.0)},
	{"id": "market", "name": "Neon Market", "district": "Infinity Central District", "pos": Vector3(50.0, 0.0, 0.0)},
	{"id": "arena", "name": "Void Arena", "district": "Infinity Central District", "pos": Vector3(0.0, 0.0, -100.0)},
	{"id": "reactor", "name": "Quantum Reactor", "district": "Quantum Industrial Docks", "pos": Vector3(200.0, 0.0, 0.0)},
	{"id": "research", "name": "Research Lab", "district": "Quantum Industrial Docks", "pos": Vector3(150.0, 0.0, -50.0)},
]

const CRYSTAL_CATALOG := [
	{"index": 1, "name": "Signal Prime Crystal", "district": "Central Plaza", "xp": 75, "color": Color(0.1, 0.95, 1.0, 1.0), "desc": "Recovered from the destabilized Plaza Signal Relay during Mission 1."},
	{"index": 2, "name": "Neon Surge Crystal", "district": "Neon Shopping Street", "xp": 90, "color": Color(1.0, 0.25, 0.72, 1.0), "desc": "Shielded the civilian district along Neon Tech Exchange during Mission 2."},
	{"index": 3, "name": "Quantum Core Crystal", "district": "Quantum Reactor Core", "xp": 110, "color": Color(1.0, 0.62, 0.14, 1.0), "desc": "Stabilized East District reactor conduits during Mission 3."},
	{"index": 4, "name": "Emerald Protocol Crystal", "district": "Alien Research Sector", "xp": 125, "color": Color(0.28, 1.0, 0.56, 1.0), "desc": "Decoded alien security telemetry inside Research Sector during Mission 4."},
	{"index": 5, "name": "Void Breaker Crystal", "district": "North Containment Arena", "xp": 150, "color": Color(0.75, 0.28, 1.0, 1.0), "desc": "Claimed from the shattered core of THE VOID COLOSSUS in Mission 5."},
	{"index": 6, "name": "Solar Convergence Crystal", "district": "Quantum Reactor Core", "xp": 200, "color": Color(1.0, 0.92, 0.35, 1.0), "desc": "Final convergence crystal sealing the Cosmic Rift in Mission 6."},
]


static func pm() -> Variant:
	var ml := Engine.get_main_loop() as SceneTree
	if ml and ml.root:
		return ml.root.get_node_or_null("ProgressionManager")
	return null


static func get_xp_for_next_level(level: int) -> int:
	var lv: int = maxi(1, level)
	return int(round(150.0 + float(lv - 1) * 90.0 + pow(float(lv - 1), 1.35) * 15.0))


static func get_suits() -> Array[Dictionary]:
	return [
		# HERO NOVA (5 suits)
		{"id": "nova_obsidian", "hero_id": "hero_nova", "name": "Obsidian Cyan", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Starter Tactical Suit", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.0, 1.0, 1.0), "armor_tint": Color(1.0, 1.0, 1.0), "accent_tint": Color(0.0, 0.92, 1.0), "secondary_tint": Color(1.0, 0.2, 0.62)},
		{"id": "nova_cobalt", "hero_id": "hero_nova", "name": "Titanium Cobalt", "rarity": "Rare", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "variant_idx": 1, "preset_idx": 0, "suit_tint": Color(1.15, 1.25, 1.5), "armor_tint": Color(1.35, 1.45, 1.75), "accent_tint": Color(0.25, 0.72, 1.0), "secondary_tint": Color(0.0, 0.95, 1.0)},
		{"id": "nova_crimson", "hero_id": "hero_nova", "name": "Crimson Pulse", "rarity": "Rare", "unlock_type": "level", "unlock_value": 3, "req_text": "Reach Player Level 3", "variant_idx": 2, "preset_idx": 1, "suit_tint": Color(1.2, 0.85, 1.0), "armor_tint": Color(1.35, 0.85, 1.15), "accent_tint": Color(1.0, 0.24, 0.68), "secondary_tint": Color(0.0, 0.92, 1.0)},
		{"id": "nova_solar", "hero_id": "hero_nova", "name": "Solar Vanguard", "rarity": "Epic", "unlock_type": "crystals", "unlock_value": 3, "req_text": "Collect 3 Energy Crystals", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.25, 1.12, 0.78), "armor_tint": Color(1.55, 1.32, 0.68), "accent_tint": Color(1.0, 0.82, 0.22), "secondary_tint": Color(0.15, 0.95, 1.0)},
		{"id": "nova_celestial", "hero_id": "hero_nova", "name": "Cosmic Sovereign", "rarity": "Legendary", "unlock_type": "achievement", "unlock_value": "crystal_collector", "req_text": "Achievement: Crystal Collector", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(0.85, 0.95, 1.3), "armor_tint": Color(1.4, 1.2, 1.85), "accent_tint": Color(0.25, 1.0, 0.85), "secondary_tint": Color(1.0, 0.85, 0.25)},

		# VOLT STRIKER (5 suits)
		{"id": "volt_storm", "hero_id": "volt_striker", "name": "Volt Blue MK-I", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Starter Sprinter Suit", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.0, 1.0, 1.0), "armor_tint": Color(1.0, 1.0, 1.0), "accent_tint": Color(0.15, 0.78, 1.0), "secondary_tint": Color(1.0, 0.85, 0.25)},
		{"id": "volt_hyper", "hero_id": "volt_striker", "name": "Hyper Cobalt", "rarity": "Rare", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "variant_idx": 1, "preset_idx": 0, "suit_tint": Color(1.0, 1.15, 1.45), "armor_tint": Color(1.25, 1.35, 1.65), "accent_tint": Color(0.2, 0.95, 1.0), "secondary_tint": Color(0.65, 0.95, 1.0)},
		{"id": "volt_plasma", "hero_id": "volt_striker", "name": "Magenta Arc", "rarity": "Rare", "unlock_type": "level", "unlock_value": 4, "req_text": "Reach Player Level 4", "variant_idx": 2, "preset_idx": 1, "suit_tint": Color(1.15, 0.88, 1.2), "armor_tint": Color(1.3, 0.9, 1.35), "accent_tint": Color(1.0, 0.3, 0.82), "secondary_tint": Color(0.15, 0.92, 1.0)},
		{"id": "volt_ion", "hero_id": "volt_striker", "name": "Overdrive Gold", "rarity": "Epic", "unlock_type": "achievement", "unlock_value": "alien_slayer", "req_text": "Achievement: Alien Slayer", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.1, 1.05, 0.85), "armor_tint": Color(1.5, 1.35, 0.6), "accent_tint": Color(1.0, 0.9, 0.25), "secondary_tint": Color(0.25, 0.88, 1.0)},
		{"id": "volt_apex", "hero_id": "volt_striker", "name": "Apex Tempest", "rarity": "Legendary", "unlock_type": "achievement", "unlock_value": "guardian_champion", "req_text": "Achievement: Guardian Champion", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(0.9, 1.2, 1.4), "armor_tint": Color(1.5, 1.5, 1.85), "accent_tint": Color(0.25, 1.0, 1.0), "secondary_tint": Color(1.0, 0.45, 0.95)},

		# FROST GUARDIAN (5 suits)
		{"id": "frost_cryo", "hero_id": "frost_guardian", "name": "Cryo Sentinel", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Starter Cryo Suit", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.0, 1.0, 1.0), "armor_tint": Color(1.0, 1.0, 1.0), "accent_tint": Color(0.35, 0.95, 1.0), "secondary_tint": Color(0.75, 0.95, 1.0)},
		{"id": "frost_glacier", "hero_id": "frost_guardian", "name": "Glacier Titan", "rarity": "Rare", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "variant_idx": 1, "preset_idx": 1, "suit_tint": Color(0.95, 1.12, 1.35), "armor_tint": Color(1.2, 1.35, 1.6), "accent_tint": Color(0.2, 0.85, 1.0), "secondary_tint": Color(0.55, 1.0, 0.95)},
		{"id": "frost_aurora", "hero_id": "frost_guardian", "name": "Aurora Borealis", "rarity": "Rare", "unlock_type": "level", "unlock_value": 3, "req_text": "Reach Player Level 3", "variant_idx": 2, "preset_idx": 0, "suit_tint": Color(0.92, 1.2, 1.15), "armor_tint": Color(1.1, 1.4, 1.35), "accent_tint": Color(0.28, 1.0, 0.68), "secondary_tint": Color(0.65, 0.35, 1.0)},
		{"id": "frost_valkyrie", "hero_id": "frost_guardian", "name": "Diamond Aegis", "rarity": "Epic", "unlock_type": "achievement", "unlock_value": "boss_breaker", "req_text": "Achievement: Boss Breaker", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.3, 1.35, 1.5), "armor_tint": Color(1.6, 1.65, 1.8), "accent_tint": Color(0.7, 0.98, 1.0), "secondary_tint": Color(1.0, 0.35, 0.78)},
		{"id": "frost_empress", "hero_id": "frost_guardian", "name": "Eternal Frostbite", "rarity": "Legendary", "unlock_type": "achievement", "unlock_value": "cosmic_survivor", "req_text": "Achievement: Cosmic Survivor", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(0.85, 1.0, 1.35), "armor_tint": Color(1.25, 1.45, 1.85), "accent_tint": Color(0.25, 0.95, 1.0), "secondary_tint": Color(1.0, 0.82, 0.3)},

		# SHADOW X (5 suits)
		{"id": "shadow_night", "hero_id": "shadow_x", "name": "Nightshade MK-I", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Starter Stealth Suit", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(1.0, 1.0, 1.0), "armor_tint": Color(1.0, 1.0, 1.0), "accent_tint": Color(0.72, 0.25, 1.0), "secondary_tint": Color(1.0, 0.22, 0.68)},
		{"id": "shadow_eclipse", "hero_id": "shadow_x", "name": "Eclipse Spec-Ops", "rarity": "Rare", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "variant_idx": 1, "preset_idx": 1, "suit_tint": Color(0.85, 0.85, 1.0), "armor_tint": Color(1.05, 1.0, 1.25), "accent_tint": Color(0.2, 0.9, 1.0), "secondary_tint": Color(0.72, 0.28, 1.0)},
		{"id": "shadow_crimson", "hero_id": "shadow_x", "name": "Phantom Crimson", "rarity": "Rare", "unlock_type": "level", "unlock_value": 4, "req_text": "Reach Player Level 4", "variant_idx": 2, "preset_idx": 1, "suit_tint": Color(1.1, 0.8, 0.92), "armor_tint": Color(1.3, 0.78, 0.95), "accent_tint": Color(1.0, 0.22, 0.45), "secondary_tint": Color(1.0, 0.75, 0.25)},
		{"id": "shadow_spectre", "hero_id": "shadow_x", "name": "Cyber Spectre", "rarity": "Epic", "unlock_type": "achievement", "unlock_value": "city_explorer", "req_text": "Achievement: City Explorer", "variant_idx": 0, "preset_idx": 1, "suit_tint": Color(0.82, 1.05, 1.2), "armor_tint": Color(1.05, 1.28, 1.48), "accent_tint": Color(0.15, 0.98, 0.78), "secondary_tint": Color(0.88, 0.28, 1.0)},
		{"id": "shadow_void", "hero_id": "shadow_x", "name": "Void Phantom", "rarity": "Legendary", "unlock_type": "achievement", "unlock_value": "legendary_hero", "req_text": "Achievement: Legendary Hero (Lv.5)", "variant_idx": 0, "preset_idx": 0, "suit_tint": Color(0.75, 0.65, 1.1), "armor_tint": Color(1.35, 0.95, 1.75), "accent_tint": Color(0.95, 0.28, 1.0), "secondary_tint": Color(1.0, 0.84, 0.24)},
	]


static func get_weapon_skins() -> Array[Dictionary]:
	return [
		# Pulse Rifle
		{"id": "pulse_standard", "weapon_id": "pulse_rifle", "name": "Factory Standard", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Standard Issue", "body_color": Color(0.14, 0.18, 0.26), "barrel_color": Color(0.28, 0.34, 0.45), "beam_color": Color(0.05, 0.92, 1.0)},
		{"id": "pulse_arctic", "weapon_id": "pulse_rifle", "name": "Arctic Titanium", "rarity": "Rare", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "body_color": Color(0.62, 0.74, 0.88), "barrel_color": Color(0.82, 0.92, 1.0), "beam_color": Color(0.25, 0.98, 1.0)},
		{"id": "pulse_solar", "weapon_id": "pulse_rifle", "name": "Nova Gold", "rarity": "Epic", "unlock_type": "achievement", "unlock_value": "alien_slayer", "req_text": "Achievement: Alien Slayer", "body_color": Color(0.55, 0.42, 0.14), "barrel_color": Color(0.88, 0.72, 0.26), "beam_color": Color(1.0, 0.85, 0.22)},

		# Plasma Blaster
		{"id": "plasma_standard", "weapon_id": "plasma_blaster", "name": "Magenta Core", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Standard Issue", "body_color": Color(0.18, 0.12, 0.24), "barrel_color": Color(0.34, 0.24, 0.42), "beam_color": Color(1.0, 0.22, 0.68)},
		{"id": "plasma_quantum", "weapon_id": "plasma_blaster", "name": "Quantum Amber", "rarity": "Rare", "unlock_type": "crystals", "unlock_value": 3, "req_text": "Collect 3 Energy Crystals", "body_color": Color(0.32, 0.22, 0.12), "barrel_color": Color(0.68, 0.48, 0.22), "beam_color": Color(1.0, 0.65, 0.16)},
		{"id": "plasma_void", "weapon_id": "plasma_blaster", "name": "Void Rupture", "rarity": "Legendary", "unlock_type": "achievement", "unlock_value": "boss_breaker", "req_text": "Achievement: Boss Breaker", "body_color": Color(0.16, 0.08, 0.28), "barrel_color": Color(0.56, 0.22, 0.85), "beam_color": Color(0.88, 0.28, 1.0)},

		# Rapid Energy SMG
		{"id": "smg_standard", "weapon_id": "rapid_smg", "name": "Cyber Emerald", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Standard Issue", "body_color": Color(0.12, 0.20, 0.22), "barrel_color": Color(0.24, 0.38, 0.40), "beam_color": Color(0.22, 1.0, 0.62)},
		{"id": "smg_crimson", "weapon_id": "rapid_smg", "name": "Crimson Viper", "rarity": "Rare", "unlock_type": "level", "unlock_value": 3, "req_text": "Reach Player Level 3", "body_color": Color(0.38, 0.10, 0.16), "barrel_color": Color(0.75, 0.22, 0.34), "beam_color": Color(1.0, 0.28, 0.42)},
		{"id": "smg_chrome", "weapon_id": "rapid_smg", "name": "Platinum Surge", "rarity": "Epic", "unlock_type": "achievement", "unlock_value": "mission_specialist", "req_text": "Achievement: Mission Specialist", "body_color": Color(0.74, 0.78, 0.86), "barrel_color": Color(0.92, 0.95, 1.0), "beam_color": Color(0.32, 0.96, 1.0)},

		# Precision Railgun
		{"id": "rail_standard", "weapon_id": "precision_railgun", "name": "Cobalt Accelerator", "rarity": "Common", "unlock_type": "free", "unlock_value": 0, "req_text": "Standard Issue", "body_color": Color(0.12, 0.16, 0.28), "barrel_color": Color(0.26, 0.34, 0.56), "beam_color": Color(0.45, 0.85, 1.0)},
		{"id": "rail_gold", "weapon_id": "precision_railgun", "name": "Marksman Gold", "rarity": "Epic", "unlock_type": "achievement", "unlock_value": "headshot_master", "req_text": "Achievement: Headshot Master", "body_color": Color(0.45, 0.34, 0.10), "barrel_color": Color(0.95, 0.78, 0.25), "beam_color": Color(1.0, 0.92, 0.35)},
		{"id": "rail_prism", "weapon_id": "precision_railgun", "name": "Prism Ascendant", "rarity": "Legendary", "unlock_type": "level", "unlock_value": 5, "req_text": "Reach Player Level 5", "body_color": Color(0.22, 0.28, 0.45), "barrel_color": Color(0.45, 0.92, 1.0), "beam_color": Color(1.0, 0.35, 0.88)},
	]


static func get_ability_upgrades() -> Array[Dictionary]:
	return [
		{"id": "nova_condenser", "hero_id": "hero_nova", "ability_id": "energy_blast", "name": "Plasma Condenser", "desc": "Reduces Energy Blast cooldown by 12% (2.5s -> 2.2s) in PvE modes.", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "cooldown_mult": 0.88, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 0.0},
		{"id": "nova_overcharge", "hero_id": "hero_nova", "ability_id": "energy_blast", "name": "Nova Overcharge", "desc": "Boosts Energy Blast impact damage by 15% (35 -> 40) in PvE modes.", "unlock_type": "missions", "unlock_value": 2, "req_text": "Complete 2 Story Missions", "cooldown_mult": 1.0, "damage_mult": 1.15, "radius_bonus": 0.0, "duration_bonus": 0.0},

		{"id": "volt_coil", "hero_id": "volt_striker", "ability_id": "thunder_strike", "name": "Capacitor Coil", "desc": "Expands Thunder Strike shockwave radius by +1.2m (7.0m -> 8.2m) in PvE.", "unlock_type": "level", "unlock_value": 2, "req_text": "Reach Player Level 2", "cooldown_mult": 1.0, "damage_mult": 1.0, "radius_bonus": 1.2, "duration_bonus": 0.0},
		{"id": "volt_surge", "hero_id": "volt_striker", "ability_id": "thunder_strike", "name": "Arc Surge", "desc": "Reduces Thunder Strike cooldown by 12% (3.5s -> 3.08s) in PvE modes.", "unlock_type": "achievement", "unlock_value": "elite_hunter", "req_text": "Achievement: Elite Hunter", "cooldown_mult": 0.88, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 0.0},

		{"id": "frost_core", "hero_id": "frost_guardian", "ability_id": "frost_shield", "name": "Glacial Core", "desc": "Extends Frost Shield duration by +1.0s (4.5s -> 5.5s) in PvE modes.", "unlock_type": "level", "unlock_value": 3, "req_text": "Reach Player Level 3", "cooldown_mult": 1.0, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 1.0},
		{"id": "frost_cycle", "hero_id": "frost_guardian", "ability_id": "frost_shield", "name": "Cryo Capacitor", "desc": "Reduces Frost Shield cooldown by 12% (6.0s -> 5.28s) in PvE modes.", "unlock_type": "crystals", "unlock_value": 4, "req_text": "Collect 4 Energy Crystals", "cooldown_mult": 0.88, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 0.0},

		{"id": "shadow_weave", "hero_id": "shadow_x", "ability_id": "shadow_cloak", "name": "Phase Weave", "desc": "Extends Shadow Cloak stealth by +1.0s (4.0s -> 5.0s) in PvE modes.", "unlock_type": "level", "unlock_value": 3, "req_text": "Reach Player Level 3", "cooldown_mult": 1.0, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 1.0},
		{"id": "shadow_step", "hero_id": "shadow_x", "ability_id": "shadow_cloak", "name": "Nightstep Capacitor", "desc": "Reduces Shadow Cloak cooldown by 12% (6.5s -> 5.72s) in PvE modes.", "unlock_type": "achievement", "unlock_value": "city_explorer", "req_text": "Achievement: City Explorer", "cooldown_mult": 0.88, "damage_mult": 1.0, "radius_bonus": 0.0, "duration_bonus": 0.0},
	]


static func get_achievements() -> Array[Dictionary]:
	return [
		{"id": "alien_slayer", "title": "Alien Slayer", "desc": "Eliminate 50 hostile alien units across any mode.", "stat": "enemies_eliminated", "target": 50, "xp": 150, "glyph": "AS", "color": Color(0.18, 0.92, 1.0)},
		{"id": "elite_hunter", "title": "Elite Hunter", "desc": "Eliminate 10 shielded Elite Guardians.", "stat": "elites_eliminated", "target": 10, "xp": 200, "glyph": "EH", "color": Color(0.84, 0.35, 1.0)},
		{"id": "cosmic_survivor", "title": "Cosmic Survivor", "desc": "Reach and survive through Wave 10 in Alien Invasion Survival.", "stat": "survival_high_wave", "target": 10, "xp": 250, "glyph": "CS", "color": Color(1.0, 0.32, 0.68)},
		{"id": "boss_breaker", "title": "Boss Breaker", "desc": "Defeat THE VOID COLOSSUS.", "stat": "boss_victories", "target": 1, "xp": 250, "glyph": "BB", "color": Color(0.95, 0.25, 0.85)},
		{"id": "crystal_collector", "title": "Crystal Collector", "desc": "Recover all 6 Cosmic Energy Crystals across the campaign.", "stat": "crystals_collected", "target": 6, "xp": 300, "glyph": "CC", "color": Color(0.25, 1.0, 0.72)},
		{"id": "mission_specialist", "title": "Mission Specialist", "desc": "Complete all 6 Story Campaign missions.", "stat": "missions_completed", "target": 6, "xp": 300, "glyph": "MS", "color": Color(1.0, 0.82, 0.24)},
		{"id": "headshot_master", "title": "Headshot Master", "desc": "Score 25 precision eliminations (headshots / Railgun crits).", "stat": "precision_eliminations", "target": 25, "xp": 200, "glyph": "HM", "color": Color(1.0, 0.56, 0.18)},
		{"id": "guardian_champion", "title": "Guardian Champion", "desc": "Win 5 Guardian Showdown local 2P matches.", "stat": "showdown_wins", "target": 5, "xp": 250, "glyph": "GC", "color": Color(1.0, 0.38, 0.82)},
		{"id": "city_explorer", "title": "City Explorer", "desc": "Discover all 8 designated landmarks across both districts.", "stat": "landmarks_count", "target": 8, "xp": 200, "glyph": "CE", "color": Color(0.32, 0.88, 1.0)},
		{"id": "legendary_hero", "title": "Legendary Hero", "desc": "Reach Player Level 5.", "stat": "level", "target": 5, "xp": 350, "glyph": "LH", "color": Color(1.0, 0.88, 0.25)},
	]


static func capture_session_snapshot() -> Dictionary:
	var prog: Variant = pm()
	if not prog:
		return {"xp": 0, "kills": 0, "level": 1, "achs": [], "suits": [], "skins": []}
	var d: Dictionary = prog.data
	return {
		"xp": int(d.get("total_xp", 0)),
		"kills": int(d.get("enemies_eliminated", 0)),
		"level": int(d.get("level", 1)),
		"achs": (d.get("unlocked_achievements", []) as Array).duplicate(),
		"suits": (d.get("unlocked_suits", []) as Array).duplicate(),
		"skins": (d.get("unlocked_weapon_skins", []) as Array).duplicate(),
	}


static func diff_session_snapshot(snap: Dictionary) -> Dictionary:
	var prog: Variant = pm()
	if not prog or snap.is_empty():
		return {"xp_gained": 0, "kills_gained": 0, "level": 1, "new_achs": [], "new_rewards": []}
	var d: Dictionary = prog.data
	var xp_gained: int = maxi(0, int(d.get("total_xp", 0)) - int(snap.get("xp", 0)))
	var kills_gained: int = maxi(0, int(d.get("enemies_eliminated", 0)) - int(snap.get("kills", 0)))
	var prev_achs: Array = snap.get("achs", [])
	var new_achs: Array[String] = []
	var ach_defs: Array[Dictionary] = get_achievements()
	for aid_v in d.get("unlocked_achievements", []):
		var aid: String = String(aid_v)
		if not prev_achs.has(aid):
			var title := aid
			for a in ach_defs:
				if String(a["id"]) == aid:
					title = String(a["title"])
					break
			new_achs.append(title)
	var new_rewards: Array[String] = []
	var prev_suits: Array = snap.get("suits", [])
	for sid_v in d.get("unlocked_suits", []):
		var sid: String = String(sid_v)
		if not prev_suits.has(sid):
			for s in get_suits():
				if String(s["id"]) == sid:
					new_rewards.append("Suit: " + String(s["name"]))
					break
	var prev_skins: Array = snap.get("skins", [])
	for wid_v in d.get("unlocked_weapon_skins", []):
		var wid: String = String(wid_v)
		if not prev_skins.has(wid):
			for w in get_weapon_skins():
				if String(w["id"]) == wid:
					new_rewards.append("Weapon Skin: " + String(w["name"]))
					break
	return {
		"xp_gained": xp_gained,
		"kills_gained": kills_gained,
		"level": int(d.get("level", 1)),
		"new_achs": new_achs,
		"new_rewards": new_rewards,
	}
