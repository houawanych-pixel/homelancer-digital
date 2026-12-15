class_name Surface
extends RefCounted
## Planet surfaces as flat free-flight tiles (Star Fox all-range style), not spheres.
## A planet is a grid of square tiles (1 = moon, 2x2 = medium, 3x3 = large). Only ONE tile is ever loaded.
## Edges wrap like Pac-Man on a torus: east of the last column is column 0, north of row 0 is the last row.
## Terrain height comes from one noise field in planet coordinates, so neighbouring tiles line up; each tile's mesh
## reaches MARGIN past its edge and fog hides the end, so you never see the world stop.

const TILE := 5000.0        # playable width of a tile (m)
const MARGIN := 1600.0      # extra terrain drawn past each edge, hidden by fog
const CEILING := 2600.0     # climb above this to leave the atmosphere
const GRID_N := 128         # terrain quads per side
const EDGE := TILE * 0.5

# Biomes: height shape, colours by height, sky and fog. "sea" = water level (null = no water).
const BIOMES := {
	"ocean": {"name": "Open ocean", "amp": 260.0, "base": -140.0, "sea": 0.0, "low": Color(0.76, 0.7, 0.52), "mid": Color(0.3, 0.5, 0.28), "high": Color(0.45, 0.45, 0.42),
		"sky": Color(0.32, 0.55, 0.9), "horizon": Color(0.72, 0.82, 0.92), "fog": Color(0.7, 0.8, 0.9), "water": Color(0.08, 0.3, 0.5)},
	"coast": {"name": "Coastal city", "amp": 380.0, "base": 20.0, "sea": 0.0, "low": Color(0.8, 0.74, 0.55), "mid": Color(0.34, 0.55, 0.3), "high": Color(0.5, 0.5, 0.46),
		"sky": Color(0.3, 0.55, 0.92), "horizon": Color(0.78, 0.85, 0.92), "fog": Color(0.74, 0.82, 0.9), "water": Color(0.1, 0.34, 0.52)},
	"canyon": {"name": "Red canyon", "amp": 560.0, "base": 40.0, "sea": 0.0, "terrace": true, "detail": 1.0, "strata": 1.0,
		"low": Color(0.62, 0.36, 0.22), "mid": Color(0.74, 0.44, 0.26), "high": Color(0.8, 0.56, 0.36),
		"sky": Color(0.42, 0.6, 0.88), "horizon": Color(0.95, 0.8, 0.62), "fog": Color(0.9, 0.74, 0.58), "water": Color(0.14, 0.34, 0.36)},
	"desert": {"name": "Desert", "detail": 1.0, "strata": 1.0, "amp": 420.0, "base": 40.0, "sea": null, "low": Color(0.86, 0.7, 0.45), "mid": Color(0.8, 0.58, 0.36), "high": Color(0.62, 0.42, 0.3),
		"sky": Color(0.45, 0.62, 0.9), "horizon": Color(0.95, 0.85, 0.7), "fog": Color(0.92, 0.82, 0.66)},
	"mountains": {"name": "Mountains", "strata": 0.15, "amp": 760.0, "base": 80.0, "sea": null, "low": Color(0.35, 0.48, 0.3), "mid": Color(0.45, 0.42, 0.38), "high": Color(0.95, 0.96, 1.0),
		"sky": Color(0.3, 0.5, 0.88), "horizon": Color(0.75, 0.82, 0.92), "fog": Color(0.72, 0.78, 0.88)},
	"city": {"name": "Capital city", "amp": 300.0, "base": 30.0, "sea": 0.0, "low": Color(0.55, 0.55, 0.5), "mid": Color(0.4, 0.52, 0.34), "high": Color(0.55, 0.52, 0.48),
		"sky": Color(0.34, 0.55, 0.88), "horizon": Color(0.8, 0.84, 0.9), "fog": Color(0.76, 0.8, 0.86), "water": Color(0.12, 0.32, 0.46)},
	"forest": {"name": "Forest", "amp": 520.0, "base": 60.0, "sea": 0.0, "low": Color(0.2, 0.4, 0.2), "mid": Color(0.14, 0.34, 0.16), "high": Color(0.36, 0.4, 0.3),
		"sky": Color(0.32, 0.52, 0.85), "horizon": Color(0.7, 0.8, 0.82), "fog": Color(0.62, 0.72, 0.7), "water": Color(0.1, 0.28, 0.3)},
	"ice": {"name": "Ice sheet", "amp": 600.0, "base": 60.0, "sea": 0.0, "low": Color(0.78, 0.86, 0.94), "mid": Color(0.9, 0.94, 1.0), "high": Color(1, 1, 1),
		"sky": Color(0.5, 0.65, 0.9), "horizon": Color(0.88, 0.92, 0.98), "fog": Color(0.86, 0.9, 0.96), "water": Color(0.2, 0.4, 0.55)},
	"industrial": {"name": "Industrial zone", "amp": 320.0, "base": 30.0, "sea": null, "low": Color(0.42, 0.4, 0.38), "mid": Color(0.36, 0.34, 0.3), "high": Color(0.5, 0.46, 0.4),
		"sky": Color(0.5, 0.5, 0.52), "horizon": Color(0.7, 0.64, 0.56), "fog": Color(0.62, 0.58, 0.52)},
	"wasteland": {"name": "Wasteland", "detail": 0.6, "strata": 0.7, "amp": 480.0, "base": 30.0, "sea": null, "low": Color(0.5, 0.42, 0.32), "mid": Color(0.42, 0.36, 0.3), "high": Color(0.3, 0.26, 0.24),
		"sky": Color(0.55, 0.5, 0.48), "horizon": Color(0.8, 0.66, 0.52), "fog": Color(0.72, 0.6, 0.5)},
	"jungle": {"name": "Alien jungle", "amp": 560.0, "base": 40.0, "sea": 0.0, "low": Color(0.16, 0.42, 0.28), "mid": Color(0.2, 0.5, 0.2), "high": Color(0.3, 0.36, 0.22),
		"sky": Color(0.36, 0.6, 0.68), "horizon": Color(0.7, 0.86, 0.72), "fog": Color(0.56, 0.74, 0.6), "water": Color(0.08, 0.3, 0.26)},
	"volcanic": {"name": "Volcanic", "amp": 640.0, "base": 40.0, "sea": null, "low": Color(0.14, 0.12, 0.12), "mid": Color(0.24, 0.18, 0.16), "high": Color(0.9, 0.35, 0.12),
		"sky": Color(0.35, 0.2, 0.18), "horizon": Color(0.8, 0.42, 0.25), "fog": Color(0.45, 0.3, 0.26)},
	# v1.4l: one-tile surfaces for the planet types that had none. Colours follow the planet seen from space.
	"barren": {"name": "Barren plain", "detail": 0.4, "strata": 0.5, "amp": 210.0, "base": 40.0, "sea": null, "low": Color(0.36, 0.35, 0.37), "mid": Color(0.46, 0.45, 0.46), "high": Color(0.62, 0.6, 0.58),
		"sky": Color(0.05, 0.06, 0.1), "horizon": Color(0.3, 0.32, 0.38), "fog": Color(0.26, 0.27, 0.31)},
	"clouds": {"name": "Cloud deck", "amp": 260.0, "base": -90.0, "sea": 0.0, "detail": 0.3,
		"low": Color(0.95, 0.85, 0.66), "mid": Color(0.86, 0.68, 0.45), "high": Color(0.7, 0.5, 0.34),
		"sky": Color(0.86, 0.68, 0.42), "horizon": Color(0.98, 0.88, 0.68), "fog": Color(0.93, 0.78, 0.55), "water": Color(0.9, 0.74, 0.5)},
	"crystal": {"name": "Crystal fields", "amp": 760.0, "base": 40.0, "sea": null, "terrace": true, "detail": 0.8,
		"low": Color(0.34, 0.2, 0.55), "mid": Color(0.5, 0.4, 0.82), "high": Color(0.82, 0.9, 1.0),
		"sky": Color(0.24, 0.14, 0.42), "horizon": Color(0.7, 0.55, 0.95), "fog": Color(0.55, 0.42, 0.8)},
	"toxic": {"name": "Toxic marsh", "amp": 380.0, "base": 20.0, "sea": 0.0, "low": Color(0.42, 0.5, 0.12), "mid": Color(0.28, 0.34, 0.12), "high": Color(0.55, 0.6, 0.2),
		"sky": Color(0.4, 0.5, 0.14), "horizon": Color(0.72, 0.82, 0.3), "fog": Color(0.55, 0.66, 0.22), "water": Color(0.42, 0.6, 0.08)},
	"machine": {"name": "Machine plates", "amp": 240.0, "base": 30.0, "sea": null, "terrace": true, "detail": 0.3,
		"low": Color(0.12, 0.14, 0.2), "mid": Color(0.26, 0.28, 0.34), "high": Color(0.2, 0.7, 0.8),
		"sky": Color(0.05, 0.07, 0.11), "horizon": Color(0.16, 0.4, 0.48), "fog": Color(0.1, 0.2, 0.26)},
	# the surface of a star: a glowing magma sea with dark crust islands, under a yellow sky ("glow" = the sea shines)
	"sun": {"name": "Solar surface", "amp": 300.0, "base": -70.0, "sea": 0.0, "glow": true, "detail": 0.6,
		"low": Color(1.0, 0.72, 0.2), "mid": Color(0.75, 0.28, 0.06), "high": Color(0.22, 0.08, 0.05),
		"sky": Color(1.0, 0.72, 0.22), "horizon": Color(1.0, 0.9, 0.55), "fog": Color(1.0, 0.72, 0.28), "water": Color(1.0, 0.5, 0.08)},
}

# Planets with surfaces. tiles: row-major biome list (row 0 = north). locations: named places you can land at /
# fast-travel to (pos = metres from the tile centre, x east, y south).
static var PLANETS: Dictionary = _all_planets()
static func _all_planets() -> Dictionary:
	var out: Dictionary = CORE_PLANETS.duplicate(true)
	out.merge(SystemBuilder.suns(out))
	out.merge(SystemBuilder.planets(out))   # v1.4l: every planet has at least one tile
	out.merge(SystemBuilder.added_planets(out))   # v12.26 (owner: "I couldn't enter the atmosphere" of Haven): planets added by hand too
	# v12.66: the catalog's other worlds as the systems have them now: dropped ones gone, gas giants with no surface,
	# the rest lifeless (their own biome), moons small worlds with one dock
	var extra := {}
	for sid in Data.SYSTEMS:
		for x in (Data.SYSTEMS[sid] as Dictionary).get("more_planets", []): extra[str(x.get("id", ""))] = x
	for pid in out.keys():
		if not str(pid).contains("_planet_"): continue
		if not extra.has(pid) or bool(extra[pid].get("gas_giant", false)):
			out.erase(pid)
			continue
		var x: Dictionary = extra[pid]
		out[pid]["tiles"] = [Data.PLANET_BIOME.get(str(x.get("palette", "")), "barren")]
		if x.get("uninhabited", false): out[pid]["uninhabited"] = true
		if x.get("moon", false): out[pid]["moon"] = true
	# v12.91 (owner: "the planet's size decides its map"): small 1 tile, medium 2 x 2, large 3 x 3 (hand-made maps kept)
	var bodies := {}
	for sid in Data.SYSTEMS:
		var sy: Dictionary = Data.SYSTEMS[sid]
		if (sy.get("planet", {}) as Dictionary).has("id"): bodies[str(sy["planet"]["id"])] = sy["planet"]
		for x in sy.get("more_planets", []): bodies[str(x.get("id", ""))] = x
	for pid in out.keys():
		if CORE_PLANETS.has(pid) or bool(out[pid].get("sun", false)) or not bodies.has(pid): continue
		var sz := str(bodies[pid].get("size", ""))
		if not Data.PLANET_SIZES.has(sz): continue
		var g := int(Data.PLANET_SIZES[sz]["grid"])
		if g < 1 or g == int(out[pid]["grid"]): continue
		out[pid]["grid"] = g
		out[pid]["tiles"] = mixed_tiles(str(out[pid]["tiles"][0]), g, str(pid))
	for pid in out: _sky_docks(str(pid), out[pid])
	return out

## v12.91: a bigger world's sectors: its own ground in the first and in at least half, its neighbours in the rest
static func mixed_tiles(base: String, g: int, pid: String) -> Array:
	var mix: Array = Data.PLANET_TILE_MIX.get(base, [base])
	var out: Array = []
	for i in g * g:
		var h := absi(hash(pid + ":" + str(i)))
		out.append(base if i == 0 or h % 2 == 0 else str(mix[h % mix.size()]))
	return out

## v12.54 (owner: "too many docking stations ... a faction's planet has two: its own and the rival's, like the allies
## and rivals in space; they're sky docks, castles in the sky; enemy worlds have no dock you can use"): a planet's
## landing places: the system's own faction's SKY PORT and its rival's AIR DOCK (the two hand-made ones kept where a
## world has them), far apart. An enemy world has none. Each gets its "faction".
const ALLY_FACTIONS := ["Unity", "Imperium", "Liberator", "Covenant", "Orion", "Solarion", "Elyza", "Savagers"]
static func planet_sides(pid: String, P: Dictionary) -> Array:   # [own faction, rival faction] ([] = an enemy world)
	var sid := str(P.get("system", ""))
	var sy: Dictionary = Data.SYSTEMS.get(sid, {})
	if sy.is_empty() or SystemBuilder.is_enemy_space(sy) or str(sy.get("faction", "")) in ["Kaijurai", "Cybermorph", "Enemy"]: return []
	var own := str(sy.get("faction", ""))
	if not own in ALLY_FACTIONS: own = ALLY_FACTIONS[absi(hash(sid)) % ALLY_FACTIONS.size()]
	var riv := str((sy.get("rival", {}) as Dictionary).get("faction", ""))
	if riv == "" or riv == own or not riv in ALLY_FACTIONS:
		var pool: Array = ALLY_FACTIONS.filter(func(f): return f != own)
		riv = pool[absi(hash(sid + "|rival")) % pool.size()]
	return [own, riv]

static func _sky_docks(pid: String, P: Dictionary) -> void:
	if bool(P.get("sun", false)): return
	var sides := planet_sides(pid, P)
	var locs: Array = P.get("locations", [])
	if sides.is_empty() or bool(P.get("uninhabited", false)):   # (v12.66: nobody lives on the lifeless worlds: no docks)
		P["locations"] = []
		return
	var g := int(P.get("grid", 1))
	var keep: Array = []
	var hand: Array = locs.filter(func(l): return str(l.get("role", "")).to_lower().find("capital") >= 0 or str(l.get("role", "")).to_lower().find("spaceport") >= 0)
	var rest: Array = locs.filter(func(l): return not hand.has(l))
	if not hand.is_empty(): keep.append(hand[0])
	rest.reverse()   # (the last of the others is the rival's)
	for l in rest:
		if keep.size() >= 2: break
		if keep.is_empty() or int(l["tile"]) != int(keep[0]["tile"]) or g == 1: keep.append(l)
	var nm := str(P.get("name", pid))
	while keep.size() < 2:
		var i := keep.size()
		var t := 0 if i == 0 else (g * g - 1 if g > 1 else 0)
		var pos := Vector2(-1400.0, 900.0) if i == 0 else Vector2(1500.0, -1100.0)
		keep.append({"id": "%s_dock%d" % [pid, i], "name": "%s %s" % [sides[i], "Sky Port" if i == 0 else "Air Dock"], "kind": "planet",
			"role": "%s sky dock" % sides[i], "tile": t, "pos": pos, "desc": "%s's floating dock over %s." % [sides[i], nm]})
	for i in 2:
		keep[i]["faction"] = sides[i]
		keep[i]["sky"] = true
		if i == 1 and str(keep[i].get("role", "")).find("dock") < 0: keep[i]["role"] = "%s air dock (rival)" % sides[1]
	if bool(P.get("moon", false)):   # v12.66: a gas giant's moon: one small dock, its own side's
		keep = keep.slice(0, 1)
		keep[0]["name"] = "%s Moonbase" % str(P.get("name", nm))
		keep[0]["role"] = "%s moon dock" % sides[0]
	P["locations"] = keep
const CORE_PLANETS := {
	"new_terra": {"name": "New Terra", "system": "solara", "grid": 3,
		"tiles": ["ocean", "coast", "desert", "mountains", "city", "forest", "ice", "industrial", "canyon"],
		"locations": [
			{"id": "port_meridian", "name": "Port Meridian", "kind": "planet", "role": "Capital city", "tile": 4, "pos": Vector2(0, 600),
				"desc": "New Terra's capital. Shipyards, traders and the colonial government."},
			{"id": "saltmarsh", "name": "Saltmarsh Docks", "kind": "planet", "role": "Coastal trade city", "tile": 1, "pos": Vector2(-700, 300),
				"desc": "Fishing fleets and cargo haulers on the northern coast."},
			{"id": "dust_flats", "name": "Dust Flats Colony", "kind": "planet", "role": "Mining colony", "tile": 2, "pos": Vector2(400, -500),
				"desc": "Ore diggers in the red desert. Raiders like their payroll."},
			{"id": "ridgeback", "name": "Ridgeback Base", "kind": "planet", "role": "Military base", "tile": 3, "pos": Vector2(-300, 0),
				"desc": "Unity garrison high in the western range."},
			{"id": "iron_foundry", "name": "Iron Foundry", "kind": "planet", "role": "Mission zone", "tile": 7, "pos": Vector2(500, 400),
				"desc": "Abandoned smelters. Pirates hide gunships in the stacks."},
		]},
	# Stars you can fly into (the sun sphere in space is the way in). One small tile that wraps onto itself, nothing on
	# it yet. "sun": the heat drains shield then hull unless the ship has a heat shield (see space.gd).
	"solara_sun": {"name": "Solara's Star", "system": "solara", "grid": 1, "tiles": ["sun"], "locations": [], "sun": true},
	"vega_sun": {"name": "Vega's Star", "system": "vega", "grid": 1, "tiles": ["sun"], "locations": [], "sun": true},
	"eden_prime": {"name": "Eden Prime", "system": "vega", "grid": 2,
		"tiles": ["jungle", "coast", "volcanic", "jungle"],
		"locations": [
			{"id": "verdant_terrace", "name": "Verdant Terrace", "kind": "planet", "role": "Spaceport city", "tile": 1, "pos": Vector2(0, 300),
				"desc": "Terraced landing pads above the jungle canopy."},
			{"id": "ashfall", "name": "Ashfall Outpost", "kind": "planet", "role": "Mission zone", "tile": 2, "pos": Vector2(-400, -300),
				"desc": "Research station on the lava plains. Corsairs raid it."},
		]},
}

static var _noise := {}   # planet id -> FastNoiseLite
static var _ridge := {}
static var _mesh_cache := {} # "planet|tile" -> ArrayMesh

## v13.366: a Breath of the Wild test world (smooth painted land, wind grass, haze; no block ground outside its cities)?
## v13.375 (owner: test one, then "roll it out to the whole world"; blocks shelved): every world has the Breath of the
## Wild land now (Data.BOTW_ALL), except any in Data.BOTW_EXCLUDE; blocks stay only on city squares.
static func botw(planet_id: String) -> bool:
	if planet_id in Data.BOTW_PLANETS: return true
	return Data.BOTW_ALL and not (planet_id in Data.BOTW_EXCLUDE) and PLANETS.has(planet_id) and not is_sun(planet_id)
## How green a tile's land is painted (meadow on its flats): 1 green land, a little on hills and coasts, 0 elsewhere.
static func green_land(planet_id: String, tile: int) -> float:
	var kind := str(PLANETS[planet_id]["tiles"][tile])
	if Data.CITY_LAND.has(kind): return 1.0
	return {"mountains": 0.7, "canyon": 0.15}.get(kind, 0.0)

static func is_sun(planet_id: String) -> bool:
	return bool(PLANETS.get(planet_id, {}).get("sun", false))

static func has_surface(planet_id: String) -> bool:
	return PLANETS.has(planet_id)

static func grid(planet_id: String) -> int:
	return maxi(1, int(PLANETS.get(planet_id, {}).get("grid", 1)))   # v13.384: an unknown world is one square (was an error every frame, gigabytes of log)

static func biome(planet_id: String, tile: int) -> Dictionary:
	if not PLANETS.has(planet_id): return BIOMES.values()[0]   # v13.384 (same)
	return BIOMES[PLANETS[planet_id]["tiles"][tile]]

static func tile_name(planet_id: String, tile: int) -> String:
	var g := grid(planet_id)
	return "%s · SECTOR %s%d · %s" % [PLANETS[planet_id]["name"].to_upper(), "ABCDEFG"[tile / g], tile % g + 1, biome(planet_id, tile)["name"].to_upper()]

## Neighbour across an edge, wrapping around (dir: Vector2i(±1,0) east/west, (0,±1) south/north).
static func neighbour(planet_id: String, tile: int, dir: Vector2i) -> int:
	var g := grid(planet_id)
	var c := posmod(tile % g + dir.x, g)
	var r := posmod(tile / g + dir.y, g)
	return r * g + c

## Which tile you fall into when entering from space at `d` (unit vector from the planet centre).
static func tile_from_direction(planet_id: String, d: Vector3) -> int:
	var g := grid(planet_id)
	var lon := atan2(d.x, d.z)
	var lat := asin(clampf(d.y, -1.0, 1.0))
	var c := clampi(int(floor((lon + PI) / TAU * g)), 0, g - 1)
	var r := clampi(int(floor((0.5 - lat / PI) * g)), 0, g - 1)
	return r * g + c

## Where inside that tile (local x east, z south, metres) the entry point lies, so you come out over the same spot.
static func local_from_direction(planet_id: String, d: Vector3) -> Vector2:
	var g := grid(planet_id)
	var lon := atan2(d.x, d.z)
	var lat := asin(clampf(d.y, -1.0, 1.0))
	var fx := clampf((lon + PI) / TAU * g, 0.0, g - 0.001)
	var fz := clampf((0.5 - lat / PI) * g, 0.0, g - 0.001)
	return Vector2((fx - floorf(fx) - 0.5) * TILE * 0.9, (fz - floorf(fz) - 0.5) * TILE * 0.9)

## The reverse: which way out of the planet a tile faces (for climbing back to orbit).
static func direction_from_tile(planet_id: String, tile: int) -> Vector3:
	var g := grid(planet_id)
	var lon := (float(tile % g) + 0.5) / g * TAU - PI
	var lat := (0.5 - (float(tile / g) + 0.5) / g) * PI * 0.8
	return Vector3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat)).normalized()

static func locations_in(planet_id: String, tile: int) -> Array:
	return PLANETS[planet_id]["locations"].filter(func(l): return int(l["tile"]) == tile)

static func location(planet_id: String, loc_id: String) -> Dictionary:
	for l in PLANETS[planet_id]["locations"]:
		if l["id"] == loc_id: return l
	return {}

static func _n(planet_id: String) -> FastNoiseLite:
	if not _noise.has(planet_id):
		var n := FastNoiseLite.new()
		n.seed = hash(planet_id)
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.00042
		n.fractal_octaves = 5
		_noise[planet_id] = n
		var r := FastNoiseLite.new()
		r.seed = hash(planet_id) + 7
		r.frequency = 0.0006
		r.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		r.fractal_octaves = 4
		_ridge[planet_id] = r
	return _noise[planet_id]

## Ground height at local tile coordinates (x east, z south of the tile centre).
static func height(planet_id: String, tile: int, x: float, z: float) -> float:
	var g := grid(planet_id)
	return sample(planet_id, float(tile % g) * TILE + x, float(tile / g) * TILE + z)[0]

## Height and colour anywhere on the planet (planet metres; tile c's centre is at c * TILE).
## Seamless everywhere by construction:
##  - one noise field for the whole planet, and across the wrap line (east of the last column = column 0) the noise
##    is cross-faded with its copy one planet-width away, so the heights meet exactly;
##  - each biome is pure in the middle 60 % of its tile and blends into its neighbour's shape and colour over the
##    outer 20 % on each side, so crossing a border never shows a cliff or colour line.
## Returns [height, Color (alpha = how much of the ground texture's own colour to show)].
static func sample(planet_id: String, gx: float, gz: float) -> Array:
	var g := grid(planet_id)
	var wp := float(g) * TILE
	var u := fposmod(gx + EDGE, wp)
	var w := fposmod(gz + EDGE, wp)
	var bz := TILE * 0.5
	var su := _smooth((u - (wp - bz)) / bz)
	var sw := _smooth((w - (wp - bz)) / bz)
	var nr := _nr(planet_id, u, w) * (1.0 - su) * (1.0 - sw)
	if su > 0.0: nr += _nr(planet_id, u - wp, w) * su * (1.0 - sw)
	if sw > 0.0: nr += _nr(planet_id, u, w - wp) * (1.0 - su) * sw
	if su > 0.0 and sw > 0.0: nr += _nr(planet_id, u - wp, w - wp) * su * sw
	# biome weights from the four nearest tile centres
	var cx := u / TILE - 0.5
	var cz := w / TILE - 0.5
	var c0 := floori(cx)
	var r0 := floori(cz)
	var tx := _smooth((cx - c0 - 0.3) / 0.4)
	var tz := _smooth((cz - r0 - 0.3) / 0.4)
	var h := 0.0
	var col := Color(0, 0, 0, 0)
	var al := Vector3.INF
	var sea_w := 0.0
	for k in 4:
		var wx := tx if k % 2 == 1 else 1.0 - tx
		var wz := tz if k >= 2 else 1.0 - tz
		var wt := wx * wz
		if wt <= 0.0001: continue
		var t := posmod(r0 + (1 if k >= 2 else 0), g) * g + posmod(c0 + (k % 2), g)
		var bd: Dictionary = biome(planet_id, t)
		var hb: Array = _biome_height(bd, nr.x, nr.y)
		var ak: float = float(Data.TERRAIN_ALIEN.get(str(PLANETS[planet_id]["tiles"][t]), 0.0))
		if ak > 0.0 and not BlockField.force and not BlockField.regions_test:   # v12.7 (owner: "amazing terrain ... high drop-off cliffs, canyons, mountains that bend"): the sculpt
			if al == Vector3.INF: al = _alien_blend(planet_id, u, w, wp, su, sw)
			var amp: float = float(bd["amp"])
			hb[0] = float(hb[0]) + ak * (al.x * amp * Data.ALIEN_RIDGE + al.y * amp * Data.ALIEN_MESA - al.z * amp * Data.ALIEN_CANYON)
			hb[1] = _biome_col(bd, float(hb[0]))   # (the colour follows the sculpted height: canyon floors low, crests high)
		if not BlockField.force and not BlockField.regions_test:   # v12.32 (owner): moons get craters, deserts dunes
			var land := str(PLANETS[planet_id]["tiles"][t])
			var crk: float = float(Data.GEO_CRATERS.get(land, 0.0))
			var duk: float = float(Data.GEO_DUNES.get(land, 0.0))
			if crk > 0.0: hb[0] = float(hb[0]) + crk * _craters(planet_id, u, w, wp)
			if duk > 0.0: hb[0] = float(hb[0]) + duk * _dunes(u, w, wp, nr.x)
			if crk > 0.0 or duk > 0.0: hb[1] = _biome_col(bd, float(hb[0]))
		h += hb[0] * wt
		col += (hb[1] as Color) * wt
		if bd["sea"] != null and not bd.get("glow", false): sea_w += wt   # (v13.375: lakes only where the land has water)
	# v13.367 (owner: "we gotta make the water, the trees, everything"): lakes and ponds in the lowlands of a
	# Breath of the Wild world (the sea level is 0: the land dips under it in soft round basins)
	if botw(planet_id) and sea_w > 0.0 and not BlockField.force and not BlockField.regions_test: h = lerpf(h, _lakes(u, w, wp, h), sea_w)
	# flatten the ground under settlements (looked up in the tile that contains this point)
	var tc := (floori(w / TILE) % g) * g + floori(u / TILE) % g
	var lx := u - floorf(u / TILE) * TILE - EDGE
	var lz := w - floorf(w / TILE) * TILE - EDGE
	for l in (locations_in(planet_id, tc) if not BlockField.enabled() else []):   # (v1.7c: with blocks, pads float instead)
		var d := Vector2(lx, lz).distance_to(l["pos"])
		if d < 900.0:
			var kk := clampf((d - 450.0) / 450.0, 0.0, 1.0)
			h = lerpf(pad_height(planet_id, tc), h, kk * kk)
	# v11.92 (owner: "no building sits on water ... it should sit into a voxel land"): a flat pad of land under each
	# faction base, above the sea, so the smooth ground and the voxel blocks (built from this height) are solid there
	if not _no_pads:
		for bp: Array in base_pads(planet_id):
			if int(bp[0]) != tc: continue
			var dd := Vector2(lx, lz).distance_to(bp[1])
			var r: float = float(bp[2])
			if dd < r * 1.8:
				var kb := clampf((dd - r) / (r * 0.8), 0.0, 1.0)
				h = lerpf(float(bp[3]), h, kb * kb * (3.0 - 2.0 * kb))
	# v13.275 (owner: "the city shouldn't be a flat slab pressed on the hills: blend into the land"): the ground meets the
	# city's street level at its edge and eases back to the land's own over Data.CITY_SLOPE (inside: the street level,
	# just under it so the blocks built from this come out at the street)
	if Data.CITIES and not _no_city and CityPlan.is_city_tile(planet_id, tc):
		var cr := CityPlan.rect(planet_id, tc)
		var rr := Rect2(-EDGE + cr.position.x * Data.BLOCK_REGION, -EDGE + cr.position.y * Data.BLOCK_REGION, cr.size.x * Data.BLOCK_REGION, cr.size.y * Data.BLOCK_REGION)
		var q := Vector2(clampf(lx, rr.position.x, rr.end.x), clampf(lz, rr.position.y, rr.end.y))
		var room := minf(minf(rr.position.x + EDGE, EDGE - rr.end.x), minf(rr.position.y + EDGE, EDGE - rr.end.y))   # (room to the tile's edge: it eases back before it, no cliff at the border)
		var slope := clampf(room * 0.3, 120.0, Data.CITY_SLOPE)
		var apron := clampf(room - slope, 0.0, Data.CITY_APRON if not CityPlan.is_town(planet_id, tc) else Data.CITY_APRON * 0.3)
		var dc := maxf(0.0, q.distance_to(Vector2(lx, lz)) - apron)   # v13.348: a flat apron round it first
		if dc < slope:
			var kc := clampf(dc / slope, 0.0, 1.0)
			h = lerpf(CityPlan.ground(planet_id, tc) - Data.BLOCK_MARGIN - 0.01, h, kc * kc * (3.0 - 2.0 * kc))
	return [h, col]

## Lakes: where a soft wave pattern (whole waves round the planet, so it meets across the wrap line) peaks, the low
## land sinks to Data.BOTW_LAKE_DEPTH under the sea level; higher land is left alone (no dry pits on the hills).
static func _lakes(u: float, w: float, wp: float, h: float) -> float:
	var f1 := TAU * maxf(1.0, round(wp * Data.BOTW_LAKE_FREQ / TAU)) / wp
	var f2 := TAU * maxf(1.0, round(wp * Data.BOTW_LAKE_FREQ * 1.7 / TAU)) / wp
	var n := 0.5 + 0.3 * sin(u * f1 + 0.7) * sin(w * f1 * 1.13 + 1.9) + 0.2 * sin(u * f2 - w * f2 + 0.4)
	var lk := smoothstep(Data.BOTW_LAKES.x, Data.BOTW_LAKES.y, n) * (1.0 - smoothstep(Data.BOTW_LAKE_LOW.x, Data.BOTW_LAKE_LOW.y, h))
	if lk <= 0.0: return h
	return lerpf(h, minf(h, -Data.BOTW_LAKE_DEPTH), lk)

static var _no_city := false   # (v13.275: while the city's own street level is being worked out from the bare land)

## v12.32 (owner: "on the moon should have more like craters"): impact craters, a bowl with a raised rim, big ones
## (90-240 m across... radius) and small ones, scattered by a hash of the cell so they're the same every visit and meet
## across the wrap line (the cells divide the planet's width).
static func _ih(a: int, b: int, c: int) -> int:
	var x := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	x = ((x >> 13) ^ x) * 1274126177
	return absi(x ^ (x >> 16))

static func _craters(planet_id: String, u: float, w: float, wp: float) -> float:
	var out := 0.0
	var seed_i := hash(planet_id)
	for spec in [[625.0, 90.0, 240.0, 0.7, 0.42], [250.0, 22.0, 70.0, 0.55, 0.4]]:
		var cs: float = spec[0]
		var nc := int(round(wp / cs))
		var ci := floori(u / cs)
		var cj := floori(w / cs)
		for dj in [-1, 0, 1]:
			for di in [-1, 0, 1]:
				var a: int = ci + di
				var b: int = cj + dj
				var hs := _ih(posmod(a, nc), posmod(b, nc), seed_i + int(cs))
				if float(hs & 1023) / 1023.0 > float(spec[3]): continue
				var r: float = lerpf(float(spec[1]), float(spec[2]), float((hs >> 10) & 1023) / 1023.0)
				var hs2 := _ih(hs, 7, 11)
				var px := (a + 0.25 + 0.5 * float(hs2 & 1023) / 1023.0) * cs
				var pz := (b + 0.25 + 0.5 * float((hs2 >> 10) & 1023) / 1023.0) * cs
				var k := Vector2(u - px, w - pz).length() / r
				if k > 1.8: continue
				var depth: float = r * float(spec[4])
				if k < 1.0: out += depth * (0.35 - (1.0 - k * k))
				else: out += depth * 0.35 * exp(-pow((k - 1.0) / 0.28, 2.0))
	return out

## v12.32 (owner: "a small desert ... will have more dunes"): long wind-blown ridges, wave counts whole across the planet
## so they meet at the wrap line.
static func _dunes(u: float, w: float, wp: float, n: float) -> float:
	var k1 := roundf(wp / 190.0)
	var k2 := roundf(wp / 410.0)
	var a := TAU * (k1 * u + k2 * w) / wp + n * 3.0
	var b := TAU * (roundf(wp / 620.0) * u - roundf(wp / 900.0) * w) / wp
	var ridge := pow(0.5 + 0.5 * sin(a), 2.2)
	return 34.0 * ridge * (0.6 + 0.4 * sin(b)) + 6.0 * sin(b * 3.0)

static var _no_pads := false
static var _base_pad_cache := {}   # planet id -> [[tile, Vector2 tile-local, radius, height]]
## The faction bases' pads on this planet (Data.PLANET_BASES; the system whose main world it is), worked out once:
## each at its spot on tile 0, at the ground's own height there (never below Data.BASE_PAD_MIN_H, over the sea).
## v11.96 (owner: "every planet has bases with Armored Core tunnels ... 2 at the minimum, 3 or 4 at the most"): the
## facilities on a world, on its first sector: the faction's own bases first (Data.PLANET_BASES), then bunker entrances
## (the base parts) up to 2-4 in all. Each: {name, file, side, difficulty 1..4, spot (sector-local x, z)}. Seeded.
static var _fac_cache := {}
static func facility_sites(planet_id: String) -> Array:
	if _fac_cache.has(planet_id): return _fac_cache[planet_id]
	var sid := ""
	for k in Data.SYSTEMS:
		if str((Data.SYSTEMS[k].get("planet", {}) as Dictionary).get("id", "")) == planet_id: sid = k
	var pname := planet_id.replace("_planet", "").replace("_", " ").capitalize()
	if sid != "": pname = str(Data.SYSTEMS[sid]["planet"].get("name", pname))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("facilities:" + planet_id)
	# v12.54 (owner: "Armored Core facility bases, hidden on the terrain ... 3x3: three each for the two factions (six);
	# 2x2: two each; one tile: one each; spaced well apart; enemy worlds: only enemy facilities"): a mission for one side
	# sends you to the other side's
	var P: Dictionary = PLANETS.get(planet_id, {})
	var g := int(P.get("grid", 1))
	var sides := planet_sides(planet_id, P)
	# v13.257 (owner: "we can't flood it: a one-tile world gets one random base, a bigger one maybe two"): a faction's
	# bases on a world: one on a one-tile world, two on a bigger one (an enemy world: only theirs)
	var per := 1 if g <= 1 else 2
	var owners: Array = []
	if sides.is_empty():
		var ef := str((Data.SYSTEMS.get(sid, {}) as Dictionary).get("faction", "Enemy"))
		for i in per: owners.append(ef if ef != "" else "Enemy")
	else:
		for i in per:
			owners.append(sides[0])
			owners.append(sides[1])
	var out: Array = []
	var hand: Array = Data.PLANET_BASES.get(sid, [])
	var words := ["Deep Works", "Old Mine", "Sump Bunker", "Signal Vault", "Foundry Shaft", "Cold Store", "Relay Bunker", "Pit Station", "Ice Vault", "Deep Silo"]
	for i in owners.size():
		var f: String = owners[i]
		if i < hand.size():
			out.append({"name": str(hand[i][1]), "file": str(hand[i][0]), "side": str(hand[i][2]), "faction": f})
		else:
			out.append({"name": "%s %s" % [pname, words[(i + rng.randi() % 3) % words.size()]], "file": "HL_Asset_BunkerPillar", "side": "faction", "bunker": true, "faction": f})
	var tiles: Array = []
	for t in g * g: tiles.append(t)
	var placed: Array = []   # [tile, spot]
	var dock_spots: Array = []
	for l in P.get("locations", []): dock_spots.append([int(l["tile"]), l["pos"] as Vector2])
	for i in out.size():
		out[i]["difficulty"] = clampi(1 + i / 2 + (1 if sides.is_empty() else 0), 1, 5)   # v13.244: an enemy faction's world: one harder (level 5 at the top)
		var t: int = tiles[(i * 5 + absi(hash(planet_id)) % tiles.size()) % tiles.size()]
		var spot := Vector2.ZERO
		for tries in 30:   # hidden somewhere on the land, well apart from the others and the docks
			spot = Vector2(rng.randf_range(-EDGE + 900.0, EDGE - 900.0), rng.randf_range(-EDGE + 900.0, EDGE - 900.0))
			var ok := true
			for q in placed + dock_spots:
				if int(q[0]) == t and (q[1] as Vector2).distance_to(spot) < Data.FACILITY_GAP: ok = false
			if ok: break
		if i == 0 and hand.size() > 0 and not CityPlan.in_city(planet_id, t, Data.BASE_SPOTS[0], Data.CITY_BASE_CLEAR): spot = Data.BASE_SPOTS[0]
		var guard := 0
		while CityPlan.in_city(planet_id, t, spot, Data.CITY_BASE_CLEAR) and guard < 40:   # v13.274: never on a city square
			spot = Vector2(rng.randf_range(-EDGE + 900.0, EDGE - 900.0), rng.randf_range(-EDGE + 900.0, EDGE - 900.0))
			guard += 1
		placed.append([t, spot])
		out[i]["tile"] = t
		out[i]["spot"] = spot
		out[i]["planet"] = planet_id
	_fac_cache[planet_id] = out
	return out

## v12.3 (owner: "we're not about castles ... you don't need to stretch it out ... just connectors, like a walkway into
## the next building ... 3 pieces is good enough: the tower and 2 little extensions that move into it ... this is the
## future"): a bunker facility is its tower with two walkway sections (the long low gun-battery piece, unstretched)
## running into it from two sides: straight through, an L, or a wide V, turned to its own bearing.
## Each part: [file, offset (x, z), width (m), turn, stretch (x, y, z)]; the tower comes first.
static func compound(site: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bunker3:" + str(site.get("name", "")))
	var W: float = Data.BUNKER_WIDTH
	var turn := rng.randf() * TAU
	var spread: float = [PI, PI * 0.5, PI * 2.0 / 3.0][rng.randi() % 3]
	# v12.88 (owner: "those garages, those are facilities on the planet terrain"): a facility's main building is the
	# bunker tower or one of the three Tripo garages (Data.FACILITY_MAIN), each with its gun batteries running out
	var mains: Array = Data.FACILITY_MAIN
	var main: Array = mains[rng.randi() % mains.size()]
	var mw: float = W * float(main[1])
	if Data.FACILITY_ONE_ASSET != "":   # v13.384 (owner, Dec 2: "just keep one, not the longer pieces attached ... one asset, proper size: some are smaller, some bigger"): one building, one size
		return [[Data.FACILITY_ONE_ASSET, Vector2.ZERO, Data.FACILITY_ONE_W, turn, Vector3.ONE]]
	var out: Array = [[str(main[0]), Vector2.ZERO, mw, turn, Vector3.ONE]]
	var lw := W * Data.BUNKER_WALK_W
	for k in 2:
		var a := turn + (0.0 if k == 0 else spread)
		var dir := Vector2(cos(a), sin(a))
		var off := dir * (mw * 0.46 + lw * 0.5 - W * 0.06)   # (its end tucked into the main building's side)
		out.append(["HL_Asset_GunBattery", off, lw, atan2(-dir.y, dir.x), Vector3.ONE])   # its long side running out from the tower
	return out

static func base_pads(planet_id: String) -> Array:
	if _base_pad_cache.has(planet_id): return _base_pad_cache[planet_id]
	_base_pad_cache[planet_id] = []
	var list: Array = facility_sites(planet_id)
	if list.is_empty(): return []
	var out: Array = []
	_no_pads = true
	for i in list.size():
		var spot: Vector2 = list[i]["spot"]
		var hs := 0.0
		for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			hs += height(planet_id, int(list[i].get("tile", 0)), spot.x + o.x * Data.BASE_PAD_R * 0.6, spot.y + o.y * Data.BASE_PAD_R * 0.6)
		out.append([int(list[i].get("tile", 0)), spot, Data.BASE_PAD_R, maxf(hs / 5.0, Data.BASE_PAD_MIN_H)])
	_no_pads = false
	_base_pad_cache[planet_id] = out
	return out

static func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## v12.7: the alien sculpt at a point: x = bent ridges (warped, sharp crests that curve into arcs), y = mesa steps
## (0..2: plateaus with sheer drop-off cliffs), z = canyons (0..1: deep cuts with steep walls and flat floors).
static var _alien_n := {}
static func _alien_at(planet_id: String, x: float, z: float) -> Vector3:
	if not _alien_n.has(planet_id):
		var mk := func(seed_add: int, f: float, t: int, oct: int) -> FastNoiseLite:
			var q := FastNoiseLite.new()
			q.seed = hash(planet_id) + seed_add
			q.noise_type = t
			q.frequency = f
			q.fractal_octaves = oct
			return q
		_alien_n[planet_id] = [mk.call(31, Data.ALIEN_WARP_FREQ, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 2), mk.call(57, Data.ALIEN_RIDGE_FREQ, FastNoiseLite.TYPE_SIMPLEX, 3),
			mk.call(83, Data.ALIEN_MESA_FREQ, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 2), mk.call(101, Data.ALIEN_CANYON_FREQ, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 2)]
	var nz: Array = _alien_n[planet_id]
	var W: float = Data.ALIEN_WARP
	var wx := (nz[0] as FastNoiseLite).get_noise_2d(x, z) * W
	var wz := (nz[0] as FastNoiseLite).get_noise_2d(x + 5311.0, z - 2917.0) * W
	var rr := 1.0 - absf((nz[1] as FastNoiseLite).get_noise_2d(x + wx, z + wz))
	var ridge := _smooth((clampf(rr, 0.0, 1.0) - 0.55) / 0.45)   # (broad crests that rise in a curve, not needles)
	ridge = ridge * ridge
	var mv := (nz[2] as FastNoiseLite).get_noise_2d(x + wx * 0.4, z + wz * 0.4)
	var mesa := _smooth((mv - 0.12) / 0.06) + _smooth((mv - 0.38) / 0.06)
	var cv := absf((nz[3] as FastNoiseLite).get_noise_2d(x + wx * 0.7, z + wz * 0.7))
	var canyon := 1.0 - _smooth((cv - 0.035) / 0.05)
	return Vector3(ridge, mesa, canyon)

static func _alien_blend(planet_id: String, u: float, w: float, wp: float, su: float, sw: float) -> Vector3:
	var a := _alien_at(planet_id, u, w) * (1.0 - su) * (1.0 - sw)   # (cross-faded over the wrap line, like the base noise)
	if su > 0.0: a += _alien_at(planet_id, u - wp, w) * su * (1.0 - sw)
	if sw > 0.0: a += _alien_at(planet_id, u, w - wp) * (1.0 - su) * sw
	if su > 0.0 and sw > 0.0: a += _alien_at(planet_id, u - wp, w - wp) * su * sw
	return a

static func _nr(planet_id: String, x: float, z: float) -> Vector2:
	return Vector2(_n(planet_id).get_noise_2d(x, z), (_ridge[planet_id] as FastNoiseLite).get_noise_2d(x, z))

## One biome's height and colour from the shared noise (n: rolling, r: ridged).
static func _biome_height(b: Dictionary, n: float, r: float) -> Array:
	var amp: float = b["amp"]
	var base: float = b["base"]
	var h: float
	if b.get("terrace", false):
		# canyon country: flat-topped mesas in steps with sheer walls, winding river channels on the floor
		var v := clampf(n * 0.62 + 0.5 + maxf(0.0, r) * 0.25, 0.0, 1.0)
		var t := clampf((v - 0.4) / 0.6, 0.0, 1.0) * 3.0
		var stepped := floorf(t) + _smooth((t - floorf(t) - 0.6) / 0.4)
		h = base + stepped / 3.0 * amp
		if v < 0.4: h = base - 70.0 * _smooth((0.4 - v) / 0.12)
	else:
		# v1.5h: ridges squared (rounded crests instead of needles), a bigger share for mountain country, and the
		# highest ground eased off so peaks broaden instead of spiking
		var rr := maxf(0.0, r)
		var ridge: float = Data.TERRAIN_RIDGE_HIGH if amp >= Data.TERRAIN_RIDGE_AMP else Data.TERRAIN_RIDGE_LOW
		var lift := n * amp + rr * rr * amp * ridge * 2.0
		var cap: float = amp * Data.TERRAIN_PEAK_EASE
		if lift > cap: lift = cap + (lift - cap) * 0.45
		h = base + lift
	return [h, _biome_col(b, h)]

## A biome's ground colour at a height (low -> mid -> high).
static func _biome_col(b: Dictionary, h: float) -> Color:
	var amp: float = b["amp"]
	var base: float = b["base"]
	var lo := base - amp * (0.2 if b.get("terrace", false) else 0.6)
	var hi := base + amp * 1.1
	var k := clampf((h - lo) / maxf(1.0, hi - lo), 0.0, 1.0)
	var c: Color = (b["low"] as Color).lerp(b["mid"], clampf(k * 2.0, 0.0, 1.0)) if k < 0.5 else (b["mid"] as Color).lerp(b["high"], clampf(k * 2.0 - 1.0, 0.0, 1.0))
	c.a = float(b.get("detail", 0.0))
	return c

## v13.240 (owner: "let's put a base on the floating land dock, expand the land to fit"): a port's floating island also
## carries the world's base (Data.PLANET_BASES, the first that isn't hostile), beside the pad; the island grows to hold
## both. pad_base(): {file, at (tile-local x/z of the base's middle)} or {}; island_shape(): [centre, radius].
static func pad_base(planet_id: String, l: Dictionary) -> Dictionary:
	if not Data.PAD_ISLAND_BASE: return {}
	if capitol_port(planet_id, l): return {}   # v13.306 (owner: "get rid of the base on that docking platform; model a dome on it")
	var sys := str(PLANETS.get(planet_id, {}).get("system", ""))
	var list: Array = Data.PLANET_BASES.get(sys, [])
	var pick: Array = []
	for b in list:
		if str(b[2]) != "hostile":
			pick = b
			break
	if pick.is_empty(): return {}
	var a := float(absi(hash(str(l.get("id", ""))) % 360)) * PI / 180.0   # (each port its own side)
	var off := Data.PAD_RADIUS + Data.PAD_BASE_GAP + Data.PAD_BASE_WIDTH * 0.5
	return {"file": str(pick[0]), "name": str(pick[1]), "at": (l["pos"] as Vector2) + Vector2(cos(a), sin(a)) * off}
## v13.304-306: a city's port is the capitol's overwatch: its disc and the dome on it.
static func capitol_port(planet_id: String, l: Dictionary) -> bool:
	return Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, int(l.get("tile", -1)))
## The overwatch's dome (tile-local x, z of its middle), beside the landing pad on the far side of the disc.
static func deck_dome(planet_id: String, l: Dictionary) -> Vector2:
	var sh := island_shape(planet_id, l)
	var p2: Vector2 = l["pos"]
	var c: Vector2 = sh[0]
	return c + (c - p2).normalized() * float(sh[1]) * Data.DOME_AT
static func island_shape(planet_id: String, l: Dictionary) -> Array:
	var p2: Vector2 = l["pos"]
	if capitol_port(planet_id, l):   # the disc: the pad on one side, the dome on the other
		var a := float(absi(hash(str(l.get("id", ""))) % 360)) * PI / 180.0
		return [p2 + Vector2(cos(a), sin(a)) * Data.DECK_SHIFT, Data.DECK_R]
	var pb := pad_base(planet_id, l)
	if pb.is_empty(): return [p2, Data.PAD_ISLAND_RADIUS]
	var q: Vector2 = pb["at"]
	return [(p2 + q) * 0.5, p2.distance_to(q) * 0.5 + maxf(Data.PAD_RADIUS, Data.PAD_BASE_WIDTH * 0.5) + Data.PAD_ISLAND_RIM]

static var _pad_cache := {}
## v1.7c: the top of the floating island the landing pads stand on: a clear PAD_ISLAND_CLEAR over the highest ground
## under any pad on the tile (the old flat-ground pad height when blocks are off).
static func pad_top(planet_id: String, tile: int) -> float:
	if not BlockField.enabled(): return pad_height(planet_id, tile)
	var key := "%s|%d" % [planet_id, tile]
	if _pad_cache.has(key): return _pad_cache[key]
	var hm := pad_height(planet_id, tile) - Data.PAD_ISLAND_CLEAR
	var g := grid(planet_id)
	var ox := float(tile % g) * TILE
	var oz := float(tile / g) * TILE
	for l in locations_in(planet_id, tile):
		var sh := island_shape(planet_id, l)
		var p2: Vector2 = sh[0]
		var r := float(sh[1]) + 40.0
		for j in 13:
			for i in 13:
				var q := p2 + Vector2(-r + i * r / 6.0, -r + j * r / 6.0)
				hm = maxf(hm, float(sample(planet_id, ox + q.x, oz + q.y)[0]))
	if biome(planet_id, tile)["sea"] != null: hm = maxf(hm, 0.0)
	var clear: float = Data.CAPITOL_DECK_CLEAR if Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, tile) else Data.PAD_ISLAND_CLEAR   # v13.304 (owner: "elevated high in the sky"): a capitol's landing deck rides high up its tower
	var top := ceilf((hm + clear) / 5.0) * 5.0
	_pad_cache[key] = top
	return top

## How far the island's underside hangs at distance d from its middle (0 outside it).
static func island_depth(d: float, rad := Data.PAD_ISLAND_RADIUS) -> float:
	if d >= rad: return 0.0
	var k := d / rad
	return 6.0 + Data.PAD_ISLAND_DEPTH * (rad / Data.PAD_ISLAND_RADIUS) * (1.0 - k * k)

## The floating pad island over a tile-local point: [top, bottom], or [] where there is none.
static func island_at(planet_id: String, tile: int, x: float, z: float) -> Array:
	if not BlockField.enabled(): return []
	for l in locations_in(planet_id, tile):
		var sh := island_shape(planet_id, l)
		var d := Vector2(x, z).distance_to(sh[0])
		if d < float(sh[1]) + (Data.DECK_RIM if Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, tile) else 0.0):
			var top := pad_top(planet_id, tile)
			if Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, tile): return [top, top - Data.DECK_T - (50.0 if d < float(sh[1]) * 0.88 else 0.0)]   # v13.305: the disc (and its rings under the middle)
			return [top, top - island_depth(d, float(sh[1]))]
	return []

static func pad_height(planet_id: String, tile: int) -> float:
	var b := biome(planet_id, tile)
	return maxf(float(b["base"]) + 25.0, 30.0 if b["sea"] != null else -INF)

## Water shows in a tile if it or a neighbour has sea (so blended shorelines near borders stay wet). Sea level is 0.
static func has_water(planet_id: String, tile: int) -> bool:
	if biome(planet_id, tile)["sea"] != null: return true
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if biome(planet_id, neighbour(planet_id, tile, d))["sea"] != null: return true
	return false

# ---------------------------------------------------------------- v1.5h water
## The sea: rolling waves (sums of moving sines, no textures), deep water darker than the shallows, a turquoise rim
## and white foam where it meets the land (the depth below each vertex is baked into the mesh's colour), the sky in it
## at low angles (fresnel) and a sun glint. Works in the gl_compatibility renderer (no depth or screen texture).
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;
uniform vec3 deep_col : source_color = vec3(0.03, 0.16, 0.3);
uniform vec3 shallow_col : source_color = vec3(0.12, 0.5, 0.55);
uniform vec3 sky_col : source_color = vec3(0.6, 0.75, 0.9);
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform float wave_h = 1.6;
uniform float wave_speed = 1.0;
uniform float foam_depth = 7.0;
uniform float shallow_depth = 45.0;
varying float depth;
varying vec3 wpos;
float wave(vec2 p, vec2 d, float f, float sp, float t) { return sin(dot(p, d) * f + t * sp); }
float waves(vec2 p, float t) {
	return wave(p, normalize(vec2(1.0, 0.3)), 0.021, 1.1, t) * 0.5 + wave(p, normalize(vec2(-0.4, 1.0)), 0.034, 1.5, t) * 0.3
		+ wave(p, normalize(vec2(0.7, -0.8)), 0.061, 2.2, t) * 0.15 + wave(p, normalize(vec2(-1.0, -0.2)), 0.13, 3.1, t) * 0.06;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth = COLOR.r * 255.0;
	float t = TIME * wave_speed;
	VERTEX.y += waves(wpos.xz, t) * wave_h * clamp(depth / 12.0, 0.15, 1.0);
}
void fragment() {
	if (depth < 0.05) discard;   // v1.8g: no sea under dry land (a hole dug in the blocks shows its own bottom, not a flat sea)
	float t = TIME * wave_speed;
	vec2 p = wpos.xz;
	float e = 1.5;
	float hx = waves(p + vec2(e, 0.0), t) - waves(p - vec2(e, 0.0), t);
	float hz = waves(p + vec2(0.0, e), t) - waves(p - vec2(0.0, e), t);
	// fine ripples on top of the swell
	float r1 = sin(p.x * 0.37 + p.y * 0.21 + t * 4.0) + sin(p.x * -0.29 + p.y * 0.41 + t * 3.3);
	vec3 n = normalize(vec3(-hx * wave_h * 0.6 - r1 * 0.03, 2.0 * e, -hz * wave_h * 0.6 - r1 * 0.03));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float sh = 1.0 - smoothstep(0.0, shallow_depth, depth);
	vec3 col = mix(deep_col, shallow_col, sh * sh);
	vec3 v = normalize(-VERTEX);
	float fres = pow(1.0 - clamp(dot(NORMAL, v), 0.0, 1.0), 4.0);
	col = mix(col, sky_col, fres * 0.75);
	// shore foam: a band at the waterline that breathes with the waves
	float fb = 1.0 - smoothstep(0.0, foam_depth, depth + sin(t * 1.3 + p.x * 0.05 + p.y * 0.04) * 1.5);
	float fn = 0.5 + 0.5 * sin(p.x * 0.9 + t * 2.0) * sin(p.y * 0.8 - t * 1.7);
	float foam = clamp(fb * (0.55 + 0.6 * fn), 0.0, 1.0);
	ALBEDO = mix(col, vec3(0.95, 0.97, 1.0), foam);
	ROUGHNESS = mix(0.08, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = mix(0.78, 0.97, clamp(depth / shallow_depth, 0.0, 1.0)) + foam * 0.2;
	ALPHA = clamp(ALPHA, 0.0, 1.0);
}
"""
static var _water_shader: Shader
static func water_material(b: Dictionary, clear := false) -> ShaderMaterial:
	if _water_shader == null:
		_water_shader = Shader.new()
		_water_shader.code = WATER_SHADER
	var m := ShaderMaterial.new()
	m.shader = _water_shader
	var wc: Color = b.get("water", Color(0.1, 0.3, 0.45))
	m.set_shader_parameter("deep_col", wc.darkened(0.45))
	m.set_shader_parameter("shallow_col", wc.lightened(0.25).lerp(Color(0.2, 0.7, 0.68), 0.35))
	m.set_shader_parameter("sky_col", (b.get("horizon", Color(0.7, 0.8, 0.9)) as Color))
	m.set_shader_parameter("wave_h", Data.WATER_WAVE_H)
	m.set_shader_parameter("wave_speed", Data.WATER_WAVE_SPEED)
	m.set_shader_parameter("foam_depth", Data.WATER_FOAM_DEPTH)
	m.set_shader_parameter("shallow_depth", Data.WATER_SHALLOW_DEPTH)
	if clear:   # v13.367: Breath of the Wild water: clear turquoise shallows, deep teal, calmer waves
		m.set_shader_parameter("deep_col", Data.BOTW_WATER_DEEP)
		m.set_shader_parameter("shallow_col", Data.BOTW_WATER_SHALLOW)
		m.set_shader_parameter("shallow_depth", 14.0)
		m.set_shader_parameter("wave_h", Data.WATER_WAVE_H * 0.35)
		m.set_shader_parameter("foam_depth", 2.5)
	return m

static var _water_cache := {}
## The sea's grid for one tile: WATER_GRID x WATER_GRID quads; each vertex's colour holds the sea depth below it
## (0..255 m in red), taken from the same height field as the terrain, so the foam sits exactly on the shoreline.
static func _water_mesh(planet_id: String, tile: int) -> ArrayMesh:
	var key := "%s|%d" % [planet_id, tile]
	if _water_cache.has(key): return _water_cache[key]
	var n: int = Data.WATER_GRID
	var size := TILE + MARGIN * 2.0
	var g := grid(planet_id)
	var ox := float(tile % g) * TILE
	var oz := float(tile / g) * TILE
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			var x := -size * 0.5 + size * float(i) / float(n)
			var z := -size * 0.5 + size * float(j) / float(n)
			var gh: float = sample(planet_id, ox + x, oz + z)[0]
			verts.append(Vector3(x, 0.0, z))
			norms.append(Vector3.UP)
			cols.append(Color(clampf(-gh, 0.0, 255.0) / 255.0, 0, 0, 1))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_water_cache[key] = am
	return am

static var _terrain_mat: ShaderMaterial
static func terrain_material(strata: float) -> Material:
	if not ResourceLoader.exists("res://assets/terrain/ground_albedo.jpg"):
		# planet pack not mounted (download failed): plain vertex colours still fly fine
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.roughness = 0.95
		return plain
	if _terrain_mat == null:
		_terrain_mat = ShaderMaterial.new()
		_terrain_mat.shader = load("res://assets/terrain/terrain.gdshader")
		_terrain_mat.set_shader_parameter("detail_tex", load("res://assets/terrain/ground_albedo.jpg"))
		_terrain_mat.set_shader_parameter("detail_nrm", load("res://assets/terrain/ground_normal.png"))
		# big soft bumps: 'render clouds' noise baked into a tiling normal map at load time
		var nt := NoiseTexture2D.new()
		nt.width = 512
		nt.height = 512
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 6.0
		var fn := FastNoiseLite.new()
		fn.frequency = 0.012
		fn.fractal_octaves = 5
		nt.noise = fn
		_terrain_mat.set_shader_parameter("cloud_nrm", nt)
	var m := _terrain_mat.duplicate() as ShaderMaterial
	m.set_shader_parameter("strata", strata if strata >= 0.0 else 0.1)
	return m

## v13.366: the painted look for a test world: the same terrain shader with soft wrapped light (no harsh black
## shadows) and lush meadow colour on the flat green ground: big light and dark patches like wind on a field.
static var _paint_shader: Shader
static func paint_material(strata: float) -> Material:
	var m := terrain_material(strata)
	if not (m is ShaderMaterial): return m
	if _paint_shader == null:
		var code: String = (load("res://assets/terrain/terrain.gdshader") as Shader).code
		code = code.replace("render_mode diffuse_lambert,", "render_mode diffuse_lambert_wrap,")
		code = code.replace("uniform float cliff_rock = 0.0;", "uniform float cliff_rock = 0.0;\nuniform float green_land = 0.0;\nuniform vec3 meadow_a = vec3(0.25, 0.40, 0.15);\nuniform vec3 meadow_b = vec3(0.47, 0.56, 0.22);\nuniform sampler2DArray g_tex : source_color, filter_linear_mipmap, repeat_enable;\nuniform vec3 g_grass_avg = vec3(0.36, 0.36, 0.063);")
		code = code.replace("	ALBEDO = col;", """	// v13.366: meadow: soft painted greens drifting across the land on the flat (cliffs keep their stone)
	float flat_g = (1.0 - smoothstep(0.55, 0.9, slope)) * green_land;
	float pa = sin(wpos.x * 0.004 + sin(wpos.z * 0.003) * 2.0) * 0.5 + 0.5;
	float pb = sin(wpos.z * 0.011 - wpos.x * 0.007) * 0.5 + 0.5;
	vec3 meadow = mix(meadow_a, meadow_b, pa * 0.7 + pb * 0.3) * (0.92 + 0.16 * lum);
	col = mix(col, meadow, flat_g * 0.92);
	// v13.371 (owner: "here looks cheap"): painted ground textures on green land: grass with its own painted
	// detail (kept in the meadow's colours), patches of forest floor and worn dirt, bare rock on the steep faces
	// (seen from the side, so cliffs don't stretch). Two scales mixed so the tiling never shows.
	if (green_land > 0.01) {
		vec2 gu = wpos.xz / 11.0;
		vec3 tg = mix(texture(g_tex, vec3(gu, 0.0)).rgb, texture(g_tex, vec3(gu * 0.19 + 0.31, 0.0)).rgb, 0.4) / g_grass_avg;
		vec3 tf = mix(texture(g_tex, vec3(gu * 0.8, 1.0)).rgb, texture(g_tex, vec3(gu * 0.17 + 0.57, 1.0)).rgb, 0.35);
		vec3 td = mix(texture(g_tex, vec3(gu * 0.9, 2.0)).rgb, texture(g_tex, vec3(gu * 0.21 + 0.13, 2.0)).rgb, 0.35);
		vec2 ru = vec2(wpos.x + wpos.z, wpos.y * 1.3) / 16.0;
		vec3 tr = mix(texture(g_tex, vec3(ru, 3.0)).rgb, texture(g_tex, vec3(wpos.xz / 16.0, 3.0)).rgb, 1.0 - slope);
		float near_g = clamp(1.0 - length(VERTEX) / 2200.0, 0.0, 1.0);
		vec3 grass = meadow * mix(vec3(1.0), tg, 0.75 * near_g);
		float fpatch = smoothstep(0.55, 0.8, sin(wpos.x * 0.006 + 1.7) * sin(wpos.z * 0.0052 - 0.6) * 0.5 + 0.5 + 0.25 * sin(wpos.x * 0.021 + wpos.z * 0.017));
		float dpatch = smoothstep(0.62, 0.86, sin(wpos.x * 0.009 - 0.4) * sin(wpos.z * 0.0077 + 1.2) * 0.5 + 0.5 + 0.2 * sin(wpos.x * 0.033 - wpos.z * 0.027)) + smoothstep(0.55, 0.75, slope) * 0.45;
		vec3 ground = mix(grass, tf * 0.85, fpatch * 0.55);
		ground = mix(ground, td, clamp(dpatch, 0.0, 1.0) * 0.8);
		ground = mix(ground, tr * vec3(0.92, 0.88, 0.8) * mix(vec3(1.0), meadow / 0.4, 0.25), smoothstep(0.72, 0.97, slope));   // rock only on real cliffs; grassy slopes stay green
		col = mix(col, ground, green_land);
	}
	ALBEDO = col;""")
		_paint_shader = Shader.new()
		_paint_shader.code = code
	var pm := (m as ShaderMaterial).duplicate() as ShaderMaterial
	pm.shader = _paint_shader
	var gt := ground_layers()
	if gt != null: pm.set_shader_parameter("g_tex", gt)
	return pm

## v13.376 (owner's picture: New Terra all white on the phone): the four painted ground textures as ONE texture array
## (layers grass, forest floor, dirt, rock). As four separate textures the ground shader asked for more texture slots
## than a phone browser (WebGL) gives a shader, so phones didn't draw the ground at all.
static var _ground_layers: Texture2DArray
static func ground_layers() -> Texture2DArray:
	if _ground_layers != null: return _ground_layers
	var imgs: Array[Image] = []
	for k in ["grass", "forest", "dirt", "rock"]:
		var tp := "res://assets/nature/ground/%s.jpg" % k
		if not ResourceLoader.exists(tp): return null
		var im: Image = (load(tp) as Texture2D).get_image()
		if im.is_compressed(): im.decompress()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGBA8)
		if im.get_width() != 512 or im.get_height() != 512: im.resize(512, 512)
		im.generate_mipmaps()
		imgs.append(im)
	_ground_layers = Texture2DArray.new()
	_ground_layers.create_from_images(imgs)
	return _ground_layers

## Build everything visible in one tile under a new root node (terrain, water, settlements, landmarks).
static func build_tile(planet_id: String, tile: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Tile_%d" % tile
	var b := biome(planet_id, tile)
	var key := "%s|%d" % [planet_id, tile]
	if not _mesh_cache.has(key): _terrain_mesh(planet_id, tile)
	var terrain := MeshInstance3D.new()
	terrain.mesh = _mesh_cache[key]
	terrain.name = "Terrain"
	terrain.material_override = paint_material(float(b.get("strata", 0.1))) if botw(planet_id) else terrain_material(float(b.get("strata", 0.1)))
	if botw(planet_id) and terrain.material_override is ShaderMaterial: (terrain.material_override as ShaderMaterial).set_shader_parameter("green_land", green_land(planet_id, tile))
	if terrain.material_override is ShaderMaterial: (terrain.material_override as ShaderMaterial).set_shader_parameter("cliff_rock", float(Data.TERRAIN_ALIEN.get(str(PLANETS[planet_id]["tiles"][tile]), 0.0)))   # v12.7: alien cliffs are bare stone
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(terrain)
	if has_water(planet_id, tile):
		var w := MeshInstance3D.new()
		if b.get("glow", false):   # magma: it gives off its own light (a flat glowing sea, as before)
			var pm := PlaneMesh.new()
			pm.size = Vector2(TILE + MARGIN * 2.0, TILE + MARGIN * 2.0)
			w.mesh = pm
			var wm := StandardMaterial3D.new()
			wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wm.albedo_color = Color(b["water"], 0.93)
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			w.material_override = wm
		else:
			w.mesh = _water_mesh(planet_id, tile)   # v1.5h: a grid that knows how deep the sea is at each point (shore foam, shallows)
			w.material_override = water_material(b, botw(planet_id))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.position.y = 0.0
		w.name = "Water"
		root.add_child(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for l in locations_in(planet_id, tile): _settlement(root, planet_id, tile, l, rng)
	for c in wrap_corners(planet_id, tile): _corner_cloud(root, planet_id, tile, c, rng)
	if PLANETS[planet_id]["tiles"][tile] in ["desert", "mountains", "wasteland", "volcanic", "industrial", "ice"]:
		_landmarks(root, planet_id, tile, rng)
	if CityPlan.is_city_tile(planet_id, tile):   # v13.272: the city's far skyline
		var cr := CityPlan.rect(planet_id, tile)
		var cm := StandardMaterial3D.new()
		cm.vertex_color_use_as_albedo = true
		cm.roughness = 0.8
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for rz in cr.size.y:
			for rx in cr.size.x:
				var r := cr.position + Vector2i(rx, rz)
				var mesh := CityPlan.skyline_mesh(planet_id, tile, r)
				if mesh == null: continue
				var ci := MeshInstance3D.new()
				ci.name = "City_%d_%d" % [r.x, r.y]
				ci.mesh = mesh
				ci.material_override = cm
				ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(ci)
				var tws := CityPlan.towers(planet_id, tile, r)   # v13.302: the megatowers, seen from far away
				if not tws.is_empty():
					var fb: Array = CityTowers.build(tws, CityTowers.bridges_for(tws, absi(hash("%s|%d|%s|bridges" % [planet_id, tile, str(r)]))), true)
					var tm := MeshInstance3D.new()
					tm.name = "FarTowers"
					tm.mesh = fb[0]
					tm.material_override = CityTheme.material(planet_id)   # (v13.394: the world's colours)
					tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					ci.add_child(tm)
		if Data.CITY_DRESS:   # v13.354 (owner's picture): street lamps, banners, bollards, cherry trees
			for dz in cr.size.y:
				for dx in cr.size.x: root.add_child(CityDress.build(planet_id, tile, cr.position + Vector2i(dx, dz)))
		var links: Array = CityTowers.city_links(planet_id, tile)   # v13.304: skyways, glass tunnels, the capitol
		if not (links[0] as Array).is_empty():
			var lmi := MeshInstance3D.new()
			lmi.name = "CityLinks"
			lmi.mesh = CityTowers.build([], links[0], false)[0]
			lmi.material_override = CityTheme.material(planet_id)   # (v13.394: the world's colours)
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(lmi)
		if CityPlan.domed(planet_id):   # v13.280: an airless world's city under its oxygen dome
			var dm := CityPlan.dome_mesh(planet_id, tile)
			if dm != null:
				var di := MeshInstance3D.new()
				di.name = "CityDome"
				di.mesh = dm
				var gm := StandardMaterial3D.new()
				gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				var dtc: Color = CityTheme.trim(planet_id).lerp(Color.WHITE, 0.35)   # v13.394: the dome's shimmer in the world's colour
				gm.albedo_color = Data.CITY_DOME_GLASS if CityTheme.of(planet_id)["faction"] == "Unity" else Color(dtc.r, dtc.g, dtc.b, Data.CITY_DOME_GLASS.a)
				gm.cull_mode = BaseMaterial3D.CULL_DISABLED
				gm.roughness = 0.05
				gm.metallic_specular = 1.0
				gm.rim_enabled = true
				gm.rim = 0.8
				gm.rim_tint = 0.6
				gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				di.set_surface_override_material(0, gm)
				var fm := StandardMaterial3D.new()
				fm.albedo_color = CityTheme.trim(planet_id)   # v13.394: the ribs glow in the world's colour
				fm.emission_enabled = true
				fm.emission = CityTheme.trim(planet_id)
				fm.emission_energy_multiplier = 1.6
				fm.cull_mode = BaseMaterial3D.CULL_DISABLED
				di.set_surface_override_material(1, fm)
				di.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(di)
	var hw_parts: Array = Highways.parts(planet_id, tile)   # v13.345: the raised highways between the cities
	if not hw_parts.is_empty():
		var hmi := MeshInstance3D.new()
		hmi.name = "Highways"
		hmi.mesh = CityTowers.build([], hw_parts, false)[0]
		hmi.material_override = CityTheme.material(planet_id)   # (v13.394: the world's colours)
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hmi)
	if BlockField.wanted(planet_id, tile):   # EXPERIMENT: the big-block test patch
		var bf := BlockField.new()
		bf.build(planet_id, tile)
		root.add_child(bf)
	return root

## v13.369 (owner's lake picture: jagged shores): a Breath of the Wild world's far land is drawn twice as fine (32 m)
## so lake shores and hills are smooth past the near ground too.
static func grid_n(planet_id: String) -> int: return GRID_N * 2 if botw(planet_id) else GRID_N

static func _terrain_mesh(planet_id: String, tile: int) -> ArrayMesh:
	while not prepare(planet_id, tile, grid_n(planet_id) + 1): pass
	return _mesh_cache["%s|%d" % [planet_id, tile]]

static var _jobs := {}   # "planet|tile" -> {row, hs: PackedFloat32Array, cols: PackedColorArray}

static func is_ready(planet_id: String, tile: int) -> bool:
	return _mesh_cache.has("%s|%d" % [planet_id, tile])

## Build a tile's terrain a few rows at a time (call every frame) so the next sector is ready before you reach it,
## without a hitch. Returns true when the mesh is in the cache.
static func prepare(planet_id: String, tile: int, rows: int) -> bool:
	var key := "%s|%d" % [planet_id, tile]
	if _mesh_cache.has(key): return true
	var n := grid_n(planet_id)
	var size := TILE + MARGIN * 2.0
	var step := size / n
	var g := grid(planet_id)
	var ox := float(tile % g) * TILE
	var oz := float(tile / g) * TILE
	if not _jobs.has(key):
		var hs := PackedFloat32Array()
		hs.resize((n + 1) * (n + 1))
		var cols := PackedColorArray()
		cols.resize((n + 1) * (n + 1))
		_jobs[key] = {"row": 0, "hs": hs, "cols": cols}
	var job: Dictionary = _jobs[key]
	var hs2: PackedFloat32Array = job["hs"]
	var cols2: PackedColorArray = job["cols"]
	var j0: int = job["row"]
	for j in range(j0, mini(j0 + rows, n + 1)):
		for i in n + 1:
			var hc := sample(planet_id, ox - size * 0.5 + i * step, oz - size * 0.5 + j * step)
			var c: Color = hc[1]
			var jitter := 0.94 + 0.12 * fposmod(sin(i * 12.9898 + j * 78.233) * 43758.5453, 1.0)
			hs2[j * (n + 1) + i] = hc[0]
			if BlockField.wanted(planet_id, tile):   # EXPERIMENT: sink the smooth sheet under the block patch so it never shows
				var lx := -size * 0.5 + i * step
				var lz := -size * 0.5 + j * step
				var half: float = float(Data.BLOCK_TEST["size"]) * 0.5 - step   # only well inside: the slope down hides under the edge blocks
				var bc: Vector2 = Data.BLOCK_TEST["center"]
				if absf(lx - bc.x) < half and absf(lz - bc.y) < half: hs2[j * (n + 1) + i] = hc[0] - Data.BLOCK_SINK
			cols2[j * (n + 1) + i] = Color(c.r * jitter, c.g * jitter, c.b * jitter, c.a)
	job["row"] = mini(j0 + rows, n + 1)
	job["hs"] = hs2
	job["cols"] = cols2
	if job["row"] <= n: return false
	_jobs.erase(key)
	_mesh_cache[key] = _assemble_stepped(hs2, cols2, n, size, step) if (Data.FAR_GROUND_STEPPED and not botw(planet_id)) else _assemble(hs2, cols2, n, size, step)
	if _mesh_cache.size() > 6: _mesh_cache.erase(_mesh_cache.keys()[0])   # keep only recent sectors in memory
	return true

## Height grid -> mesh, with normals and tangents worked out from the grid directly (fast, no SurfaceTool).
static func _assemble(hs: PackedFloat32Array, cols: PackedColorArray, n: int, size: float, step: float) -> ArrayMesh:
	var w := n + 1
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uvs := PackedVector2Array()
	verts.resize(w * w)
	nrm.resize(w * w)
	tan.resize(w * w * 4)
	uvs.resize(w * w)
	for j in w:
		for i in w:
			var k := j * w + i
			var x := -size * 0.5 + i * step
			var z := -size * 0.5 + j * step
			verts[k] = Vector3(x, hs[k], z)
			var hl := hs[j * w + maxi(i - 1, 0)]
			var hr := hs[j * w + mini(i + 1, n)]
			var hu := hs[maxi(j - 1, 0) * w + i]
			var hd := hs[mini(j + 1, n) * w + i]
			nrm[k] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
			var tg := Vector3(2.0 * step, hr - hl, 0.0).normalized()
			tan[k * 4] = tg.x
			tan[k * 4 + 1] = tg.y
			tan[k * 4 + 2] = tg.z
			tan[k * 4 + 3] = -1.0
			uvs[k] = Vector2(x, z) * 0.014
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = _indices(n)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static var _idx_cache: PackedInt32Array
## v13.512 (owner: "when I come in I can see the box on one screen and it's not in the other screens ... I thought the
## terrain was just one landscape"): the far ground was a smooth sheet while the ground round you is 5 m blocks, so the
## block regions showed as a box sitting in smooth land on the way down. Now the far sheet is blocks too, just bigger
## and simpler: each grid square (about 64 m) is one flat-topped column snapped to the same 5 m height steps, with a
## wall wherever it steps to its neighbour. Near you the real 5 m block regions still replace it (the cut mask), so it
## reads as one block landscape all the way to the horizon, with only the ground round you at full detail.
static func _assemble_stepped(hs: PackedFloat32Array, cols: PackedColorArray, n: int, size: float, step: float) -> ArrayMesh:
	var w := n + 1
	var q := Data.BLOCK_MIN
	var top := PackedFloat32Array()
	top.resize(n * n)
	var tc := PackedColorArray()
	tc.resize(n * n)
	var walls := 0
	for j in n:
		for i in n:
			var a := j * w + i
			top[j * n + i] = round((hs[a] + hs[a + 1] + hs[a + w] + hs[a + w + 1]) * 0.25 / q) * q
			tc[j * n + i] = (cols[a] + cols[a + 1] + cols[a + w] + cols[a + w + 1]) * 0.25
	for j in n:
		for i in n:
			var y := top[j * n + i]
			if i + 1 < n and top[j * n + i + 1] != y: walls += 1
			if j + 1 < n and top[(j + 1) * n + i] != y: walls += 1
	var nq := n * n + walls
	var verts := PackedVector3Array()
	verts.resize(nq * 4)
	var nrm := PackedVector3Array()
	nrm.resize(nq * 4)
	var tan := PackedFloat32Array()
	tan.resize(nq * 16)
	var col := PackedColorArray()
	col.resize(nq * 4)
	var uvs := PackedVector2Array()
	uvs.resize(nq * 4)
	var idx := PackedInt32Array()
	idx.resize(nq * 6)
	var half := size * 0.5
	var v := 0
	var t := 0
	var s := 0.014
	for j in n:
		var z0 := -half + j * step
		var z1 := z0 + step
		for i in n:
			var y := top[j * n + i]
			var c: Color = tc[j * n + i]
			var x0 := -half + i * step
			var x1 := x0 + step
			# the flat top (same winding as the smooth sheet: a, a+x, a+z / a+x, a+xz, a+z)
			verts[v] = Vector3(x0, y, z0); verts[v + 1] = Vector3(x1, y, z0); verts[v + 2] = Vector3(x0, y, z1); verts[v + 3] = Vector3(x1, y, z1)
			uvs[v] = Vector2(x0, z0) * s; uvs[v + 1] = Vector2(x1, z0) * s; uvs[v + 2] = Vector2(x0, z1) * s; uvs[v + 3] = Vector2(x1, z1) * s
			for k in 4:
				nrm[v + k] = Vector3.UP
				col[v + k] = c
				tan[(v + k) * 4] = 1.0; tan[(v + k) * 4 + 3] = -1.0
			idx[t] = v; idx[t + 1] = v + 1; idx[t + 2] = v + 2; idx[t + 3] = v + 1; idx[t + 4] = v + 3; idx[t + 5] = v + 2
			v += 4
			t += 6
			if i + 1 < n:   # the wall to the east neighbour, facing the lower side, in the higher column's colour
				var ye := top[j * n + i + 1]
				if ye != y:
					var hi := maxf(y, ye)
					var lo := minf(y, ye)
					var east := y > ye
					var cw: Color = c if east else tc[j * n + i + 1]
					verts[v] = Vector3(x1, hi, z0); verts[v + 1] = Vector3(x1, hi, z1); verts[v + 2] = Vector3(x1, lo, z0); verts[v + 3] = Vector3(x1, lo, z1)
					uvs[v] = Vector2(x1 + z0, hi) * s; uvs[v + 1] = Vector2(x1 + z1, hi) * s; uvs[v + 2] = Vector2(x1 + z0, lo) * s; uvs[v + 3] = Vector2(x1 + z1, lo) * s
					var ne := Vector3.RIGHT if east else Vector3.LEFT
					for k in 4:
						nrm[v + k] = ne
						col[v + k] = cw
						tan[(v + k) * 4 + 2] = 1.0; tan[(v + k) * 4 + 3] = -1.0
					if east: idx[t] = v; idx[t + 1] = v + 1; idx[t + 2] = v + 2; idx[t + 3] = v + 1; idx[t + 4] = v + 3; idx[t + 5] = v + 2
					else: idx[t] = v; idx[t + 1] = v + 2; idx[t + 2] = v + 1; idx[t + 3] = v + 1; idx[t + 4] = v + 2; idx[t + 5] = v + 3
					v += 4
					t += 6
			if j + 1 < n:   # the wall to the south neighbour
				var ys := top[(j + 1) * n + i]
				if ys != y:
					var hi2 := maxf(y, ys)
					var lo2 := minf(y, ys)
					var south := y > ys
					var cs: Color = c if south else tc[(j + 1) * n + i]
					verts[v] = Vector3(x0, hi2, z1); verts[v + 1] = Vector3(x1, hi2, z1); verts[v + 2] = Vector3(x0, lo2, z1); verts[v + 3] = Vector3(x1, lo2, z1)
					uvs[v] = Vector2(x0 + z1, hi2) * s; uvs[v + 1] = Vector2(x1 + z1, hi2) * s; uvs[v + 2] = Vector2(x0 + z1, lo2) * s; uvs[v + 3] = Vector2(x1 + z1, lo2) * s
					var ns := Vector3.BACK if south else Vector3.FORWARD
					for k in 4:
						nrm[v + k] = ns
						col[v + k] = cs
						tan[(v + k) * 4] = 1.0; tan[(v + k) * 4 + 3] = -1.0
					if south: idx[t] = v; idx[t + 1] = v + 2; idx[t + 2] = v + 1; idx[t + 3] = v + 1; idx[t + 4] = v + 2; idx[t + 5] = v + 3
					else: idx[t] = v; idx[t + 1] = v + 1; idx[t + 2] = v + 2; idx[t + 3] = v + 1; idx[t + 4] = v + 3; idx[t + 5] = v + 2
					v += 4
					t += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _indices(n: int) -> PackedInt32Array:
	if _idx_cache.size() == n * n * 6: return _idx_cache
	var idx := PackedInt32Array()
	idx.resize(n * n * 6)
	var c := 0
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx[c] = a
			idx[c + 1] = a + 1
			idx[c + 2] = a + n + 1
			idx[c + 3] = a + 1
			idx[c + 4] = a + n + 2
			idx[c + 5] = a + n + 1
			c += 6
	_idx_cache = idx
	return idx

## Corners of this tile that are the planet's wrap corner (where east/west and north/south wrapping meet).
## That one logical spot shows up in up to four tiles' corners; a cloud bank sits on it to cover the awkward corner.
static func wrap_corners(planet_id: String, tile: int) -> Array:
	var g := grid(planet_id)
	var c := tile % g
	var r := tile / g
	var out: Array = []
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			if ((sx < 0 and c == 0) or (sx > 0 and c == g - 1)) and ((sz < 0 and r == 0) or (sz > 0 and r == g - 1)):
				out.append(Vector2(sx * EDGE, sz * EDGE))
	return out

static var _cloud_tex: ImageTexture
## Cheap cloud bank: a few dozen soft billboards around a corner point (local coords), tinted by the biome.
static func _corner_cloud(root: Node3D, planet_id: String, tile: int, at: Vector2, rng: RandomNumberGenerator) -> void:
	if _cloud_tex == null:
		var nz := FastNoiseLite.new()
		nz.seed = 5
		nz.frequency = 0.05
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * clampf(0.5 + nz.get_noise_2d(x, y), 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_cloud_tex = ImageTexture.create_from_image(img)
	var b := biome(planet_id, tile)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _cloud_tex
	m.albedo_color = Color((b["fog"] as Color).lerp(Color.WHITE, 0.45), 0.85)
	m.disable_fog = true   # bright cloud bank stays visible through the distance fog
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 70
	var gy := maxf(height(planet_id, tile, clampf(at.x, -EDGE, EDGE), clampf(at.y, -EDGE, EDGE)), 0.0)
	for i in 70:
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1100.0
		var sz := rng.randf_range(380.0, 760.0)
		var p := Vector3(at.x + cos(ang) * r, gy + rng.randf_range(60.0, 750.0), at.y + sin(ang) * r)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sz, sz * 0.6, sz)), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.name = "CornerCloud"
	root.add_child(mmi)

static var _box: BoxMesh
static var _cyl: CylinderMesh
static func _prims() -> void:
	if _box: return
	_box = BoxMesh.new()
	_cyl = CylinderMesh.new()
	_cyl.radial_segments = 12
	_cyl.rings = 1

## v1.7c: the floating island under a landing pad: 10 m block columns, ground-coloured on top, rock below, hanging
## deepest in the middle like a chunk of ground torn up into the air (one MultiMesh).
@warning_ignore("integer_division")
static func _pad_island(root: Node3D, planet_id: String, tile: int, p2: Vector2, gy: float, rad := Data.PAD_ISLAND_RADIUS, dome_at := Vector2.INF) -> void:
	var cell: float = Data.PAD_ISLAND_CELL
	var nr := int(ceil(rad / cell))
	var g := grid(planet_id)
	var top_c: Color = sample(planet_id, float(tile % g) * TILE + p2.x, float(tile / g) * TILE + p2.y)[1]
	var capitol := Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, tile)   # v13.304 (owner): a city's port is the capitol's black landing deck, white below
	if capitol:   # v13.305: the overwatch's black disc (its tower of kit boxes is in CityLinks)
		var dmi := MeshInstance3D.new()
		dmi.name = "PadIsland"
		dmi.mesh = CityTowers.deck_mesh(p2, gy, rad, dome_at)
		dmi.material_override = CityTheme.material(planet_id)   # (v13.394: the world's colours)
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(dmi)
		return
	var cols: Array = []
	for j in range(-nr, nr):
		for i in range(-nr, nr):
			var c := Vector2((i + 0.5) * cell, (j + 0.5) * cell)
			var dep := island_depth(c.length(), rad)
			if dep <= 0.0: continue
			dep += fposmod(sin(i * 12.9898 + j * 78.233) * 43758.5453, 1.0) * 8.0   # a ragged underside
			dep = ceilf(dep / 5.0) * 5.0
			if capitol: dep = 15.0 + (5.0 if c.length() < rad * 0.6 else 0.0)   # (a clean deck, not a torn-up chunk of ground)
			cols.append([c, dep])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box
	mm.instance_count = cols.size() * 2
	var k := 0
	for cd in cols:
		var c: Vector2 = cd[0]
		var dep: float = cd[1]
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(cell, 5.0, cell)), Vector3(p2.x + c.x, gy - 2.5, p2.y + c.y)))
		mm.set_instance_color(k, Color(top_c.r, top_c.g, top_c.b))
		k += 1
		var rock := Data.BLOCK_ROCK * (0.85 + 0.3 * fposmod(c.x * 0.37 + c.y * 0.11, 1.0))
		if capitol: rock = Data.CAPITOL_DECK_SIDE * (0.92 + 0.08 * fposmod(c.x * 0.37 + c.y * 0.11, 1.0)) if dep < 30.0 or int(c.x + c.y) % 3 != 0 else Data.CAPITOL_DECK * 1.4
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(cell, dep - 5.0, cell)), Vector3(p2.x + c.x, gy - 5.0 - (dep - 5.0) * 0.5, p2.y + c.y)))
		mm.set_instance_color(k, Color(rock.r, rock.g, rock.b))
		k += 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.name = "PadIsland"
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mi.material_override = mat
	root.add_child(mi)

## A settlement: landing pad (the dockable port) plus a cluster of buildings drawn with one MultiMesh.
static func _settlement(root: Node3D, planet_id: String, tile: int, l: Dictionary, rng: RandomNumberGenerator) -> void:
	_prims()
	var p2: Vector2 = l["pos"]
	var gy := pad_top(planet_id, tile)
	if BlockField.enabled():
		var sh := island_shape(planet_id, l)   # v13.240: the island holds the port's base too
		_pad_island(root, planet_id, tile, sh[0], gy, float(sh[1]), deck_dome(planet_id, l) if capitol_port(planet_id, l) else Vector2.INF)
	# the landing pad: flat disc with green guide lights
	var pad := MeshInstance3D.new()
	pad.mesh = _cyl
	pad.scale = Vector3(180, 1.5, 180)
	pad.position = Vector3(p2.x, gy + 1.5, p2.y)
	pad.material_override = ShipFactory.mat(Color(0.3, 0.33, 0.38) if not (Data.CITY_TOWERS and CityPlan.is_city_tile(planet_id, tile)) else Data.CAPITOL_DECK * 1.6, false, 0.3)
	root.add_child(pad)
	for i in 12:
		var a2 := i * TAU / 12.0
		var lm := MeshInstance3D.new()
		lm.mesh = _box
		lm.scale = Vector3(4, 2, 4)
		lm.position = Vector3(p2.x + cos(a2) * 84.0, gy + 4.0, p2.y + sin(a2) * 84.0)
		lm.material_override = ShipFactory.mat(Data.CITY_TRIM if CityPlan.is_city_tile(planet_id, tile) and Data.CITY_TOWERS else Color(0.3, 1.0, 0.6), true)   # (v13.304: the capitol's deck lights are cyan)
		lm.set_meta("blink", i * 0.08)
		root.add_child(lm)

## Rock spires / ice pillars / stacks so open tiles still have landmarks to fly around (rocky biomes only).
static func _landmarks(root: Node3D, planet_id: String, tile: int, rng: RandomNumberGenerator) -> void:
	_prims()
	var b := biome(planet_id, tile)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var spire := CylinderMesh.new()   # tapered rock spire
	spire.top_radius = 0.18
	spire.bottom_radius = 0.6
	spire.radial_segments = 7
	spire.rings = 2
	mm.mesh = spire
	mm.instance_count = 24
	for i in 24:
		var x := rng.randf_range(-EDGE, EDGE)
		var z := rng.randf_range(-EDGE, EDGE)
		var gy := height(planet_id, tile, x, z)
		var h := rng.randf_range(120.0, 380.0)
		var r := rng.randf_range(20.0, 55.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))).scaled(Vector3(r, h, r)), Vector3(x, gy + h * 0.45, z)))
		mm.set_instance_color(i, (b["high"] as Color).lerp(b["mid"], 0.5))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.name = "Spires"
	root.add_child(mmi)
