class_name FleetCatalog
extends RefCounted
## v12.97 (owner brief "Put the eight friendly faction fleets into the game's systems"): the 8 factions x 9 classes
## of the faction fleet rosters (HL_<Faction>Fleet_TopDown_20261109_v1.png). Ids are lowercase faction_class
## (unity_capital, elyza_scout, imperium_destroyer, ...).
##
## What exists for each ship today:
##   - token: the ship cut out of its faction's roster sheet (tools/fleet/crop_tokens.py; the crop box is in
##     assets/fleet_tokens/fleet_crops.json). The in-space stand-in is this flat top-down token, labelled PLACEHOLDER.
##     There are NO 3D models of these 72 ships yet (no approved front/side/back views; nothing sent to Tripo).
##   - holodeck: the official one-deck plan (HL_<Faction><Class>_HoloDeck_YYYYMMDD_vN), when the owner has made it.
##   - stage: the walkable interior built from that plan (scripts/ship_interior.gd), when it has been blocked out.
## The player's own ships (Data.SHIPS: Cadet, Ranger, Lancer) and the older faction battleships (Data.FACTION_FLEET)
## are untouched.

const FACTIONS := ["Unity", "Elyza", "Solarion", "Covenant", "Savagers", "Imperium", "Orion", "Liberator"]
## v13.381 (owner brief "SOLRATH FLEET GLB"): the hostile factions with a 9-class fleet of their own. They fly it in the
## systems they hold (Data.SYSTEMS enemy_faction); kept apart from FACTIONS (the friendly fleets: dealers, holodecks,
## boarding jobs).
static var HOSTILE_FACTIONS: Array = ["Solrath"] + Data.HOSTILE_FLEET_FILES.keys()   # v13.383: + batch 2
const CLASSES := ["Capital", "Cruiser", "Destroyer", "Resupply", "TroopTransport", "Frigate", "Escort", "Scout", "Bomber"]
const CLASS_NAME := {"Capital": "Capital Ship", "Cruiser": "Cruiser", "Destroyer": "Destroyer", "Resupply": "Resupply Ship",
	"TroopTransport": "Troop Transport", "Frigate": "Frigate", "Escort": "Escort", "Scout": "Scout", "Bomber": "Bomber"}
const ROLE := {
	"Capital": "Command ship with a hangar.",
	"Cruiser": "Warship.",
	"Destroyer": "Strike warship.",
	"Resupply": "Cargo and logistics.",
	"TroopTransport": "Barracks and dropship.",
	"Frigate": "Smaller warship.",
	"Escort": "Smaller warship; screens the bigger ships.",
	"Scout": "Recon.",
	"Bomber": "Munitions; bomb bay.",
}

# ============================================================================================================
# PLACEHOLDER STATS: NOT owner-approved numbers. Scaled only by class (capitals biggest and slowest, scouts and
# bombers smallest and fastest). Every faction uses the same row for a class. Replace this table when the real
# numbers are decided; nothing else in the game reads fleet stats from anywhere else.
#   len   = length in metres in space: Data.SHIP_CLASS_LEN (v13.169: one universal length per class, every faction)
#   speed = m/s cruise   turn = rad/s   hull / shield / guns = same units as Data.SHIPS
const PLACEHOLDER_STATS := {
	"Capital":        {"len": 2448.0, "speed": 40.0,  "turn": 0.10, "hull": 9000, "shield": 6000, "guns": 24},
	"Cruiser":        {"len": 1152.0,  "speed": 60.0,  "turn": 0.18, "hull": 4000, "shield": 2600, "guns": 12},
	"Destroyer":      {"len": 920.0,  "speed": 75.0,  "turn": 0.25, "hull": 2600, "shield": 1600, "guns": 10},
	"Resupply":       {"len": 800.0,  "speed": 50.0,  "turn": 0.16, "hull": 2200, "shield": 900,  "guns": 2},
	"TroopTransport": {"len": 680.0,  "speed": 70.0,  "turn": 0.22, "hull": 1800, "shield": 900,  "guns": 4},
	"Frigate":        {"len": 600.0,  "speed": 95.0,  "turn": 0.35, "hull": 1200, "shield": 700,  "guns": 6},
	"Escort":         {"len": 440.0,  "speed": 110.0, "turn": 0.45, "hull": 800,  "shield": 500,  "guns": 4},
	"Scout":          {"len": 45.0,   "speed": 170.0, "turn": 0.9,  "hull": 240,  "shield": 160,  "guns": 2},
	"Bomber":         {"len": 30.0,   "speed": 150.0, "turn": 0.8,  "hull": 300,  "shield": 140,  "guns": 2},
}
# ============================================================================================================

## v13.357 (owner brief "ELYZA FLEET - MAP SPRITES": HL_Elyza_Fleet_Sheet.png, the top-down ships only, keyed off
## green, nose up, art untouched): the map sprites of a faction's fleet, drawn on the system map turned to each ship's
## heading.
## v13.358 (owner brief "ALL FACTION FLEETS - MAP SPRITES"): the five more sheets on Drive (HL_<Faction>_Fleet_Sheet.png,
## cut by tools/fleet/cut_map_sprites.py) add Savagers, Solarion, Orion, Liberator and Covenant. Every faction here
## also flies these sprites in space instead of the grey placeholder prism (SpaceSystem._fleet_standin). Unity and
## Imperium have no sheet (they fly their Tripo models).
const MAP_SPRITE_DIR := "res://assets/fleet_tokens/map/"
const MAP_SPRITE_FACTIONS := ["Elyza", "Savagers", "Solarion", "Orion", "Liberator", "Covenant"]
## How big each class is drawn on the map, against the capital (1.0): capital, then cruiser / troop transport /
## resupply, then destroyer / frigate / escort / bomber, the scout smallest.
const MAP_SCALE := {"Capital": 1.0, "Cruiser": 0.74, "TroopTransport": 0.7, "Resupply": 0.7, "Destroyer": 0.54, "Frigate": 0.5,
	"Escort": 0.5, "Bomber": 0.46, "Scout": 0.34}
## The owner's role line for each class (the Elyza brief), shown on the map's ship card.
const MAP_ROLE := {"Capital": "Fleet flagship.", "Cruiser": "Heavy line ship.", "Destroyer": "Attack ship.", "Resupply": "Logistics and supply.",
	"TroopTransport": "Carries troops.", "Frigate": "Mid-size warship.", "Escort": "Fleet escort.", "Scout": "Small, fast recon ship.", "Bomber": "Strike bomber."}
static func map_sprite(id: String) -> String:
	var e := get_entry(id)
	if e.is_empty() or not (str(e["faction"]) in MAP_SPRITE_FACTIONS): return ""
	var p := MAP_SPRITE_DIR + "HL_%s_%s_top.png" % [str(e["faction"]), str(e["class"])]
	return p if ResourceLoader.exists(p) else ""

const ART_DATE := "20261109"
const TOKEN_DIR := "res://assets/fleet_tokens/"
const HOLODECK_DIR := "res://assets/holodeck/"
## The official deck-plan files that existed in Homelancer Art when this was built (v1, 2026-11-09). A missing
## faction/class has no interior: its fleet entry stays a stub until the file appears (no substitute map).
const HOLODECK_FILES := [
	"HL_UnityCapital_HoloDeck_20261109_v1", "HL_UnityCruiser_HoloDeck_20261109_v1", "HL_UnityDestroyer_HoloDeck_20261109_v1",
	"HL_UnityResupply_HoloDeck_20261109_v1", "HL_UnityTroopTransport_HoloDeck_20261109_v1", "HL_UnityFrigate_HoloDeck_20261109_v1",
	"HL_UnityEscort_HoloDeck_20261109_v1", "HL_UnityScout_HoloDeck_20261109_v1", "HL_UnityBomber_HoloDeck_20261109_v1",
	"HL_ElyzaCapital_HoloDeck_20261109_v1", "HL_ElyzaCruiser_HoloDeck_20261109_v1", "HL_ElyzaDestroyer_HoloDeck_20261109_v1",
	"HL_ElyzaResupply_HoloDeck_20261109_v1", "HL_ElyzaFrigate_HoloDeck_20261109_v1",
	# v13.03 (owner: "build every one of those fleet ships ... build what we have first"): the big ships first
	"HL_ImperiumCapital_HoloDeck_20261109_v1", "HL_ImperiumCruiser_HoloDeck_20261109_v1", "HL_ImperiumDestroyer_HoloDeck_20261109_v1",
	"HL_ImperiumResupply_HoloDeck_20261109_v1", "HL_ImperiumTroopTransport_HoloDeck_20261109_v1",
	"HL_CovenantCapital_HoloDeck_20261109_v1", "HL_CovenantCruiser_HoloDeck_20261109_v1", "HL_CovenantDestroyer_HoloDeck_20261109_v1",
	"HL_CovenantResupply_HoloDeck_20261109_v1", "HL_CovenantTroopTransport_HoloDeck_20261109_v1",
]
## v13.117: ships with no deck-plan file whose main deck was COMPOSED inside the fleet token
## (v13.123: rebuilt the DERIVED_DECKS way, tools/trace/fleet_takeover.py: a traced deck of the class in the token; PROPOSED): boardable from assets/holodeck/<id>.json, map
## picture assets/holodeck/<id>_plan.jpg. The official HoloDeck pointer stays empty.
const COMPOSED := [
	"solarion_capital", "solarion_cruiser", "solarion_destroyer", "solarion_resupply", "solarion_trooptransport",
	"solarion_frigate", "solarion_escort", "solarion_scout",
	"savagers_capital", "savagers_cruiser", "savagers_destroyer", "savagers_resupply", "savagers_trooptransport",
	"savagers_frigate", "savagers_escort", "savagers_scout",
]
## v13.120 (owner: "build every one of those fleet ships"): ships with no official HoloDeck file get their deck from the
## nearest traced ship of their class, fitted to their own token (tools/trace/fleet_derive.py). Their map picture is
## assets/holodeck/<id>_plan.jpg (the token on the plan frame); "holodeck" (the official file name) stays empty.
const DERIVED_DECKS := [
	"orion_capital", "orion_cruiser", "orion_destroyer", "orion_resupply", "orion_trooptransport", "orion_frigate", "orion_escort", "orion_scout",
	"liberator_capital", "liberator_cruiser", "liberator_destroyer", "liberator_resupply", "liberator_trooptransport", "liberator_frigate", "liberator_escort", "liberator_scout",
	"imperium_frigate", "imperium_escort", "imperium_scout", "elyza_trooptransport", "elyza_escort", "elyza_scout",
	"covenant_frigate", "covenant_escort", "covenant_scout",
]
## How a faction's own systems show its fleet (FleetCatalog.spawn_plan): where each class sits.
##   patrol = slow loop well out from the station; screen = tighter loop near the station;
##   docked = parked beside the station (a visitor); traffic = runs the station-planet lane.
const PRESENCE := {"Capital": "patrol", "Cruiser": "patrol", "Destroyer": "patrol", "Frigate": "screen", "Escort": "screen",
	"Resupply": "docked", "TroopTransport": "docked", "Scout": "traffic", "Bomber": "traffic"}

## v13.389: the classes a faction's fleet has (the enemy fleets drop Data.HOSTILE_DROP_CLASSES).
static func classes_of(faction: String) -> Array:
	if faction in HOSTILE_FACTIONS: return CLASSES.filter(func(c): return not c in Data.HOSTILE_DROP_CLASSES)
	return CLASSES
static func id_of(faction: String, cls: String) -> String: return "%s_%s" % [faction.to_lower(), cls.to_lower()]

static var _all := {}
## Every entry, keyed by id (72).
static func all() -> Dictionary:
	if not _all.is_empty(): return _all
	for f in FACTIONS:
		for c in CLASSES:
			var id := id_of(f, c)
			var hd := "HL_%s%s_HoloDeck_%s_v1" % [f, c, ART_DATE]
			var has_hd: bool = hd in HOLODECK_FILES
			var stage := "%s%s.json" % [HOLODECK_DIR, id]
			_all[id] = {
				"id": id, "name": "%s %s" % [f, CLASS_NAME[c]], "faction": f, "class": c, "role": ROLE[c],
				"holodeck": (hd + ".png") if has_hd else "",                     # the official file name (Drive: Homelancer Art)
				"holodeck_res": (HOLODECK_DIR + hd + ".jpg") if has_hd else ((HOLODECK_DIR + id + "_plan.jpg") if (id in COMPOSED or id in DERIVED_DECKS) else ""),
				"stage": stage if (has_hd or id in COMPOSED or id in DERIVED_DECKS) and FileAccess.file_exists(stage) else "",
				"sheet": "HL_%sFleet_TopDown_%s_v1.png" % [f, ART_DATE],
				"token": TOKEN_DIR + "%s.png" % id,
				"stats": PLACEHOLDER_STATS[c], "stats_placeholder": true,
				"presence": PRESENCE[c],
				"is_capital": c == "Capital",   # v13.357
				"map_sprite": (MAP_SPRITE_DIR + "HL_%s_%s_top.png" % [f, c]) if f in MAP_SPRITE_FACTIONS else "",
			}
	return _all

static func get_entry(id: String) -> Dictionary: return all().get(id, hostile_all().get(id, {}))

static var _hostile := {}
## The hostile fleets' entries (ids like solrath_capital): the same fields, no holodeck, token or stage yet.
static func hostile_all() -> Dictionary:
	if not _hostile.is_empty(): return _hostile
	for f in HOSTILE_FACTIONS:
		for c in classes_of(f):
			var id := id_of(f, c)
			_hostile[id] = {"id": id, "name": "%s %s" % [Data.HOSTILE_NAME.get(f, f), CLASS_NAME[c]], "faction": f, "class": c, "role": ROLE[c],
				"holodeck": "", "holodeck_res": "", "stage": "", "sheet": "HL_%s_Fleet_Sheet.png" % f, "token": "",
				"stats": PLACEHOLDER_STATS[c], "stats_placeholder": true, "presence": PRESENCE[c], "is_capital": c == "Capital",
				"map_sprite": "", "hostile": true}
	# v13.649: the machine faction's three ships you can board (its deck: assets/holodeck/<id>.json); the class that was dropped from the
	# enemy fleets (the cruiser) is only here for that job, in a stand-in hull (Data.HOSTILE_STANDIN)
	for g: String in Data.GIANT_FACTIONS:
		var f2: String = g.capitalize()
		for c in ["Capital", "Destroyer", "Cruiser"]:
			var id2 := id_of(f2, c)
			if not _hostile.has(id2):
				_hostile[id2] = {"id": id2, "name": "%s %s" % [Data.HOSTILE_NAME.get(f2, f2), CLASS_NAME[c]], "faction": f2, "class": c, "role": ROLE[c],
					"holodeck": "", "holodeck_res": "", "stage": "", "sheet": "", "token": "", "stats": PLACEHOLDER_STATS[c], "stats_placeholder": true,
					"presence": PRESENCE[c], "is_capital": false, "map_sprite": "", "hostile": true, "standin": true}
			var st2 := "%s%s.json" % [HOLODECK_DIR, id2]
			if FileAccess.file_exists(st2): _hostile[id2]["stage"] = st2
	return _hostile
## v13.140: the ShipFactory key of a fleet ship's 3D model ("unity_capital" -> "unity_fleet_capital"); has_model: its file is here
static func model_key(id: String) -> String:
	var p := id.split("_", true, 1)
	return "%s_fleet_%s" % [p[0], p[1]] if p.size() == 2 else id
static func has_model(id: String) -> bool: return ShipFactory.GLB.has(model_key(id)) or not ShipFactory.hostile_fleet(model_key(id)).is_empty()
## v13.569 (owner: the mission ship "expanded ... and I was stuck inside"): every model's hull box (half sizes: x, y, z),
## measured once offline (HL_SHIPLEN_WRITE), so a stand-in holds the real ship's whole space before its model arrives
static var _boxes := {}
static func hull_box(id: String) -> Vector3:
	if _boxes.is_empty():
		_boxes = {"_": 0}
		if FileAccess.file_exists("res://assets/fleet_tokens/hull_boxes.json"):
			var js = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fleet_tokens/hull_boxes.json"))
			if js is Dictionary: _boxes = js
	var b = _boxes.get(id)
	return Vector3(float(b[0]), float(b[1]), float(b[2])) if b is Array and (b as Array).size() == 3 else Vector3.ZERO
static var test_unready := false   # (tests) as if no model had arrived yet
static func model_ready(id: String) -> bool: return not test_unready and has_model(id) and ShipFactory.has_real_model(model_key(id))
static func of_faction(faction: String) -> Array:
	return classes_of(faction).map(func(c): return get_entry(id_of(faction, c)))
## The token-sheet crop box [x0, y0, x1, y1] (sheet pixels) of a ship, from tools/fleet/crop_tokens.py.
static var _crops := {}
static func crop(id: String) -> Array:
	if _crops.is_empty():
		var f := FileAccess.open(TOKEN_DIR + "fleet_crops.json", FileAccess.READ)
		if f: _crops = JSON.parse_string(f.get_as_text())
	var e := get_entry(id)
	if e.is_empty() or not _crops.has(e["faction"]): return []
	return (_crops[e["faction"]]["crops"] as Dictionary).get(e["class"], [])

static func with_stage() -> Array: return all().values().filter(func(e): return str(e["stage"]) != "")
static func missing_holodecks() -> Array: return all().values().filter(func(e): return str(e["holodeck"]) == "").map(func(e): return e["id"])

## The systems that fly a faction's fleet: the ones the faction owns (Data.SYSTEMS "faction"; no new systems).
static func systems_of(faction: String) -> Array:
	return Data.faction_systems(faction).filter(func(sid): return str(Data.SYSTEMS[sid].get("faction", "")) == faction)

## Dealer hook (ADDITIONAL entries only; the Cadet / Ranger / Lancer dealer list is unchanged): the station's faction
## fleet, shown below the ships for sale as "not for sale" cards. A ship with a stage gets a DECK PLAN button.
static func dealer_entries(faction: String) -> Array:
	if not faction in FACTIONS: return []
	return of_faction(faction)

## v13.383: the download pack a faction's fleet models come in (the friendly fleets and Solrath: faction_fleet; each
## batch-2 hostile faction: its own, so a phone fetches only the fleet of the system it is in).
static func pack_of(faction: String) -> String:
	if Data.HOSTILE_FLEET_FILES.has(faction): return "hostile_" + faction.to_lower()
	return "fleet_" + faction.to_lower() if Packs.PACKS.has("fleet_" + faction.to_lower()) else "faction_fleet"   # v13.535: per faction

## v13.383: the hostile faction that holds a system (its enemy_faction, held_by, or the role "Arctides home" / "Zard colony"), or "".
static func holder(sys: Dictionary) -> String:
	for f in [str(sys.get("enemy_faction", "")), str(sys.get("held_by", "")), str(sys.get("role", "")).get_slice(" ", 0)]:
		if f in HOSTILE_FACTIONS: return f
	return ""
