class_name Factions
extends RefCounted
## Job V (v1.4r): the faction records and the reputation rules. Data-driven: a faction is filled in here (and its six
## characters in Data.ROSTERS, its fighters in Data.ENEMIES) when the owner delivers its pack. Nothing here is
## Savagers-only code. Factions whose pack is not in yet keep their placeholder patrols (character_roster "").
##
## reputation_mode "normal": the faction sits on the purple -> red spectrum and shares ONE number with its rival
## (helping one side moves you toward it and away from the other). "enemy": a GRAY permanent enemy, no diplomacy.
## The four rival pairs are a first guess (the Savagers' neighbour on the map is the Liberators): one line each to change.

const DEFS := {
	"Savagers": {"faction_id": "savagers", "ui_background": "savagers", "display_name": "Savagers", "primary_color": Color(0.78, 0.25, 0.12), "secondary_color": Color(0.12, 0.11, 0.11),
		"rival_faction_id": "Liberator", "reputation_mode": "normal", "base_standing": -40.0,
		"character_roster": "Savagers", "fighter_pool": ["scrapfang", "redclaw", "ironhowl", "warboar"],
		"station_pool": ["savagers_cross_station", "HL_STATION_CrossShaped_01", "light_beacon_station"],
		"base_types": ["hidden station", "nebula hideout", "asteroid base", "underground hangar", "wreck field"],
		"environment_tags": ["desert", "wasteland", "badlands", "scrapyard", "caves", "black market", "salvage"],
		"spawn_weights": {"patrol": 6.0, "raider_group": 3.0, "scavenger_convoy": 1.0, "named": 1.0, "boss": 0.2}, "incursion": true, "replaces_patrols": true},
	"Liberator": {"faction_id": "liberator", "character_roster": "Liberator", "fighter_pool": ["liberator_cross", "liberator_fighter", "liberator_heavy"], "ui_background": "liberator", "display_name": "Liberators", "primary_color": Color(0.3, 0.75, 0.72), "secondary_color": Color(0.9, 0.92, 0.95),
		"rival_faction_id": "Savagers", "reputation_mode": "normal", "base_standing": 10.0},
	"Unity": {"faction_id": "unity", "character_roster": "Unity", "fighter_pool": ["ph_unity"], "ui_background": "unity", "display_name": "Unity", "primary_color": Color(0.78, 0.9, 0.96), "secondary_color": Color(0.2, 0.35, 0.6),
		"rival_faction_id": "Imperium", "reputation_mode": "normal", "base_standing": 10.0},
	"Imperium": {"faction_id": "imperium", "character_roster": "Imperium", "fighter_pool": ["imperium_fighter", "imperium_gunship"], "ui_background": "imperium", "display_name": "Imperium", "primary_color": Color(0.75, 0.25, 0.28), "secondary_color": Color(0.15, 0.1, 0.1),
		"rival_faction_id": "Unity", "reputation_mode": "normal", "base_standing": 10.0},
	"Elyza": {"faction_id": "elyza", "character_roster": "Elyza", "fighter_pool": ["elyza_fighter"], "ui_background": "elyza", "display_name": "Elyza", "primary_color": Color(0.45, 0.6, 0.95), "secondary_color": Color(0.85, 0.87, 0.95),
		"rival_faction_id": "Covenant", "reputation_mode": "normal", "base_standing": 10.0},
	"Covenant": {"faction_id": "covenant", "character_roster": "Covenant", "fighter_pool": ["covenant_fighter", "covenant_interceptor", "covenant_lance"], "ui_background": "covenant", "display_name": "Covenant", "primary_color": Color(0.6, 0.4, 0.85), "secondary_color": Color(0.2, 0.15, 0.3),
		"rival_faction_id": "Elyza", "reputation_mode": "normal", "base_standing": 10.0},
	"Solarion": {"faction_id": "solarion", "character_roster": "Solarion", "fighter_pool": ["ph_solarion"], "ui_background": "solarion", "display_name": "Solarion", "primary_color": Color(0.95, 0.72, 0.3), "secondary_color": Color(0.3, 0.22, 0.1),
		"rival_faction_id": "Orion", "reputation_mode": "normal", "base_standing": 10.0},
	"Orion": {"faction_id": "orion", "character_roster": "Orion", "fighter_pool": ["ph_orion"], "ui_background": "orion", "display_name": "Orion", "primary_color": Color(0.25, 0.7, 0.45), "secondary_color": Color(0.1, 0.2, 0.14),
		"rival_faction_id": "Solarion", "reputation_mode": "normal", "base_standing": 10.0},
	"Cybermorph": {"faction_id": "cybermorph", "character_roster": "Cybermorph", "fighter_pool": ["cybermorph_star", "cybermorph_fighter"], "ui_background": "cybermorphs", "display_name": "Cybermorph", "primary_color": Color(0.62, 0.64, 0.68), "secondary_color": Color(0.1, 0.1, 0.12),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0},
	# v1.4s: the other permanent-enemy factions. Outside the rival pairs; their interface art is used for captured
	# places, enemy terminals and story screens.
	"Solrath": {"faction_id": "solrath", "character_roster": "Solrath", "fighter_pool": ["solrath_blade_a", "solrath_blade_b", "solrath_batwing", "solrath_spire"], "ui_background": "solrath", "display_name": "Solrath", "primary_color": Color(0.8, 0.15, 0.2), "secondary_color": Color(0.08, 0.05, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0},
	"Gadversee": {"faction_id": "gadversee", "character_roster": "Gadversee", "fighter_pool": ["ph_gadversee"], "ui_background": "gadversee", "display_name": "Gadversee", "primary_color": Color(0.55, 0.85, 0.3), "secondary_color": Color(0.08, 0.1, 0.05),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0},
	"Arctides": {"faction_id": "arctides", "character_roster": "Arctides", "fighter_pool": ["ph_arctides"], "ui_background": "arctides", "display_name": "Arctides", "primary_color": Color(0.6, 0.8, 1.0), "secondary_color": Color(0.08, 0.12, 0.2),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0},
	"Phenom": {"faction_id": "phenom", "character_roster": "Phenom", "fighter_pool": ["phenom_fighter", "phenom_interceptor", "phenom_scout", "phenom_heavy"], "ui_background": "phenom", "display_name": "Phenom", "primary_color": Color(0.65, 0.4, 1.0), "secondary_color": Color(0.08, 0.05, 0.14),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0},
	# v12.78 (owner: "nexus, unknown, exile, zard, voidborn, nether, yezer, celeste: add these enemy factions"): permanent
	# enemies, warp / rift gates only, stand-in fighters until their ships and pilots come
	"Nexus": {"faction_id": "nexus", "character_roster": "", "fighter_pool": ["ph_nexus", "ph_nexus_heavy"], "ui_background": "nexus", "display_name": "Nexus", "primary_color": Color(0.2, 0.95, 0.9), "secondary_color": Color(0.02, 0.1, 0.12),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Nexus Collective"},
	"Unknown": {"faction_id": "unknown", "character_roster": "", "fighter_pool": ["ph_unknown", "ph_unknown_heavy"], "ui_background": "unknown", "display_name": "Unknown", "primary_color": Color(0.75, 0.75, 0.8), "secondary_color": Color(0.05, 0.05, 0.07),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Unknown"},
	"Exile": {"faction_id": "exile", "character_roster": "", "fighter_pool": ["ph_exile", "ph_exile_heavy"], "ui_background": "exile", "display_name": "Exile", "primary_color": Color(0.85, 0.6, 0.3), "secondary_color": Color(0.12, 0.08, 0.04),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Exiled Fleet"},
	"Celeste": {"faction_id": "celeste", "character_roster": "", "fighter_pool": ["ph_celeste", "ph_celeste_heavy"], "ui_background": "celeste", "display_name": "Celeste", "primary_color": Color(0.95, 0.9, 1.0), "secondary_color": Color(0.35, 0.3, 0.6),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Celestine Choir"},
	"Zard": {"faction_id": "zard", "character_roster": "", "fighter_pool": ["ph_zard", "ph_zard_heavy"], "ui_background": "zard", "display_name": "Zard", "primary_color": Color(0.55, 0.9, 0.25), "secondary_color": Color(0.08, 0.12, 0.03),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Zard Brood-Lords"},
	"Voidborn": {"faction_id": "voidborn", "character_roster": "", "fighter_pool": ["ph_voidborn", "ph_voidborn_heavy"], "ui_background": "voidborn", "display_name": "Voidborn", "primary_color": Color(0.55, 0.2, 0.9), "secondary_color": Color(0.04, 0.02, 0.08),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Voidborn"},
	"CorsairPirates": {"faction_id": "corsairpirates", "character_roster": "", "fighter_pool": ["corsairpirates_scout", "corsairpirates_bomber"], "ui_background": "corsairpirates", "display_name": "Corsair Pirates", "primary_color": Color(0.97, 0.45, 0.45), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Corsair Pirates"},   # v13.513
	"Creators": {"faction_id": "creators", "character_roster": "", "fighter_pool": ["creators_scout", "creators_bomber"], "ui_background": "creators", "display_name": "Creators", "primary_color": Color(0.98, 0.75, 0.14), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Creators"},   # v13.513
	"DriftTamers": {"faction_id": "drifttamers", "character_roster": "", "fighter_pool": ["drifttamers_scout", "drifttamers_bomber"], "ui_background": "drifttamers", "display_name": "Drift Tamers", "primary_color": Color(0.2, 0.83, 0.6), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Drift Tamers"},   # v13.513
	"EnforcerSyndicate": {"faction_id": "enforcersyndicate", "character_roster": "", "fighter_pool": ["enforcersyndicate_scout", "enforcersyndicate_bomber"], "ui_background": "enforcersyndicate", "display_name": "Enforcer Syndicate", "primary_color": Color(0.58, 0.77, 0.99), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Enforcer Syndicate"},   # v13.513
	"HeartWardens": {"faction_id": "heartwardens", "character_roster": "", "fighter_pool": ["heartwardens_scout", "heartwardens_bomber"], "ui_background": "heartwardens", "display_name": "Heart Wardens", "primary_color": Color(0.99, 0.73, 0.45), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Heart Wardens"},   # v13.513
	"HollowRequiem": {"faction_id": "hollowrequiem", "character_roster": "", "fighter_pool": ["hollowrequiem_scout", "hollowrequiem_bomber"], "ui_background": "hollowrequiem", "display_name": "Hollow Requiem", "primary_color": Color(0.65, 0.55, 0.98), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Hollow Requiem"},   # v13.513
	"Hollowfang": {"faction_id": "hollowfang", "character_roster": "", "fighter_pool": ["hollowfang_scout", "hollowfang_bomber"], "ui_background": "hollowfang", "display_name": "Hollowfang", "primary_color": Color(0.91, 0.47, 0.98), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Hollowfang"},   # v13.513
	"IronHalo": {"faction_id": "ironhalo", "character_roster": "", "fighter_pool": ["ironhalo_scout", "ironhalo_bomber"], "ui_background": "ironhalo", "display_name": "Iron Halo", "primary_color": Color(0.9, 0.91, 0.92), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Iron Halo"},   # v13.513
	"RogueDrones": {"faction_id": "roguedrones", "character_roster": "", "fighter_pool": ["roguedrones_scout", "roguedrones_bomber"], "ui_background": "roguedrones", "display_name": "Rogue Drones", "primary_color": Color(0.13, 0.83, 0.93), "secondary_color": Color(0.04, 0.04, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Rogue Drones"},   # v13.513
	"Nether": {"faction_id": "nether", "character_roster": "", "fighter_pool": ["ph_nether", "ph_nether_heavy"], "ui_background": "nether", "display_name": "Nether", "primary_color": Color(0.3, 0.85, 0.55), "secondary_color": Color(0.03, 0.08, 0.06),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Nether Court"},
	"Yezer": {"faction_id": "yezer", "character_roster": "", "fighter_pool": ["ph_yezer", "ph_yezer_heavy"], "ui_background": "yezer", "display_name": "Yezer", "primary_color": Color(1.0, 0.45, 0.7), "secondary_color": Color(0.12, 0.03, 0.08),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0, "title": "The Yezer Dominion"},
	"Kaijurai": {"faction_id": "kaijurai", "character_roster": "Kaijurai", "fighter_pool": ["kaijurai_dart", "kaijurai_heavy", "kaijurai_gunship"], "ui_background": "kaijurai", "display_name": "Kaijurai", "primary_color": Color(0.95, 0.8, 0.35), "secondary_color": Color(0.12, 0.1, 0.05),
		"rival_faction_id": "", "reputation_mode": "enemy", "base_standing": -100.0},
}

static func has(f: String) -> bool: return DEFS.has(f)
## Do this faction's own people fly ALL the patrols in its space (its placeholder raiders are gone)?
static func replaces_patrols(f: String) -> bool: return bool(DEFS.get(f, {}).get("replaces_patrols", false))
## Does this faction have fighters in the game, so its people can fly at all?
static func has_fighters(f: String) -> bool: return not (DEFS.get(f, {}).get("fighter_pool", []) as Array).is_empty()
static func def(f: String) -> Dictionary: return DEFS.get(f, {})
static func normal(f: String) -> bool: return DEFS.get(f, {}).get("reputation_mode", "") == "normal"
static func rival(f: String) -> String: return str(DEFS.get(f, {}).get("rival_faction_id", ""))
static func majors() -> Array: return DEFS.keys().filter(func(f): return normal(f))

## The systems a faction holds (from the galaxy map): territory_ids / home_systems of the record.
static func territory(f: String) -> Array:
	var out: Array = []
	for id in Data.SYSTEMS:
		if str(Data.SYSTEMS[id].get("faction", "")) == f: out.append(id)
	return out

## Full record with the computed fields the brief lists (territory_ids, home_systems, character_roster as people).
static func record(f: String) -> Dictionary:
	if not DEFS.has(f): return {}
	var d: Dictionary = (DEFS[f] as Dictionary).duplicate()
	d["territory_ids"] = territory(f)
	d["home_systems"] = d["territory_ids"].filter(func(id): return str(Data.SYSTEMS[id].get("role", "")) == "capital")
	d["characters"] = Data.ROSTERS.get(str(d.get("character_roster", "")), {}).get("pilots", [])
	return d

## One shared number per rival pair, stored under the two names in alphabetical order; + favours the first name.
static func axis_key(f: String) -> String:
	var r := rival(f)
	if r == "": return f
	return "%s|%s" % ([f, r] if f < r else [r, f])

static func _side(f: String) -> float:
	var r := rival(f)
	return 1.0 if (r == "" or f < r) else -1.0

static func standing(f: String) -> float:
	if not DEFS.has(f): return 0.0
	return clampf(float(DEFS[f]["base_standing"]) + _side(f) * float(GS.rep.get(axis_key(f), 0.0)), -Data.REP_LIMIT, Data.REP_LIMIT)

## "purple" .. "red", or "gray" for a permanent enemy. Factions with no record yet read "green".
static func band(f: String) -> String:
	if not DEFS.has(f): return "green"
	if not normal(f): return "gray"
	var v := standing(f)
	for b in Data.REP_BANDS:
		if v >= float(b[1]): return b[0]
	return "red"

static func info(f: String) -> Dictionary: return Data.REP_INFO[band(f)]
static func hostile(f: String) -> bool: return bool(Data.REP_INFO[band(f)]["hostile"])
static func hunted(f: String) -> bool: return band(f) == "red"

## Move your standing with a faction (+ helped them, - hurt them). Its rival moves the other way: same number.
static func adjust(f: String, delta: float) -> void:
	if not normal(f): return
	var k := axis_key(f)
	GS.rep[k] = clampf(float(GS.rep.get(k, 0.0)) + _side(f) * delta * (Data.REP_RIVAL_SHARE if rival(f) != "" else 1.0), -Data.REP_LIMIT * 2.0, Data.REP_LIMIT * 2.0)
	GS.changed.emit()

## v13.321: how far below neutral (0) your standing with f really is (past the -100 floor too); 0 if not below.
static func below_neutral(f: String) -> float:
	if not DEFS.has(f) or not normal(f): return 0.0
	return maxf(0.0, -(float(DEFS[f]["base_standing"]) + _side(f) * float(GS.rep.get(axis_key(f), 0.0))))

## v13.321: put your standing with f back to neutral (0). Its rival moves the other way (one shared number).
static func set_neutral(f: String) -> void:
	var d := below_neutral(f)
	if d > 0.0: adjust(f, d / (Data.REP_RIVAL_SHARE if rival(f) != "" else 1.0))

## The faction that raids this system's owner (its rival, if that rival has people and raids). "" = nobody.
static func raider_of(f: String) -> String:
	var r := rival(f)
	if r != "" and DEFS[r].get("incursion", false) and Data.ROSTERS.has(str(DEFS[r].get("character_roster", ""))): return r
	return ""

## v3.6 (owner): the faction placeholder pictures are gone; stations use their 360 rooms (hub.gd), and a plain
## backdrop until a faction's rooms are in. Kept so callers get the same shape: always neutral now.
static func hub_background(station: Dictionary, system: Dictionary) -> Dictionary:
	return {"path": "", "pack": "", "source": "neutral", "faction": owner_of(station, system)}

## Who owns a station or planet: its own "faction" if it has one, else the system's.
## v1.5l: a faction's leader (slot 06) and its coordinator (the named slot 02-04 whose role reads like handing out
## work, else slot 03). {} = no roster.
static func leader(f: String) -> Dictionary:
	for p in Data.ROSTERS.get(f, {}).get("pilots", []):
		if int(p["slot"]) == 6: return Data.roster_pilot(p["id"])
	return {}

static func coordinator(f: String) -> Dictionary:
	var pilots: Array = Data.ROSTERS.get(f, {}).get("pilots", [])
	for p in pilots:
		if int(p["slot"]) in [2, 3, 4]:
			var role := str(p.get("type", "")).to_lower()
			for h in Data.COORDINATOR_HINTS:
				if role.find(h) >= 0: return Data.roster_pilot(p["id"])
	for p in pilots:
		if int(p["slot"]) == 3: return Data.roster_pilot(p["id"])
	return {}

## v1.5l: who you meet at a station: the coordinator at every station of a main faction, the leader too at its capital.
static func people_at(station: Dictionary, system: Dictionary) -> Array:
	var f := owner_of(station, system)
	if not normal(f): return []
	var out: Array = []
	var c := coordinator(f)
	if not c.is_empty(): out.append({"role": "coordinator", "pilot": c})
	if str(system.get("role", "")) == "capital" and str(station.get("id", "")) == str(system.get("station", {}).get("id", "")):
		var l := leader(f)
		if not l.is_empty(): out.push_front({"role": "leader", "pilot": l})
	return out

static func owner_of(station: Dictionary, system: Dictionary) -> String:
	return str(station.get("faction", system.get("faction", "")))
