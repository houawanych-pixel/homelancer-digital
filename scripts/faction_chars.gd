class_name FactionChars
extends RefCounted
## v13.649 (owner: "all the enemies look the same. They need to be the real enemies. From the factions"; "pull them
## through Blender and then get them rigged, save each one under whatever it needs, and then plug them into the game"):
## each faction's own twelve rigged characters, from the owner's Tripo sheets: six fighters (the guards, with the
## rifle) and six civilians (two scientists, two medics, a technician, an engineer). Every one wears the guard
## skeleton (22 bones) and its Walk / Idle clips, so whatever drives the old guard drives these.
## Files: assets/chars3d/<faction>/<faction>_<NN>_<name>.glb, one shared picture per faction, one pack per faction.
## Made by tools/charkit (split the sheet, fit the skeleton, weight, write).
const FIGHTERS := {
	"imperium": ["trooper", "vexa", "garrik", "nyx", "dominion_guard", "kraeg"],
	"unity": ["trooper", "mira", "rowan", "selene", "elite_guard", "elara"],
	"elyza": ["soldier", "serin", "cael", "lyra", "elite_guard", "aurelia"],
	"covenant": ["acolyte", "nerea", "kael", "lyra", "hierarch_guard", "selen"],
	"solarion": ["trooper", "lira", "taron", "seraph", "guard", "valen"],
	"orion": ["survey_trooper", "ryan", "syra", "korvax", "vanguard", "caleb"],
	"savagers": ["soldier", "jackal", "razor", "veil", "brakk", "dreadmaw"],
	"liberator": ["trooper", "lena", "brok", "kai", "vanguard", "marcus"],
}
const CIVILIANS := ["scientist_a", "scientist_b", "medic_a", "medic_b", "technician", "engineer"]

## "Imperium", "Liberators", "Savager raiders" -> the folder key ("" for a faction with no set of its own)
static func key(faction: String) -> String:
	var f := faction.to_lower().strip_edges()
	for k in FIGHTERS:
		if f.begins_with(k) or f.begins_with(str(k).trim_suffix("s")): return k
	return ""

static func pack(faction: String) -> String:
	var k := key(faction)
	return "" if k == "" else "chars3d_" + k

static func path(k: String, n: int) -> String:
	var nm: String = FIGHTERS[k][n] if n < 6 else CIVILIANS[n - 6]
	return "res://assets/chars3d/%s/%s_%02d_%s.glb" % [k, k, n + 1, nm]

## Ask for the faction's pack (nothing to do for a faction without one). Returns the pack name.
static func request(faction: String) -> String:
	var p := pack(faction)
	if p != "": Packs.request(p)
	return p

static func _list(faction: String, from: int) -> Array:
	var out: Array = []
	var k := key(faction)
	if k == "" or not Packs.is_ready("chars3d_" + k): return out
	for n in range(from, from + 6):
		var p := path(k, n)
		if ResourceLoader.exists(p): out.append(p)
	return out

## The faction's six fighters / six civilians, once its pack is in (empty until then: the caller keeps its stand-in).
static func fighters(faction: String) -> Array: return _list(faction, 0)
static func civilians(faction: String) -> Array: return _list(faction, 6)
