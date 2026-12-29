class_name GiantDeck
## v13.649 (owner, Dec 28 2026: "cybermorphs are more Cybertron, Decepticon, their ships are like mech sizes. They're giant transformers ...
## so it's not a people ship anymore"): a deck of the tabletop's rooms built at the size of a mech. Same layout, same pieces, everything
## Data.GIANT_K times as big (a door 28 m wide), so your mech walks all of it and the crew are mechs. The floors stay as far apart as they were.

## the factions whose ships are built this way
static func is_giant(fac: String) -> bool: return fac.to_lower() in Data.GIANT_FACTIONS

## how many times the size of a people ship the deck you are on is (1 = a people ship)
static func k() -> float: return float(Boarding.INFO.get("giant", 1.0))
static func on() -> bool: return Boarding.INFO.has("giant")

## a layout from Boarding.board_layout, grown
static func grow(L: Dictionary) -> Dictionary:
	var g: float = Data.GIANT_K
	var flat := func(a: Array) -> Array: return [float(a[0]) * g, float(a[1]), float(a[2]) * g]   # (a point: its floor stays)
	for key in L["rooms"]:
		var R: Dictionary = L["rooms"][key]
		R["r"] = (R["r"] as Array).map(func(v): return float(v) * g)
		R["h"] = float(R["h"]) * g
		if R.get("at") is Array: R["at"] = [float(R["at"][0]) * g, float(R["at"][1]) * g]
		for q in ["cdoors", "plugs"]:
			for d in R.get(q, []):
				for i in range(1, 5): d[i] = float(d[i]) * g
		for b in R.get("solid", []):
			for i in b.size(): b[i] = float(b[i]) * g
		for f in R.get("free", []):
			for i in 2: f[i] = float(f[i]) * g
		R.erase("pilot")   # (nothing in here is too low for a mech)
		if str(R.get("kind", "")) == "pilot": R["kind"] = "mech"
	for q in ["start", "core", "boss"]:
		var v: Vector3 = L[q]
		L[q] = Vector3(v.x * g, v.y, v.z * g)
	var info: Dictionary = L["info"]
	info["giant"] = g
	info["door_open_at"] = float(info.get("door_open_at", 20.0)) * g
	var pm: Dictionary = info["plan_map"]
	for q in ["w", "h"]: pm[q] = float(pm[q]) * g
	if info.has("terminal"): info["terminal"]["at"] = flat.call(info["terminal"]["at"])
	var F: Dictionary = info["fleet"]
	for c in F.get("cards", []): c["at"] = flat.call(c["at"])
	for t in (F.get("targets", {}) as Dictionary).values(): t["at"] = flat.call(t["at"])
	if F.has("exit"): F["exit"]["at"] = flat.call(F["exit"]["at"])
	return L
