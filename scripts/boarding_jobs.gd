class_name BoardingJobs
## v13.02 BOARDING missions (owner, 10 Nov): "add a boarding mission to the mission [board] listing rival ships from the
## station ... the ship appears only when the mission is accepted ... 2 or 3 random spawn points a good distance from
## the station ... some hidden in nebula clouds ... bigger ships have 10 to 15 fighters depending on size" and "we are
## only boarding the big ships ... Fighters bombers those you can't board ... for now, just the big ships".
## A job = one rival fleet ship (FleetCatalog) + one of the three deck missions its deck plan has (ShipInterior):
## blow up the generator, capture the captain, rescue the hostage. Reaching the ship boards it; finishing the deck
## mission and leaving by the hangar pays. Nothing here is saved to disk yet (a job lasts until you finish, drop or quit).

const BIG := ["Capital", "Cruiser", "Destroyer", "TroopTransport", "Resupply"]   # "for now, just the big ships"
const FIGHTERS := {"Capital": 15, "Cruiser": 13, "Destroyer": 12, "TroopTransport": 11, "Resupply": 10, "Frigate": 8}
const PAY := {"Capital": 9000, "Cruiser": 7000, "Destroyer": 6000, "TroopTransport": 5000, "Resupply": 4500, "Frigate": 4000}
const GIANT_PAY := 1.5   # v13.650: the machines are the harder fight
const KIND_PAY := {"sabotage": 1.0, "capture": 1.2, "rescue": 1.35}
const KIND_TITLE := {"sabotage": "BLOW UP THE GENERATOR", "capture": "CAPTURE THE CAPTAIN", "rescue": "RESCUE THE HOSTAGE"}
## v13.135 (owner's boarding formula): cards in order to the big middle room, then out another way
const KIND_BRIEF := {"sabotage": "Board in your mech. Find the key-card guards (yellow, orange, red), reach the generator in the big middle room and blow it. The clock starts and the way you came in is blocked: find another way out.",
	"capture": "Board in your mech. Find the key-card guards (yellow, orange, red), take the captain in the big middle room. The clock starts and the way you came in is blocked: find another way out.",
	"rescue": "Board in your mech. Find the key-card guards (yellow, orange, red), free the hostage held in the big middle room. The clock starts and the way you came in is blocked: find another way out."}
const DIST := [16000.0, 19000.0, 22000.0]   # m from the station: the three places the ship can be waiting
## Owner (10 Nov): "I need to either bring the shield down or bring the ship's power down by fifty percent. When the ship
## reaches 50%, it cannot generate its shield anymore because its shield is damaged." Your shots take the ship's power
## from 100% to 50%; there the shield fails for good and you can board. It never goes below 50% (you board it, not sink it).
const SHIELD_HP := {"Capital": 900.0, "Cruiser": 700.0, "Destroyer": 600.0, "TroopTransport": 500.0, "Resupply": 450.0, "Frigate": 400.0}   # laser damage to take 100% -> 50%
const BOARD_RANGE := 260.0                  # m past the hull: this close and you are aboard

## The deck missions a ship's plan has ([] = no deck plan with missions yet).
static func kinds_of(id: String) -> Array:
	if not ShipInterior.can_open(id): return []
	var f := FileAccess.open(FleetCatalog.HOLODECK_DIR + id + ".json", FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary): return []
	return ((d as Dictionary).get("objectives", {}) as Dictionary).keys()

## built of the tabletop's finished 3D rooms
static func finished(id: String) -> bool:
	var f := FileAccess.open(FleetCatalog.HOLODECK_DIR + id + ".json", FileAccess.READ)
	return f != null and f.get_as_text().contains("\"card\":\"")

## v13.599: what a ship of the tabletop's rooms asks of you, read from its own deck: where you EJECT, how many cards, which room on which floor
static func card_brief(id: String, kind: String) -> String:
	var d = JSON.parse_string(FileAccess.get_file_as_string(FleetCatalog.HOLODECK_DIR + id + ".json"))
	var fl: Dictionary = d["board"]["fleet"]
	var tg: Dictionary = fl["targets"][kind]
	var room: Dictionary = d["board"]["rooms"][str(tg["room"])]
	var n := int(tg["key"])
	var names: Array = []
	for k in range(1, n + 1): names.append(str(ShipInterior.KEY_NAME[k]).to_lower())
	var where := "the %s on floor %d" % [str(room["label"]).to_lower(), int(round(float(room["y"][0]) / 170.0)) + 1]
	if GiantDeck.is_giant(id.split("_")[0]):   # v13.650
		return "A machine ship: every room is built for giants, so you STAY IN YOUR MECH all the way. Find the %d key-card machines (%s). %s" % [n, ", ".join(names),
			{"sabotage": "Reach %s and blow it. A clock starts: run back to the launch lock.", "capture": "Beat its commander in %s and take him, then go back to the launch lock.", "rescue": "Free the hostage in %s, then go back to the launch lock."}[kind] % where]
	var big: bool = (d["board"]["rooms"]["sbay"]["cdoors"] as Array).any(func(c): return float(c[4]) > 10.0)
	return "Board in your mech, then EJECT in the %s: the rest is on foot. Find the %d key-card guards (%s). %s" % ["hangar" if big else "launch lock", n, ", ".join(names),
		{"sabotage": "Reach %s and blow it. A clock starts: run back to the launch lock.", "capture": "Take the captain in %s, then go back to the launch lock.", "rescue": "Free the hostage in %s, then go back to the launch lock."}[kind] % where]

## The board's list at a station owned by `owner`: its rival's big ships, biggest first. A ship whose deck plan has no
## missions yet is listed but cannot be taken ("ready" false).
static func offers(sys_id: String, owner: String) -> Array:
	var rival := Factions.rival(owner)
	if rival == "" or not rival in FleetCatalog.FACTIONS: return []
	var out := offers_of(sys_id, rival)
	for g: String in Data.GIANT_FACTIONS: out += offers_of(sys_id, g.capitalize())   # v13.650: everybody's enemy: after the rival's, on every board
	return out

static func offers_of(sys_id: String, rival: String) -> Array:
	var out: Array = []
	var giant := GiantDeck.is_giant(rival)
	for e in (FleetCatalog.of_faction(rival) if not giant else ["Capital", "Destroyer", "Cruiser"].map(func(c): return FleetCatalog.get_entry(FleetCatalog.id_of(rival, c)))):
		var cls := str(e["class"])
		# v13.608 (owner: "any mission board that doesn't have a ship, we can kind of dump it because maybe it has the old kind
		# of a ship"): the board only offers ships built of the tabletop's 3D rooms. The others come back as they are built.
		if not finished(str(e["id"])): continue
		var ks := kinds_of(str(e["id"]))
		var first := str(ks[absi(hash(sys_id + str(e["id"]))) % ks.size()]) if not ks.is_empty() else ""
		# v13.599 (owner: "accept the mission ... blow the reactor, capture, or rescue"): a ship built of the tabletop's rooms offers all three jobs, not one of them
		for kind: String in ([first] + ks.filter(func(q): return str(q) != first) if finished(str(e["id"])) else [first]):
			out.append({"id": str(e["id"]), "key": str(e["id"]) + ("" if kind == first else "_" + kind), "name": str(e["name"]), "class": cls, "faction": rival, "sys": sys_id, "kind": kind, "ready": kind != "",
				"fighters": int(FIGHTERS[cls]), "pay": int(round(float(PAY[cls]) * float(KIND_PAY.get(kind, 1.0)) * (GIANT_PAY if giant else 1.0) / 100.0)) * 100,
				"title": "BOARD THE %s: %s" % [str(e["name"]).to_upper(), str(KIND_TITLE.get(kind, "DECK NOT BUILT YET"))],
				"brief": ("%s Escort: %d fighters. The ship shows up once you take the job, well away from the station." % [(card_brief(str(e["id"]), kind) if finished(str(e["id"])) else str(KIND_BRIEF[kind])), int(FIGHTERS[cls])]) if kind != ""
					else "This ship's deck plan has no missions built yet."})
	out.sort_custom(func(a, b): return int(a["pay"]) > int(b["pay"]))
	out += random_offers(sys_id, rival)
	return out

## the rival's RANDOM ship (owner, Dec 28 2026: "it can be a random one ... and you're not gonna know what's inside"): its rooms are dealt anew each time you
## take the job, and so is the outside: any of the three ships they build (deal_random, at ACCEPT). The board shows no picture and says so.
static func random_offers(sys_id: String, rival: String) -> Array:
	var out: Array = []
	if random_hulls(rival).is_empty(): return out
	for kind in ["rescue", "capture", "sabotage"]:
		out.append({"id": "%s_random" % rival.to_lower(), "key": "%s_random_%s" % [rival.to_lower(), kind], "name": "Unknown %s Ship" % rival, "class": "Cruiser", "faction": rival, "sys": sys_id, "kind": kind, "ready": true, "random": true,
			"fighters": int(FIGHTERS["Cruiser"]), "pay": int(round(float(PAY["Cruiser"]) * 1.15 * (GIANT_PAY if GiantDeck.is_giant(rival) else 1.0) * float(KIND_PAY[kind]) / 100.0)) * 100, "title": "BOARD AN UNKNOWN %s SHIP: %s" % [rival.to_upper(), str(KIND_TITLE[kind])],
			"brief": "Nobody knows which ship it is, or what is inside: both are different every time you take the job. %s Get Aurora to a terminal near the way in: she plugs in, and then she can guide you. Find the 4 key-card guards. %s Escort: unknown." % ["Every room is built for giants: stay in your mech all the way." if GiantDeck.is_giant(rival) else "Board in your mech, then EJECT in the hangar.", {
				"rescue": "Free the hostage in the detention cells, then go back to the launch lock.", "capture": "Take the captain on the bridge, then go back to the launch lock.", "sabotage": "Reach the reactor core and blow it. A clock starts: run back to the launch lock."}[kind]]})
	return out

static func random_hulls(fac: String) -> Array: return ["capital", "destroyer", "cruiser"].map(func(c): return "%s_%s" % [fac.to_lower(), c]).filter(func(id): return finished(id))
## the job as you take it: which ship it is outside, and the number its rooms are dealt from
static func deal_random(job: Dictionary) -> void:
	var hulls := random_hulls(str(job["faction"]))
	var id := str(hulls[randi() % hulls.size()])
	job["id"] = id
	job["class"] = str(FleetCatalog.get_entry(id)["class"])
	job["fighters"] = int(FIGHTERS[job["class"]])
	job["deal"] = "shuffle:ship:%s:%d" % [str(job["faction"]).to_lower(), randi()]

## The three places the ship can wait, about the station at `c`: far out on three bearings; where the system has
## nebula clouds, the first two are inside a cloud. `clouds` = [{center: Vector3, radius: float}].
## v13.139 (owner: "don't make all the missions in the same place: there are many nebula clouds, use different ones,
## random places, it keeps it interesting"): each job picks its own spot: most often inside one of the system's clouds
## (a random one, somewhere inside it), otherwise far out on a random bearing; never near the station.
static func random_point(c: Vector3, clouds: Array, rng: RandomNumberGenerator) -> Dictionary:
	var inside: Array = []
	for cl in clouds:
		if not (cl is Dictionary) or not (cl as Dictionary).has("center"): continue
		var cc = cl["center"]
		var cp: Vector3 = cc if cc is Vector3 else (Vector3(float(cc[0]), float(cc[1]) if (cc as Array).size() > 2 else 0.0, float(cc[(cc as Array).size() - 1])) if cc is Array else Vector3.ZERO)
		if cp.distance_to(c) < 9000.0: continue
		if SystemBuilder.inside_cells(cp).distance_to(cp) > 1.0: continue   # v13.146 (owner): only the clouds inside the map (not the far backdrop ones, not the border squares)
		inside.append([cp, float((cl as Dictionary).get("radius", 0.0))])
	if not inside.is_empty() and rng.randf() < 0.75:
		var pick: Array = inside[rng.randi_range(0, inside.size() - 1)]
		var r := float(pick[1]) * 0.45 * sqrt(rng.randf())
		var ang := rng.randf() * TAU
		return {"pos": SystemBuilder.inside_cells((pick[0] as Vector3) + Vector3(cos(ang) * r, rng.randf_range(-400.0, 400.0), sin(ang) * r)), "nebula": true}
	var a := rng.randf() * TAU
	var d := rng.randf_range(DIST[0], DIST[2] * 1.4)
	return {"pos": SystemBuilder.inside_cells(c + Vector3(cos(a) * d, rng.randf_range(100.0, 600.0), sin(a) * d)), "nebula": false}

static func points(sys_id: String, c: Vector3, clouds: Array) -> Array:
	var out: Array = []
	var a0 := float(absi(hash(sys_id + "_boardjob")) % 628) / 100.0
	for i in 3:
		var a := a0 + float(i) * TAU / 3.0
		out.append({"pos": c + Vector3(cos(a) * DIST[i], 180.0 + 120.0 * float(i), sin(a) * DIST[i]), "nebula": false})
	var k := 0
	for cl in clouds:
		if k >= 2: break
		if not (cl is Dictionary) or not (cl as Dictionary).has("center"): continue
		var cc = cl["center"]
		var cp: Vector3 = cc if cc is Vector3 else (Vector3(float(cc[0]), float(cc[1]) if (cc as Array).size() > 2 else 0.0, float(cc[(cc as Array).size() - 1])) if cc is Array else Vector3.ZERO)
		if cp.distance_to(c) < 9000.0: continue      # (too near the station to be "a good distance")
		out[k] = {"pos": cp, "nebula": true}
		k += 1
	return out
