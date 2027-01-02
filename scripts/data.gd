class_name Data
extends RefCounted
## Static game data for Homelancer Digital v1.2. All names, ships and places are original Homelancer content.

# Beta version shown on the start screen and on the Hova Matrix landing page (which reads it from web_shell.html).
# Scheme (owner): the letter is the Chief job that shipped it: v1.2x, v1.2y, v1.2z, then v1.3a, v1.3b ...
# Change it in BOTH places for every job: here and the hl-version meta + title in web_shell.html (a test checks it).
# v1.8t: the background content packs, in the order they are fetched (PACK_PARALLEL at a time): what the game needs to
# play first (planet ground, the mech), the big ones (enemy pictures 17 MB, structures 56 MB) last.
const PACK_ORDER := ["sky", "worlds", "planets", "mechs", "cockpit", "structures", "voice_m1", "voice_m2", "voice_m3", "voice_m4", "voice_f1", "voice_f2", "voice_f3", "voice_f4", "voice_a1", "voice_a2", "voice_r1", "voice_mask", "lancer", "ranger", "hauler", "enemies"]
const PACK_PARALLEL := 2
const RING_PACKS := ["ring_gate", "ring_dock"]   # v1.9r (owner: missing dock rings): the jump gate ring and the dock arch, fetched on arrival in every system
# v1.8v (owner: fewer enemies, asteroids and moving cargo ships, to keep memory low): the lighter numbers below, plus
# ASTEROID_COUNT 34 -> 18, ASTEROID_PIECES_MAX 220 -> 120 and ROSTER_PATROL_SIZE 3 -> 2.
const PATROL_GROUPS := 2            # patrol wings out in a system at once (each system has 3 patrol points; the first ones are used)
const TRAFFIC_PER_RUN := 1          # moving cargo ships on each station <-> planet run (was 3: hauler, freighter, tanker)
# v1.8w (owner): what the one who pays you says when a job is done ({pay} = the credits)
const CONGRATS := [
	"[smile]Job done, pilot. {pay} credits are in your account. Good flying.",
	"[smile]That's the one. Nice work out there. {pay} credits sent.",
	"[smile]Clean work. {pay} credits, as promised. Come back when you want more.",
]
# v1.8z (owner): cloned voices. Every fixed radio line is pre-recorded in one of 12 voices cloned from the owner's
# talking clips (art/voices; who borrows which voice: art/voices/voice_map.csv), one small content pack per voice.
# v1.8x (owner): every bounty is a capture (BOUNTY_ALIVE_RANK 4 -> 1: destroy the ship, TRACTOR the pilot, hand them in);
# the threats jobs send ONE rank: PATROL = all level-1 soldiers, ELITE = all level-5 soldiers.
# v1.9a (owner): the escort job on a planet: a freighter flies from one base to another (sector to sector), the rival
# hits it twice on the way; it waits for you when you are not with it. GO TO / the waypoint follow it (no warp down there).
const LAND_ESCORT_WAIT := 1300.0    # m: farther than this from you, the freighter waits
const LAND_ESCORT_ALT := 150.0      # m over the ground it flies
const VERSION := "v13.666"
## v13.609 (owner: "ships can be mixes of the main rooms too: a new ship is a new arrangement, not new rooms"; one faction's ships reskinned per faction): the
## tabletop's rooms are painted for the Imperium. Another faction's ship wears the same rooms in its own colours: [what the Imperium's red becomes, the metal]
const CARD_LOOKS := {"unity": [Color(0.12, 0.38, 1.0), Color(1.12, 1.22, 1.38)], "elyza": [Color(0.5, 0.66, 1.0), Color(1.34, 1.34, 1.42)],
	"covenant": [Color(0.6, 0.25, 1.0), Color(0.9, 0.82, 1.1)], "solarion": [Color(1.0, 0.68, 0.16), Color(1.3, 1.14, 0.86)], "orion": [Color(0.1, 0.8, 0.38), Color(0.9, 1.12, 0.96)],
	"savagers": [Color(1.0, 0.36, 0.06), Color(1.18, 0.92, 0.72)], "liberator": [Color(0.1, 0.82, 0.78), Color(1.16, 1.24, 1.22)],
	"cybermorph": [Color(1.0, 0.1, 0.72), Color(1.0, 1.02, 1.14)]}   # v13.650: chrome and magenta, as their ships are outside; CardRooms.TECH draws its light lines
const GIANT_K := 3.5              # v13.650 (owner: "their ships are like mech sizes ... giant transformers"): a machine faction's decks, this many times a people ship's
const GIANT_FACTIONS := ["cybermorph"]
const GIANT_HP := 110.0           # one of the machines aboard (a people guard has GUARD_HP; you meet these in your mech)
const GIANT_SH := 35.0
const GIANT_LEVELS := [1.0, 1.0, 1.15, 1.35]   # how tall they come (and that much tougher)
const GIANT_GAP := 9.0            # m: how near two mechs can stand, middle to middle
const GIANT_RUN := 22.0           # m/s: changing place in a fight (38 was too quick for something that big: nearly every shot missed)
const GIANT_HIT_R := 9.5          # m: how wide one is to your shots
const CARD_ROOM_LIGHT := Color(1.8, 1.8, 1.8)   # v13.597: the tabletop rooms' baked light, turned up for a phone screen (1 = as it comes)
# v13.219 (owner, Nov 18: "the ships are the fundamentals ... a station is the ship structure, the ship gameplay, with a
# different silhouette"): stations whose deck is built with the fleet ship tools (tools/trace/station_fleet.py ...)
const BOARD_READOUT := true   # v13.579: while on board, a small line in the top-left corner (build, room, deck, position, pieces drawn, fps) for bug screenshots
const STREAM_DOOR_STEPS := 2   # v13.539: 2 (owner: "the floor kept loading" as you walked: one door was too tight)   # v13.537: rooms drawn = yours + the rooms this many doors away (the rest are behind walls)
const STATION_STREAM_R := 450.0   # v13.233: a station draws the rooms joined to yours out to this far (m); the rest is hidden
const STATION_DOOR_SPEED := 0.7   # v13.233: station doors open in ~1.4 s (ships 0.6 s), time for the next rooms to show
const STATION_SHIP_DECK := {"st3d_veranthos_customs": "res://assets/holodeck/station_liberty_v2.json", "HL_Station_Imperium_Capital_retopo": "res://assets/holodeck/station_malachar.json", "HL_Station_Covenant_Capital_retopo": "res://assets/holodeck/station_sepheron.json", "HL_Station_Liberator_Capital_retopo": "res://assets/holodeck/station_vantara.json", "HL_Station_Savagers_Capital_retopo": "res://assets/holodeck/station_raptian_major.json", "HL_Station_Solarion_Capital_retopo": "res://assets/holodeck/station_synthari_capital.json", "st3d_veranthos_senate": "res://assets/holodeck/station_veranthos.json", "st3d_aurelion_citadel": "res://assets/holodeck/station_aurelion.json", "st3d_veranthos_summit": "res://assets/holodeck/station_dreadholm.json"}
const STATION_V2_HOSTILE := true   # v13.237: a station v2 deck (STATION_SHIP_DECK) also runs its infiltration and its alarm
const STATION_BOARD_WALK := true   # v13.174: WALK THE STATION boards the station's own deck plan in the boarding engine
const STATION_ATRIUM_R := 300.0   # u from the lift axis: standing in the hub's atrium (outside the lift car) brings up ENTER MAIN HUB
const DOCK_TO_BAY := true   # v13.187 (owner: "when you dock you should be in the docking 360, then you can explore"): docking opens the hangar bay page (SUPPLIES, EXPLORE STATION, LAUNCH)
const DOCK_INTO_DECK := false   # v13.176: dock at a station with its own deck plan: you arrive in its docking bay, the 360 hub is a room inside
## v13.169 (owner: "no targets behind the wall"): inside a ship you and they need a clear line (no wall or shut door) to lock or fire
const BOARD_LOS_FRAMES := 6   # re-checked every few frames per contact
const BOARD_LOS_Y := 10.0     # chest high (boarding units)
## v11.40/v11.41 (owner: "every version saved as a new version per station set, and a set can be attached to a station"):
## room SETS per faction. Set "1" is the faction's first rooms (assets/rooms/<faction>/<room>.*); a newer set lists only the
## rooms it changes (room -> file name in the same folder, the old files stay). STATION_ROOM_SET says which set each
## station uses (by system id); a station not listed uses set "1".
const ROOM_SETS := {
	"orion": {"2": {"shipyard": "shipyard4", "weapons": "weapons2", "private_quarters": "private_quarters2", "mech_dealer": "mech_dealer2"}, "3": {"shipyard": "shipyard2"}, "4": {"shipyard": "shipyard3"}},   # set 3: hangar A; set 4: hangar B   # set 2: the owner's Nov 1 Fleet Command sheets (more rooms join as they are animated)
}
const STATION_ROOM_SET := {"dreadholm": "2", "korrath": "3", "battlespire": "4"}   # Fleet Command (Orion capital); Korrath Garrison
## v11.54 (owner, Dreadholm update): every star system has four ROLES. HUB = the home faction's own station (the system's
## main station, its full room set); ALLY = an allied faction's station (the Galaxy Bible's allies; small ally stations
## share ONE art set, told apart by tint only); RIVAL = the rival faction's station, often HIDDEN (in the system's main
## nebula, off the map until you find it); SPY = a covert contact (a person at the hub) or a small hidden outpost.
## A system listed here drops its catalog placeholder stations. Dreadholm is the first one filled in.
const SYSTEM_ROLES := {
	"dreadholm": {
		"hub": {"name": "Fleet Command"},
		"ally": {"name": "Covenant Embassy", "faction": "Covenant", "model": "HL_Station_Covenant_Trade_retopo", "tint": Color(0.82, 0.74, 1.0),
			"desc": "Covenant embassy station: Orion's allies keep an envoy, a trader and a medic here."},
		"rival": {"name": "Unity Listening Post", "faction": "Unity", "model": "HL_Station_Unity_Military_retopo", "hidden": true, "in_nebula": true,
			"desc": "A Unity listening post hidden in the Dreadholm Veil, spying on Fleet Command."},
		"spy": {"type": "contact", "at": "hub", "faction": "Unity", "name": "Veil Informant",
			"desc": "A covert contact at Fleet Command who trades word on the hidden Unity post."},
	},
	"solara": {   # v11.91 (owner: the starting system, souped up): Unity's hub, its Liberator friends, the Imperium watching
		"hub": {"name": "Liberty Hub"},
		"ally": {"name": "Liberator Freeport", "faction": "Liberator", "model": "HL_Station_Liberator_Military_retopo", "tint": Color(0.75, 0.95, 0.9),
			"desc": "Liberator freeport: Unity's allies run a fuel depot, a mech shop and a clinic for pilots passing through."},
		"rival": {"name": "Imperium Watch Post", "faction": "Imperium", "model": "HL_Station_Imperium_Military_retopo", "hidden": true, "in_nebula": true,
			"desc": "An Imperium watch post hidden in the Violet Reach: it sends the raids on Solara's lanes."},
		"spy": {"type": "contact", "at": "hub", "faction": "Imperium", "name": "Dockside Whisper",
			"desc": "A dock worker at Liberty Hub who sells word on the hidden Imperium post."},
	},
}
## v11.65 (owner, Dreadholm map talk-through, Nov 3): a system laid out by hand, in MAP SQUARES [column, row] as the map
## reads them (A = 1 ... J = 10 across, 1 ... 10 down; .5 = the middle of a square). The star sits right by the lava world
## (that's why it burns red hot), the Covenant embassy and Vassal are moved, the jump gates sit further out, and the trade
## lanes are a network: spokes from Fleet Command plus an OUTER RING, meeting at CHOKE POINTS (one lane in, a T out to two
## places). A rock field and a storm cloud sit on the straight lines, so the lanes go round them.
const SYSTEM_LAYOUT := {
	"solara": {   # v11.91 (owner: the starting system needs souping up): a full lane network, an ally, a hidden rival, a second world
		"hub": [6.0, 6.0], "planet": [7.6, 3.4], "sun": [4.0, 4.0], "belt": [4.4, 5.6], "nebula": [2.8, 2.6],
		"add_planets": [{"name": "Haven", "palette": "ice", "at": [3.0, 7.6], "radius": 650.0,
			"desc": "Ice world. Mining camps and a quiet harbour for new pilots. Fly into the atmosphere to go down."}],
		"stations": {"Liberator Freeport": [8.6, 7.2], "Imperium Watch Post": [2.8, 2.6]},
		"add_stations": [{"name": "Haven Station", "faction": "Unity", "model": "HL_Station_Unity_Trade_retopo", "at": [2.4, 8.2],
			"desc": "Unity's west corner station by Haven: ice haulers, a repair dock and a quiet bar for new pilots."}],
		"gates": {"vega": [6.2, 1.9], "veranthos": [5.6, 9.0]},
		"clouds": [
			# v13.577 (owner: "small little nebula cloud in this section when it can be put into a bigger blank area somewhere else, and expand it ...
			# an asteroid field inside one too"): Ion Shoals (was 44 km inside Frost Veil) is the east side's rock field, 200 km;
			# Ash Wisps (was 48 km, half off the west edge) fills the west gap, 150 km; Crossing Rocks (was 32 km) the south-west corner, 150 km.
			{"name": "Outer Drift", "at": [8.5, 9.4], "y": -125000.0, "radius": 156000.0, "weather": "rocks", "color": Color(0.62, 0.58, 0.55)},   # v13.143 (owner): moved to H9, 6x bigger, sunk well below the travel plane
			{"name": "Ash Wisps", "at": [1.9, 5.4], "radius": 75000.0, "weather": "storm", "color": Color(0.5, 0.45, 0.75)},
			{"name": "Liberty Haze", "at": [7.4, 8.6], "radius": 22000.0, "weather": "storm", "color": Color(0.35, 0.6, 0.95)},
			{"name": "North Veil", "at": [4.9, 2.4], "radius": 30000.0, "weather": "storm", "color": Color(0.6, 0.35, 0.9)},   # v11.94: north of mid
			{"name": "Ion Shoals", "at": [9.3, 4.8], "radius": 100000.0, "weather": "rocks", "color": Color(0.55, 0.6, 0.7)},
			{"name": "Lantern Cloud", "at": [4.6, 6.9], "radius": 20000.0, "weather": "storm", "color": Color(0.95, 0.7, 0.4)},
			{"name": "Crossing Rocks", "at": [2.9, 10.2], "radius": 75000.0, "weather": "rocks", "color": Color(0.6, 0.52, 0.45)},
			{"name": "Frost Veil", "at": [8.5, 1.5], "radius": 100000.0, "weather": "storm", "color": Color(0.45, 0.7, 0.95), "disturbance": true},   # v13.236 (owner: "put that cloud at 8.5 to 1.5 and scale it up to the size of 2 tiles"; was at [2.6, 4.5], 70 km). v12.6 (owner: "4B is good, put a big cloud there"): the disturbance hides here, well away from Haven Station
		],
		"junctions": {"North Choke Point": [6.9, 4.7], "Liberty Crossing": [6.6, 7.7]},
		"lanes": [
			["hub", "North Choke Point"], ["North Choke Point", "planet"], ["North Choke Point", "Liberator Freeport"],
			["planet", "gate:vega"], ["hub", "Liberty Crossing"], ["Liberty Crossing", "gate:veranthos"],
			["Liberty Crossing", "Liberator Freeport"], ["Liberty Crossing", "Haven Station"], ["Haven Station", "gate:veranthos"],
		],
	},
	"dreadholm": {
		"sun": [5.5, 4.5],
		"planets": {"Vassal": [2.5, 6.5]},
		"stations": {"Covenant Embassy": [4.5, 8.5]},
		"gates": {"ogden": [3.5, 5.5], "heart": [6.5, 2.8], "foggiest": [9.0, 5.5], "korrath": [3.3, 9.0], "battlespire": [7.8, 9.0]},   # v11.69 (owner's map marks): in off the edge squares
		"clouds": [
			{"name": "Cinder Shards", "at": [7.0, 4.6], "radius": 26000.0, "weather": "rocks", "color": Color(0.78, 0.42, 0.26)},
			{"name": "Ember Veil", "at": [5.0, 4.6], "radius": 30000.0, "weather": "storm", "color": Color(0.85, 0.3, 0.22)},
		],
		"junctions": {"South Choke Point": [6.8, 7.5], "East Choke Point": [7.6, 6.9], "Northeast Choke Point": [8.0, 3.6]},
		"lanes": [   # v11.69: lanes may cross clouds, never asteroids or the star; none runs through a station
			["hub", "planet"], ["hub", "South Choke Point"], ["South Choke Point", "Covenant Embassy"], ["South Choke Point", "gate:battlespire"],
			["hub", "East Choke Point"], ["East Choke Point", "gate:battlespire"], ["East Choke Point", "Northeast Choke Point"],
			["Northeast Choke Point", "gate:foggiest"], ["Northeast Choke Point", "planet"], ["Northeast Choke Point", "gate:heart"],
			["planet", "gate:heart"], ["hub", "gate:ogden"],
			["gate:korrath", "gate:ogden"], ["gate:korrath", "Covenant Embassy"], ["Covenant Embassy", "gate:battlespire"],
			["gate:battlespire", "gate:foggiest"], ["gate:heart", "gate:ogden"],
		],
	},
}
## v11.57 (owner's Orion planet biomes, Planet_biome art on Drive; originals in art/reference/planet_cards): each main
## planet's biome (its palette in flight) and its map card picture. Vortegan is a desert now (v3), not a gas giant.
const PLANET_BIOMES := {"dreadholm": "lava", "korrath": "dead", "battlespire": "desert", "ironvast": "desert", "omicron_major": "terran", "vortegan": "desert"}
const PLANET_CARDS := {"dreadholm": "res://assets/planet_cards/dreadholm.jpg", "korrath": "res://assets/planet_cards/korrath.jpg",
	"battlespire": "res://assets/planet_cards/battlespire.jpg", "ironvast": "res://assets/planet_cards/ironvast.jpg",
	"omicron_major": "res://assets/planet_cards/omicron_major.jpg", "vortegan": "res://assets/planet_cards/vortegan.jpg"}
## v11.57 (owner): a planet's own hub: its 10 rooms (assets/rooms/<faction>/planet_<system>_<room>.jpg|ogv, e.g.
## planet_dreadholm_main_hub) under its own sky; any room missing falls back to the system's main station hub room.
const PLANET_HUB_ROOMS := {"dreadholm": ["main_hub", "command", "mech_dealer", "medical_bay", "mission_center", "pilots_lounge", "private_quarters", "shipyard", "supplies", "weapons"]}
const PLANET_HUB_SKY := {"dreadholm": Color(1.0, 0.62, 0.45)}   # lava-sky light on the planet's rooms
## v11.57 (owner): Dreadholm natives: magma-skinned people (cracked obsidian skin, glowing magma seams), Orion explorers
## and pioneers, not enemies. NPCs in the Dreadholm hubs (planet and Fleet Command); their pictures come later
## (assets/crew/orion/<file>_face.png etc., like the other crew). Look prompt for the art in docs/rooms/ANIMATE_PROMPT.md.
const MAGMA_NATIVES := {"faction": "Orion", "where": ["dreadholm"], "look": "magma-skinned people: cracked obsidian skin with glowing magma seams; Orion explorers and pioneers in white-and-forest-green Exploration Corps gear; Epic Seven anime splash-art style with sci-fi MMO detail"}
const ALLY_ROOMS := ["main_hub", "supplies", "medical_bay", "mission_center", "weapons"]    # the 5 pages of an ally station (one shared art set)
const RIVAL_ROOMS := ["main_hub", "supplies", "medical_bay", "mission_center", "weapons"]   # the 5 pages of a rival station
const HIDDEN_FIND_RANGE := 2500.0   # m: fly this close to a hidden station (or scan it) and it is charted for good
const STATION_SIZE := 2.0   # v11.21 (owner: "double the size of all space stations")
const ESCORT_FREIGHTER_LEN := 360.0   # v11.89 (owner): cargo ships 2x
#  # v11.16 (owner): the escort / cargo-run freighter is a big ship (m long), not fighter-sized (was 16)
# v11.63 (owner's freighter block, Nov 3): cargo freighters fly the trade lanes. One object with three zones: the FRONT
# HEAD (cockpit, the size of the Cadet on every freighter), the CARGO BODY, the REAR BOOSTER. Type 1 is the normal size;
# type 2 has the same head and a much bigger body (and a booster to match). Hit the booster until it breaks and the
# freighter crawls at FREIGHTER_CRAWL of its speed; it only blows up when its whole hull is gone. No escorts.
# Stand-in models: the side views cut from the owner's 8-faction freight sheet (Tripo), one per faction.
const CARGO_FACTIONS := ["Elyza", "Unity", "Solarion", "Imperium", "Covenant", "Orion", "Savagers", "Liberator"]   # sheet row order
const CARGO_SHIPS := {"Elyza": {"t1": "cargo_elyza_t1", "t2": "cargo_elyza_t2"}, "Unity": {"t1": "cargo_unity_t1", "t2": "cargo_unity_t2"}, "Solarion": {"t1": "cargo_solarion_t1", "t2": "cargo_solarion_t2"}, "Imperium": {"t1": "cargo_imperium_t1", "t2": "cargo_imperium_t2"}, "Covenant": {"t1": "cargo_covenant_t1", "t2": "cargo_covenant_t2"}, "Orion": {"t1": "cargo_orion_t1", "t2": "cargo_orion_t2"}, "Savagers": {"t1": "cargo_savagers_t1", "t2": "cargo_savagers_t2"}, "Liberator": {"t1": "cargo_liberator_t1", "t2": "cargo_liberator_t2"}}
const FREIGHTER_HEAD_LEN := 18.0   # v11.89: 2x
#                # m: the head, the Cadet's length, the same on both types
const FREIGHTER_LEN := [64.0, 92.2]   # v11.89 (owner): cargo ships 2x
#            # m nose to tail: type 1, type 2 (the GLBs are built to these)
const FREIGHTER_ZONES := [{"head": 0.28, "booster": 0.17}, {"head": 0.195, "booster": 0.118}]   # share of the length from the nose / from the tail
const FREIGHTER_HIT_R := [9.0, 12.0]   # v11.89: 2x
#            # m: the hull's half-thickness (shots closer than this to the spine hit)
const FREIGHTER_HP := [900.0, 1600.0]           # whole hull
const FREIGHTER_BOOSTER_SHARE := 0.25           # the booster breaks after this share of the hull, taken on the booster
const FREIGHTER_SPEED := 55.0                   # m/s along the lane
const FREIGHTER_CRAWL := 0.1                    # booster broken: this share of the speed
const DRIFT_BOOST_RATE := 1.6               # v11.64: THRUST in a warp-speed drift swings the momentum to the nose this fast (same speed)
const FREIGHTERS_PER_SYSTEM := 6   # v11.89 (owner): the system's own, its ally's and Unity's (universal)
#               # one of each type, on the trade lanes
const FREIGHTER_RESPAWN := 90.0                 # s after one is destroyed, another starts on the lanes

# ---------------------------------------------------------------- Job J (v1.4f): desktop keyboard + mouse controls
# Every Job J number and default lives in this one block. Phone/touch controls do not use any of it.
# Each action: id (also the InputMap action name), name (shown in Settings > Controls), key (default binding:
# a key like "W", "Shift+W", "F3", or a mouse button "Mouse Left" / "Mouse Right" / "Mouse Middle"),
# rebind (can the player change it), extra (a Homelancer-only action on top of the Freelancer baseline).
# Freelancer baseline (owner correction: weapons fire on RIGHT-click; left-click selects a target, left-drag steers).
const KBM_ACTIONS := [
	{"id": "fire", "name": "Fire weapons", "key": "Mouse Right", "rebind": true, "extra": false},
	{"id": "select", "name": "Select target (click) / steer (hold + drag)", "key": "Mouse Left", "rebind": false, "extra": false},
	{"id": "mouse_flight", "name": "Mouse flight on/off", "key": "Space", "rebind": true, "extra": false},
	{"id": "missile", "name": "Fire missiles", "key": "Q", "rebind": true, "extra": false},
	{"id": "forward", "name": "Throttle up", "key": "W", "rebind": true, "extra": false},
	{"id": "back", "name": "Throttle down", "key": "S", "rebind": true, "extra": false},
	{"id": "strafe_left", "name": "Strafe left", "key": "A", "rebind": true, "extra": false},
	{"id": "strafe_right", "name": "Strafe right", "key": "D", "rebind": true, "extra": false},
	{"id": "brake", "name": "Reverse / brake", "key": "X", "rebind": true, "extra": false},
	{"id": "engine_kill", "name": "Engine kill", "key": "Z", "rebind": true, "extra": false},
	{"id": "cruise", "name": "Cruise engine (warp drive) on/off", "key": "Shift+W", "rebind": true, "extra": false},
	{"id": "afterburner", "name": "Afterburner (hold)", "key": "Tab", "rebind": true, "extra": false},
	{"id": "target_closest", "name": "Target closest enemy", "key": "R", "rebind": true, "extra": false},
	{"id": "target_next", "name": "Next target", "key": "T", "rebind": true, "extra": false},
	{"id": "dock", "name": "Dock / activate (stations, planets, jump gates)", "key": "F3", "rebind": true, "extra": false},
	# Homelancer-only extras (same list, also rebindable)
	{"id": "transform", "name": "Transform ship / mech", "key": "G", "rebind": true, "extra": true},
	{"id": "view", "name": "Chase / cockpit view", "key": "V", "rebind": true, "extra": true},
	{"id": "map", "name": "System map", "key": "M", "rebind": true, "extra": true},
	{"id": "special", "name": "Special lock-on (hold on target, release to fire)", "key": "F", "rebind": true, "extra": true},   # v1.5o
	{"id": "map_orient", "name": "Map / radar: north-up or heading-up", "key": "N", "rebind": true, "extra": true},
	{"id": "map_tilt", "name": "Map / radar: angled or overhead", "key": "B", "rebind": true, "extra": true},
	{"id": "yaw_left", "name": "Turn left (keyboard)", "key": "Left", "rebind": true, "extra": true},
	{"id": "yaw_right", "name": "Turn right (keyboard)", "key": "Right", "rebind": true, "extra": true},
	{"id": "pitch_up", "name": "Nose up (keyboard)", "key": "Up", "rebind": true, "extra": true},
	{"id": "pitch_down", "name": "Nose down (keyboard)", "key": "Down", "rebind": true, "extra": true},
	{"id": "settings", "name": "Settings", "key": "F1", "rebind": false, "extra": true},
]
const KBM_RESERVED := []              # keys that can never be bound to an action (empty by default)
const KBM_CANCEL_KEY := "Escape"      # cancels a "Press a key…" prompt (so it can't be bound)
const CONTROL_MODE_DEFAULT := "auto"  # auto | touch | kbm
const MOUSE_FLIGHT_DEFAULT := true    # mouse flight starts ON in keyboard + mouse mode, like Freelancer
const MOUSE_FLIGHT_RANGE := 0.45      # cursor this far from centre (fraction of half the screen height) = full turn
const MOUSE_DEAD_ZONE := 0.06         # no turn while the cursor is this close to the centre (same units)
const MOUSE_DRAG_PX := 8.0            # a left press that moves further than this is a steer drag, not a click
const MOUSE_DRAG_RANGE := 120.0       # pixels of left-drag for a full turn
const MOUSE_PICK_PX := 56.0           # a left click this close (pixels) to something on screen selects it
const WHEEL_THROTTLE := true          # mouse wheel moves the throttle
const WHEEL_STEP := 0.1               # throttle change per wheel notch (-1 .. 1)
const SETTINGS_PATH := "user://settings.cfg"   # new settings file (Job J); section "controls": mode, bindings
const SETTINGS_ROW_H := 48.0          # Controls list row height (big enough for a thumb or a mouse)
const SETTINGS_RESET_CONFIRM_S := 3.0 # press Reset again within this many seconds to confirm
# v1.7y (owner): saving progress. One save file on the device (the browser keeps it); written when you dock, when a job
# pays, after a jump and every SAVE_EVERY seconds in flight; START picks up where you left off. Settings > START OVER
# erases it. The keys are the GameState names and are never renamed.
const SAVE_PATH := "user://homelancer_save.txt"
const SAVE_SLOT_PATH := "user://homelancer_save_%d.txt"   # v1.9j (owner): one file per pilot
const SAVE_SLOTS := 3
const PILOT_NAME_MAX := 16
const SAVE_EVERY := 30.0
const SAVE_DELTAS_MAX := 2000000   # characters: crater notes past this size are left out of the save (the ground regrows)
# v1.8e (owner: smooth on the phone): the 3D world is drawn at most RENDER_PIXELS_MAX pixels and stretched to the
# screen (phones have very sharp screens: drawing every pixel is the biggest cost); the HUD stays sharp. On touch
# screens the 3D edge smoothing (MSAA) is off once the picture is scaled.
const RENDER_PIXELS_MAX := 1000000.0   # about 1333 x 750
const RENDER_SCALE_MIN := 0.5
# v1.7z (owner, concept art): the MECH first-person view. VIEW in mech form looks out of the mech's head: its own arms
# hold a rifle in front of you and sway with the sticks; ZOOM looks down the rifle's scope.
const FPV_EYE := Vector3(0, 3.4, -0.4)      # the mech's eye, in its own axes (m)
const FPV_FOV := 72.0
const FPV_ZOOM_FOV := 26.0                  # looking down the scope
const FPV_SWAY := Vector2(0.55, 0.4)        # how far the arms lag behind a turn (m at full stick)
const FPV_BOB := 0.12                       # m the arms bob while walking
const FPV_KICK := 0.35                      # m the rifle kicks back on each shot
const FPV_ARM_DIRS := {                      # where the bones point, in the model's own axes (+Z = forward)
	"RightUpperArm": Vector3(0.2, -0.42, 0.88), "RightLowerArm": Vector3(0.28, 0.12, 0.95),
	"LeftUpperArm": Vector3(-0.3, -0.4, 0.86), "LeftLowerArm": Vector3(-0.9, 0.12, 0.45)}
const FPV_GUN_SCALE := 0.6                  # the rifle's size in the hands
# v1.8h (owner): his futuristic gun model in the mech's hands (mechs pack); the code-made rifle is the stand-in until it loads
const FPV_GUN_MODEL := "res://assets/mechs/mech_gun_futuristic.glb"
const FPV_GUN_LENGTH := 3.6                 # m long in the hands (muzzle at -Z)
const FPV_GUN_YAW := 180.0                  # the owner's gun model points its barrel along +Z: turned to fire along -Z
const FPV_GUN_GRIP := Vector3(0.05, 0.3, -0.9)   # where the gun's middle sits from the right hand (m)
const HAND_GUN_LENGTH := 4.2                # m: the same gun in the mech's right hand, seen from outside (chase view)
const HAND_GUN_LIFT := 0.35                 # m the gun sits above the right hand (the hand under the grip)
const HAND_GUN_ARM_DIRS := {                 # the two-handed hold, seen from outside (model's own axes, +Z = forward)
	"RightUpperArm": Vector3(0.15, -0.55, 0.82), "RightLowerArm": Vector3(0.3, 0.05, 0.95),
	"LeftUpperArm": Vector3(-0.25, -0.5, 0.83), "LeftLowerArm": Vector3(-0.75, 0.1, 0.65)}
const FPV_GUN_COLORS := {"body": Color(0.86, 0.87, 0.88), "dark": Color(0.12, 0.13, 0.15), "glow": Color(0.3, 0.85, 1.0)}

# ---------------------------------------------------------------- Job K (v1.4g): jump-gate docking + warp tunnel
# Every Job K number lives in this one block. The jump destination logic is unchanged (gate "to" in the galaxy data).
const JUMP_TUNNEL_BUILD := 1.2        # s: the tunnel builds up (streaks + shake + blur) as the ship pushes through the gate
const JUMP_TUNNEL_HOLD_MIN := 1.2     # s: shortest time at full tunnel before the swap; the real load time adds to it
const JUMP_TUNNEL_CLEAR := 0.8        # s: the tunnel snaps clear once the next system is ready
const JUMP_SHAKE := 0.35              # camera shake at full tunnel (the atmosphere-entry shake start value)
const JUMP_BLUR := 0.6                # screen blur at full tunnel (0..1)
const JUMP_BLUR_PX := 6.0             # blur radius in pixels at blur 1
const JUMP_PUSH := 260.0              # m the ship travels on through the gate during the build (the old fly-through)
const JUMP_LAUNCH_MULT := 2.2         # arrival "boom": the ship is launched out at this x its top speed
const JUMP_LAUNCH_FLASH := 0.35       # s: white flash as the ship is launched out
const JUMP_FLASH_ALPHA := 0.55        # strength of that flash
const JUMP_REDUCED_FADE := 0.3        # s: reduced-effects jump: a plain fade out / in instead of streaks, shake and blur
const JUMP_STREAK_LAYERS := [[60, 0.45, 1.0], [50, 0.9, 1.8], [30, 1.6, 3.0]]   # [count, speed, width]: far, mid, near (near streaks move faster)
const REDUCED_EFFECTS_DEFAULT := false   # new setting (settings.cfg, section "effects", key "reduced"): full effects

# ---------------------------------------------------------------- Job E2 (v1.4i): placeholder planets and stations
# Every Job E2 number lives in this one block. (The new ships' stats are in SHIPS below, like every other ship.)
# Each system's first planet and station are the dockable ones; the rest of its catalog contents are placeholders:
# visible, solid, targetable, on the system map, reachable by GO TO. No docking or landing on them yet.
const PH_PLANET_DIST := 4300.0        # the first placeholder planet sits this far from the system centre ...
const PH_PLANET_STEP := 1900.0         # ... and each further one this much farther out
const PH_PLANET_JITTER := 600.0       # random extra distance (0 .. this)
const PH_PLANET_ANGLE := 1.05         # radians between one placeholder planet and the next, round the centre
const PH_PLANET_HEIGHT := 700.0       # placeholder planets sit up to this far above / below the system plane
const PH_PLANET_RADIUS := [260.0, 430.0]      # size range of a rocky placeholder planet
const PH_GIANT_RADIUS := [520.0, 680.0]       # size range of a gas giant
const PH_STATION_DIST := 1100.0       # the first placeholder station sits this far from the system centre ...
const PH_STATION_STEP := 380.0        # ... and each further one this much farther out
const PH_STATION_JITTER := 200.0      # random extra distance (0 .. this)
const PH_STATION_HEIGHT := 160.0      # placeholder stations sit up to this far above / below the system plane
const PH_STATION_MODEL_K := 0.6      # v2.2: the station model standing in for a station with no model of its own (~90 m)
const PH_STATION_RADIUS := 42.0       # collision radius of a placeholder station
const PH_GOTO_STANDOFF := 160.0       # GO TO stops this far off a placeholder's surface
const PH_BUILD_DELAY := 1.2           # s after a system loads before its placeholders are built (keeps arrival smooth)
const PH_CLEARANCE := 900.0           # v1.4m: free space kept between one planet and the next (was 260)
const PH_STATION_CLEARANCE := 260.0   # free space kept round a placeholder station (and between a planet and anything that is not a planet)
const PH_PLACE_TRIES := 30            # positions tried to find a clear spot
const PH_SPHERE_SEGMENTS := 40        # roundness of a placeholder planet (the main planet uses 72)

# ---------------------------------------------------------------- Job L (v1.4h): collision damage
# Every Job L number lives in this one block. Damage = (impact speed - threshold) x multiplier, straight to the hull.
# Impact speed = how fast the ship was moving INTO the surface (m/s). Player ship only.
const COLLIDE_THRESHOLD := 8.0        # m/s: slower contact is free (gentle nudges, landings, scrapes)
const COLLIDE_MULT := 0.9             # hull per m/s above the threshold: a full-speed Cadet hit (~46 m/s) costs ~34 of 100
const COLLIDE_GRACE := 0.5            # s after a hit when another collision can't damage the ship
const COLLIDE_FX_FULL := 0.35         # a hit of this fraction of max hull gives the strongest feedback
const COLLIDE_SHAKE_MIN := 0.25       # camera shake for the softest damaging hit (1.0 = strongest)
const COLLIDE_FLASH_MIN := 0.15       # red hit flash (s) for the softest damaging hit ...
const COLLIDE_FLASH_MAX := 0.6        # ... and for the hardest
const COLLIDE_SFX_DB_SOFT := -14.0    # hit sound volume for a soft hit ...
const COLLIDE_SFX_DB_HARD := -2.0     # ... and a hard one

# ---------------------------------------------------------------- Job M (v1.4j): lead box, missile locks, dodging
const LEAD_BOX_SIZE := 14.0           # half-width (px) of the aim box drawn ahead of the targeted enemy
const LEAD_BOX_RANGE := 6.0           # the box shows inside this x your gun range
const LEAD_BOX_ON := 16.0             # px: reticle this close to the box centre = "on target" (box turns green)
const LOCK_CONE_DEG := 15.0           # keep the target inside this cone to build missile locks
const LOCK_RANGE := 800.0
const LOCK_SPREAD_DEG := 32.0         # v1.9r: the shared locks also go to other hostiles inside this wider cone ...
const LOCK_SPREAD_MAX := 6            # ... at most this many hostiles at once (the target included)
const LIGHT_LOCK_COLOR := Color(1.0, 0.25, 0.22)   # the light missile's lock counter: red, on top of the box
const HEAVY_LOCK_COLOR := Color(0.72, 0.35, 1.0)   # the heavy missile's (slower) lock counter: purple, under the box
const LOCK_STEP := 0.5                # seconds per lock
const HEAVY_LOCKS := 4                # v11.12 (owner: "fire more if lock on more"): up to four super-missile locks (+ heavy pods), one missile per lock
const HEAVY_MISSILE_HULL_FRAC := 0.85 # heavy does at least this share of the target's hull
# the rack on the LIGHT slot. "triple" comes with every ship; "swarm" is bought at Equipment.
const MISSILE_RACKS := {
	"triple": {"name": "Triple Rack", "price": 0, "locks": 3, "damage": 1.0, "desc": "Locks three missiles on one target."},
	"swarm": {"name": "Six Rack", "price": 1800, "locks": 6, "damage": 0.6, "desc": "Locks six lighter missiles on one target."},   # v1.4l: six locks; every pilot starts with it fitted
}
const RACK_ORDER := ["triple", "swarm"]
const VOLLEY_GAP := 0.12              # seconds between missiles of one volley
const VOLLEY_SPREAD := 26.0           # sideways launch speed so a volley fans out
const MISSILE_SPEED := 190.0
const MISSILE_TURN := 2.6             # how hard a missile steers (higher = harder to shake)
const DODGE_RANGE := 140.0            # v1.8b (owner: "missiles track you too, but timing can beat them"): a missile can only be shaken inside this distance; boost too early and it just follows you (SUPERSEDES 250)
const DODGE_SIDE_FRAC := 1.15         # ...by moving sideways faster than this x your normal top speed (needs boost)
const ENEMY_DODGE_CHANCE := 0.3       # chance an enemy tries a side-boost when your missile closes in
const ENEMY_DODGE_TIME := 0.7
const ENEMY_DODGE_BOOST := 2.0        # x its normal speed, sideways
const ENEMY_MISSILE_EVERY := [12.0, 20.0]   # seconds between missiles from one enemy (types with "missiles": true)
const ENEMY_MISSILE_RANGE := 600.0
const ENEMY_MISSILE_DAMAGE := 22.0
const ENEMY_MISSILE_SPEED := 125.0
const ENEMY_MISSILE_TURN := 1.8
const ENEMY_MISSILE_LIFE := 8.0
const ENEMY_MISSILE_HIT := 7.0        # hit radius

# ---------------------------------------------------------------- Job N (v1.4k): signature attacks
# A unit whose ENEMIES entry has "signature": "<id>" fires this instead of the plain missile. Dodging works the same.
# Lockon (Cybermorph, machines only): hex tubes fire charcoal darts with crimson optic slits; a razor-red needle
# trail with dotted hex sparks that kinks once when the lock hardens; impact punches, then blooms a cyan-white core
# and a red hex-shard ring, and leaves a pulsing lock-brand scorch. Machine debris only.
const SIGNATURES := {
	"lockon": {"name": "Lock-Brand Darts", "owner": "Lockon", "faction": "Cybermorph",
		"launch": "prow_split",          # the prow splits along a hard seam: needs Lockon's model (not made yet)
		"tubes": 6, "volley": 3,         # hexagonal tubes on the model; darts per attack
		"damage": 16.0, "speed": 150.0, "turn": 2.2, "life": 8.0, "fan": 22.0,
		"dart": Color(0.13, 0.13, 0.15), "slit": Color(1.0, 0.08, 0.12), "dart_size": Vector3(0.5, 0.5, 2.6),
		"trail": Color(1.0, 0.1, 0.14), "trail_size": 1.5, "trail_life": 0.35,
		"hex_every": 0.09, "hex_size": 0.7, "hex_life": 0.45,       # the dotted hex sparks along the trail
		"kink": 16.0,                    # sideways jolt (m/s), once, when the lock hardens (inside DODGE_RANGE)
		"punch_size": 3.5, "punch_delay": 0.08,                     # punch first...
		"bloom": Color(0.78, 1.0, 1.0), "bloom_size": 5.0, "bloom_life": 0.5,   # ...then the cyan-white core
		"ring": Color(1.0, 0.1, 0.14), "ring_size": 1.3, "ring_grow": 2.2, "ring_life": 0.6, "shards": 6, "shard_speed": 14.0,
		"brand_size": 0.9, "brand_life": 4.0, "brand_pulse": 3.0,    # the lock-brand scorch left on the hull
		"debris": Color(0.42, 0.42, 0.46), "debris_count": 5,
		"hull_reach": 3.5},              # the effect is drawn this close to the ship's centre, so it sits on the hull,
}

# ---------------------------------------------------------------- Job O (v1.4l)
# missile trails: a flat white ribbon behind every missile, bright at the missile, wider and fainter toward the end
const TRAIL_LIFE := 2.2               # seconds a piece of trail lasts
const TRAIL_STEP := 0.04              # seconds between trail points
const TRAIL_WIDTH0 := 0.55             # ribbon half-width at the missile (m)...
const TRAIL_WIDTH1 := 5.0             # ...and at the fading end
const TRAIL_COLOR := Color(1.0, 1.0, 1.0)
# missiles weave on the way in (the swing dies away close to the target so they still hit)
const WEAVE_AMP := 30.0               # sideways swing (m/s)
const WEAVE_HZ := [0.9, 1.8]          # each missile picks its own rhythm in this range
const WEAVE_FADE := 120.0             # no weave inside this distance of the target
# explosions: [flash size, fireballs, debris bits, later pops, seconds between pops]
const BLAST_WING := [15.0, 9, 8, 2, 0.16]
const TOWER_LOOSE_UP := 40.0   # v13.508: how far above a hit blocks are checked for something holding them
const FLASH_NEAR := 1.2   # v13.508: a flash closer than this x its size to the camera is drawn smaller and dimmer (no white-out)
const BLAST_DEATH := [44.0, 20, 18, 6, 0.2]
const BLAST_ENEMY := [52.0, 18, 14, 5, 0.15]   # v6.7 (owner: massive explosions, like Freelancer): was [24, 10, 8, 2, 0.14]
# v13.576 (owner): rolling smoke with fire inside it (scripts/smoke_fx.gd), from the RTS's flipbooks
const SMOKE_MAX := 36                    # puffs alive at once (the oldest gives way)
const SMOKE_LIFE := 6.5                  # s: a smoke puff, from rolling out to gone
const SMOKE_FIRE_LIFE := 3.4             # s: a fireball (flame first, then its own smoke)
const SMOKE_GROW := 0.9                  # how much wider a puff gets over its life, on top of its first swell
const SMOKE_HOLD := 0.3                  # share of its life at full strength; over the rest it thins away while it widens
const SMOKE_FRAME_EASE := 0.8            # under 1: the fire frames play fast, the drifting ones slowly
const SMOKE_RISE := 0.07                 # upward drift, x the blast size per second
const SMOKE_DRAG := 0.9                  # how quickly the outward push dies away
const SMOKE_SHIP_SIZE := [9.0, 30.0]     # m: smallest and biggest cloud inside a ship (a deck is 12 m high)
const SMOKE_SHIP_K := 0.42               # cloud size indoors = this x the blast's flash size
const SMOKE_SHIP_FIRES := 3
const SMOKE_SHIP_PUFFS := 5
const SMOKE_LOOK_SHIP := {"lit": Color(0.93, 0.94, 0.96), "dark": Color(0.36, 0.37, 0.4), "flame": Color(1.0, 0.56, 0.16)}   # white and grey: no dirt indoors
const BLAST_SIZE_PER_RADIUS := 0.12            # bigger ships blow up bigger: x (1 + this x (radius - 7))
const BLAST_SCREEN_FLASH := 0.55               # a white flash on screen when a ship goes up close by (0..1)
const BLAST_FLASH_RANGE := 600.0
# trade lanes: rings in a row between two places in one system. Dock a ring and the ship is carried down the chain.
const LANE_RING_GAP := 7000.0         # metres between rings (v9.0: systems fill their tile, lanes run 50-200 km)
const LANE_MAX_RINGS := 24
const LANE_MIN_LEN := 1400.0          # shorter runs get no lane
const LANE_RING_RADIUS := 68.0   # v11.89 (owner): lanes 2x (was 34)
const LANE_RING_METAL := Color(0.13, 0.14, 0.16)   # v13.305 (owner's ring): dark gunmetal
# v13.342 (owner: "draw the curvature like a fountain, one better object to connect it, fewer pieces"): the lane ring
# turned from one profile line: (distance from the lane's axis, along it), unit ring; and the nacelle's own profile
const LANE_RING_PROFILE := [Vector2(0.86, 0.0), Vector2(0.87, 0.14), Vector2(0.9, 0.24), Vector2(0.97, 0.3), Vector2(1.06, 0.31),
	Vector2(1.14, 0.26), Vector2(1.18, 0.16), Vector2(1.16, 0.08), Vector2(1.22, 0.03), Vector2(1.3, 0.0), Vector2(1.22, -0.03),
	Vector2(1.16, -0.08), Vector2(1.18, -0.16), Vector2(1.14, -0.26), Vector2(1.06, -0.31), Vector2(0.97, -0.3), Vector2(0.9, -0.24), Vector2(0.87, -0.14)]
const LANE_POD_PROFILE := [Vector2(0.0, -0.5), Vector2(0.1, -0.47), Vector2(0.17, -0.38), Vector2(0.21, -0.2), Vector2(0.22, -0.06),
	Vector2(0.18, 0.0), Vector2(0.22, 0.06), Vector2(0.21, 0.2), Vector2(0.17, 0.38), Vector2(0.1, 0.47), Vector2(0.0, 0.5)]
const LANE_POD_AT := 1.4        # the nacelle's axis, this far out on the left (on the ring's crest)
const LANE_RING_SEGS := 36      # pieces round the ring (v13.342: fewer triangles than the old box ring)
const LANE_POD_SEGS := 12       # round the nacelle
const LANE_RING_SMOOTH := 1     # points between each pair of the profile's
const LANE_GO := Color(0.2, 1.0, 0.35)            # its glow on the side you fly in from (your right-hand row)
const LANE_STOP := Color(1.0, 0.18, 0.12)         # and on the far side (the oncoming row)
const LANE_RING_LIGHTS := false                  # (the old green / yellow / red lamps beside each ring)
const LANE_RING_TUBE := 0.2      # v11.99: how thick the solid ring frame is (share of the ring radius)
const LANE_STACK := 220.0   # v11.89: 2x with the rings
#            # the two directions sit this far apart, one ring above the other
const LANE_PLANET_STANDOFF := 4400.0   # v11.89: 2x
#  # v11.73 (owner: lanes too close to the planet): past the outer air, this much further out
const LANE_STANDOFF := 900.0   # v11.89 (owner: room to see the lane when you come out): was 330
#         # the end rings sit this far from the station / planet surface / gate
const LANE_STATION_EXTRA := 1600.0   # v11.89: was 700
#    # v11.43 (owner): the station end ring sits this much further out again (big spiky stations)
const LANE_DOCK_RANGE := 480.0   # v11.89: 2x
#       # the LANE prompt shows inside this distance of a ring
const LANE_SPEED := 10000.0           # cruise in the lane (m/s) (v11.2 owner: half; was 20000) (v9.0 owner, Freelancer-size systems: any lane ride ~10-30 s; was 650)
const LANE_RAMP := 2.5                # seconds to reach it
const LANE_SLOW_DIST := 26000.0       # start slowing this far from the last ring (v9.0: was 700 at 650 m/s)
const LANE_EXIT_SPEED := 50.0
const LANE_TINT := Color(0.35, 0.85, 1.0)
const LANE_TUNNEL_LEN := 1800.0       # v12.89 (owner: looking back in the lane, "the hole behind me is incomplete ... make it longer ... a little fade"): was 640. The energy tunnel that rides on the ship (v1.4u: was 240; long enough to pass behind the camera)
const LANE_MIN_SPREAD := 30.0         # v11.10 (owner): degrees two lanes leaving one place must be apart; closer = chain from the nearer place
const LANE_RING_STRETCH := 220.0   # v11.89: 2x
#     # v11.10 (owner): each light ring is a soft band this long along the lane
const LANE_RING_GLOW := 0.45          # v11.10: how bright the band is at its middle (see-through)
const LANE_LIGHT_RINGS := 7           # v11.7 (owner): rings of light rushing past in a lane
const LANE_RING_PACE := [0.8, 4.0]     # v11.7: rings passing per second, slow -> full lane speed
const LANE_TUNNEL_RADIUS := 92.0   # v11.89: 2x
#      # v1.4u: was 15; wide enough that the chase camera sits inside it
const LANE_SPLASH := 0.5              # seconds of ring glow as you pass
# planet type -> surface biome for the one-tile surfaces on every planet (scripts/surface.gd)
const PLANET_BIOME := {"terran": "forest", "jungle": "jungle", "ocean": "ocean", "ice": "ice", "desert": "desert", "lava": "volcanic",
	"dead": "barren", "gas": "clouds", "city": "city", "crystal": "crystal", "toxic": "toxic", "machine": "machine"}

# ---------------------------------------------------------------- Job P (v1.4m)
const TEXT_BUMP := 2                  # HUD and room text below TEXT_BUMP_BELOW px is drawn this much bigger
const TEXT_BUMP_BELOW := 17
const TEXT_MIN := 13                  # nothing on the HUD is smaller than this
# v1.7p (owner: "better readability on phone all around, bigger text"): every size in the game is scaled by this
# (the HUD, maps, hub, settings, title), and nothing drawn is under TEXT_FLOOR px.
const TEXT_SCALE := 1.25
const TEXT_FLOOR := 15
static func ts(size: int) -> int:
	return maxi(TEXT_FLOOR, int(round(size * TEXT_SCALE)))

# v1.7r (owner): the tutorial. Tap CALL with nothing targeted and the guide teaches the next lesson.
# The guide is Kim, the owner's tech officer ("tutor" in CHARACTERS; faces tutor_normal / smile / serious / sad).
# Each lesson can have an acted clip (owner's videos, numbered 1-10): assets/tutor/tutor_<n>.ogv, its own pack
# "tutor_<n>". With the clip ready it plays in her comms portrait with its own voice; without it the line is spoken.
## v12.61 (owner: "Aurora can give you tips until you know them, and then she doesn't tell you them anymore"): each tip
## comes up when it fits (where says when) until you've done the thing once (GS.learn_tip); TIPS on the START menu
## switches them off.
const EVEE_TIPS := {
	"home": {"where": "dock", "line": "Docked. I've made this your home point: if you're shot down, the tug brings you back here. Want it to stay put? Go to MY QUARTERS and tap SET HOME POINT."},
	"cruise": {"where": "launch", "line": "Tip: tap the SPEED readout at the top for CRUISE. You fly at full speed without holding the stick forward; pull back or tap STOP to end it."},
	"planet_map": {"where": "planet", "line": "On a planet, tap the radar for the planet map: zoom, pick a dock or a facility, SET COURSE, and I'll fly us there."},
	"atlas": {"where": "planet_dock", "line": "This world's map is mostly blank until we fly it. The SUPPLIES room here sells its ATLAS: it charts every sector."},
}
const EVEE_TIP_GAP := 40.0   # seconds between two of her tips at least
const TUTOR_ID := "tutor"
const TUTOR_HINT := "Need help? Tap LOG, pick TARGET / CONTROL, then CALL for a lesson."
const TUTOR_CLIPS := 10
const TUTOR_VIDEO := false   # v1.8a (owner: the clips stuttered on the phone): Kim talks with pictures and text, not video
# Each lesson: id, the line (what she says in the clip), "when" (a situation that moves it to the front:
# "hostiles", "planet", or ""; not "dock": you start next to a station), and "video" (the clip number). The intro always comes first.
const TUTORIAL := [
	{"id": "intro", "when": "", "video": 1, "line": "[smile]Oh! Hey, pilot. I'm Kim, your tech officer. Need help? Just tap CALL."},
	{"id": "fly", "when": "", "video": 2, "line": "[smile]Hey, it's okay, I gotcha. Left stick flies, right stick aims."},
	{"id": "fire", "when": "hostiles", "video": 3, "line": "[smile]Ooh, want to shoot something? Tap FIRE once, and it keeps going."},
	{"id": "missile", "when": "hostiles", "video": 4, "line": "[serious]Okay, focus. Hold the missile button until it locks, then let go."},
	{"id": "shield", "when": "hostiles", "video": 5, "line": "[sad]Ouch, you're taking hits! Tap SHIELD, then REPAIR. You'll be fine."},
	{"id": "map", "when": "", "video": 6, "line": "[smile]Hmm, lost? Open the MAP, tap GO TO, and follow the gold line."},
	{"id": "dock", "when": "", "video": 7, "line": "[smile]Ah, yeah. Need credits? Dock at a station and grab a job."},
	{"id": "planet", "when": "planet", "video": 8, "line": "[normal]You know what? On planets, shoot the ground to dig. Caves hide down there."},
	{"id": "mech", "when": "", "video": 9, "line": "[smile]Oh, this is my favourite! Tap MECH and your ship walks!"},
	{"id": "warp", "when": "", "video": 10, "line": "[smile]Warp gates jump systems. That's it, pilot, you're ready. Call me anytime."},
]
static func tutor_clip(n: int) -> String: return "res://assets/tutor/tutor_%d.ogv" % n
# ---------------------------------------------------------------- Job AR (v1.5o): the special lock-on super move (docs/SPECIAL_MOVE.md)
const SPECIAL_ARM_AT := [0.5, 0.25]     # hull shares at which the special arms (half, then critical); once each until repaired
const SPECIAL_RESET_AT := 0.75          # repaired above this, both are ready to earn again
const SPECIAL_LOCK_TIME := 2.4          # (before v1.9b) the old hold-to-lock time; the charge now builds missile locks (LOCK_STEP each)
const SPECIAL_MIN_POWER := 0.35         # v1.9c: a quick tap's beam hits the hull at this share of a full charge (shields still go)
const SPECIAL_TURN_TIME := 0.6          # v1.9c: on release the ship turns to face the target within this many seconds ...
const SPECIAL_TURN_RATE := 9.0          # ... swinging round this fast (share of the angle per second) ...
const SPECIAL_FACE_DEG := 3.0           # ... until it points within this of the target, then fires
const SPECIAL_CONE_DEG := 25.0          # keep the target inside this cone ...
const SPECIAL_RANGE := 1300.0  # v1.9b: press SPECIAL with a hostile this close           # ... and this range while charging, or the lock breaks
const SPECIAL_BREAK_CHANCE := 0.55      # chance per second the target jinks to break the lock
const SPECIAL_ROLL_TIME := 0.8          # one full barrel roll while charging takes this long
const SPECIAL_CUTIN_TIME := 2.2         # the pilot cut-in
const SPECIAL_BEAM_TIME := 0.9          # the energy blast on screen
const SPECIAL_BEAM_WIDTH := 16.0        # its radius (m): a big, hard-to-miss hit area
const SPECIAL_BEAM_OVERFLOW := 0.45     # after stripping the shields, this share of the target's max hull goes through
const SPECIAL_SIDE_HIT := 0.55          # |beam . target's side| above this = a side hit: that wing comes off
const SPECIAL_SWARM_TURN := 1.6         # the special swarm steers this much harder than normal missiles
const SPECIAL_SWARM_DODGE := 0.35       # ... and the target's dodge chance against it is this share of normal
const SPECIAL_LAUNCHERS := 1            # identical light launchers fitted (the twin-launcher rule: locks x launchers); 1 until the hangar fits two
const MISSILE_EXPIRE_BLAST := true      # a missile that runs out of life bursts into a round explosion zone
# v1.7u (owner: "missiles should always track"): your missiles can't be shaken off. An enemy may still swerve or
# outrun one, but the fuse is short: after MISSILE_LIFE seconds it blows up where it is. Every missile blast shows its
# radius: a white see-through sphere (light) or a six-pointed star burst (super), and anything inside takes splash.
const MISSILE_LIFE := 4.0               # s: the fuse
const MISSILE_BLAST_RADIUS := 18.0      # m: a light missile's blast sphere
const HEAVY_MISSILE_BLAST_RADIUS := 60.0  # m: the super missile's star burst
const MISSILE_SPLASH := 0.5             # share of the missile's damage at the centre of the blast (falls to 0 at the edge); the hit target takes full damage
const BLAST_SHAPE_COLOR := Color(1, 1, 1, 0.32)
const BLAST_SHAPE_TIME := 0.6           # s: grows, then fades
const BLAST_STAR_POINTS := 6            # the super blast: a sphere with this many spikes (one each way along three axes)
const DECOY_RADIUS := 26.0              # an enemy missile this close to one of your mines detonates on it (the mine goes too)
const PLAYER_PILOT_FACE := "gp/unity_01"  # v1.5q placeholder (owner: a character picture for now): the cut-in shows it big in the middle
# ---------------------------------------------------------------- Job AS (v1.5p): the Elyza fighter (folding wings) and the hangar
# The owner's hl_s_elyza file held two forms of one ship; the open form (wings out on their arms) was the clean, even
# one, so the game copy is that one, mirrored, nose at -Z, split into Body / WingL / WingR. The closed form is the same
# model with the wings folded in by SHIP_WINGS (model units): that is how it flies. Each ship can have its own SPECIAL
# move (SHIP_SPECIAL_MOVE): the Elyza fighter swings its wings out while it barrel-rolls; any other ship just rolls.
# ---------------------------------------------------------------- EXPERIMENT (branch planet-blocks-test): big-block ground
# The owner's Minecraft-style destructible ground, light version (no voxel engine): one test patch on New Terra's
# mountains tile built from big blocks that will split into four when hit, down to half a mech. Step 1: looks only.
const BLOCK_TEST := {"planet": "new_terra", "tile": 3, "center": Vector2(500, -700), "size": 800.0}
const BLOCK_BIG := 20.0        # big block (m): a ship-sized chunk; splits 20 -> 10 -> 5
const BLOCK_MIN := 5.0         # the smallest block: half a mech; also the height step of the ground
const BLOCK_SKIRT := 120.0     # how deep the outer edge of the patch goes (covers the sunk sheet's slope)
const BLOCK_SINK := 260.0      # the smooth ground under the patch is sunk this far (out of sight below the blocks)
# v13.272 (owner: "plain cities on the planets for GTA-style chases: floors, rooms, elevators; a city block one small map;
# one terrain tile becomes a nine-block city streamed like the terrain"): scripts/city_plan.gd
const CITIES := true
const CITY_BIOMES := ["city"]       # (v13.272; v13.274: CITY_LAND decides)
const CITY_LAND := {"city": 3, "coast": 3, "jungle": 2, "forest": 1, "industrial": 1}   # v13.274: green land gets a city at its tile's centre: 2 = a 2 x 2 of blocks, 1 = one block (snow, desert, rock: none)
const CITY_OFFCENTRE := 1.2        # v13.302: a city this many regions per extra block across may sit off the tile's middle (beside its port)
const CITY_FORCE := {"new_terra": {5: 3}}   # v13.316 (owner: "another good sized tile, same size city, same kind of build"; picked B3 Forest): tile -> blocks across, on top of the ones CITY_LAND picks
const SOLDIER_DROP_MECH := true   # v13.345: a guard made a soldier keeps no hidden mech under it (graphics memory on phones)
const BUS_SEAT := Vector3(0.0, 3.2, 1.0)   # v13.350: where you sit on a bus you ride (its own frame: up, and a little back)
const CITY_LOOPS := true            # v13.348 (owner: "like a Hot Wheels track, everything loops together"): every street end turns round in a loop
const LOOP_R := 22.0                # m: a street's turning loop (its inner lane)
const LOOP_OUT := 6.0               # m out past the city's edge before it turns
const CITY_APRON := 500.0           # v13.348: m round a city the land lies flat at its street level (its loops and interchanges stand on it), then eases back
## v13.345 (owner: "roads linking all the cities across the terrains"): raised highways between a world's cities
const HIGHWAYS := true
const HIGHWAY_W := 28.0             # m: the deck (four lanes and edges)
const HIGHWAY_CLEAR := 22.0         # m over the land at the least
const HIGHWAY_SLOPE := 0.07         # the steepest it climbs or falls
const HIGHWAY_STRAIGHT := 520.0     # m straight out of a city before it turns (past the skyways' interchanges)
const HIGHWAY_STEP := 45.0          # m between the points of its curve
const HIGHWAY_PIER_EVERY := 70.0    # m between its piers
const HIGHWAY_PIER_OFF := 9.0       # m either side of its middle
const HIGHWAY_PIER_W := 4.0         # m square
const HIGHWAY_PIER_MIN := 6.0       # no piers where the deck is this close to the ground
const HIGHWAY_GRID := 100.0         # m: the grid it picks its way over the land on
const HIGHWAY_ROAM := 1500.0        # m it may stray from the straight line between the cities
const HIGHWAY_CLIMB_COST := 14.0    # each metre up or down costs this many metres of road
const HIGHWAY_HIGH_COST := 3.0      # ...and land this high over the cities, per metre, on each step
const HIGHWAY_TUNNEL_COVER := 6.0   # m of land over the deck before it counts as a tunnel
const HIGHWAY_PORTAL_H := 12.0      # m: a tunnel portal's height over the deck
const HIGHWAY_DRAW_GROW := 1500.0   # m: a tile draws the highways that come this near it
const FLEET_MAP_PX := 64.0   # v13.357: the flagship's height on the system map (px); the other classes by FleetCatalog.MAP_SCALE
const CITY_WIDEN := {"new_terra": {4: 1}}   # v13.344 (owner: "the capital should be the biggest city"): a ring of outskirt blocks round the capital's core (tile -> blocks out)
const OUTSKIRT_H := 0.5                     # their towers: half the core's height
const OUTSKIRT_VARY := Vector2(0.8, 1.25)   # ...give or take
const OUTSKIRT_R := Vector2(0.75, 1.0)      # their giant a little slimmer
const OUTSKIRT_STYLES := ["slab", "twin", "cluster", "slab"]
const CITY_TOWNS := {"new_terra": {8: 2}}   # v13.319 (owner: "a small town, no huge skyscrapers, the same look smaller"; picked C3 Red Canyon): tile -> blocks across
const TOWN_TOWER_H_MAIN := Vector2(55.0, 85.0)   # m: a town block's middle tower (a city's is 225-575)
const TOWN_TOWER_H := Vector2(22.0, 45.0)        # m: its slim ones
const TOWN_MAIN_R := 0.55                        # its middle tower this much the width of a city's
const DEVELOP_WORLDS := true      # v13.363 (owner: "every planet should feel developed, like Unity"): CityPlan._develop settles every world (capital, city, towns)
const DEVELOP_CAPITAL_RING := 1   # a developed capital's ring of outskirt blocks round its 3 x 3 core (Port Meridian's)
const CITY_BY_LIVABILITY := true   # v13.514 (owner): fewer, domed cities on harsh and barren worlds (CityPlan.livability)
const LIVABLE_LOOKS := ["terran", "city", "jungle", "forest", "ocean"]
const BARREN_LOOKS := ["dead", "lava"]
const CITY_TILES_BIG := 2           # a 3 x 3 world has cities on at most this many tiles (a smaller one: 1)
const CITY_NO_OUTPOST := ["ocean", "sun", "clouds"]   # a world with no green land gets one block on its first tile that isn't one of these
const CITY_SLOPE := 350.0           # v13.275: m over which the land round a city eases from its street level back to its own
const CITY_BASE_CLEAR := 250.0
# v13.276 (owner: "populate the city with people"): scripts/city_life.gd
const CITY_PEDS := 24               # people in the pool round you (reused, never more)
const CITY_PED_RANGE := 260.0       # m: they're only on the blocks this close; past it they go back in the pool
const CITY_PED_ALT := 220.0         # m over the street: higher than this (flying over) there's nobody down there
const CITY_PED_INDOORS := 0.15      # share standing about in a ground-floor room
const CITY_PED_OUT_OF_DOOR := 0.2   # share that step out of a street door
const CITY_PED_GO_IN := 0.35        # of the walkers, the share that turn in at a door later
const CITY_PED_MODELS := ["future_soldier", "phenom_isara", "phenom_thalen", "phenom_vyrela", "phenom_xerathion", "phenom_aurelian_guard"]      # m: a facility / raid base / mission point keeps this far off a city square
const CITY_CLEAR := 120.0           # m kept clear between the city and a port's pad island / a facility
const CITY_AVENUE := 6              # cells (5 m) of avenue on each edge of a block: 60 m between blocks
const CITY_ALLEY := 4               # cells: the alley through the middle of a block
const CITY_PAVEMENT := 2            # cells of pavement round each building
const CITY_FLOORS := [3, 8]         # floors of a building ...
const CITY_FLOORS_DOWNTOWN := [8, 16]   # ... and in the middle block
const CITY_TRIM := Color(0.3, 0.95, 1.0)   # v13.280: the glowing trim lines, corner fins, parapets and crowns of the city
const CITY_PANEL := Color(0.82, 0.84, 0.87)   # v13.302: white panels (was dark metal 0.34, 0.37, 0.43)   # v13.280: the panel band of the clean outline (dark metal: the glowing trim stands out)
const CITY_GLASS := Color(0.1, 0.17, 0.26)    # its window band (dark glass)
const CITY_WINDOW_LIT := Color(1.0, 0.85, 0.55)   # a lit room seen through the glass
const CITY_LIT_SHARE := 0.35        # share of window pieces lit
const CITY_SHELL_PIECE := 2.5       # m: a building's outline wall is drawn in pieces this wide (each one there while the wall behind it stands)
const CITY_DOME_SPREAD := 1.04     # v13.280 (owner: "domes over cities on airless worlds"): the dome reaches this much past the city's corners
const CITY_DOME_HEADROOM := 70.0    # m over the tallest roof (spires and crowns stay inside)
const CITY_DOME_RIB := 1.6          # m: half the width of a glowing rib of its frame
const CITY_DOME_GLASS := Color(0.55, 0.85, 1.0, 0.13)   # the dome glass (a faint blue shimmer: you fly through it, the air stays in)
const TRAFFIC_POOL := 18            # v13.282 (owner: "hover traffic: simple stand-ins, cars, buses, trucks, low along the streets"): vehicles round you (reused)
const TRAFFIC_MIX := {"car": 6, "bus": 1, "truck": 2}   # share of each kind in the pool
const TRAFFIC_SIZE := {"car": Vector3(4.6, 3.2, 10.0), "bus": Vector3(6.0, 7.0, 28.0), "truck": Vector3(6.0, 7.5, 22.0)}   # m: width, height, length (people are 3.8 m)
const TRAFFIC_SPEED := {"car": Vector2(18.0, 30.0), "bus": Vector2(10.0, 14.0), "truck": Vector2(12.0, 18.0)}   # m/s
const TRAFFIC_COLORS := [Color(0.85, 0.12, 0.15), Color(0.95, 0.75, 0.15), Color(0.15, 0.45, 0.9), Color(0.92, 0.93, 0.95), Color(0.12, 0.13, 0.15), Color(0.55, 0.2, 0.75), Color(0.1, 0.65, 0.55)]
const TRAFFIC_HOVER := 1.2          # m over the street
const TRAFFIC_LANE_W := 6.0         # m a lane
const TRAFFIC_LIGHT_GREEN := 9.0     # v13.324 (owner: "traffic lights where cars stop and cars go"): s of green each way ...
const TRAFFIC_LIGHT_AMBER := 2.0     # ... then amber, then the other way's turn
const TRAFFIC_LIGHT_H := 8.0         # m: the light post (v13.335: no posts now)
const STREET_MARK_UP := 0.06        # v13.336: m the street markings lie over the street
const STREET_DASH := 6.0            # m a dash of a lane line (and the gap)
const TRAFFIC_PANEL_H := 1.6     # v13.349 (owner: "a long green panel that turns red"): m tall
const TRAFFIC_PANEL_T := 0.6     # m thick
const TRAFFIC_PANEL_SPAN := 0.92 # of the road's width it spans
const TRAFFIC_PANEL_BACK := 3.0  # m before the crossing's edge
const TL_STYLE := "holo"         # v13.353 (owner's second picture): "holo" = a glass sign floating over the crossing; "gantry" = the corner gantries (v13.352)
const TL_HOLO_H := 20.0          # m: the floating sign's middle over the street
const TL_HOLO_W := 26.0          # m: the sign's square (each glass panel is half of it wide)
const TL_HOLO_PH := 5.5          # m: the glass panels' height
const CITY_DRESS := true         # v13.354 (owner's picture): street lamps with banners, lit bollards, cherry trees on the pavements
const DRESS_EVERY := 32.0        # m between the street lamps (and the trees, between them)
const DRESS_BOLLARD_EVERY := 8.0 # m between the kerb's bollards
const DRESS_CORNER := 70.0       # m kept clear at each corner (the footbridges' escalators)
const DRESS_LAMP_H := 11.0       # m: a street lamp
const DRESS_TREE_H := 10.0       # m: a cherry tree
const DRESS_TREE_R := 4.2        # m: its crown
const DRESS_FAR := 900.0         # m: past this the dressing isn't drawn
const DRESS_BANNER := Color(0.42, 0.3, 0.78)
const DRESS_TRUNK := Color(0.28, 0.2, 0.18)
const DRESS_BLOOM := Color(1.0, 0.62, 0.82)
const CITY_ZEBRAS := true        # v13.353 (owner's picture): zebra crossings into every crossing
const ZEBRA_FROM := 1.5          # m past the crossing's edge
const ZEBRA_LEN := 6.0           # m long (the stop line is behind them)
const ZEBRA_STRIPE := 1.2        # m wide stripes, as wide again apart
const TL_H := 22.0               # v13.352 (owner's picture): m: the gantry's arm over the street (a mech, about 14 m, walks under the panel)
const TL_BACK := 4.0             # m before the crossing's edge
const TL_PANEL_H := 4.2          # m: the glass panel's height
const TL_LAMP_R := 1.3           # m: its round lamp
const TRAFFIC_LIGHT_FLOAT_H := 16.0  # v13.335 (owner: "floating signs above"): m over the middle of the crossing the light hovers
const TRAFFIC_STOP_GAP := 10.0       # m: cars wait this far short of the crossing (v13.353: behind the zebra crossing and its stop line; was 4)
const TRAFFIC_LIGHT_SEE := 70.0      # m: how far ahead a car minds a red light or the car in front
const TRAFFIC_CAR_GAP := 14.0        # m kept to the car in front in a queue
const CITY_SOLID_PAD := {"foot": 1.0, "car": 2.6, "mech": 4.0, "ship": 6.0}   # v13.325 (owner: "cars are solids, people are solids"): how wide you are against them (m)
const CITY_PED_RADIUS := 0.9         # m: a person, as a post
const TRAFFIC_YIELD := 22.0          # m: a street car stops this far short of you when you stand in its lane
const TRAFFIC_RANGE := 400.0        # m round you that has traffic
const TRAFFIC_ALT := 250.0          # m over the street: higher than this, none
const TRAFFIC_SPAWN_EVERY := 0.3    # s between new vehicles (until the pool is out)
const STEAL_REACH := 14.0           # v13.283 (owner: "stealing cars"): m from a vehicle (your middle to its) to STEAL it
const CAR_DRIVE_SPEED := 55.0       # m/s top speed in a car you took (the traffic drives 10-30)
const TRAFFIC_PARKED_MAX := 6       # vehicles you left on the street that stay (the oldest goes)
const HEAT_MAX := 5.0                # v13.284 (owner: "police chase, a heat bar in the faction's colour"): the bar's 5 steps
const HEAT_CAR_THEFT := 1.0         # heat for taking a car
const HEAT_COP_KILL := 1.0          # ... for downing one of their police ships
const HEAT_COPS_PER_LEVEL := 2      # police ships after you per step of heat (in their own or their allies' space)
const HEAT_WAVE_EVERY := 12.0       # s between reinforcement waves
const HEAT_WAVE_MAX := 3            # ships in one wave
const HEAT_SIGHT := 1500.0          # m: a police ship this close keeps you seen
const HEAT_COOL := 25.0             # s out of their sight to drop one step
const HEAT_ESCAPE_RATE := 1.0       # steps a second it drains in neutral space or in a nebula (you got away)
const HEAT_FOLLOW_MAX := 6          # ships that can follow you into the next place
## who stands with whom (the police of a faction get backup in its allies' space). A first guess: one line each to change.
const FACTION_ALLIES := {"Liberator": ["Unity", "Elyza", "Solarion"], "Unity": ["Liberator", "Elyza", "Solarion"], "Elyza": ["Liberator", "Unity", "Solarion"], "Solarion": ["Liberator", "Unity", "Elyza"],
	"Savagers": ["Imperium", "Covenant", "Orion"], "Imperium": ["Savagers", "Covenant", "Orion"], "Covenant": ["Savagers", "Imperium", "Orion"], "Orion": ["Savagers", "Imperium", "Covenant"]}
const SAFEHOUSE_REACH := 9.0        # v13.285 (owner: "safehouses"): m from the safehouse door to REST
const GARAGE_REACH := 16.0          # m from the garage bay to STORE / TAKE CAR
const GARAGE_MAX := 3               # cars kept in the garage
const GARAGE_GATE_W := 12.0         # m: the gate's opening
const GARAGE_GATE_H := 9.0
const GARAGE_SIDE := 26.0           # m along the street from the safehouse door
## v13.286 (owner: "radio", GTA style): in a car the music is the radio. RADIO steps through the stations; each plays
## one of the game's own moods (its tracks, one after another).
const RADIO_STATIONS := [{"name": "SPACEWAYS 101", "mood": "space", "tag": "easy cruising"}, {"name": "RIFT FM", "mood": "battle", "tag": "loud and fast"},
	{"name": "BLOODWATER 66", "mood": "dark", "tag": "dark side of the city"}, {"name": "VOID DRIFT", "mood": "void", "tag": "late-night ambient"},
	{"name": "INTERSTELLAR AM", "mood": "explore", "tag": "the long road"}, {"name": "RADIO OFF", "mood": "", "tag": ""}]
const GANG_HOSTILE := -20.0         # v13.287 (owner: "gangs"): standing under this and a gang's enforcers come for you on its turf
const GANG_START_REP := 0.0
const GANG_WING := 3                # enforcer gunships in a wing
const GANG_WING_EVERY := 40.0       # s before another wing comes (while you stay on hostile turf)
const GANG_KILL_REP := 5.0          # standing lost with a gang for each of its enforcers you down
const GANG_JOB_REP := 12.0          # standing gained for a job done (a hit costs as much with the other gang)
const GANG_JOB_PAY := {"boost": 900, "courier": 500, "hit": 1400}
const GANG_COURIER_TIME := 150.0    # s to get there
const GANG_DROP_R := 14.0           # m: the drop point / door ring
const GANG_FACTION := "Savagers"    # whose gunships the gangs fly (raider hardware, no faction standing involved)
const VIEW_ZOOM_MIN := 0.6           # v13.288 (owner: "pinch to zoom on every map and viewer"): how far out ...
const VIEW_ZOOM_MAX := 4.0           # ... and in
const BAY_TILT_MAX := 0.6            # rad the hangar model tips up or down with one finger
const BAY_GUN_K := 2.0               # v13.290 (owner: "I don't see the weapons equipped"): fitted guns drawn this much bigger on the hangar ship
const BAY_WEAPON_YAW := 0.65         # rad: in the WEAPONS tab the ship turns three-quarters on, so the guns show side on (front on they're just muzzles)
## v13.292 (owner's vehicle sheets): which drawn vehicles play each kind of traffic (a list cycled through the pool)
const TRAFFIC_MODELS := {"car": ["taxi_pod", "compact_pod", "arrow_coupe", "taxi_pod", "family_capsule", "street_racer", "air_yacht", "police_interceptor", "vip_stretch", "gang_bruiser", "unmarked_interceptor", "taxi_pod"],
	"bus": ["city_skybus", "prisoner_transport"],
	"truck": ["freight_hauler", "cargo_skiff", "medi_flight", "news_van", "tow_skiff", "security_carrier", "armored_police", "military_afv"]}
const VEHICLE_ROOF_AT := 0.72         # the top-view picture sits at this share of the vehicle's height (its roof line)
const GUARD_WAKE_R := 320.0         # v13.295 (owner: "the alarm room was super laggy"): guards farther than this (m) wait frozen ...
const GUARD_DECK_DY := 30.0         # ... and so do those on another deck
const GUARD_LOD_EVERY := 0.3        # s between checks
# v13.302 (owner's concept art: white sci-fi megatowers, "look at the shapes, the colours, the size"): every building is a
# walkable podium (its first CITY_PODIUM_FLOORS floors of rooms) with a megatower on top (CityTowers)
const CITY_TOWERS := true
const TOWER_BREAK := true         # v13.471 (owner: "each building stays one solid model until a missile hits it; then only the area round the hit swaps to blocks in the building's colours; hit again and they break loose as debris; if enough of the bottom goes, the part above comes down; not the capitol") (TowerBreak)
const TOWER_VOXEL := 2.5          # the blocks a hit tower wall turns into (m)
const TOWER_FALL_BLOCK := 6.0     # the coarser blocks a falling top is drawn with (m)
const TOWER_COLLAPSE_FRAC := 0.5  # a 5 m band of a tower that has lost this share of its wall brings down everything above it
const TOWER_CUTS_MAX := 32        # holes the tower shader can hold
const TOWER_BOX_CUTS_MAX := 16    # whole pieces gone (fallen tops) the tower shader can hold
const TOWER_DEBRIS_MAX := 320     # debris pieces alive at once (the oldest go first)
const TOWER_DEBRIS_LIFE := 25.0   # seconds a piece lies about
const TOWER_LAND_PIECES := 260     # debris pieces a falling top bursts into where it lands
const TOWER_RUBBLE_LIFE := 90.0   # v13.472: seconds the heap a fallen top leaves lies there
const TOWER_RUBBLE_MAX := 1500   # v13.472: settled pieces kept in the one rubble object (the oldest go first)
const TOWER_FLOOR_H := 8.0      # v13.474 (owner: "do eight ... 12 is double the size of a mech"): floors inside a holed tower, one every this (a 6 m mech fits, tight)
const TOWER_FLOOR_T := 0.8      # their thickness
const ROOM_WALK := {"imperium_lift_lobby": {"glb": "res://assets/rooms3d/imperium_lift_lobby.glb", "title": "Imperium Capital  ·  Lift Lobby (3D test room)",
	"start": Vector3(0, 0.1, 6.0), "ambient": 0.9,
	"lights": [Vector3(-7, 18.5, 3), Vector3(7, 18.5, 3), Vector3(0, 18.5, -3), Vector3(-7, 18.5, -5), Vector3(7, 18.5, -5)]}}   # v13.486 (owner: "put it in the game so I can walk it"): built 3D rooms you can walk (RoomWalk); WALK ROOM on the ship dealer page
const TOWER_FLOOR_DARKEN := 0.12 # v13.479: floors are the tower's own colour, this much darker again than its blocks
const TOWER_FLOOR_CHUNKS := 40   # v13.479 (owner: "if you hit the floor ... a chunk cut out of the floor too"): most floor pieces one blast throws
const TOWER_DROP_FRAC := 0.8     # v13.475: this share of the wall gone round the cut and the top drops straight down, crumbling; less (a felling cut on one side) and it tips like a tree toward the gap
const TOWER_TIP_OFF := 0.3       # the gap is lopsided when its middle sits this share of the footprint's size off centre (a felling cut): then it tips; spread round evenly (charges all round) it drops
const TOWER_CHUNK_VOL := 1200.0  # m3 of falling building per chunk where it lands (the mess scales with how much comes down)
const TOWER_LAND_MIN := 30       # the least chunks a fallen top leaves
const TOWER_GRAVITY := 9.8
const TOWER_BLOCK_DARKEN := 0.22  # v13.476 (owner: "the building's own colour, a bit darker"): blocks and rubble are the tower's own colour this much darker
const TOWER_BLOCK_VARY := 0.12    # and vary this much from block to block
const CITY_BRIDGE_MIN_FLOOR := 3       # v13.305 (owner: "a bridge so low the traffic can hit it"): walkway bridges only this floor up (~25 m)
const CITY_PODIUM_FLOORS := 4           # floors of rooms under each tower
const TOWER_H_DOWNTOWN := Vector2(475.0, 575.0)   # v13.305 (owner: "way too high: half that at the tallest")  # m over the podium: the downtown block's giant
const TOWER_H_MAIN := Vector2(225.0, 380.0)       # each other block's giant
const TOWER_H_SLIM := Vector2(65.0, 140.0)       # the slim towers in the lots' far corners
const TOWER_MEGA_R := 135.0             # m: a block giant's foot (corner to middle), over its four main buildings
const TOWER_SLIM_GROW := 1.15           # a slim tower a little wider than its podium's outline
## v13.394 (owner: "other cities on the allies' and rivals' planets ... use their colour theme and change the building
## order, similar to New Terra"): each world's cities in its owner's colours, with its own mix of tower builds and
## heights (CityTheme). New Terra (Unity) keeps the look it has. panel: the white concrete tinted; trim: the glowing
## lines (was cyan); glass: the window glass tint; lit: the lit rooms; styles: the giant towers' builds in turn;
## h: their heights x; slim: the slim towers' heights x.
const CITY_THEMES := {
	"Unity": {"panel": Color(1.0, 1.0, 1.0), "trim": Color(0.3, 0.95, 1.0), "glass": Color(1.0, 1.0, 1.0), "lit": Color(1.0, 0.85, 0.6), "styles": ["cluster", "twin", "slab", "cluster"], "h": 1.0, "slim": 1.0},
	"Imperium": {"panel": Color(0.42, 0.40, 0.42), "trim": Color(1.0, 0.18, 0.15), "glass": Color(0.9, 0.7, 0.65), "lit": Color(1.0, 0.55, 0.3), "styles": ["slab", "slab", "twin", "slab"], "h": 1.15, "slim": 0.9},
	"Liberator": {"panel": Color(0.78, 0.86, 0.72), "trim": Color(0.4, 1.0, 0.25), "glass": Color(0.8, 1.0, 0.9), "lit": Color(1.0, 0.9, 0.65), "styles": ["twin", "cluster", "twin", "slab"], "h": 0.85, "slim": 1.1},
	"Covenant": {"panel": Color(1.0, 0.86, 0.58), "trim": Color(1.0, 0.78, 0.25), "glass": Color(1.0, 0.9, 0.7), "lit": Color(1.0, 0.8, 0.45), "styles": ["cluster", "cluster", "twin", "cluster"], "h": 1.05, "slim": 1.0},
	"Orion": {"panel": Color(0.66, 0.72, 0.95), "trim": Color(0.65, 0.4, 1.0), "glass": Color(0.85, 0.8, 1.0), "lit": Color(0.85, 0.8, 1.0), "styles": ["twin", "slab", "cluster", "twin"], "h": 1.1, "slim": 1.15},
	"Solarion": {"panel": Color(1.0, 0.76, 0.56), "trim": Color(1.0, 0.55, 0.15), "glass": Color(1.0, 0.85, 0.7), "lit": Color(1.0, 0.75, 0.4), "styles": ["cluster", "slab", "cluster", "twin"], "h": 0.95, "slim": 0.95},
	"Elyza": {"panel": Color(1.0, 0.74, 0.86), "trim": Color(1.0, 0.3, 0.75), "glass": Color(1.0, 0.85, 0.95), "lit": Color(1.0, 0.8, 0.9), "styles": ["twin", "twin", "cluster", "slab"], "h": 1.0, "slim": 1.2},
	"Savagers": {"panel": Color(0.62, 0.5, 0.42), "trim": Color(1.0, 0.45, 0.1), "glass": Color(0.9, 0.75, 0.6), "lit": Color(1.0, 0.6, 0.25), "styles": ["slab", "cluster", "slab", "twin"], "h": 0.8, "slim": 0.8},
	"Enemy": {"panel": Color(0.35, 0.36, 0.38), "trim": Color(0.9, 0.12, 0.2), "glass": Color(0.8, 0.7, 0.75), "lit": Color(0.9, 0.4, 0.3), "styles": ["slab", "twin", "slab", "slab"], "h": 0.9, "slim": 0.85},
}
const TOWER_STYLES := ["cluster", "twin", "slab", "cluster"]   # v13.303: how a giant's kit parts are put together (one glass core, two linked, a long slab)
const TOWER_INSET := 0.9                # the tower's footprint inside the podium's outline
const TOWER_CHAMFER := 0.2              # each corner cut back this share of its edges
const TOWER_LEDGE := 1.08               # a tier-top ledge this much wider than the tier
const TOWER_LEDGE_T := 2.5              # m thick
const TOWER_SAUCER := 1.35              # a round tower's saucer deck this much wider
const TOWER_SAUCER_T := 4.0             # m thick at the rim
const TOWER_SPINE_W := 0.22             # the dark spine: this share of a main face
const TOWER_SPINE_DEPTH := 0.05         # recessed this share of the tower's radius
const TOWER_RIB_EVERY := 14.0           # m between the glowing ribs across a spine
const TOWER_LEG_OUT := 1.18             # a giant's legs: their feet this far out on the street (share of its radius)
const TOWER_LEG_W := 8.0                # m thick
const TOWER_TIERS_MAIN := [0.34, 0.26, 0.2, 0.12, 0.08]   # a giant's tiers: shares of its height (it steps in at each)
const TOWER_TIERS_SLIM := [0.55, 0.3, 0.15]
const TOWER_STEP := Vector2(0.74, 0.84) # each tier this much of the one under it
const TOWER_SPIRE := Vector2(0.08, 0.2) # the main spire: this share of the tower's height
const TOWER_PAD_CHANCE := 0.6           # a big tower has a landing pad off its second tier
const TOWER_PAD_W := 40.0               # m wide
const TOWER_PAD_OUT := 36.0             # m out from the face
const TOWER_BRIDGE_MAX := 380.0         # m: big towers closer than this may have sky bridges
const TOWER_BRIDGE_CHANCE := 0.7
const TOWER_BRIDGE_W := 12.0            # m wide
const TOWER_BRIDGE_H := 8.0             # m tall
const TOWER_WHITE := Color(0.86, 0.88, 0.9)       # the armour panels
const TOWER_SPINE := Color(0.13, 0.14, 0.17)      # the dark spine
const TOWER_GOLD := Color(1.0, 0.72, 0.3)         # gold accents (pad edges)
const KIT_BAND := 2.5                   # v13.303 (owner's modular-building photos): m, a dark floor band between core blocks
const KIT_JOINT := 1.5                  # m, the dark joint between a white pillar's pieces
const KIT_PLANTER := 3.0                # m, a planter's height
const KIT_BEVEL_WHITE := 0.1            # a white box's edges rounded this share of its width (the HyperNURBS look)
const KIT_GLASS := Color(0.08, 0.1, 0.12)   # the glass blocks
const KIT_GREEN := Color(0.3, 0.5, 0.2)     # the planters
const CAPITOL_W := 260.0               # v13.304 (owner: "the capitol: the docking building, the highest tower"): m across its twin towers
const CAPITOL_ABOVE := 600.0           # m its roof stands over the landing deck (the tallest tower: downtown's is ~1150 over the street)
const CAPITOL_DECK_CLEAR := 320.0       # m its landing deck floats over the highest ground under it (other ports: PAD_ISLAND_CLEAR)
const DECK_R := 200.0                   # v13.306: m, the overwatch disc (the pad on one side, the dome on the other)
const DECK_SHIFT := 95.0                # m from the pad to the disc's middle
const DOME_AT := 0.45                   # the dome this share of the radius past the middle, away from the pad
const DOME_R := 48.0                    # m, the dome's radius
const DOME_H := 42.0                    # m, its rise over its glass band
const DECK_T := 14.0                    # v13.305 (owner: "the black disc on top, an overwatch"): m, the landing disc's thickness
const DECK_RIM := 14.0                  # m, its white rim
const DECK_GATE := 0.12                 # radians: the gaps in the rim (dark gate blocks)
const CAPITOL_PLINTH := 40.0            # m, its white plinth
const CAPITOL_REACH := 60.0             # m from its face to the landing deck (dark arms, a glass tunnel)
const CAPITOL_DECK := Color(0.07, 0.075, 0.085)   # the landing deck (was the island's grass)
const CAPITOL_DECK_SIDE := Color(0.82, 0.84, 0.87) # its sides and underside: white panels
const SKYWAY_Y := 75.0                  # v13.304 (owner: "futuristic overroads, skyways"): m over the street, the raised roads
const SKYWAY_Y2 := 150.0                # a second level on one avenue
const SKYWAY_W := 40.0                  # m wide (v13.320: 4 lanes, was 24)
const SKYWAY_PIER_AT := [0.25, 0.75]    # v13.320: piers at these shares along each block (clear of the crossing avenues and the alley)
const SKYWAY_PIER_OFF := 34.0           # v13.320: piers this far either side of its middle: on the pavement, off the 60 m avenue (was 18, in the road)
const SKYWAY_PIER_W := 6.0              # m square
const CITY_RAMPS := true                # v13.331 (owner: "curve and swirl round, a real loop from top to bottom; ramps that carry it up; one continuous track")
const RAMP_R := [52.0, 64.0]            # m: the spiral's radius for the skyway's level 1 and level 2
const RAMP_TURNS := [2, 3]              # whole turns down (about a 12 % slope)
const RAMP_GAP := 30.0                  # m between the city's edge, the spirals and the turning loop (v13.332: was 18)
const RAMP_SPLIT := 14.0                # v13.332: m each spiral stands off its lanes (the two of an avenue never cross)
const RAMP_MERGE := 34.0                # m past a spiral where its foot joins the street
const RAMP_WALL_H := 1.8                # m: the walls along a ramp's edges
const RAMP_WALL_T := 0.6                # m thick
const RAMP_MID := 6.0                   # m from the avenue's middle line to the middle of a spiral's two lanes
const RAMP_W := 18.0                    # m: a spiral's deck (two lanes and edges)
const RAMP_LOOP_R := 34.0               # m: the turning loop at the far end
const RAMP_STEP_DEG := 12.0             # degrees per piece of a curve
const RAMP_COLUMNS := 6                 # columns round each spiral
const CITY_FOOTBRIDGES := true          # v13.337 (owner: "crosswalks like escalators, up and over, covered; covered walkways along the roads")
const FOOTBRIDGE_H := 21.0              # m: the footbridge's deck over the street (v13.349 owner: "raised up so the mech can go under it": a mech is about 14 m; was 12)
const FOOTBRIDGE_ESC := 44.0            # m: the escalator's run along the pavement (up 21 m; v13.349: was 26)
const FOOTBRIDGE_FROM := 8.0            # m past the crossing's edge
const FOOTBRIDGE_W := 7.0               # m wide (v13.349: was 5)
const FOOTBRIDGE_ROOF_H := 4.6          # m: its glass roof over the deck (people are 3.8 m)
const CANOPY_H := 6.0                   # m: the glass canopy over the pavements
const CANOPY_POST_EVERY := 30.0         # m between its posts
const RAMP_REACH := 460.0               # m the interchanges reach out past the city (the traffic runs out there too)
const TUNNEL_W := 16.0                  # v13.304 (owner: "bridges with glass tunnels"): m wide
const TUNNEL_RING_EVERY := 36.0         # m between the white rings round a tunnel
const SHOP_ROW_H := 104.0               # v13.308 (owner: "weapon thumbnails bigger, that section a lot better"): px, a weapon row
const SHOP_PIC_W := 200.0               # px, its picture
const SHOP_DETAIL_PIC := Vector2(240, 96)   # px, the picked weapon's picture over the list
const TOWER_PAD_R_FOOT := 1.0           # m a person on foot keeps off a tower's wall (a ship: RETOPO_BOX_PAD)
const CITY_FLOOR_LAYERS := 2        # layers (5 m) a floor: 1 of room (5 m: people, not mechs), 1 of slab (v13.273: was 3)
const MODULE := 10                  # v13.273: cells a building module is across: a 3 x 3 grid of 2 x 2-cell rooms (10 m) in 1-cell walls, the middle room the lift
const CITY_BRIDGE_CHANCE := 0.6     # the chance of a walkway across the alley between two facing buildings
const CITY_SETBACK_FROM := 6        # floors from which a building steps in higher up ...
const CITY_SETBACK_IN := 3          # ... by this many cells
const CITY_COLORS := {"concrete": Color(0.8, 0.82, 0.85), "glass": Color(0.18, 0.3, 0.42), "street": Color(0.42, 0.44, 0.47),   # v13.302: the light grey plazas and white armour of the owner's art
	"walk": Color(0.68, 0.7, 0.72), "lift": Color(0.95, 0.75, 0.2), "door": Color(0.25, 0.95, 1.0), "bridge": Color(0.5, 0.52, 0.56)}
const BLOCK_MARGIN := 3.0      # column tops sit this much over the highest ground sampled under them
# Step 9 (v1.7a): the whole planet as blocks. The ground near you is built from the seed in square regions as you fly
# (the far ground stays the smooth sheet, cut out wherever a region stands). Behind ?blocks until the owner says go.
const BLOCK_REGION := 500.0         # region side (m): 10 x 10 regions per 5 km tile, 100 x 100 cells each
const BLOCK_REGION_REACH := 1       # regions this many squares around yours are built (1 = a 3 x 3 block of 1.5 km)
const BLOCK_REGION_KEEP := 1        # ...and freed once you are more than this many squares away
const FAR_GROUND_STEPPED := true  # v13.512 (owner: the block ground showed as a box in smooth land on the way down): the far ground is drawn as big flat-topped blocks (Surface._assemble_stepped)
# v1.7c (owner): landing pads sit on a floating island of blocks above the ground, so the block ground runs natural
# right under them (no flattening) and world building never has to step round a city. Later: buildings up there.
const PAD_ISLAND_RADIUS := 120.0    # island radius (m); the pad itself is 90
const PAD_ISLAND_CLEAR := 70.0      # its top floats this far over the highest ground under it (arches, roots and all)
const PAD_ISLAND_DEPTH := 45.0      # how far its rocky underside hangs down at the middle (m)
const PAD_ISLAND_CELL := 10.0       # its block size (m)
const PAD_ISLAND_BASE := true       # v13.240 (owner): the world's base stands on its port's island, beside the pad (the island grows to fit)
const PAD_RADIUS := 90.0            # the landing pad's radius (m)
const PAD_BASE_WIDTH := 200.0       # the base on the island: this wide (m)
const PAD_BASE_GAP := 25.0          # between the pad's edge and the base
const PAD_ISLAND_RIM := 20.0        # island ground left round the pad and the base
const BLOCK_REGION_FEATURES := 0.39 # features per region compared with the 800 m test patch (its area share)
const BLOCK_CUTS_MAX := 32         # (the terrain shader holds this many cut-out squares)
const BLOCK_REGION_CANYON := 0.2    # the chance a region has a canyon running through it
const BLOCK_ROCK := Color(0.32, 0.3, 0.29)   # the deep rock colour under the surface
# Step 2 (v1.5t): craters. Every block inside a blast's radius is hit; a block only partly inside splits into four
# (20 -> 10 -> 5 m) so only the hit part goes; obsidian never splits (it chips, then breaks off whole, in half).
const BLOCK_HITS := {"concrete": 6, "glass": 2, "street": 5, "walk": 5, "lift": 8, "door": 6, "bridge": 6, "sand": 1, "dirt": 2, "stone": 4, "obsidian": 8, "gold": 6, "diamond": 12, "wood": 3, "leaf": 1, "leaf2": 1, "vine": 2, "frond": 1, "glow": 1, "bloom": 1}   # light-gun hits to break a 5 m layer, by tier
const GUNS_DIG := false     # v13.355 (owner: "a lot of lag ... fire at the ground changes terrain; only missiles, mines or a nuke change the terrain"): gunfire leaves the ground alone
const SUPER_DIGS := false   # ... and so does the super beam
const BLOCK_BLAST := {"gun": [2.4, 1], "missile": [12.0, 4], "heavy": [20.0, 8], "special": [40.0, 16], "thrust": [7.5, 1], "thrust_soft": [7.5, 2]}   # [radius m, hits dealt]; thrust = the mech pushing into a wall
const BLOCK_BREAK_PIECES := {"obsidian": 2, "stone": 3, "dirt": 4, "sand": 5, "gold": 4, "diamond": 3, "wood": 3, "leaf": 5, "leaf2": 5}   # each material breaks its own way: harder = fewer, bigger pieces
const BLOCK_CLEAVE_SPEED := 12.0     # an obsidian piece landing faster than this (m/s) cleaves in half once more
const BLOCK_RUBBLE_FRAC := 0.5       # about half of what a blast breaks flies out as rubble (the rest is dust); obsidian always flies whole
const BLOCK_RUBBLE_PER_BLAST := 10   # at most this many flying pieces per blast (big chunks at the edge, small in the middle)
const BLOCK_RUBBLE_LIVE := 60        # pieces alive at once (the oldest go first)
const BLOCK_RUBBLE_REST := 25.0      # seconds a landed piece lies there before it sinks away (settling/merging is a later step)
const BLOCK_DEPTH_FLOOR := 200.0     # nothing digs deeper than this under the original ground (the kill floor comes later)
const BLOCK_DELTAS_MAX := 4000       # crater notes kept per patch (oldest dropped)
const BLOCK_CHUNK := 40              # the patch is drawn in squares of this many 5 m cells (only the hit squares redraw)
const BLOCK_SLICE_BUDGET_MS := 250.0   # v1.7q test: the longest staged slice allowed on the test machine (a phone is a few times slower)
const BLOCK_CHUNK_REGION := 20   # v1.9c: was 25 (v1.7q): smaller squares, so redrawing one after a hit is a shorter hitch
const BLOCK_REDRAW_BUDGET_MS := 6.0  # v1.9c: changed ground squares redraw a frame at a time while this much frame time is left (at least one)
# Tones from the planet's own ground colour, darker = tougher: [mix toward white (+) or black (-), keep saturation]
# v1.7g (owner's pictures, docs/blocks_look/): dirt is earthy brown under a thin grass cap in the planet's own colour,
# and the ground is built from blocks of many sizes: long rectangles and big solid cubes, not one size of square.
const BLOCK_GRASS_BAND := 1.2        # m of grass cap down the side of a natural top
const DIRT_BROWN := Color(0.46, 0.31, 0.19)   # dirt's own colour...
const DIRT_PLANET := 0.25            # ...with this much of the planet's ground colour in it
const BLOCK_SHAPES := [[1, 1, 34], [2, 1, 18], [1, 2, 18], [2, 2, 12], [3, 1, 6], [1, 3, 6], [3, 2, 3], [2, 3, 3]]   # [cols wide, cols deep, weight]
const BLOCK_SHAPE_EVEN := 10.0       # m: columns only join into one block where the ground under them is this even
const BLOCK_BIG_RISE := 0.0   # v13.277 (owner: "smooth hills"): no big blocks standing a step proud any more (was 0.25)         # the chance a big joined block (4+ columns) stands a step or two proud of the ground
const BLOCK_TONES := {"sand": [0.38, 0.8], "dirt": [-0.12, 0.9], "stone": [-0.45, 0.45], "obsidian": [-0.8, 0.35]}
const BLOCK_DAMAGE_DARK := 0.35      # a cracked block darkens up to this much before it breaks
# v1.5u (owner): underground you touch walls all the time. Over the block ground a bump is free up to cruising speed
# (and always while braking); only faster than that hurts (counted from this speed up). The mech is never hurt by
# the ground at all. Lava and enemy fire are unchanged.
const BLOCK_SAFE_BUMP := 40.0        # m/s (50 still hurts)
# v1.5y step 5, support and collapse: shots can dig INTO walls (tunnels, overhangs, caves). A piece over a hole stays up
# only if it is joined sideways to grounded ground within its material's reach (5 m cells); otherwise it falls.
const BLOCK_REACH := {"concrete": 6, "glass": 6, "street": 3, "walk": 3, "lift": 6, "door": 6, "bridge": 6, "sand": 0, "dirt": 1, "stone": 3, "obsidian": 5, "gold": 3, "diamond": 5, "wood": 4, "leaf": 2, "leaf2": 2, "vine": 3, "frond": 2, "glow": 2, "bloom": 2}
# v1.5z step 6, settling: landed rubble merges into the ground as its own material (nothing mixes); dirt sticks to
# the wall it hits; sand slumps into a pile; pieces that fall keep their material.
const BLOCK_MERGE_DELAY := 1.0       # s a landed piece lies there before it becomes ground
const BLOCK_DEPOSIT_MAX := 3.0       # most layers one piece can add
const BLOCK_SAND_STEP := 1           # sand stands at most this many layers over a neighbour (45-degree sides)
# v1.6a the skin over the blocks (look only, collision stays square): [inset m, drop m] where the top steps down.
const BLOCK_SKIN := {"sand": [2.2, 4.0], "dirt": [1.4, 1.8], "stone": [1.2, 1.5], "gold": [1.0, 1.2], "diamond": [0.8, 1.0], "obsidian": [0.0, 0.0]}   # v12.41 (owner: "not so boxy"): rounder edges (was dirt 1.0/1.2, stone 0.7/0.8)
const BLOCK_SHARD_HEIGHT := 8.0      # how far a fused obsidian top points up (m, at most)
# v1.7e the slanted outer form (look only, blocks underneath for the logic): natural ground where the top steps down
# leans into slanted slabs and wedges instead of square stairs, worked out per corner so slabs always meet edge
# to edge (no gaps); where something stands higher the block stays square, so slabs and steps interlock.
const BLOCK_SLANT_MAX := 10.0        # how far a top corner may lean down (m)
const BLOCK_SMOOTH_MAX := 10.0       # v13.277 (owner: "smooth hills, only big jumps linear"): steps this small (2 layers) round a corner blend into one slope
const BLOCK_SLANT_ZONE := -1.0       # v12.41 (owner: "anything we can do so they don't look so boxy"): every whole big block of sand / dirt / stone may lean now (was 0.22: patches only). v1.7g (owner: "a few slants"): slants only in patches, where the planet's slant
const BLOCK_SLANT_FREQ := 0.006      #   noise is over this; the rest is square steps like the owner's pictures
# v1.6b water and lava. Sealed pockets from the seed (water in stone, lava deeper in obsidian), asleep until opened;
# they flow only near the player. Water turns sand to dirt; lava eats sand, trades with dirt, stops at stone; lava +
# water = obsidian. Lava burns.
const FLUID_POCKETS := {"water": 8, "lava": 5}
## v12.32 (owner: "take the basic geography of the planet and make the whole planet more of that genre ... it may not
## have water but it may have lava"): each kind of land has its own ground. Underground water / lava pockets scaled by land
## (missing = 1.0); impact craters (moons, dead worlds); wind-blown dunes (deserts).
const GEO_FLUID := {"barren": {"water": 0.0, "lava": 0.4}, "volcanic": {"water": 0.0, "lava": 3.0}, "desert": {"water": 0.0, "lava": 0.3},
	"wasteland": {"water": 0.0, "lava": 0.8}, "ice": {"water": 1.2, "lava": 0.0}, "crystal": {"water": 0.0, "lava": 0.0}, "machine": {"water": 0.0, "lava": 0.0},
	"jungle": {"water": 1.6, "lava": 0.0}, "forest": {"water": 1.2, "lava": 0.1}, "ocean": {"water": 1.4, "lava": 0.0}, "coast": {"water": 1.2, "lava": 0.1},
	"toxic": {"water": 1.0, "lava": 0.0}, "clouds": {"water": 0.0, "lava": 0.0}, "canyon": {"water": 0.4, "lava": 0.5}, "mountains": {"water": 0.8, "lava": 0.3}}
const GEO_CRATERS := {"barren": 1.4, "wasteland": 0.45, "volcanic": 0.3, "crystal": 0.2}
const GEO_DUNES := {"desert": 1.0, "wasteland": 0.25}
const FLUID_DEPTH := {"water": [20.0, 60.0], "lava": [60.0, 150.0]}   # m under the ground
const FLUID_TICK := 0.25             # s per flow step
const LAVA_SLOW := 3                 # lava moves every this many steps (slower)
const FLUID_RADIUS := 250.0          # m: only this close to the player does anything flow
const FLUID_MAX_MOVES := 200         # moves per step at most
const FLUID_COLOR := {"water": Color(0.12, 0.42, 0.95, 0.62), "lava": Color(1.0, 0.42, 0.08, 0.85)}
const LAVA_DPS := 25.0               # hull per second while in lava (ship and mech)
# v1.6c mining. Gold and diamond veins from the seed: deep (diamond often in the obsidian round a lava pocket), and on
# some worlds a few right out on the surface. Very tough. Breaking one drops pickup pieces (they never fuse back); the
# blast destroys the rest, so careful digging keeps more (MINING_KEEP by weapon). The tractor beam pulls them in.
const VALUABLE_COLOR := {"gold": Color(1.0, 0.78, 0.22), "diamond": Color(0.78, 0.95, 1.0), "silver": Color(0.85, 0.88, 0.92), "orb": Color(0.75, 0.45, 1.0)}
const MINE_VEINS := {"gold": 6, "diamond": 3}
const VEIN_DEPTH := {"gold": [25.0, 120.0], "diamond": [80.0, 170.0]}
const SURFACE_TREASURE_CHANCE := 0.6   # chance a world has a few veins right out on the surface
const MINING_KEEP := {"gun": 0.75, "thrust": 0.75, "thrust_soft": 0.75, "missile": 0.5, "heavy": 0.35, "special": 0.2}
const MINE_VALUE := {"gold": 40, "diamond": 120, "silver": 22, "orb": 220}   # (v13.268: + silver and energy orbs, looted)   # base credits per piece (v1.8l: paid when you SELL it at a base)
# v1.8l (owner): mined gold / diamond goes into the hold (one stack each in GS.cargo) and is sold at a station or planet
# base under YOUR SHIP. Every base pays its own fixed share of the base price (from its name, nothing stored).
const ORE_PRICE_SWING := [0.8, 1.5]
const ORE_NAME := {"gold": "Gold", "diamond": "Diamond", "silver": "Silver", "orb": "Energy Orb"}
# v1.6d world generation, part 1. Caves: a few self-contained pockets of winding tunnels (3D noise in a rounded box),
# sealed. The bottom of the ground (BLOCK_DEPTH_FLOOR down) is the KILL FLOOR under a KILL_CAP of obsidian: dug open
# it glows; water, lava and rubble reaching it are gone; the ship touching it is destroyed.
const CAVE_COUNT := 5
const CAVE_SIZE := 24                # cells across (70 m)
const CAVE_LAYERS := 12               # layers tall (40 m)
const CAVE_DEPTH := [45.0, 110.0]    # m under the ground (its middle)
const CAVE_NOISE_FREQ := 0.11
const CAVE_THRESHOLD := 0.18
# v1.7h MOLDS (owner's voxel notes + picture 07): designed shapes stamped into the ground as filled volumes of 5 m
# cells, either cut out (caves) or added (trees, roots: next). The first: a cave system with a big chamber, tunnels
# out to side rooms (floors at different heights) and one tunnel climbing to a surface entrance, all big enough to fly.
# v1.7j winding tunnels (the notes' "spaghetti caves"): from a mold cave's side rooms, tunnels wander by noise out to
# the nearest sealed caves, so the cave system links up (deliberately connected, as the notes ask).
const LINK_MAX := 2                  # tunnels out of each mold cave
const LINK_REACH := 70               # cells: only caves this close get a tunnel
const LINK_RADIUS := 2               # cells: tunnel radius (about 20 m across, room to fly)
const LINK_TALL := 4                 # layers
const LINK_WANDER := 0.55            # how much it winds
const MOLD_CAVE_CHANCE := 0.3        # the share of regions with one
const MOLD_CHAMBER := [16, 20]       # chamber width in cells (80-100 m)
const MOLD_CHAMBER_TALL := 7         # layers (35 m)
const MOLD_TUNNEL_W := 4             # cells (20 m): room to fly
const MOLD_TUNNEL_TALL := 4          # layers (20 m)
const MOLD_TUNNEL_LEN := [8, 14]     # cells from the chamber to a side room
const MOLD_ROOM := [7, 10]           # side room width in cells
const MOLD_ROOM_TALL := 5            # layers
const MOLD_CEILING := 3              # layers of rock left over the chamber and rooms at least (15 m)
const MOLD_RAMP := 2                 # the entrance tunnel climbs one layer every this many cells, then a shaft opens up
# v1.7i ALIEN TREES (the owner's picture 06): a chunky twisting WOOD trunk and branches under big flat LEAF slabs in
# two colours (teal and purple), roots spreading underground; one tree beside each mold cave sends a root down into
# its chamber. Wood and leaves CATCH FIRE (owner): missiles and lava set them burning, fire spreads to touching wood
# and leaves, burns them away and dies out; water puts it out. Like the fluids, fire only runs near the player.
const WOOD_COLOR := Color(0.40, 0.35, 0.30)
const WOOD_ROUND_SIDES := 10        # v13.278 (owner: "round, smooth tree trunks"): sides of a trunk / limb ring (look only)
const WOOD_ROUND_K := 1.0           # ring radius = a circle as big as the layer's wood cells, times this
const WOOD_ROOT_FLARE := 1.2        # the foot of a trunk flares out a little where it meets the ground
const WOOD_TIP_TAPER := 0.7         # the end of a limb narrows
const WOOD_LOG_RATIO := 2.2         # a layer's wood this much longer than wide is a branch lying out sideways (a log)
const LEAF_COLORS := {"leaf": Color(0.16, 0.55, 0.50), "leaf2": Color(0.52, 0.40, 0.72),
	"vine": Color(0.10, 0.40, 0.22), "frond": Color(0.30, 0.68, 0.26), "glow": Color(0.22, 0.95, 0.92), "bloom": Color(0.95, 0.34, 0.74)}   # (v12.22: the lush ones keep their own colour)
## v12.22 (owner: "lush forests ... Avatar style ... floating voxels connected by vines ... high lush waterfalls ... lots of
## different vegetation"): jungle ground grows a dense mixed forest (giant trees, palms, glowing mushrooms, bushes,
## ferns), floating islands of rock held up by vines that hang to the ground (and vine bridges between them), with
## waterfalls pouring off their edges. Counts are per 500 m region.
const LUSH := {"jungle": {"trees": 16, "gap": 8, "tall_bonus": 4, "plants": 150, "islands": 3, "island_falls": 2}}
const LUSH_PLANTS := {"palm": 0.30, "bush": 0.30, "fern": 0.22, "mushroom": 0.18}   # the mix
const ISLAND_LIFT := [12, 22]        # layers (60-110 m) from the highest ground under it to an island's underside
const ISLAND_RADIUS := [6, 10]       # cells (30-50 m)
const ISLAND_BRIDGE := 46            # cells: islands this close get a vine bridge
# v12.0 (owner): leaf colour pairs by the land: [leaf, leaf2], one pair per planet (BlockField.leaf_colors)
const LEAF_SETS := {
	"hot": [[Color(0.92, 0.45, 0.12), Color(0.78, 0.15, 0.10)], [Color(0.80, 0.16, 0.14), Color(0.50, 0.20, 0.62)], [Color(0.95, 0.62, 0.15), Color(0.85, 0.30, 0.10)]],
	"cold": [[Color(0.78, 0.92, 0.98), Color(0.45, 0.75, 0.92)], [Color(0.70, 0.75, 0.88), Color(0.62, 0.55, 0.85)]],
	"toxic": [[Color(0.62, 0.85, 0.12), Color(0.88, 0.82, 0.15)], [Color(0.25, 0.70, 0.30), Color(0.15, 0.55, 0.55)]],
	"crystal": [[Color(0.92, 0.45, 0.75), Color(0.55, 0.35, 0.90)], [Color(0.35, 0.85, 0.90), Color(0.85, 0.35, 0.85)]],
	"green": [[Color(0.16, 0.55, 0.50), Color(0.52, 0.40, 0.72)], [Color(0.22, 0.60, 0.18), Color(0.40, 0.72, 0.22)], [Color(0.12, 0.45, 0.22), Color(0.78, 0.72, 0.18)]]}
const TREES_PER_TILE := {"forest": 10, "coast": 4, "mountains": 3, "city": 3, "canyon": 2, "industrial": 1, "ocean": 1, "desert": 0, "ice": 0, "volcanic": 0, "sun": 0, "barren": 0, "crystal": 0, "machine": 0, "wasteland": 0, "clouds": 0, "toxic": 1}   # per 800 m (a region gets its share); others 2 (v12.32: no trees on moons and dead worlds)
const TREE_TRUNK := [2, 3]           # trunk width in cells (10-15 m)
const TREE_TALL := [6, 10]           # trunk height in layers (30-50 m)
const TREE_BRANCHES := [3, 5]
const TREE_CANOPY := [5, 9]          # leaf slab width in cells
const TREE_ROOTS := [3, 5]
const PLANET_PATROLS := true
const PLANET_PATROL_ALLY := 5            # v12.54: ships patrolling a sector of a friendly faction's world
const PLANET_PATROL_ENEMY := [10, 20]    # ... of an enemy world (in groups of 5)
const PLANET_BACKUP_ALLY := [5, 10]      # ships a patrol under fire calls in
const PLANET_BACKUP_ENEMY := [20, 30]
const PLANET_BACKUP_DELAY := 6.0         # s before the backup arrives
const FACILITY_GAP := 2600.0   # v12.54: m at least between two facilities (or a facility and a dock) on one sector
const LEAF_CARDS := true      # v12.53: the fluffy leaf cards on tree canopies
const LEAF_CARDS_K := 1.6     # cards per puff = 4 + radius² x this
const LEAF_CARD_VIEW := 650.0 # m: drawn this far (phones)
const LEAF_TOP_HOLD := 3.0   # v12.53: m under a leaf top you still stand on it; deeper in, you pass through the leaves
# v1.7l WATERFALLS (the owner's picture 06): where a cliff drops sharply, a pool set back on its top pours over a rock
# lip down the face into a pool with white foam at its foot. The falling sheet is a moving picture; the pools are real
# water. Blast the lip or the cliff face and the fall stops.
const FALLS_PER_TILE := {"jungle": 6, "forest": 3, "coast": 3, "mountains": 4, "canyon": 3, "city": 1, "industrial": 1, "ocean": 1, "desert": 0, "volcanic": 0, "ice": 0, "sun": 0, "barren": 0, "crystal": 0, "machine": 0, "wasteland": 0, "clouds": 0, "toxic": 1}   # per 800 m; others 2 (v12.32: no waterfalls on dry worlds)
const FALL_DROP := 20.0              # m: the least drop for a waterfall
const FALL_WIDE := 2                 # cells across (10 m)
const FALL_COLOR := Color(0.62, 0.86, 1.0, 0.85)
# v1.7m UNDERGROUND LIGHT (the design notes): under cover (cave floors, roofs, walls facing a hole) the sun and the sky
# don't reach, so it is dark; light comes from the ship's flashlight and from things that glow by themselves: lava,
# fire, gold (warm), diamond (cold), the kill floor. Obsidian is glossy. Cheap for phones: the glows are emissive,
# only a few real lights (the nearest ones to you) light their surroundings.
const CAVE_DARK := 0.12              # how much of the sun and sky reaches a covered face
const BLOCK_GLOW := {"door": 1.3, "glass": 0.12, "gold": 0.55, "diamond": 1.1, "glow": 1.0, "bloom": 0.55}   # how brightly treasure glows by itself
const BLOCK_GLOSS := {"glass": 0.9, "obsidian": 1.0, "diamond": 0.8, "gold": 0.6}   # glassy shine
const GLOW_LIGHTS := 3               # real lights at the nearest glowing things to you
const GLOW_LIGHT := {"lava": [Color(1.0, 0.45, 0.12), 2.2, 34.0], "fire": [Color(1.0, 0.55, 0.15), 2.0, 30.0], "diamond": [Color(0.7, 0.9, 1.0), 1.6, 22.0], "gold": [Color(1.0, 0.8, 0.35), 1.2, 16.0], "kill": [Color(1.0, 0.35, 0.1), 3.0, 60.0]}   # [colour, energy, range m]
const GLOW_REACH := 140.0            # m: glowing things this near you get a real light
const FLASHLIGHT := [Color(1.0, 0.97, 0.9), 3.0, 160.0, 28.0]   # [colour, energy, range m, cone degrees]: on underground
# v1.8j (planet polish): the lamp shows a small glare at the ship's nose when it is on; under water it is always on,
# turns sea-green and reaches less far, and the view is tinted (light through water).
const FLASHLIGHT_FLARE := [Color(1.0, 0.95, 0.8, 0.55), 2.2]     # [glare colour, size m]
const FLASHLIGHT_WATER := [Color(0.55, 1.0, 0.92), 4.0, 70.0, 34.0]   # under water: [colour, energy, range m, cone degrees]
const UNDERWATER_TINT := Color(0.05, 0.35, 0.45, 0.38)
# v1.8k (owner): bounty targets come back, so the boards never run out: a pilot you hand in breaks out later, one you
# killed is back (a new ship) later; real time, so it carries over between sessions. Handed in at a station or killed:
# 30 minutes; handed in at a planet (more secure): an hour. The price stays the same.
const BOUNTY_ESCAPE_STATION := 1800.0   # s
const BOUNTY_ESCAPE_PLANET := 3600.0    # s
const FIRE_TICK := 0.5               # s
const FIRE_BURN := {"wood": 4.0, "leaf": 1.5, "leaf2": 1.5, "vine": 2.5, "frond": 1.5, "glow": 1.5, "bloom": 1.5}   # s a burning layer lasts before it is gone
const FIRE_SPREAD := {"wood": 0.25, "leaf": 0.5, "leaf2": 0.5, "vine": 0.35, "frond": 0.5, "glow": 0.4, "bloom": 0.4}   # chance per tick it catches from a burning neighbour
# v13.366 (owner: "shelve the Minecraft blocks ... I want it to look like Breath of the Wild: the wild grass, the terrain, the
# mountains ... the world still self-generating ... test one first, give me a screenshot"): the TEST world. On these
# planets the ground is the smooth generated land (no block regions except where a city stands), painted soft, with
# fields of wind-swept grass round you and haze in the distance. Approved -> every world.
const BOTW_PLANETS: Array = []   # v13.377 (owner: "revert back to the Minecraft blocks ... transfer that terrain of the new style to Chronicle Clash"): no world uses it in Homelancer now (was Keldrix and New Terra); the code stays for Chronicle Clash
const BOTW_ALL := false                        # v13.375: every world gets the Breath of the Wild land (false = only BOTW_PLANETS)
const BOTW_EXCLUDE: Array = []                  # worlds that keep the block land
const BOTW_GROUND_STEP := 5.0                  # m between the points of the near ground (the tile sheet's are 64 m)
const BOTW_GRASS_R := 130.0                    # m round you that grass is grown
const BOTW_GRASS_CELL := 20.0                  # m: grass is grown and dropped in cells this wide
const BOTW_GRASS_PER_CELL := 260               # clumps in a full cell of green land
const BOTW_GRASS_SIZE := Vector2(1.3, 2.4)     # a clump's size (m across and tall)
const BOTW_GRASS_TIP := Color(0.78, 0.93, 0.42)
const BOTW_GRASS_ROOT := Color(0.18, 0.42, 0.14)
const BOTW_HAZE := Color(0.70, 0.80, 0.90)     # the soft blue haze over far hills
const BOTW_FOG := Vector2(220.0, 4300.0)       # m: haze starts / is full
const BOTW_FOG_ALT := Vector2(1.5, 7.0)         # v13.375: per metre of height above the ground the haze starts / is full that much further out
const BOTW_WIND := Vector2(0.8, 0.6)           # the way the wind gusts roll across the grass
# v13.367 (owner: "we gotta make the water, the trees, everything ... whatever they got"): the rest of the land
const BOTW_TREE_R := 1100.0                    # m round you that trees and rocks are grown
const BOTW_TREE_CELL := 120.0                  # m: grown and dropped in cells this wide
const BOTW_TREE_NEAR := 380.0                  # m: closer than this the full tree, further a light copy
const BOTW_TREES := {"forest": 48.0, "jungle": 55.0, "coast": 9.0, "city": 6.0, "mountains": 10.0, "industrial": 4.0, "toxic": 6.0}   # trees a hectare in a grove, by land
const BOTW_FIR_HEIGHT := 160.0                 # m: above this most trees are firs, below most are round broadleaf
const BOTW_LEAF_TOP := Color(0.52, 0.72, 0.26)
const BOTW_LEAF_BOTTOM := Color(0.13, 0.30, 0.12)
const BOTW_FIR_TOP := Color(0.24, 0.46, 0.22)
const BOTW_FIR_BOTTOM := Color(0.08, 0.22, 0.12)
const BOTW_ROCKS := 2.5                        # stones a hectare
const BOTW_CAMPFIRES := 3                      # campfires a tile
const BOTW_LEAVES := 160                       # leaves and pollen drifting in the wind round you
const BOTW_LAKES := Vector2(0.66, 0.8)         # the lake pattern: lakes start / are full at these values (higher = fewer)
const BOTW_LAKE_FREQ := 0.0019                 # lakes ~600-900 m across
const BOTW_LAKE_LOW := Vector2(90.0, 200.0)    # m: lakes only in land lower than this (fading out)
const BOTW_LAKE_DEPTH := 12.0                  # m under the sea level at a lake's middle
const BOTW_WATER_DEEP := Color(0.04, 0.27, 0.36)
const BOTW_WATER_SHALLOW := Color(0.28, 0.78, 0.72)
# v13.370 (owner: "here looks cheap"): artist-made stylized nature near you (assets/nature, Quaternius, CC0)
const BOTW_KIT := true
const BOTW_KIT_NEAR := 320.0                   # m: the models this close, the light card trees further out
const BOTW_KIT_SCALE := 2.4                    # the kit's trees are ~6 m: Breath of the Wild trees stand ~12 m
const BOTW_KIT_BROAD := [["normal_tree_2", 4.0], ["normal_tree_3", 4.0], ["normal_tree_4", 4.0], ["maple_tree_1", 0.6], ["maple_tree_2", 0.6], ["maple_tree_3", 0.5], ["birch_tree_2", 0.8]]
const BOTW_KIT_FIR := [["pine_tree_1", 1.0], ["pine_tree_2", 1.0], ["pine_tree_4", 0.6]]
const BOTW_KIT_ROCK := [["rock_1", 1.0], ["rock_2", 1.0], ["rock_3", 1.0], ["rock_4", 0.7], ["rock_5", 1.0]]
const BOTW_KIT_BUSH := [["bush", 3.0], ["bush_large", 2.0], ["bush_small", 2.0], ["bush_flowers", 1.0], ["bush_large_flowers", 0.7]]
const BOTW_KIT_PLANT := [["plant_1", 2.0], ["plant_2", 2.0], ["plant_flowers", 1.0], ["flower_1_clump", 1.0], ["flower_2_clump", 1.0], ["flower_3_clump", 1.0], ["flower_4_clump", 1.0], ["flower_5_clump", 1.0]]
const BOTW_BUSHES := 6.0                       # bushes a hectare anywhere green (plus more at the woods)
const BOTW_PLANTS := 14.0                      # leafy plants and flower clumps a hectare
# v13.372 (owner: "here looks cheap", C): the light on PC (phones keep the plain light)
const BOTW_PC_LIGHT := true
const BOTW_EXPOSURE := 1.08
const BOTW_GLOW := Vector2(0.7, 0.06)          # bloom strength, bloom spread
const BOTW_SATURATION := 1.12
const BOTW_RIM := 0.35                         # the bright edge where light catches leaves and grass
# v13.373 (owner: "every animation that you manually prompting needs to go"): mechs on foot walk real clips
## v13.387: the player mech's layered clips (Sections.mech_layers): Quaternius UAL 1 & 2 (CC0)
const MECH_GUN_HOLD_CLIP := "ual_gun2_hold"    # v13.393 (owner: "it needs to hold the rifle"): both hands on the rifle (the owner's mech gun, Sections.hold_rifle)
const MECH_GUN_SHOOT_CLIP := "ual_gun2_shoot"  #   the shot
const MECH_AIM_ARMS := true                    #   the aim swings the arms (and so the rifle) with the torso
const MECH_RIFLE_LEN_K := 0.5                  #   the rifle's length x the mech's height (v13.578: was 0.42)
const MECH_RIFLE_GRIP_K := 0.2                 #   its middle sits this share of its length ahead of the right hand
const MECH_RIFLE_SIDE_K := 0.05                #   v13.578: the grip, this share of the shoulder width to the right of the chest's middle (a mech's arms are short for its shoulders: both hands only meet near the middle)
const MECH_RIFLE_DROP_K := 0.28                #     ... this share of it below the shoulders
const MECH_RIFLE_REACH_K := 0.36                #     ... and this share of an arm's length ahead of them
const MECH_RIFLE_FORE_K := 0.42                #   the left hand holds it this share of its length ahead of the grip
const MECH_CAM_BACK := 14.0                # v13.392 (owner: "closer to camera, full body, feet at the bottom"): m behind the mech
const MECH_CAM_UP := 4.0                   #   m up
const MECH_CAM_LOOK_UP := 6.0              #   it looks this high over the mech, 30 m ahead (the mech fills the lower screen)
const MECH_AIR_CLIP := "ual_air_hover"          # airborne, knees bent (flying in space and over a world)
const MECH_STRAFE_L_CLIP := "ual_strafe_l"
const MECH_STRAFE_R_CLIP := "ual_strafe_r"
const MECH_DODGE_L_CLIP := "ual_dodge_l"
const MECH_DODGE_R_CLIP := "ual_dodge_r"
const MECH_AIM_YAW_MAX := 1.2     # rad the torso and arms swing toward a target (~70 degrees)
const MECH_AIM_PITCH_MAX := 0.9   # rad up / down (~50 degrees)
const TRANSFORM_WING_FOLD_DEG := 105.0   # v13.388: the transformation: wings fold up and over the body this far
const TRANSFORM_WING_SWEEP_DEG := 28.0   #   and sweep back this far first
const TRANSFORM_PITCH_DEG := 80.0        #   the fighter rears nose-up (the mech stands where the nose was); the mech lies forward to become the fighter
const MECH_FOLD_LEG_CLIP := "ual_air_tuck"   #   the mech's folded legs (CC0 Quaternius)
const MECH_FOLD_ARM_CLIP := "ual_fold_arms"  #   the mech's arms folded in
const MECH_AIM_RATE := 7.0        # how fast the aim follows (per s)
const MECH_ANIM_RATE := 12.0      # how fast the body settles into a clip's pose (per s)
const MECH_WALK_CLIP := "ual_walk_formal"       # a heavy, upright walk (Quaternius UAL, CC0)
const MECH_RUN_CLIP := "ual_jog"
const MECH_IDLE_CLIP := "ual_idle"
const BOTW_FLOWER_R := 70.0                    # m round you that flowers grow
const BOTW_FLOWERS_PER_PATCH := 26
const BOTW_FLOWER_COLS := [Color(0.97, 0.97, 0.95), Color(1.0, 0.86, 0.25), Color(0.45, 0.62, 1.0), Color(1.0, 0.6, 0.75)]
const GRASS_COVER := {"forest": 0.4, "jungle": 0.75, "coast": 0.25, "mountains": 0.2, "toxic": 0.32, "city": 0.12, "canyon": 0.08, "wasteland": 0.1, "industrial": 0.06, "crystal": 0.12, "volcanic": 0.05}   # v12.7: share of the dirt ground with grass blocks, by land
const GRASS_PATCH_FREQ := 0.012      # the grass grows in patches and meadows ~80 m across
const GRASS_TIP_GREEN := Color(0.72, 0.95, 0.42)   # v12.8: green land: light green tips ...
const GRASS_ROOT_GREEN := Color(0.22, 0.5, 0.18)   # ... from a green root (mixed with the ground's own colour)
const GRASS_VIEW := 520.0            # m: grass further than this isn't drawn
const GRASS_MAX_LAYERS := 4          # owner: "4 blocks is the most"
const GRASS_BLADES := 7              # blades across one sheet
const GRASS_SEGMENTS := 5            # bends along a sheet (the weave)
## v12.27 (owner: "inside a block ... three by three or four by four blades of grass", "merge into a bigger blade", "a
## shape like a flower"): each grass block is a 4 x 4 grid of tufts (3 blades each); four blocks together are one clump
## twice the size (the blades twice as big). Some blocks are flowers instead: star bloom, glow bulb, fan flower, bell
## flower; four together open into one giant bloom.
## v12.28 (owner: "how do the animals work? ... the sheep or the deer", alien ones): wildlife on the grass (scripts/wildlife.gd).
## size: metres (the model is ~1 unit); walk / run: m/s; flee: how near the player can come before it bolts.
# v12.41 (owner: planet wildlife, "sheep, deer, bear, giant worm" - original alien fauna with clear roles; docs/WILDLIFE.md):
# data-driven species profiles. All PLACEHOLDERS (owner: "those animals will be placeholders"); what matters is the role:
#   role prey     - never fights: notices you, warns the herd, runs
#   role defense  - stands its ground: warns, holds; fights only if you come right up or hurt it; never hunts or chases far
#   role predator - hunts: goes after prey animals, warns you once briefly, then attacks if you stay in its ground
# arch: grazer (graze, herd, flee) / prey (alert the herd, bolt) / predator (patrol, warn,
# attack, give up past its territory) / burrower (ripple, telegraph, emerge, exposed, re-burrow) / giant (threat display,
# charge, slam, throw). size = metres (the model is ~1 unit), notice / flee / territory / reach in m, dmg per hit.
# ground: grass (only on grass), flowers, land (any dry ground). model: which body is drawn (variants share one).
# col: the colour overrides for a variant. active: when it is about (the surface has no clock yet: data only for now).
const WILDLIFE := {
	"strider": {"role": "prey", "name": "Strider", "arch": "prey", "size": 6.0, "walk": 4.0, "run": 26.0, "notice": 90.0, "flee": 70.0, "alert_t": 0.6,
		"flag": 60.0, "herd": [2, 4], "ground": "grass", "hp": 60.0, "diet": "leaves, flowers", "active": "dawn, dusk"},
	"prismhart": {"role": "prey", "name": "Prismhart", "arch": "prey", "model": "strider", "crystal": true, "size": 6.0, "walk": 4.0, "run": 24.0, "notice": 90.0,
		"flee": 70.0, "alert_t": 0.6, "flag": 60.0, "herd": [2, 3], "ground": "land", "hp": 70.0, "diet": "mineral lichen", "active": "dawn, dusk",
		"col": {"hide": Color(0.43, 0.35, 0.66), "stripe": Color(1.0, 0.44, 0.82), "belly": Color(0.9, 0.88, 1.0), "antler": Color(0.79, 0.65, 1.0)}},
	"grazer": {"role": "prey", "name": "Glow grazer", "arch": "grazer", "size": 5.0, "walk": 2.0, "run": 6.0, "notice": 30.0, "flee": 22.0, "alert_t": 1.0,
		"herd": [1, 3], "ground": "grass", "hp": 80.0, "diet": "grass", "active": "night"},
	"hopper": {"role": "prey", "name": "Hopper", "arch": "prey", "size": 1.8, "walk": 3.0, "run": 14.0, "notice": 45.0, "flee": 35.0, "alert_t": 0.2,
		"herd": [2, 5], "ground": "flowers", "hp": 15.0, "diet": "flowers", "active": "day"},
	"mossfleece": {"role": "prey", "name": "Mossfleece", "arch": "grazer", "size": 2.6, "walk": 2.5, "run": 11.0, "notice": 40.0, "flee": 30.0, "alert_t": 1.0,
		"herd": [4, 7], "ground": "grass", "hp": 40.0, "diet": "grass, moss", "active": "day"},
	"drift_woolly": {"role": "prey", "name": "Drift woolly", "arch": "grazer", "model": "mossfleece", "size": 2.8, "walk": 2.2, "run": 10.0, "notice": 40.0,
		"flee": 30.0, "alert_t": 1.0, "herd": [3, 6], "ground": "land", "hp": 45.0, "diet": "ice moss", "active": "day",
		"col": {"wool": Color(0.95, 0.97, 1.0), "skin": Color(0.18, 0.29, 0.45), "moss": Color(0.62, 0.9, 1.0), "horn": Color(0.81, 0.91, 1.0)}},
	"grumbark": {"role": "defense", "name": "Grumbark", "arch": "predator", "size": 6.5, "walk": 3.0, "run": 15.0, "notice": 60.0, "warn_t": 2.0, "territory": 160.0,
		"reach": 9.0, "dmg": 10.0, "cd": 1.8, "herd": [1, 1], "cap": 1, "ground": "land", "hp": 260.0, "diet": "berries, grazers", "active": "day"},
	"rime_grumbark": {"role": "defense", "name": "Rime grumbark", "arch": "predator", "model": "grumbark", "size": 6.8, "walk": 3.0, "run": 14.0, "notice": 60.0,
		"warn_t": 2.0, "territory": 160.0, "reach": 9.0, "dmg": 11.0, "cd": 1.8, "herd": [1, 1], "cap": 1, "ground": "land", "hp": 280.0,
		"diet": "fur grazers", "active": "any",
		"col": {"fur": Color(0.87, 0.91, 0.96), "bark": Color(0.44, 0.53, 0.66), "moss": Color(0.66, 0.94, 1.0)}},
	"vexmaw": {"role": "predator", "name": "Vexmaw", "arch": "predator", "size": 4.5, "walk": 4.0, "run": 22.0, "notice": 70.0, "warn_t": 2.0, "territory": 150.0,
		"reach": 8.0, "dmg": 8.0, "cd": 1.4, "herd": [1, 2], "cap": 2, "ground": "land", "hp": 160.0, "hunts": true, "diet": "meat (striders)", "active": "dusk, night"},
	"shale_stalker": {"role": "predator", "name": "Shale stalker", "arch": "predator", "model": "vexmaw", "size": 4.5, "walk": 4.0, "run": 20.0, "notice": 70.0,
		"warn_t": 2.0, "territory": 150.0, "reach": 8.0, "dmg": 8.0, "cd": 1.4, "herd": [1, 2], "cap": 2, "ground": "land", "hp": 200.0, "hunts": true,
		"diet": "meat", "active": "any",
		"col": {"skin": Color(0.54, 0.48, 0.42), "stripe": Color(0.35, 0.29, 0.25), "eye": Color(0.48, 1.0, 0.85)}},
	"sandmaw": {"role": "defense", "name": "Sandmaw", "arch": "burrower", "size": 18.0, "walk": 6.0, "run": 16.0, "notice": 120.0, "territory": 300.0, "ring": 13.0,
		"tele_t": 1.5, "exposed_t": 4.0, "dmg": 18.0, "herd": [1, 1], "cap": 1, "ground": "land", "hp": 500.0, "diet": "anything that walks", "active": "any"},
	"rimeback": {"role": "defense", "name": "Rimeback", "arch": "giant", "size": 14.0, "walk": 3.5, "run": 13.0, "notice": 100.0, "warn_t": 2.5, "territory": 250.0,
		"reach": 14.0, "slam_r": 22.0, "dmg": 14.0, "throw_dmg": 9.0, "cd": 2.6, "herd": [1, 1], "cap": 1, "ground": "land", "hp": 600.0,
		"diet": "fur grazers, ice moss", "active": "any"},
}
## Which animals live on which ground (tile kind): the share each kind spawns at and the most at once.
const WILDLIFE_BIOMES := {
	"jungle": {"max": 14, "kinds": {"strider": 0.3, "grazer": 0.28, "hopper": 0.24, "vexmaw": 0.18}},
	"forest": {"max": 12, "kinds": {"mossfleece": 0.35, "strider": 0.3, "hopper": 0.2, "grumbark": 0.15}},
	"coast": {"max": 8, "kinds": {"mossfleece": 0.4, "grazer": 0.3, "hopper": 0.3}},
	"mountains": {"max": 6, "kinds": {"strider": 0.45, "mossfleece": 0.35, "grumbark": 0.2}},
	"toxic": {"max": 6, "kinds": {"grazer": 0.6, "hopper": 0.4}},
	"ice": {"max": 8, "kinds": {"drift_woolly": 0.55, "rimeback": 0.2, "rime_grumbark": 0.25}},
	"crystal": {"max": 7, "kinds": {"prismhart": 0.75, "hopper": 0.25}},
	"desert": {"max": 4, "kinds": {"sandmaw": 0.4, "shale_stalker": 0.6}},
	"canyon": {"max": 4, "kinds": {"shale_stalker": 0.6, "sandmaw": 0.4}},
}
const WILDLIFE_PAD_CLEAR := 260.0     # m: nothing spawns this near a base / landing pad, and hunters won't follow you in
const WILDLIFE_DMG := {"gun": 10.0, "missile": 35.0, "heavy": 70.0, "special": 45.0}   # what a blast near an animal takes off it
const WILDLIFE_TOON := true           # cel shading + an ink outline (the anime look)
## The wildlife test area (?wildtest / HL_WILDTEST): every species at fixed spots round the landing point, [kind, angle deg, distance m, count].
const WILDLIFE_PARK := [["mossfleece", 0, 110, 5], ["drift_woolly", 25, 150, 3], ["strider", 50, 140, 3], ["prismhart", 75, 170, 2],
	["hopper", 100, 95, 4], ["grazer", 125, 120, 2], ["grumbark", 160, 210, 1], ["vexmaw", 205, 200, 1], ["shale_stalker", 245, 230, 1],
	["rimeback", 290, 240, 1], ["sandmaw", 330, 220, 1]]
const WILDLIFE_SPAWN := [80.0, 260.0]   # m from the player: where new ones appear
const WILDLIFE_DESPAWN := 420.0         # m: further than this they go
const WILDLIFE_SHADOWLESS := true       # (phones: no shadows from the animals)
const GRASS_GRID := 4
## v12.40 (owner, on foot: "grass and flowers too high, make lower, I'm like an ant"): grass was 5-15 m tall (1-3 blocks);
## now about knee to shoulder height for the pilot, ankle-high for the mech. Flowers scaled the same way.
const GRASS_HEIGHT_K := 0.17
const FELL_PIECES := 14
const ROCK_JAG := 2.2     # v12.43: m bare rock walls push in / out (0 = flat walls)
const ROCK_FLUTE := 2.6   # v12.52: m the flutes up a rock wall push in / out
const ROCK_COLS := 4      # v12.52: columns across each 5 m of rock wall (was 2: room for the flutes)
const ROCK_ROW := 2.5     # m between the rows of a rock wall's grid    # v12.43: falling pieces when a burnt tree comes down
const FLOWER_HEIGHT_K := 0.3
const FLOWER_SHARE := {"jungle": 0.14, "forest": 0.07, "coast": 0.05, "toxic": 0.06, "mountains": 0.03, "city": 0.02}   # share of the grass that is flowers
const FLOWER_KINDS := ["star", "bulb", "fan", "bell"]
const FLOWER_COLORS := {"star": [Color(1.0, 0.42, 0.78), Color(0.72, 0.42, 1.0)], "bulb": [Color(0.3, 1.0, 0.92), Color(0.5, 0.85, 1.0)],
	"fan": [Color(1.0, 0.62, 0.25), Color(1.0, 0.85, 0.3)], "bell": [Color(0.55, 0.6, 1.0), Color(0.95, 0.95, 1.0)]}
const GRASS_FIRE_CHANCE := {"gun": 0.35, "missile": 0.6, "heavy": 0.5, "special": 0.8}   # a shot sets the grass alight (else blows it away)
const GRASS_SPREAD := 0.45           # chance per tick the fire jumps to the next clump
const GRASS_BURN := 1.6              # s a clump burns before it is gone
const FIRE_MAX := 300                # burning layers at once at most
const FIRE_RADIUS := 300.0           # m: fire only runs this near the player
const FIRE_GUN_CHANCE := 0.2         # a light-gun hit on wood sets it alight this often (missiles always do)
# v12.7 (owner: "amazing terrain ... very unworldly, high drop-off cliffs, lots of different canyons, huge caves and
# caverns ... mountains that bend a certain way ... they're not supposed to all look like Earth"): the alien sculpt on
# top of each biome's own shape (Surface._alien_at), by how alien the land is (0 = Earth-like, 1 = full).
const TERRAIN_ALIEN := {"crystal": 1.0, "barren": 1.0, "canyon": 1.0, "volcanic": 0.9, "jungle": 0.85, "toxic": 0.8, "wasteland": 0.85,
	"desert": 0.6, "mountains": 0.7, "ice": 0.6, "machine": 0.35, "forest": 0.35, "industrial": 0.15, "coast": 0.15}
const ALIEN_WARP := 1400.0          # m the ridges and canyons are bent sideways (curves and arcs instead of straight lines)
const ALIEN_WARP_FREQ := 0.00032
const ALIEN_RIDGE_FREQ := 0.00036   # bent crests ~2-3 km apart
const ALIEN_RIDGE := 1.05           # their height (share of the biome's amp)
const ALIEN_MESA_FREQ := 0.00022    # plateaus ~4 km across ...
const ALIEN_MESA := 0.42            # ... each step this tall (share of amp): sheer cliffs at the edges
const ALIEN_CANYON_FREQ := 0.00028
const ALIEN_CANYON := 0.75          # how deep the canyons cut (share of amp)
const KILL_CAP := 30.0               # m of obsidian over the kill floor
const KILL_COLOR := Color(1.0, 0.82, 0.45)
# v1.6e world generation, part 2: landmarks. Flyable arches (stone, some obsidian, some with treasure in the span) and
# Pride Rock promontories (a slab jutting out over open air). Sizes in 5 m cells / metres; realistic, no thin spikes.
const LANDMARK_TEST := {"ARCH_SPAN": [6, 11], "ARCH_CLEAR": [25.0, 45.0], "OVERHANG_JUT": [3, 5], "OVERHANG_RISE": [35.0, 60.0],
	"LANDMARK_FLAT": 25.0, "CAVE_SIZE": 14, "CAVE_LAYERS": 8, "HALL_SIZE": 24, "HALL_LAYERS": 10, "CANYON_DEPTH": [40.0, 70.0]}   # v13.279 (owner: "those art shapes need to be deleted permanently"): no arches, rock slabs, lean-tos or A-frames anywhere, test ground included   # v12.7: the route tests' ground keeps the sizes they were written for
const ARCH_COUNT := 0   # v12.32 (owner: "get rid of those arcs ... looks dumb all over the place"); v12.7 was 6
const ARCH_SPAN := [8, 20]           # cells of open air between the legs (30-55 m)
const ARCH_CLEAR := [40.0, 90.0]     # m of headroom under the middle
const ARCH_THICK := 10.0             # m of rock over the opening
const OVERHANG_COUNT := 0   # v12.32: the pillar-and-slab rocks go with the arches; v12.7 was 4
const OVERHANG_JUT := [4, 8]         # cells the slab juts out (15-25 m)
const OVERHANG_RISE := [45.0, 100.0]  # m the promontory stands over the ground
const OVERHANG_THICK := 10.0
# v1.7f leaning slabs (owner: "two leaning slabs make a natural A-frame arch; shoot the prop and it falls flat").
# Blocks underneath for the logic (a staircase of cells over air, propped), one straight tilted slab for the eyes
# while it's whole; break any part and it shows as the blocks it really is, and what loses its prop falls.
const SLAB_COUNT := 0                # lean-tos (a slab propped on a pillar) per 800 m of ground (a region gets its share)
const AFRAME_COUNT := 0              # A-frames (two slabs leaning on each other) per 800 m
const SLAB_LEN := [6, 10]            # cells along the slab (30-50 m)
const SLAB_RISE := [20.0, 35.0]      # how high its raised end stands over the ground (m)
const SLAB_WIDE := 3                 # cells across (15 m)
const SLAB_THICK := 10.0             # m
const LANDMARK_FLAT := 40.0         # m: how uneven the ground under a landmark may be
# v1.6f world generation, part 3. Realistic heights (no thin spires), a winding canyon, obsidian roots piercing the
# surface.
const SPIRE_MAX := 15.0              # m a column may stand over all its neighbours
const CANYON_DEPTH := [60.0, 120.0]   # m under the ground
const CANYON_WIDTH := 3.0            # cells (half-width; 15 m)
const ROOT_COUNT := 0                # v13.279 (owner: "delete those art shapes permanently"): no obsidian shards sticking out of the ground (was 6)
const ROOT_RISE := [12.0, 35.0]      # m the shards stand out of the ground
const ROOT_DEPTH := 80.0             # m the obsidian root runs down under them
const ROOT_SOIL_CHANCE := 0.6        # v1.8i: chance each spot beside a tree's buttress roots gets sand / dirt banked up in it
const ROOT_SOIL_SAND := 0.35         # ...and the share of those that are sand (the rest dirt)
# v1.6h the deep world: great halls right over the obsidian cap, with obsidian trunks and branches holding the rock up
# and lava pools glowing between them. In sections, sealed.
const HALL_COUNT := 3
const HALL_SIZE := 36               # cells across (120 m)
const HALL_LAYERS := 14             # layers tall (50 m)
const HALL_TRUNK_SPACING := 5       # cells between trunks
const HALL_LAVA := 0.04             # share of the floor that is a lava pool
# v1.5v (owner): the mech digs by thrusting its body into a wall, by the same break rules as a shot. Sand and dirt it
# plows straight through; stone breaks but shoves it back each push (chip, bounce, chip); obsidian won't break, it just
# bounces the mech off. Never any damage to the mech.
const MECH_DIG_REACH := 4.5          # m ahead of the mech's middle where it meets a wall
const MECH_DIG_STEP := 5.0           # a rise up to this is just a step it walks up, not a wall
const FOOT_WALL_REACH := 1.0        # v13.301: m ahead of a person on foot where they meet a wall (a door is one 5 m cell)
const FOOT_MID := 1.0               # m over a person's feet: a wall solid here (and over a step) stops them
const MECH_DIG_SOFT_TICK := 0.12     # s between digs into sand / dirt (one 5 m dirt layer each)
const MECH_DIG_STONE_TICK := 0.35    # s between pushes into stone (one hit each, then the bounce)
const MECH_DIG_BOUNCE := 14.0        # m/s the stone / obsidian shoves the mech back
# ---------------------------------------------------------------- Job AT (v1.5q): clean-up + placeholder fighters
# The owner's placeholder fighter set (hlpshplholder_faction): one fighter per faction, tinted in its own colour, so every
# faction's six pilots have a ship (and their voices) until the real ships come. Factions that already fly the owner's
# own ships keep them; PLACEHOLDER_SHIPS says which placeholder each faction has (one line each to swap in).
const PLACEHOLDER_SHIP_LEN := 11.0
const PLACEHOLDER_SHIPS := {"Savagers": "ph_savagers", "Liberator": "ph_liberator", "Unity": "ph_unity", "Imperium": "ph_imperium",
	"Elyza": "ph_elyza", "Covenant": "ph_covenant", "Solarion": "ph_solarion", "Orion": "ph_orion", "Cybermorph": "ph_cybermorph",
	"Solrath": "ph_solrath", "Gadversee": "ph_gadversee", "Arctides": "ph_arctides", "Phenom": "ph_phenom", "Kaijurai": "ph_kaijurai",
	"Nexus": "ph_nexus", "Unknown": "ph_unknown", "Exile": "ph_exile", "Celeste": "ph_celeste", "Zard": "ph_zard", "Voidborn": "ph_voidborn", "Nether": "ph_nether", "Yezer": "ph_yezer",
	"CorsairPirates": "corsairpirates_scout", "Creators": "creators_scout", "DriftTamers": "drifttamers_scout", "EnforcerSyndicate": "enforcersyndicate_scout", "HeartWardens": "heartwardens_scout", "HollowRequiem": "hollowrequiem_scout", "Hollowfang": "hollowfang_scout", "IronHalo": "ironhalo_scout", "RogueDrones": "roguedrones_scout"}
const ELYZA_FIGHTER_LEN := 12.0
const SHIP_WINGS := {"elyza_fighter": 1.2}            # model key -> how far the wings fold in (model units; 0 = open). v10: the remodel is in metres (12 m)
const SHIP_SPECIAL_MOVE := {"elyza_fighter": "wings_out"}   # model key -> its own special move ("roll" when not listed)
const WINGS_OPEN_RATE := 2.5                          # wings open / close per second (fraction of the way)

# ---------------------------------------------------------------- Job AQ (v1.5n): thrust arc (looks only, flight unchanged)
const THRUST_ARC_DEG := 22.0      # how far the nose rears up at most while THRUST is on
const THRUST_ARC_BASE := 0.45     # share of that on a level boost; climbing or pulling up adds the rest
const THRUST_ARC_IN := 5.0        # how fast it rears up
const THRUST_ARC_OUT := 2.5       # how fast it settles back to level after you let go

# ---------------------------------------------------------------- Job AP (v1.5m): GPS stage 3: fastest route, lanes clear of rocks, GO
const LANE_BELT_CLEAR := 350.0     # the asteroid field keeps this far (past its radius) from every trade-lane line
const GPS_LANE_GAIN := 0.85        # the GPS sends you by trade lane when that is at least this much faster than flying direct
const GPS_WARP_FROM := 1500.0      # legs longer than this count as flown at warp (as the autopilot does)

# ---------------------------------------------------------------- Job AO (v1.5l): the roster deployed across the game
const BOUNTY_SLOTS := [2, 3, 4, 6]            # who is wanted, in every faction with ships
const BOUNTY_FACTIONS := ["Savagers", "Imperium", "Liberator", "Covenant", "Phenom", "Kaijurai", "Cybermorph", "Solrath"]
const COORDINATOR_HINTS := ["officer", "strategist", "leader", "engineer", "warden", "scientist", "captain"]   # a role that sounds like handing out work

# ---------------------------------------------------------------- Job AN (v1.5k): test-flow foundation (owner's brief of 8 Oct)
## The opening system's enemies: the start system's RIVAL NATION (Unity's rival, the Imperium), low ranks only, always
## hostile: ordinary troops, never a story boss or a placeholder raider leader. Slot 01 (Imperium Trooper, male) and
## 02 (Vexa Drak, female) so both voices are heard.
const OPENING_SYSTEMS := {"solara": {"faction": "Imperium", "max_slot": 2}}
const PATROL_MAX_SLOT := 5           # patrols never fly a faction's leader (slot 06): leaders keep their story roles
const HUB_LAUNCH_SIZE := Vector2(230, 58)   # the hub's LAUNCH button (always on screen, upper right)

# ---------------------------------------------------------------- Job AM (v1.5j): voice system stage 1 (scripts/voice.gd, Sfx.play_character_voice)
const VOICE_LIVE_API := false                 # stage 3 only, behind a secure server: never a key in this client
const VOICE_PROFILE_ROLLOUT := ["*"]   # v1.5k: everyone (was the four test characters: Rennick, Vale, UNIT-01, Kaijurai trooper)
const VOICE_PITCH_RANGE := [0.55, 1.5]        # never so far that speech is hard to follow
const VOICE_RATE_RANGE := [0.75, 1.35]
const VOICE_SEX_PITCH_NUDGE := 1.18           # the device has no voice of that sex: raise (female) / lower (male) the pitch this much instead
## Defaults per voice persona (the roster documents' "voice_persona"); effect = sounds played around the line.
const VOICE_PERSONAS := {
	"male": {"voice_type": "male", "pitch": 0.95, "speaking_rate": 1.0, "volume": 80, "effect": "radio"},
	"female": {"voice_type": "female", "pitch": 1.06, "speaking_rate": 1.02, "volume": 80, "effect": "radio"},
	"male_masked": {"voice_type": "male", "pitch": 0.86, "speaking_rate": 0.98, "volume": 80, "effect": "radio"},
	"male_augmented": {"voice_type": "male", "pitch": 0.78, "speaking_rate": 0.94, "volume": 85, "effect": "radio"},
	"male_alien": {"voice_type": "male", "pitch": 0.76, "speaking_rate": 1.12, "volume": 80, "effect": "alien"},
	"male_alien_masked": {"voice_type": "male", "pitch": 0.72, "speaking_rate": 1.06, "volume": 80, "effect": "alien"},
	"male_alien_augmented": {"voice_type": "male", "pitch": 0.66, "speaking_rate": 0.95, "volume": 85, "effect": "alien"},
	"female_alien": {"voice_type": "female", "pitch": 1.24, "speaking_rate": 1.12, "volume": 80, "effect": "alien"},
	"male_hive": {"voice_type": "male", "pitch": 0.8, "speaking_rate": 1.0, "volume": 80, "effect": "alien"},
	"male_masked_hive": {"voice_type": "male", "pitch": 0.76, "speaking_rate": 0.98, "volume": 80, "effect": "alien"},
	"female_hive": {"voice_type": "female", "pitch": 1.16, "speaking_rate": 1.05, "volume": 80, "effect": "alien"},
	"neutral_machine_echo": {"voice_type": "machine", "pitch": 0.72, "speaking_rate": 0.9, "volume": 85, "effect": "robot"},
	"neutral_machine_echo_heavy": {"voice_type": "machine", "pitch": 0.62, "speaking_rate": 0.85, "volume": 90, "effect": "robot"},
	"neutral_machine_echo_command": {"voice_type": "machine", "pitch": 0.58, "speaking_rate": 0.82, "volume": 90, "effect": "robot"},
}
## One character on top of their persona (editable).
const VOICE_PROFILES := {
	"rennick": {"voice_persona_note": "older hauler captain", "pitch": 0.88, "speaking_rate": 0.93},
	"vale": {"voice_persona_note": "station commander", "pitch": 1.04, "speaking_rate": 0.97},
}
## The sounds an effect plays: [before the line, behind it (quiet, looped while speaking), after it] ("" = none).
const VOICE_EFFECT_SOUNDS := {"radio": ["fx_static", "", ""], "robot": ["fx_robot", "fx_hum", "fx_robot"], "alien": ["fx_alien", "", "fx_alien"]}
const TALK_FINISH_WAIT := 1.5               # after you let go of TALK, wait this long at most for the browser's last words
const VOICE_SAME_LINE_GUARD := 0.4            # the same line for the same character within this many seconds is not spoken twice

# ---------------------------------------------------------------- Job AL (v1.5i): GPS (destination list, A -> B route, distance and ETA)
const GPS_ARRIVE := 250.0          # this close, the GPS says you have arrived and clears the destination
const GPS_ROUTE_COLOR := Color(0.35, 0.65, 1.0)   # the blue route line
const GPS_LIST_ROWS := 9           # destinations listed at once on the map (nearest first)
const GPS_MAX_STOPS := 3           # stops a route can hold (the last one is the final destination)

# ---------------------------------------------------------------- Job AK (v1.5h): planet surface terrain and water (scripts/surface.gd)
const TERRAIN_RIDGE_HIGH := 0.55      # ridge share for big-amplitude country (mountains), squared ridges (was 0.8, sharp)
const TERRAIN_RIDGE_LOW := 0.25       # ...for everything else
const TERRAIN_RIDGE_AMP := 700.0      # amplitude from which a biome counts as mountain country
const TERRAIN_PEAK_EASE := 0.85       # above this share of the amplitude, ground rises at under half the rate (broad peaks)
const WATER_GRID := 64                # the sea's grid per tile (64 x 64 quads)
const WATER_WAVE_H := 1.6             # wave height (m) in open water
const WATER_WAVE_SPEED := 1.0
const WATER_FOAM_DEPTH := 7.0         # foam where the sea is shallower than this (m)
const WATER_SHALLOW_DEPTH := 45.0     # shallows turn turquoise above this depth (m)

# ---------------------------------------------------------------- Job AJ (v1.5g): ship scan (tap a ship to target it, tap the target box to scan it)
const SCAN_RANGE := 1500.0            # a ship this close can be scanned
const SCAN_FAR := 25000.0             # v13.167: the big fleet ships scan from this far
const SCAN_TIME := 1.2                # seconds the scan takes
const SHIP_TAP_STICK := 34.0          # v1.8u: ...inside a stick's side of the screen the tap must be this close (and clear of the stick itself)
const SHIP_BOX := 18.0                # v1.8u: the size of the lock box every ship on screen wears
const SHIP_TAP_RADIUS := 46.0         # a tap this close to a ship on screen targets it
const SCAN_GOODS := ["Water", "Fuel cells", "Ore", "Medical supplies", "Food rations", "Machine parts", "Electronics", "Coolant", "Scrap metal", "Munitions"]
const SCAN_ENEMY_GOODS := {"Savagers": ["Scrap metal", "Stolen goods", "Munitions"], "Cybermorph": ["Nanite slurry", "Data cores"], "Kaijurai": ["Behemoth spores", "Bio-resin"],
	"Phenom": ["Crystal relics", "Void glass"], "Solrath": ["Void ash", "Dark alloy"]}

# ---------------------------------------------------------------- Job AI (v1.5f): missions (scripts/missions.gd)
const MISSION_POINT_DIST := [3200.0, 5200.0]   # a mission point lies this far from the station
const MISSION_ARRIVE := 700.0                   # this close to the point, its wave is there
const MISSION_PLANET_CLEAR := 900.0             # a point keeps this much clear of a planet's surface
const MISSION_GROUP := [3, 3]                   # ships in a wave: [first waves, last wave] (v1.9b: a bounty's last wave = target + BOUNTY_HELPERS)
const BOUNTY_HELPERS := 6
# v11.97 (owner): a bounty is two waypoints, harder by its level (the pilot's rank 1-6): [ships, fighter level] at the
# first point, then at the second (plus the target). Level 2 = elite fighters. Rank 5-6 targets fly a Level 3 ship.
const BOUNTY_WAVES := {1: [[5, 1], [10, 1]], 2: [[10, 1], [15, 1]], 3: [[10, 1], [10, 2]], 4: [[10, 2], [15, 2]], 5: [[15, 2], [20, 2]], 6: [[20, 2], [30, 2]]}
const BOUNTY_BOSS_TIER := {1: 2, 2: 2, 3: 2, 4: 2, 5: 3, 6: 3}
const BOUNTY_NEAR_DIST := [4000.0, 6500.0]   # v13.386 (owner: "no reason I should travel so far"): a space bounty's two waypoints, m from the station
const BOUNTY_POINT_DIST := [9000.0, 14000.0]   # bounty points lie further out than other jobs' (owner: "too close")
const BOUNTY_DIST_PER_RANK := 1500.0           # and further still the higher the level
const BOUNTY_WAVE_LIVE := 8                    # at most this many of a wave at once; the rest jump in as reinforcements (v13.386: 15 -> 8, owner: "a lot of lag" on a bounty)
const BOUNTY_REINFORCE_AT := 6                 # reinforcements come when fewer than this are left
# v11.97 (owner): every Level 3 ship fires super missiles and drops mines (they only hit you, never their own side)
const ENEMY_SUPER_EVERY := [9.0, 15.0]
const ENEMY_SUPER_DAMAGE := 60.0
const ENEMY_MINE_EVERY := [10.0, 16.0]
const ENEMY_MINE_DAMAGE := 45.0
const ENEMY_MINE_R := 40.0
const ENEMY_MINE_LIFE := 40.0
const PLATFORM_RADIUS := 70.0                   # v1.9b (owner): every planet's floating docking platform: deck radius (m)
const PLATFORM_ALT := 260.0                     # ... how far over the planet's surface it floats                       # v1.9b (owner): a bounty target never flies alone: at least six of its own wing with it
const MISSION_PAY := {"threats": 900, "escort": 700, "convoy": 1600, "ground": 1400, "outlaws": 600, "land_escort": 1200, "invasion": 3600, "disturbance_ship": 9000, "disturbance_base": 14000,
	"intercept": 900, "air_sweep": 2400, "facility": 1500, "planet_invasion": 16000, "mothership": 60000}   # v12.56: the planet's own jobs   # v1.7w: "convoy" = the cargo run into the next system
# v1.8m (owner): ground jobs. A strike on the system's planet: fly down into the atmosphere, go to two mission points in
# one sector of the surface and destroy the landing party at each. Paid on the spot when the last one is down.
const MISSION_GROUND_ALT := 220.0               # a ground job's wave waits this high over the ground
const MISSION_GROUND_SPREAD := 1500.0           # its points lie within this of the sector's centre
# v1.8n (owner): enemy mechs on foot. Each wave of a ground job also has Assault Mechs walking the ground under it.
const MISSION_GROUND_PILOTS := 2              # v12.56 (owner: "mechs as well as pilots"): soldiers on foot at each strike point
const TRANSPORT_RUN := 3200.0                   # v12.56: m the enemy transport flies in to its facility
const TRANSPORT_SPEED := 32.0                   # m/s
const TRANSPORT_ALT := 260.0                    # m over the ground
const TRANSPORT_ARRIVE := 220.0                 # m from the facility: it made it
const TRANSPORT_ESCORT := 6                     # fighters round it
const TRANSPORT_MECHS := 3                      # their mechs on the ground near the facility
const AIR_SWEEP := [[10, 2], [15, 2]]           # v12.56 (owner: "clear 20 fighters with reinforcements of 30, by difficulty"): [ships, level] per waypoint
const AIR_SWEEP_HARD := [[20, 3], [30, 3]]
const PLANET_INV_FIGHTERS := 16                 # v12.56: fighters with the battleships in a planetary invasion
const MISSION_GROUND_MECHS := [1, 2]            # mechs on foot at [the first point, the last point]
const SURFACE_PATROL_SLOT := 2                   # v1.8o: the rival patrol over a planet sector sends soldiers up to this slot
const WALKER_STAND := 7.0                       # m: a mech on foot stands this far over the ground (its middle)
const SOLDIER_CHEST := 0.62                     # v13.653: a soldier's own point (marker, aim, line of sight) is this far up his height: his chest
const WALL_OVER := 5.0                          # m: a shot or a look passing this little over a card room's wall top still hits it (that gap is ceiling)
const AURORA_M := 2.1                           # v13.654: world units per metre aboard (a 3.8-unit pilot is 1.8 m): the distances Aurora calls
const AURORA_AT_DOOR := 6.0                     # this near the next door she calls the one after it
const AURORA_WAY_WORDS := ["which way", "where do i go", "where am i", "where to", "direction", "lost", "lead me", "guide me", "how do i get", "next waypoint", "where is", "where's", "way to go", "go left", "go right"]
const WALKER_SPEED := 0.45                      # share of its flying speed when it walks
const WALKER_HOLD := 220.0                      # m: this close (flat distance or not) it stops and fires
const WALKER_STRIDE_RATE := 5.0                 # leg swings (rad / s)
const WALKER_STRIDE_DEG := 28.0                 # how far the legs swing at full walk
const MISSION_HARD_MULT := 2.2                  # the ELITE threats job pays this much more
const MISSION_PATROL_SLOT := 3                  # v11.13 (owner: "common soldiers ... should be more elite"): PATROL sends level-3 veterans (was level 1)
const MISSION_HARD_SLOT := 5                    # ...and sends the slot 05 elites
const MISSION_FALLBACK_ENEMIES := ["Kaijurai", "Phenom", "Cybermorph", "Solrath"]   # when nobody raids the owner
const BOUNTY_ALIVE_RANK := 1                    # named pilots of this rank and up are wanted ALIVE (bring them back); below, dead (paid on the spot)
const REP_MISSION := 3.0                        # standing gained with the giver's faction per job done
const CARGO_HOLD := 8                           # pods and crates a ship carries
# v13.266 (owner: "the cargo hold scales with your ship's level; swapped-out parts go in; you lose it if destroyed")
const HOLD_BY_LEVEL := [100, 200, 300]   # v13.310 (owner: "level one holds a hundred, two two hundred, three three hundred"): units
const HOLD_L2_PRICE := 6000
const HOLD_L3_PRICE := 10000
const HOLD_CARGO_SHIP := 500         # a cargo ship (the Hauler)
const CARGO_STACK := 1               # v13.310: every piece of ore or goods takes 1 unit
const PART_SELL_K := 0.5             # a spare part sells for half its price
const CARGO_LOST_ON_DEATH := true    # shot down: the hold goes with the ship (prisoners are kept in the brig pod)
const HOLD_NO_LIMIT := false         # v13.296 had no limit; v13.310 (owner): a limit by ship level again, but a big one
const HOLD_ROOM_NO_LIMIT := 1000000  # (hold_free with no limit)
const JETTISON_COLOR := Color(0.45, 0.42, 0.4)   # v13.295: a crate you threw out (dull, no glow: the tractor leaves it)
const JETTISON_BACK := 8.0           # m behind the ship it appears
const JETTISON_SPEED := 10.0         # m/s it tumbles away
const JETTISON_LIFE := 40.0          # s before it's gone
# v13.267 (owner: "weapons only: enemies drop weapons you tractor in; better enemies drop more")
const WEAPON_DROPS := true
const WEAPON_DROP_REWARD := 2500.0      # a kill worth this much drops a weapon at WEAPON_DROP_MAX chance
const WEAPON_DROP_MIN := 0.04           # the least a kill gives
const WEAPON_DROP_MAX := 0.8
const WEAPON_DROP_MOST := 3             # weapons from one kill at most
const WEAPON_DROP_NEXT_K := 0.45        # each further weapon is this much less likely
const WEAPON_DROP_PRICE_BASE := 800     # the dearest gun a kill can drop: this + reward x K
const WEAPON_DROP_PRICE_K := 4
const WEAPON_DROP_LIFE := 150.0         # s the gun case floats before it's gone
# v13.268 (owner: "light trade: rations, water, oxygen, ammo, parts; valuables gold, silver, diamond, orbs (mined or
# looted, not bought); contraband: big pay, patrols scan you, sold only at shady places like Shroud; planets sell
# cheap, stations pay more the farther away; delivery jobs too; keep it simple")
const TRADE_GOODS := {"rations": {"name": "Rations", "price": 30}, "water": {"name": "Water", "price": 20}, "oxygen": {"name": "Oxygen", "price": 40},
	"ammo": {"name": "Ammo Crates", "price": 70}, "parts": {"name": "Spare Parts", "price": 90}}
const TRADE_ORDER := ["rations", "water", "oxygen", "ammo", "parts"]
const CONTRABAND := {"spice": {"name": "Black Spice", "price": 260}, "stolen_tech": {"name": "Stolen Tech", "price": 380}}
const SHADY_SYSTEMS := ["shroud", "omega", "nullpoint"]   # smugglers' bases: contraband is bought and sold here only
const PLANET_BUY_K := 0.7       # a planet sells goods cheap
const STATION_BUY_K := 1.0
const PLANET_SELL_K := 0.6      # what a base pays (x the base price), before the distance bonus
const STATION_SELL_K := 0.85
const TRADE_JUMP_K := 0.35      # + this share for every jump from where it was bought
const TRADE_JUMPS_MAX := 5
const TRADE_BUY_LOT := 5        # the buy slider starts here
const TRADE_MAX_QTY := 999      # v13.309: the most one slider can buy or sell at once
const TRADE_KNOB := 34          # v13.309: the slider knob (px)
const CONTRABAND_SCAN := 0.4    # chance a customs patrol scans you as you dock at a lawful base with contraband
const CONTRABAND_FINE_K := 0.5  # fine: this share of what was found (and it's taken)
# v13.270 (owner: "contraband: patrols scan you"): in flight too
const FLIGHT_SCANS := true
const PATROL_SCAN_RANGE := 1500.0        # m: a patrol this close (the system's own battleship or cruiser) starts a scan
const PATROL_SCAN_BREAK_RANGE := 2600.0  # m: get this far away before it finishes and you slip it
const PATROL_SCAN_TIME := 8.0            # s the scan takes
const PATROL_SCAN_DETECT := 0.6          # chance a finished scan finds the contraband
const PATROL_SCAN_COOLDOWN := 120.0      # s before another patrol scan
# v13.271 (owner: "getting caught: the patrol turns hostile and your standing drops")
const REP_CONTRABAND := 4.0       # standing lost with the faction whose patrol / customs catches you
const REP_SCAN_RUN := 2.0         # standing lost for running from a patrol scan ...
const SCAN_RUN_HOSTILE := true    # ... and that patrol turns on you (guns and its hangar's fighters)
const CAPITAL_FILM_BLASTS := 24   # v13.384: blasts running over a downed capital's hull before its rays and reactor go
const CAPITAL_BLASTS := 9          # v13.327: a capital ship going down: big blasts chained across its hull
const CAPITAL_BOOM_CLASSES := ["battleship", "cruiser", "frigate", "destroyer", "kaiju cruiser", "kaiju destroyer", "hive station"]
const CAPITAL_LOOT := 8            # ... and this many extra loot drops (each 1-2 crates or valuables)
const CAPITAL_GEMS := 3            # ... plus gold, silver and an energy orb
const LOOT_VALUABLE_CHANCE := 0.22      # a crate from a kill is a valuable (silver / gold / orb) instead of credits
const LOOT_CONTRABAND_CHANCE := 0.12    # a pirate's or raider's crate is contraband
const DELIVERY_CRATES := [2, 4]         # crates a delivery job puts in your hold (one slot each)
const DELIVERY_PAY_PER_JUMP := 900
const ESCORT_HULL := 600.0                      # the escorted freighter's hull
const ESCORT_FIRE := 25.0                       # hull it loses a second per attacker within ESCORT_RANGE
const ESCORT_RANGE := 500.0
const ESCORT_SPEED := 45.0                      # m/s on its run station -> planet
const ESCORT_AMBUSH := 900.0                    # ambush waves appear this far off the freighter
const ESCORT_DOCK := 260.0                      # this close to the planet dock point it has arrived
# v1.7w (owner): the cargo run. The freighter flies from the station to the jump gate (one ambush on the way), jumps
# to the next system, and you follow it through; there it flies from the arrival gate to that system's station with a
# bigger fight on the way. Paid when it docks there. The only job that leaves the system.
const CONVOY_GATE := 220.0                      # this close to the gate, the freighter jumps
const CONVOY_START := 700.0                     # in the next system it comes out this far in front of the arrival gate
const CONVOY_WAVE_AT := [0.5, 0.35]             # how far along each leg its ambush comes
const CONVOY_WAVE_SHIPS := [3, 4]               # ships in each ambush (the second, in the next system, is the battle)
# v1.7x (owner): asteroids made of blocks, for mining. Rock outside, obsidian streaks, gold / diamond in some cores; no
# sand or dirt. Zero gravity: broken blocks drift off, and anything floating past the field's invisible sphere is gone.
const ASTEROIDS_BLOCK := true
const FIELD_ROCKS := 900               # v10.4: more for the bigger fields. v9.0: scenery rocks drawn through a whole field (3 batches; fixed, however big the field)
const FIELD_ROCK_SIZE := [22.0, 420.0]   # their size range (m), most small. v13.577 (owner): bigger, was 14-260
const FIELD_THICK := 0.12               # how thick the field is (share of its radius, up and down)
const FIELD_OFF_PLANE := Vector2(0.35, 0.6)   # v13.364 (owner: "offset ... so nothing sits evenly on the horizon"): an asteroid field's middle sits this share of its radius up or down
const SUN_BELOW_SOME := true           # v13.364: half the stars sit below the travel plane instead of above (as far, so warp still never hits one)
const ROCK_LIFT := Vector2(0.35, 0.6)  # v13.364: a rock-field cloud's middle this share of its radius up or down (storms: NEBULA_LIFT)
const LANE_DETOURS := true             # v13.364 (owner: lanes avoid asteroid fields, planets and the sun; may cross clouds): a lane that would hit one bends round it
const LANE_DETOUR_GAP := 2500.0        # m: how far past an obstacle's edge a bend keeps
const ASTEROID_BUBBLE := 2500.0         # v9.0: the mineable block asteroids stay within this of you inside the field
const ASTEROID_COUNT := 18                # block asteroids per field (they replace the old round rocks)
const ASTEROID_SIZE := [4, 8]             # blocks across (most are small: the size leans to the low end)
const ASTEROID_BIG := [3, 11]             # [how many big ones, blocks across]
const ASTEROID_SMOOTH := 3           # v13.260 (owner: "not so blocky, like real asteroids"): rounding passes over the block surface (0 = blocks)
const ASTEROID_SMOOTH_K := 0.5        # how far each corner moves toward its neighbours per pass
const ASTEROID_LUMPS := 0.35          # lumps and dents, in blocks
const ROCK_BUMP := 2.2                # the rock bump texture's strength (craters, cracks, grit)
const ROCK_PATTERN_M := 2.5           # the rock pattern repeats every this many blocks (rock sizes)
const ASTEROID_CELL := 6.0                # m per block (v1.8d owner: big blocks, like the planet; was 3)
const ASTEROID_TREASURE := {"gold": 0.4, "diamond": 0.15}   # chance an asteroid hides a gold / diamond cluster in its core
# v1.8d (owner): asteroids break like the arcade game: whole -> 2 big pieces -> 4 each -> 4 each -> destroyed.
const ASTEROID_TIER_HP := [150.0, 80.0, 40.0, 16.0]   # damage a piece takes before it splits (laser bolts ~8 each)
const ASTEROID_SPLIT := [2, 4, 4]                     # pieces each tier splits into; the last tier is destroyed
const ASTEROID_OBSIDIAN_TOUGH := 1.5      # an obsidian-heavy piece is tougher: x(1 + this x its obsidian share)
const ASTEROID_MISSILE := {"missile": [160.0, 14.0, 70.0], "heavy": [600.0, 30.0, 260.0]}   # [damage to the piece hit, splash radius m, splash damage at the middle]
const ASTEROID_SPLIT_SPEED := [3.0, 9.0]  # m/s the pieces fly apart
const ASTEROID_PIECES_MAX := 120          # pieces in a field at once (past it a hit piece is destroyed instead of splitting)
const ASTEROID_BOUND := 1.3               # the invisible sphere = field radius x this; pieces and pickups drifting past it are gone
# v1.8f (owner: "a planet like Saturn with rings of asteroids"): Nebulax, a gas giant in a quiet system, has a ring:
# a see-through band you see from far away, and block asteroids in it you can mine (same rules as the fields).
const RINGED_PLANETS := {"nebulax": {"inner": 1.5, "outer": 2.3, "count": 70, "tilt_deg": 14.0, "thick": 40.0,
	"size": [3, 6], "band": Color(0.86, 0.8, 0.68), "treasure": {"gold": 0.5, "diamond": 0.2}}}
# ---------------------------------------------------------------- Job AG (v1.5c): Covenant, Cybermorph, Solrath fighters; Liberator and Imperium rebuilt
# Light, mirrored, levelled copies from the owner's sets (hl_2covenant, hl_Cybermorph, hl_solrath, hl_Liberator, hl_Imperium).
# Fighters only (the owner: ships and battleships matter, not the look-alike missiles and turrets). Nose at -Z, yaw 0.
const COVENANT_FIGHTER_LEN := 11.0
const COVENANT_INTERCEPTOR_LEN := 12.0
const COVENANT_LANCE_LEN := 14.0
const CYBERMORPH_FIGHTER_LEN := 13.0
const CYBERMORPH_STAR_LEN := 10.0
const SOLRATH_BATWING_LEN := 14.0
const SOLRATH_BLADE_LEN := 13.0
const SOLRATH_SPIRE_LEN := 15.0
const LIBERATOR_CROSS_LEN := 9.0
# ---------------------------------------------------------------- Job AC (v1.4y): Kaijurai and Phenom ships
# The owner's Kaijurai and Phenom ship sets (hl_Kaijurai_ship_set, hl_Phenom_ship_set): light, mirrored copies. Every
# one was levelled and checked from above: nose at -Z, so the extra yaw is 0. Names are guesses from the shapes.
const KAIJURAI_DART_LEN := 12.0
const KAIJURAI_HEAVY_LEN := 15.0
const KAIJURAI_GUNSHIP_LEN := 18.0
const PHENOM_FIGHTER_LEN := 12.0
const PHENOM_INTERCEPTOR_LEN := 12.0    # thruster repair: the upright tail cannon was cut off, thrusters from Phenom fighter c grafted on
const PHENOM_SCOUT_LEN := 11.0          # thruster repair, same donor
const PHENOM_HEAVY_LEN := 15.0
const ALIEN_SHIP_YAW := 0.0
# v6.2 (owner, Oct 27): the second Kaijurai set (hl_kaiju_fighter, hl_kdest, hl_kaiju_cat, hl_kdog, hl_kbird). Names are
# guesses from the shapes. Each was checked from above with its yaw: nose up. Creatures and some ships are bigger.
const KAIJURAI_FANG_LEN := 16.0        # hl_kaiju_fighter: wide spiked fighter (lies across: yaw 90)
const KAIJURAI_FANG_YAW := 90.0
const KAIJURAI_RAVAGER_LEN := 140.0     # hl_kdest: the long spined destroyer (its model faces back: yaw 180)
const KAIJURAI_RAVAGER_YAW := 180.0
const KAIJURAI_STALKER_LEN := 95.0     # hl_kaiju_cat: tentacled creature ship
const KAIJURAI_HOUND_LEN := 80.0       # hl_kdog: legged creature ship
const KAIJURAI_REAPER_LEN := 115.0      # hl_kbird: many-tailed creature (lies across: yaw 90)
const KAIJURAI_REAPER_YAW := 90.0
# v6.4 (owner): the kaiju creatures are cruiser / destroyer size and take a lot to bring down, but fly like fighters.
# Come close and their tentacles reach out; each grab tears one thing off: first your shields, then your wings, then you.
# Their fighters fly in packs of at least ten, with lasers and missiles.
const KAIJU_REACH := 45.0          # m past the creature's own size where the tentacles can take you
const KAIJU_WINDUP := 0.7          # s the tentacles stretch out before they grab (time to break away)
const KAIJU_GRAB_EVERY := 2.0      # s between grabs
const KAIJU_PACK := 10             # fighters in a Kaijurai fighter pack
const KAIJU_PACK_SHIPS := ["kaijurai_fang", "kaijurai_dart", "kaijurai_fang", "kaijurai_heavy", "kaijurai_fang", "kaijurai_dart", "kaijurai_fang", "kaijurai_gunship", "kaijurai_fang", "kaijurai_dart"]
const KAIJU_NEST := {   # v10.8 (owner): the carriers in the unknown areas and how many fighters each keeps in the air
	"vessel": {"unit": "kaijurai_hound", "brood": 5},
	"battleship": {"unit": "kaijurai_reaper", "brood": 10},
	"station": {"unit": "kaiju_hive", "brood": 15, "scale": 2.6}}
const NEST_FIGHTERS := ["kaijurai_fang", "kaijurai_dart", "kaijurai_fang", "kaijurai_heavy"]
const NEST_WAKE := 6000.0          # a carrier launches only while you are this close (m)
const NEST_LAUNCH_EVERY := 3.0     # s between launches from one carrier
const NEST_MAX_OUT := 18           # fighters from all the nests in the air at once, at most (phones)
const NEST_HIVE_CHANCE := 0.4      # share of unknown areas that also hold a Kaijurai hive station
## v12.68 (owner's spec: "chart the uncharted map regions ... fill them with wildlife, pirates, rogue drones or derelicts,
## NOT the existing enemy factions. Seed Level 3 ships there as rare encounters or hidden finds, with a spawn table per
## zone"): every unknown square is charted as one of these zones (SystemBuilder.zone_of). "brood" keeps the owner's v10.8
## Kaijurai carriers in a few squares; the other four hold no faction at all.
const ZONE_TYPES := {
	"wildlife": {"short": "WILD", "name": "Wild Drift", "col": Color(0.45, 1.0, 0.6), "units": ["void_ray", "void_ray", "void_ray_alpha"], "groups": 4, "size": [2, 4]},
	"pirates": {"short": "PIRATES", "name": "Pirate Haven", "col": Color(1.0, 0.55, 0.2), "units": ["pirate_raider", "pirate_raider", "pirate_corsair", "pirate_gunboat"], "groups": 4, "size": [2, 3]},
	"drones": {"short": "DRONES", "name": "Rogue Drone Field", "col": Color(0.6, 0.8, 1.0), "units": ["rogue_drone", "rogue_drone", "rogue_drone", "rogue_drone_heavy"], "groups": 5, "size": [3, 5]},
	"derelict": {"short": "HULKS", "name": "Derelict Graveyard", "col": Color(0.75, 0.7, 0.6), "units": ["derelict_sentry"], "groups": 2, "size": [1, 2], "hulks": 4},
	"brood": {"short": "BROOD", "name": "Kaijurai Brood", "col": Color(0.9, 0.35, 0.9), "units": [], "groups": 0, "size": [0, 0]}}
const ZONE_ORDER := ["wildlife", "pirates", "drones", "derelict", "wildlife", "pirates", "drones", "derelict", "brood"]   # (brood about 1 square in 9)
## The Level 3 ships: rare, ONLY in their zone, never in general spawns or at dealers. [unit, chance per visit]
## A derelict's L3 is a hidden find (a dead hulk you board or crack open), not a fight.
const ZONE_L3 := {
	"wildlife": [["l3_tamer", 0.06]],
	"pirates": [["l3_corsair_king", 0.08]],
	"drones": [["l3_sentinel", 0.05]],
	"derelict": [["l3_relic", 0.12]],
	"brood": []}
const L3_UNITS := ["l3_tamer", "l3_corsair_king", "l3_sentinel", "l3_relic", "l3_tripo"]
const L3_TRIPO_CHANCE := 0.06   # v12.70: each of the owner's other Tripo L3 ships (from the sheets), per visit to its zone
const BOARD_BEASTS := {"Kaijurai": [["kaijurai_fang", "kaijurai_stalker"], ["kaijurai_hound", "kaijurai_reaper"]]}   # v12.5 (owner): who guards a boarded ship on foot instead of mechs: [guards, alpha]
const BEAST_LEN := 34.0        # m: a brood beast on a boarded deck (a mech stands about 14 m)
const BEAST_BOSS_LEN := 60.0   # m: the alpha that guards the reactor / bridge
const KAIJU_BIG := ["kaijurai_stalker", "kaijurai_hound", "kaijurai_reaper", "kaijurai_ravager"]
# v6.2 (owner): "the strange tail behind it ... a very strange kind of flow movement": the back of these models waves.
# key: [tail direction in the model's own axes, wave size (share of the model), waves along the body, speed]
const SHIP_FLOW := {
	"kaijurai_stalker": [Vector3(0, 0, 1), 0.06, 5.0, 2.2], "kaijurai_hound": [Vector3(0, 0, 1), 0.04, 4.0, 2.6],
	"kaijurai_reaper": [Vector3(-1, 0, 0), 0.07, 5.5, 1.9], "kaijurai_ravager": [Vector3(0, 0, -1), 0.02, 3.0, 1.4],
	"kaijurai_fang": [Vector3(-1, 0, 0), 0.025, 3.5, 3.0],
}
# which ships fly the patrols of an enemy home system (by the map's role text). The patrol's ships are taken from this
# list in turn. Systems not listed keep sys["enemy"].
const HOME_FLEETS := {
	"Nexus colony": ["nexus_scout", "nexus_scout", "nexus_bomber"],   # v13.383: its own ships
	"Unknown colony": ["unknown_scout", "unknown_scout", "unknown_bomber"],   # v13.383: its own ships
	"Exile colony": ["exile_scout", "exile_scout", "exile_bomber"],   # v13.383: its own ships
	"Celeste colony": ["celeste_scout", "celeste_scout", "celeste_bomber"],   # v13.383: its own ships
	"Zard colony": ["zard_scout", "zard_scout", "zard_bomber"],   # v13.383: its own ships
	"Voidborn colony": ["voidborn_scout", "voidborn_scout", "voidborn_bomber"],   # v13.383: its own ships
	"Nether colony": ["nether_scout", "nether_scout", "nether_bomber"],   # v13.383: its own ships
	"Yezer colony": ["yezer_scout", "yezer_scout", "yezer_bomber"],   # v13.383: its own ships
	"Nexus home": ["nexus_scout", "nexus_scout", "nexus_bomber", "nexus_bomber", "nexus_escort", "nexus_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Unknown home": ["unknown_scout", "unknown_scout", "unknown_bomber", "unknown_bomber", "unknown_escort", "unknown_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Exile home": ["exile_scout", "exile_scout", "exile_bomber", "exile_bomber", "exile_escort", "exile_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Celeste home": ["celeste_scout", "celeste_scout", "celeste_bomber", "celeste_bomber", "celeste_escort", "celeste_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Zard home": ["zard_scout", "zard_scout", "zard_bomber", "zard_bomber", "zard_escort", "zard_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Voidborn home": ["voidborn_scout", "voidborn_scout", "voidborn_bomber", "voidborn_bomber", "voidborn_escort", "voidborn_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Nether home": ["nether_scout", "nether_scout", "nether_bomber", "nether_bomber", "nether_escort", "nether_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"Yezer home": ["yezer_scout", "yezer_scout", "yezer_bomber", "yezer_bomber", "yezer_escort", "yezer_frigate"],   # v13.383: its own ships (v12.78 stand-ins gone)
	"CorsairPirates home": ["corsairpirates_scout", "corsairpirates_scout", "corsairpirates_bomber", "corsairpirates_bomber", "corsairpirates_escort", "corsairpirates_frigate"],   # v13.513: placed in the unknown
	"Creators home": ["creators_scout", "creators_scout", "creators_bomber", "creators_bomber", "creators_escort", "creators_frigate"],   # v13.513: placed in the unknown
	"DriftTamers home": ["drifttamers_scout", "drifttamers_scout", "drifttamers_bomber", "drifttamers_bomber", "drifttamers_escort", "drifttamers_frigate"],   # v13.513: placed in the unknown
	"EnforcerSyndicate home": ["enforcersyndicate_scout", "enforcersyndicate_scout", "enforcersyndicate_bomber", "enforcersyndicate_bomber", "enforcersyndicate_escort", "enforcersyndicate_frigate"],   # v13.513: placed in the unknown
	"HeartWardens home": ["heartwardens_scout", "heartwardens_scout", "heartwardens_bomber", "heartwardens_bomber", "heartwardens_escort", "heartwardens_frigate"],   # v13.513: placed in the unknown
	"HollowRequiem home": ["hollowrequiem_scout", "hollowrequiem_scout", "hollowrequiem_bomber", "hollowrequiem_bomber", "hollowrequiem_escort", "hollowrequiem_frigate"],   # v13.513: placed in the unknown
	"Hollowfang home": ["hollowfang_scout", "hollowfang_scout", "hollowfang_bomber", "hollowfang_bomber", "hollowfang_escort", "hollowfang_frigate"],   # v13.513: placed in the unknown
	"IronHalo home": ["ironhalo_scout", "ironhalo_scout", "ironhalo_bomber", "ironhalo_bomber", "ironhalo_escort", "ironhalo_frigate"],   # v13.513: placed in the unknown
	"RogueDrones home": ["roguedrones_scout", "roguedrones_scout", "roguedrones_bomber", "roguedrones_bomber", "roguedrones_escort", "roguedrones_frigate"],   # v13.513: placed in the unknown
	"Kaijurai home": ["kaijurai_dart", "kaijurai_fang", "kaijurai_heavy", "kaijurai_stalker", "kaijurai_gunship", "kaijurai_reaper", "kaijurai_hound", "kaijurai_ravager", "kaijurai_scout", "kaijurai_bomber", "kaijurai_escort", "kaijurai_frigate"],   # v13.383: + the fleet ships;
	"Gadversee home": ["gadversee_scout", "gadversee_scout", "gadversee_bomber", "gadversee_bomber", "gadversee_escort", "gadversee_frigate"],   # v13.383: its own ships (were Kaijurai stand-ins);   # v6.2: no ships of their own yet: Kaijurai stand in (owner)
	"Arctides home": ["arctides_scout", "arctides_scout", "arctides_bomber", "arctides_bomber", "arctides_escort", "arctides_frigate"],   # v13.383: its own ships (were Kaijurai stand-ins);
	"Phenom home": ["phenom_fighter", "phenom_interceptor", "phenom_scout", "phenom_heavy"],
	"Cybermorph home": ["cybermorph_scout", "cybermorph_scout", "cybermorph_bomber", "cybermorph_bomber", "cybermorph_escort", "cybermorph_frigate"],   # v13.389 (owner): the scouts are its fighters (the older fighter set retired from patrols)   # v13.383: + the fleet ships;   # v1.5c
	"Solrath home": ["solrath_scout", "solrath_scout", "solrath_bomber", "solrath_bomber", "solrath_escort", "solrath_frigate"],   # v13.389 (owner): the scouts are its fighters (blades, batwing and spire retired from patrols)   # v1.5c; v13.381: + the fleet ships you fight
}
# ---------------------------------------------------------------- Job AD (v1.4z): the six enemy casts
# whose people fly the patrols of an enemy home system (by the map's role text). Only factions with a roster AND
# ships in the game are listed; the ship lists above stay as the fallback when no one from the roster can fly.
const HOME_FACTION := {"Kaijurai home": "Kaijurai", "Phenom home": "Phenom", "Cybermorph home": "Cybermorph", "Solrath home": "Solrath", "Nexus home": "Nexus", "Unknown home": "Unknown", "Exile home": "Exile", "Celeste home": "Celeste", "Zard home": "Zard", "Voidborn home": "Voidborn", "Nether home": "Nether", "Yezer home": "Yezer", "Nexus colony": "Nexus", "Unknown colony": "Unknown", "Exile colony": "Exile", "Celeste colony": "Celeste", "Zard colony": "Zard", "Voidborn colony": "Voidborn", "Nether colony": "Nether", "Yezer colony": "Yezer", "CorsairPirates home": "CorsairPirates", "Creators home": "Creators", "DriftTamers home": "DriftTamers", "EnforcerSyndicate home": "EnforcerSyndicate", "HeartWardens home": "HeartWardens", "HollowRequiem home": "HollowRequiem", "Hollowfang home": "Hollowfang", "IronHalo home": "IronHalo", "RogueDrones home": "RogueDrones"}   # v12.78 (owner): + 8 enemy factions   # v1.5c: + Cybernet, Void System
# ---------------------------------------------------------------- Job AB (v1.4x): one warp effect, three looks
# gate kind -> look.  tunnel = jump gate (energy tube), cloud = warp gate (gas anomaly), rift = rift gate (a tear in space)
const WARP_SKINS := {"jump": "tunnel", "warp": "cloud", "rift": "rift"}
const WARP_BUILD := {"tunnel": 1.2, "cloud": 2.0, "rift": 3.0}   # v5.7 (owner: too fast, it skipped): longer     # s: slow start, then fast
const WARP_CLEAR := {"tunnel": 0.8, "cloud": 1.2, "rift": 1.1}     # s: ease out on arrival
const WARP_FLASH := {"tunnel": 0.55, "cloud": 0.0, "rift": 0.0}    # white flash on arrival (0 = smooth, no flash)
const WARP_RINGS := {"tunnel": true, "cloud": false, "rift": false} # (v1.9z: a warp gate is a hole in space: no rings) # fly through the gate rings first (the rift just opens)
const WARP_PACE_SLOW := 0.45         # layers passing per second at the start ("slow booms")
const WARP_PACE_FAST := 4.2          # layers passing per second at full speed (held while the next system loads)
const WARP_SPIN_SLOW := 0.15         # turns per second at the start
const WARP_SPIN_FAST := 1.3          # turns per second at full speed
const WARP_BOOM_BELOW := 0.75        # each passing layer makes a boom while the pace is below this share of full speed
const RIFT_STAR_R := 58.0            # v10.9 (owner): the rift gate is a six-pointed star this big (point radius, m) ...
const RIFT_STAR_BAND := 4.5          # ... its frame this thick (v11.7: no frame any more)
const RIFT_CLOTH := 5.0              # v11.7 (owner): the sheet ripples like fabric this far (m)
const RIFT_SPARKS := 140             # v11.7: sparks thrown off its edge
const RIFT_MIST_PUFFS := 28          # v11.7: cloud puffs boiling round it
const RIFT_STAR_GLOW := Color(0.78, 0.55, 1.0)   # the electric violet round it
const RIFT_BOLT_BOW := 0.55          # how far a bolt bows out from its chord (share of its length)
const RIFT_BOLT_RATE := 0.45         # bolts per second per pair of points (each boils up, bows, snaps)
const RIFT_LAYERS := 10              # sheets of sky in the tear (1..12)
const RIFT_OVAL := 1.6               # the tear is this much wider than tall
const RIFT_RAGGED := 0.2             # how torn the edge is (0 = clean oval)
const RIFT_MIST := 0.6               # coloured mist on each tear's edge
const RIFT_TINT_MIN_HUE := 0.12      # two tears in a row differ in hue by at least this
const TUNNEL_WIND := 0.0            # v2.5 (owner, like MvC2's portal): the jump and warp-gate tunnels snake left then right
const TUNNEL_WIND_FREQ := 0.45       # how tight the S bends are (lower = longer, gentler swoops)
const TUNNEL_TWIST := 0.55           # jump tunnel: how much the energy bands corkscrew
const TUNNEL_BANDS := 3.0            # jump tunnel: bands around the tube (whole number)
const CLOUD_LAYERS := 6              # warp-gate anomaly: gas layers rushing past
const WARP_MAX_STEP := 0.05      # v1.5d: the most warp time one frame may advance (a long build frame does not jump the layers)
const WARP_MIN_COLOUR := 0.55       # the effect's main colour is at least this saturated
const WARP_ALPHA := 0.96             # how solid the effect is at full strength
# ---------------------------------------------------------------- Job AA (v1.4w): seven more faction casts
const GUARD_SIZE := 2                # a faction's own guard wing near its main station (factions that have fighters)
const GUARD_DIST := 2400.0   # v11.90: clear of the 4x stations
#           # how far from the station the wing holds
const GUARD_MAX_SLOT := 5            # the faction commander (slot 06) does not fly guard duty
const IMPERIUM_FIGHTER_LEN := 12.0
const IMPERIUM_GUNSHIP_LEN := 16.0
const LIBERATOR_FIGHTER_LEN := 12.0
const LIBERATOR_HEAVY_LEN := 15.0
const LIBERATOR_YAW := 0.0           # v1.5c: the Liberator copies were rebuilt levelled and mirrored, nose at -Z (was 180: the old copies lay tail-first)
const FACTION_FACE_PX := 84          # portrait size in the FACTION page's pilot strip
# what a faction pilot says when you hail them and they are not hostile ({name}, {faction}); placeholder wording until
# the owner writes each character's lines
const ROSTER_HAIL := ["[normal]{name}, {faction} patrol. You are clear, pilot.", "[normal]This is {name}. Keep your weapons cold and fly safe."]

# ---------------------------------------------------------------- Job Z (v1.4v): named stations, three placed models, the fog beacon
const FOG_RADIUS := 700.0            # Foggiest: the grey cloud that wraps Greywhistle Beacon
const FOG_COLOR := Color(0.62, 0.65, 0.7)
# v1.9s (owner: Freelancer-style nebulae): each cloud is hundreds of soft smoke puffs drawn in one batch, real fog inside
# that thickens the deeper you go, smoke streaming past the ship, lightning flashes, and more clouds per system.
const NEBULA_SIZE := 165.0            # v10.4 (owner: "Freelancer clouds were huge"): ~2.3x (main cloud ~150 km across, was ~65). the system's own nebula is this many times its listed radius (v9.0 owner, Freelancer: ~40 km across; was 3.2)
const BELT_CLOUD_OFF := 0.55         # v10.4: the field's cloud sits this share of the field's radius off its middle ...
const BELT_CLOUD_SIZE := 0.75        # ... and is this share of the field's radius
const NEBULA_STATION_GAP := 8000.0   # v10.4: the main station stays this far outside its system's (bigger) cloud
## v13.584 (owner: no nebula clouds in the path of trade lanes; move them to open areas, out toward the borders)
const NEBULA_LANE_GAP := 12000.0       # a cloud's edge stays this far (m) from every trade lane
const NEBULA_OFF_LANE_EDGE := 0.93     # a moved cloud's middle may sit out to this share of the tile's half width
const NEBULA_OFF_LANE_TRIES := 220     # spots tried per size; the one furthest from the lanes wins
const NEBULA_OFF_LANE_SHRINKS := 6     # sizes tried, each NEBULA_OFF_LANE_SHRINK of the last, when no spot is big enough
const NEBULA_OFF_LANE_SHRINK := 0.8
const NEBULA_OFF_LANE_APART := 0.75    # moved clouds keep this share of their two radii apart from the others
## v13.666 (owner: "the other star systems don't have any nebula clouds ... they need big nebula clouds ... they can't be clustered, they got to
## be evenly divided around, and they can't be going through trade lanes ... not just on the flat plane ... asteroid fields, maybe two, per
## star system"): every system but Solara (laid out by hand with him) and the Void (its own rule) gets this many big clouds,
## spread over the whole map, and a second asteroid field on the far side from the first (see SpaceSystem._spread_clouds).
const SPREAD_KEEP := ["solara"]
const SPREAD_CLOUDS := 8                      # big clouds, the system's own named nebula among them
const SPREAD_R := [68000.0, 110000.0]         # their sizes, smallest to biggest (radius, m)
const SPREAD_MAIN_R := 120000.0               # the system's own nebula
const SPREAD_FIELD_R := 52000.0               # the second asteroid field
const SPREAD_LIFT := [0.3, 0.65]              # up or down off the flight plane, by this share of their size (you still fly through them)
const SPREAD_TRIES := 260
const SPREAD_SHRINK := 0.86                   # no room: a step smaller, down to SPREAD_MIN_R
const SPREAD_MIN_R := 30000.0
const SPREAD_EDGE := 0.84                     # their middles stay inside this share of the tile
const SPREAD_PUFF_K := 0.75                   # a bigger cloud, fewer puffs (phones)
const SPREAD_FIELD_ROCKS := 620
const SPREAD_FIELD_FOG := 0.018                # dust, not cloud: you see the rocks for kilometres, as rock (the cloud fog painted them flat past a few hundred metres)
const SPREAD_FIELD_HAZE := 0.35               # its share of the cloud's sky haze, pattern and passing smoke
const SPREAD_FIELD_CLUMP_R := 9000.0
const NEBULA_EXTRA := 5               # extra unnamed clouds in every system, other sizes and colours
const NEBULA_EXTRA_RADIUS := [45000.0, 90000.0]   # v11.97 (owner): bigger. was [32000, 70000];   # v10.4: ~2.5x. v9.1: 1,000 km systems (v8.9: 9-22 km; was 700-1600)
const NEBULA_GATE_RADIUS := [18000.0, 30000.0]   # v10.4: 2x. the cloud a gate hides in (Freelancer: gates in the clouds); one of the extras (v9.0: was 850-1300)
const NEBULA_EXTRA_DIST := [90000.0, 350000.0]   # how far from the main station the extra clouds sit (v9.0: was 2.6-5.8 km)
const NEBULA_AVOID_K := 8.0          # v9.0: the clouds keep this many times their old gaps from stations, planets and the field
const NEBULA_BACKDROPS := 3          # v12.2: huge clouds out past the system edge (backdrop only)
## v13.361 (owner: "the void systems need a lot more asteroid fields and nebula clouds, and scale them up three times"):
## in the void systems (SystemBuilder.is_void) every cloud and rock field is this many times bigger, and these many more
## storms and rock fields are added. A rock field never reaches a station, world or gate (it shrinks to fit instead).
const VOID_CLOUD_SCALE := 3.0
const VOID_MORE_STORMS := 8
const VOID_MORE_ROCKS := 6
const VOID_STORM_R := [90000.0, 150000.0]   # (the auto layout's inside storms, 30-50 km, x3)
const VOID_ROCK_R := [48000.0, 78000.0]     # (its rock fields, 16-26 km, x3)
const VOID_PUFF_K := 0.4   # their clouds use this share of the puffs (each puff is 3x bigger): keeps the overdraw near the old clouds' on phones
const NEBULA_BACKDROP_R := [160000.0, 260000.0]
const NEBULA_PUFFS := 240             # smoke puffs in a full-size cloud (smaller clouds get fewer)
const NEBULA_PUFF_ALPHA := 0.55
const BOARD_MODEL_WAIT := 90.0   # v13.236: s a boarding target waits for its real model before it is put out (then a stand-in)
const NEBULA_NEAR_SHIP_FOG := 0.3   # v13.236: the cloud's fog thins to this share while a big ship is close (it keeps a light haze)
const NEBULA_FILM_FOG := 0.12   # v13.238: the cloud's fog x this while the escape film plays (the ship and the blast show)
const NEBULA_FILM_CLEAR := 3.0   # v13.238: cloud puffs clear this many ship radii round the ship in the film
const NEBULA_CLEAR_SHIPS := 4   # v13.238: the nearest big ships the cloud puffs thin round (no hard cut across a hull)
const NEBULA_SHIP_CLEAR := 4000.0   # v13.234 (owner): in a cloud, ships nearer than this (m) show their own colours, not the white haze
const NEBULA_FOG_DENSITY := 0.005   # (v1.9z: thicker: deep inside you see a few hundred metres, not the other side)    # fog at the heart of a cloud (things ~600 m off fade into the haze)
const NEBULA_STREAM := 40             # smoke puffs streaming past the ship inside a cloud
const NEBULA_STREAM_RANGE := 320.0
const NEBULA_FLASH_EVERY := [2.5, 8.0]  # seconds between lightning flashes in each cloud
# v1.9z (owner: "inside a Freelancer cloud you can't see out; it has its own weather"): deep inside, the fog hides the
# sky completely, and every cloud has its own weather: snow, rain, an electric storm (rain + much more lightning) or a
# rock field (drifting rocks you can hit, with dust).
const NEBULA_WEATHERS := ["snow", "rain", "storm", "rocks"]
const NEBULA_WEATHER_NAME := {"snow": "SNOW", "rain": "RAIN", "storm": "ELECTRIC STORM", "rocks": "ROCK FIELD"}
const NEBULA_WX := 260               # weather flakes / streaks kept round the ship
const NEBULA_WX_RANGE := 80.0
const NEBULA_ROCKS := 140            # rocks in a rock-field cloud and in every main cloud (v10.4: 26 -> 140, in clumps)
const NEBULA_ROCK_CLUMPS := 5        # v10.4: they gather in this many clumps ...
const NEBULA_ROCK_CLUMP_R := 3500.0  # ... about this wide (m)
const NEBULA_ROCK_SIZE := [14.0, 220.0]   # their size range (m), most small. v13.577 (owner: "grow the asteroids ... the size doesn't cost"): was 8-90
const NEBULA_ROCK_CLUMP_PER := 14000.0   # v13.577: a big rock cloud gets one clump per this much radius (m), 5 at least, 14 at most, each with its own share of rocks
const NEBULA_STORM_FLASH := [0.8, 2.6]
const DETOUR_PAD := 500.0   # v11.91: m the autopilot keeps round a station in its way
const GATE_GROW := 2.0   # v11.89 (owner): jump, warp and rift gates 2x
const WARP_HOLE_SIZE := 240.0          # v1.9z (owner): the warp gate as a Freelancer-style hole: its size (m)
const WARP_HOLE_SPARKS := 120
const WARP_HOLE_RIM := Color(1.0, 0.45, 0.75)
const WARP_TUNNEL_TINT := Color(1.0, 0.42, 0.82)   # v10.6 (owner: "that amazing pink, alive"): the warp tunnel takes the gate's pink
const WARP_HOLE_CLOUD := Color(0.75, 0.25, 0.6)   # the cloud each warp gate hides in
const JUMP_TUNNEL_SPIN := [0.04, 0.22]   # v1.9z (owner): the jump-gate tunnel (his picture) spins, turns a second slow .. full speed
const NEBULA_MIST := Color(0.93, 0.95, 1.0)   # v6.7 (owner): white mist inside a cloud, like Freelancer
const NEBULA_MIST_MIX := 0.3       # how far toward white (0 = the cloud's own colour) (v13.260 owner: "a green cloud turns white inside": was 0.65)
const NEBULA_DOME_SCALE := 0.55    # the cloud wall's noise is stretched this much (no repeating tiles)
const NEBULA_DOME_CONTRAST := 0.45 # soft billows, not a hard pattern
const NEBULA_STREAM_ALPHA := 0.4   # the smoke rushing past the ship (v13.259: lighter, the wisps do the work; was 0.75)
const NEBULA_STREAM_NEAR := Vector2(0.6, 1.6)   # v13.259: those puffs fade this many sizes off the camera (was 0.12-0.7: flat edges up close)
const NEBULA_PUFF_NEAR := Vector2(0.8, 1.8)     # v13.259: the cloud's big puffs fade this many sizes off (was 0.3-1.0)
const NEBULA_WISPS := 26                        # v13.259 (owner: "swirling wisps"): soft streaks of mist round the ship in a cloud
const NEBULA_WISP_LEN := [90.0, 240.0]          # m, half-length of a wisp (its width 8-20 % of that)
const NEBULA_WISP_ALPHA := 0.7                 # see-through
const NEBULA_WISP_RANGE := 900.0                # m: kept within this of the camera, put back ahead when passed
const NEBULA_DOME_K := 0.55                      # v13.259 (owner: "it looks like I'm inside a sphere with a cloud filter"): the cloud-pattern ball round you, this share
const NEBULA_SKY_HIDE := 0.8                    # v13.259: the fog hides this share of the stars (they still show faintly)
const NEBULA_FOG_K := 0.75                      # v13.259: the fog this much thinner
const NEBULA_FOG_PATCH := 2500.0                # m: the size of the thicker / clearer patches of fog
const NEBULA_FOG_PATCHY := [0.45, 1.25]         # the fog's density x this, clearest to thickest patch
const NEBULA_DOME_R := 1400.0       # the cloud shell round the camera (beyond it, only haze)
const NEBULA_HUD_TINT := 0.16         # the screen tint inside a cloud (the fog does most of the work now; was 0.36)
const STATION_MODEL_YAW := {"hollow_requiem": 90.0}   # degrees: the dead liner lies across the docking approach

# ---------------------------------------------------------------- Job Y (v1.4u): more room, cleaner prompts, lane tunnel
const SYSTEM_SPREAD := 1.8           # every system: planets, gates, belt, nebula and patrols sit this much farther from the main station (v1.5m: was 1.4)
# v9.0 (owner, Freelancer maps: "use the whole tile"): after SYSTEM_SPREAD each system is fanned out again (same shape, just
# bigger) so its typical object sits about SYSTEM_REACH out; the fan stays between these limits
const SYSTEM_REACH := 230000.0       # v9.0: a typical object (60th percentile) ends up about this far from the main station
const SYSTEM_FAN := [6.0, 120.0]
const SYSTEM_EDGE_SOFT := 380000.0   # past this, places are pulled in toward the centre (they bunch a little near the border)
const FIELD_GROW := 120.0             # v10.4 (owner): ~2.1x (fields ~36 km out from their middle, was ~17). v9.0: asteroid fields grow this much (380 m radius -> ~11 km)
const PLANET_GROW := 8.0             # v10.6 (owner): twice the size again (was 4.0). v9.0: planets grow this much (so they read across a 400 km system)
const SUN_LANE_CLEAR := 3.2         # v10.6 (owner: "the sun is so close to the trade lanes"): the sun keeps this many of its radii from every lane line and place
const SUN_LIFT := 1.6                 # v13.71 (owner): the sun's middle is at least this many of its radii above the travel plane
const NEBULA_LIFT := 0.45              # v13.71 (owner: "offset the nebula clouds ... not all on the same horizon line, but you still hit it"): a cloud's middle up or down by up to this share of its radius
const FLEET_LIFT := [250.0, 900.0]    # v13.71 (owner: "same with ships, push them off a little"): a fleet ship's patrol height, up or down (m)
const SUN_KEEP_OUT := 2.2            # v9.0: nothing is placed within this many sun radii of the sun
const UNKNOWN_STORMS := 6                        # v12.6 (owner): the uncharted areas: big storm clouds ...
const UNKNOWN_STORM_R := [55000.0, 95000.0]
const UNKNOWN_ROCK_FIELDS := 4                   # ... and asteroid-rock clouds (fields to hide in)
const UNKNOWN_ROCK_R := [45000.0, 75000.0]
const UNKNOWN_ALLY_KIND := "cruiser"            # the nearest fleet faction's vessel hiding in a rock cloud there
const UNKNOWN_BELT_K := 1.8                      # their main field is this much bigger
const UNKNOWN_CLOUD_COLORS := [Color(0.55, 0.3, 0.85), Color(0.3, 0.75, 0.7), Color(0.85, 0.4, 0.35), Color(0.4, 0.5, 0.95), Color(0.75, 0.65, 0.3), Color(0.8, 0.35, 0.65)]
const UNKNOWN_CLOUD_WORDS := ["Hollow", "Murk", "Ember", "Gloam", "Thorn", "Wraith", "Pale", "Shiver", "Cinder", "Drowned"]
const UNKNOWN_ORBITS := {"station": 90000.0, "planet": 210000.0, "asteroids": 300000.0, "nebula": 240000.0, "gate": 380000.0, "extra": [140000.0, 400000.0]}   # v9.0 (owner): the unknown areas: the sun in the middle, everything on orbits round it
const DOCK_RANGE_STATION := 190.0    # was 260: you must be this close to a station (or its docking mouth) for DOCK
const DOCK3D_PAD := 450.0   # v12.6: a big 3D station's hull stops you up to ~400 m outside its dock ring from some sides: this much more reach
const DOCK_RANGE_PLANET := 240.0     # was 300: measured from the planet's surface
const LANE_TUNNEL_BACK := 0.5        # share of the lane tunnel's length that trails BEHIND the ship (so the camera never sees its rim)

# ---------------------------------------------------------------- Job X (v1.4t): voice ON by default
const VOICE_DEFAULT := "read"            # "read" = voice ON (lines are spoken), "bleep" = voice OFF (radio blips)
const VOICE_DIR := "res://assets/voices/"   # <voice_id>/<line key>.ogg : a character's recorded or generated lines
const VOICE_KEY_LEN := 60                # letters of the line used for the clip's file name
# v1.8z: who speaks with which cloned voice (folder under VOICE_DIR, one content pack each). Made by
# tools/voices/build_voice_lines.py from art/voices/voice_map.csv; a voice_id not listed keeps its own folder.
const VOICE_POOL := {
	"amari": "v_f3", "arctides_01_ice_guard": "v_mask", "arctides_02_seryn": "v_f1", "arctides_03_kaldren": "v_m1", "arctides_04_lysara": "v_f3",
	"arctides_05_house_warden": "v_mask", "arctides_06_vorstane": "v_m4", "ax01": "v_mask", "ax02": "v_mask", "ax03": "v_mask",
	"ax04": "v_mask", "ax05": "v_mask", "ax06": "v_mask", "banshee": "v_f2", "covenant_01_acolyte": "v_mask",
	"covenant_02_nerea": "v_f2", "covenant_03_kael": "v_m1", "covenant_04_lyra": "v_a2", "covenant_05_hierarch_guard": "v_mask", "covenant_06_selen": "v_m4",
	"cybermorph_01_unit": "v_r1", "cybermorph_02_vx_raid": "v_r1", "cybermorph_03_orion_k": "v_r1", "cybermorph_04_nex_m7": "v_r1", "cybermorph_05_ax9": "v_r1",
	"cybermorph_06_prime_nexus": "v_r1", "elyza_01_soldier": "v_mask", "elyza_02_serin": "v_f1", "elyza_03_cael": "v_m2", "elyza_04_lyra": "v_f3",
	"elyza_05_elite_guard": "v_mask", "elyza_06_aurelia": "v_f4", "gadversee_01_thrall": "v_mask", "gadversee_02_mireya": "v_f2", "gadversee_03_grath": "v_m3",
	"gadversee_04_vesh": "v_a2", "gadversee_05_spore_guard": "v_mask", "gadversee_06_mother": "v_f4", "imperium_01_trooper": "v_mask", "imperium_02_vexa": "v_f1",
	"imperium_03_garrik": "v_m3", "imperium_04_nyx": "v_a2", "imperium_05_dominion_guard": "v_mask", "imperium_06_kraeg": "v_m1", "jackal": "v_f1",
	"kaijurai_01_containment_trooper": "v_mask", "kaijurai_02_zhara": "v_a2", "kaijurai_03_drakk": "v_a1", "kaijurai_04_syrak": "v_f3", "kaijurai_05_cradle_guard": "v_mask",
	"kaijurai_06_vorrax": "v_m4", "kessler": "v_m4", "liberator_01_trooper": "v_mask", "liberator_02_lena": "v_f2", "liberator_03_brok": "v_a1",
	"liberator_04_kai": "v_f3", "liberator_05_vanguard": "v_mask", "liberator_06_marcus": "v_m3", "oduya": "v_f4", "orion_01_survey_trooper": "v_mask",
	"orion_02_ryan": "v_m2", "orion_03_syra": "v_a2", "orion_04_korvax": "v_a1", "orion_05_vanguard": "v_mask", "orion_06_caleb": "v_m4",
	"phenom_01_aurelian_guard": "v_mask", "phenom_02_vyrela": "v_f1", "phenom_03_thalen": "v_m4", "phenom_04_isara": "v_a2", "phenom_05_ascendant_guard": "v_mask",
	"phenom_06_xerathion": "v_m1", "rennick": "v_m3", "revenant": "v_mask", "savagers_01_soldier": "v_mask", "savagers_02_jackal": "v_m2",
	"savagers_03_razor": "v_f1", "savagers_04_veil": "v_f3", "savagers_05_brakk": "v_m1", "savagers_06_dreadmaw": "v_a1", "solarion_01_trooper": "v_mask",
	"solarion_02_lira": "v_f2", "solarion_03_taron": "v_m3", "solarion_04_seraph": "v_f1", "solarion_05_guard": "v_mask", "solarion_06_valen": "v_m1",
	"solrath_01_void_trooper": "v_mask", "solrath_02_velkira": "v_a2", "solrath_03_kharvek": "v_a1", "solrath_04_nyssara": "v_f3", "solrath_05_void_enforcer": "v_mask",
	"solrath_06_azrath": "v_m1", "tutor": "v_f2", "unity_01_trooper": "v_mask", "unity_02_mira": "v_f2", "unity_03_rowan": "v_m2",
	"unity_04_selene": "v_f1", "unity_05_elite_guard": "v_mask", "unity_06_elara": "v_f4", "vale": "v_f4", "voss": "v_m1",
	"wraith": "v_f3",
}

# ---------------------------------------------------------------- Job W (v1.4s): static faction hub backgrounds
# v3.5 (owner): every station room is a 360 panorama you look round in (drag, the right stick, or turn the phone).
# Only factions whose rooms are stitched are listed; the rest keep the station picture for now.
# v3.7 (owner): the station assistant stands in the HOME room (his green-screen clips, keyed in the game). She stays at
# one spot in the 360 room, so she moves when you look round. Tap her to talk; the brain answers (Echo Vision's later).
const ASST_YAW := 0.188         # where she stands along the room loop (the front view's middle)
const ASST_HEIGHT := 0.65       # her height as a share of the screen
const EVEE_VS_MECH := 0.27      # v5.1 (owner): Aurora beside a mech reaches a little under its knee
const CALL_FOLD_AFTER := 9.0   # v5.6: s before a greeting folds to its tab
const CALL_FACE := 170.0       # v5.5 (owner): a caller's face is this big everywhere (flight comms and the talk box)
const MAP_CELLS := 10           # v10.3 (owner): 10 x 10, columns A-J, rows 1-10, 100 km a square. v9.0 (owner, Freelancer): the system map is an 8 x 8 grid, columns A-H, rows 1-8
const SYS_MAP_FOG := Color(0.0, 0.0, 0.01, 0.9)    # v9.0: unseen map squares stay dark ...
const SYS_MAP_SEEN := Color(0.07, 0.19, 0.34, 0.9)   # ... the ones you have seen are lit
const FOG_REVEAL := 90000.0      # v9.0: the map squares within this of your ship are uncovered as you fly (fog of war)
const ORIGIN_GRID := 20000.0   # v9.1: the draw shift moves the world in steps of this (m): the ship is drawn within 10 km of zero
const PLACE_EDGE := 0.78   # v11.69 (owner: "nothing in the border squares except asteroids or clouds"): stations, planets and gates stay inside this share of the edge (the outer ring of map squares starts at 0.8)
const SPACE_EDGE := 500000.0   # v9.1 (owner): 1,000 km tile (500 km each way; the draw shift keeps it steady). v8.9: 500 km. v6.2 (owner): each system's space is one tile;
                               # past it you cross into the neighbouring tile of the galaxy board (Pac-Man wrap at the board's edge)
const WARP_GATE_SQUARES := [3, 4]   # v6.5 (owner): how far a warp gate in the unknown reaches (squares, with the wrap)
const RIFT_GATE_SQUARES := [5, 6]   # ... and a rift gate
const RIFT_CLOUD := Color(0.55, 0.25, 0.95)   # v6.5: the purple cloud round a rift gate (in space and on planets)
const PLANET_RIFT_POS := Vector3(1400.0, 0.0, -1400.0)   # where a planet's rift gate stands on its tile (height: above the ground)
const PLANET_RIFT_HEIGHT := 650.0
const RIFT_POOL_R := 560.0   # v12.87 (owner: "a lot bigger")
const RIFT_RIDE_EXTRA := 4.0   # v12.87: extra seconds floating through the rift's living tube
const RIFT_POOL_R_V1283 := 320.0   # v12.83 (owner: "the rift gates are huge, huge enough for a giant kaiju to come out of it"): the whirlpool's radius (m, before GATE_GROW)
const ENEMY_SPACE_POWER := 1.6   # v6.2 (owner): enemy space is deadlier: hull, shields, damage and pay x this
const ENEMY_SPACE_GROUPS := 1     # v11.99 (owner): alien space has every patrol wing out (3, not 2)
const ENEMY_SPACE_EXTRA := 2      # ... and one more ship in every patrol
const ENEMY_SPACE_FLEET := ["kaijurai_fang", "kaijurai_stalker", "kaijurai_fang", "kaijurai_hound", "kaijurai_reaper", "kaijurai_ravager"]
const ENEMY_OUTPOST_MODEL := "HL_Station_Kaijurai_Military_retopo"   # v6.2: the outposts in enemy-held squares (Kaijurai stand in for all)   # enemies with no ships of their own fly Kaijurai (owner: placeholders for the rest)
const ROOM_SND_FRONT := 0.75   # v11.9 (owner): a room part's own sound when you face its middle (was 0.5)
const ROOM_SND_SEAM := 0.5     # v11.9 (owner): each of the two at a join (was 0.25); turned out of view = silent
const ROOM_SND_GONE := 0.25    # v13.142 (owner): a room part is silent once it is 90 degrees (a quarter turn) off your view
const ROOM_SND_DUCK := 1.0 / 3.0   # v13.142 (owner): while someone speaks the room plays at this share (75% facing it -> 25%); never 100%
const HUB_MUSIC := 0.1         # v5.9 (owner): the faction's music under the hub, at 10%
const CALL_VOICE_DB := 0.0     # v5.9 (owner): calls (Aurora, the station's people) at 100%
## v13.340 (owner: "I tap Aurora on my phone and call her; I ask her to come, she answers 'All right, I'll be there right
## away', hangs up, and walks over"). Until then she is only on your phone.
const EVEE_QUARTERS_X := 0.6        # v13.572: where across the screen (0..1) she stands in MY QUARTERS
const EVEE_IN_QUARTERS := true   # v13.572 (owner): Aurora stands in MY QUARTERS with you from the start; tap her to talk
## v13.572: what she says when you tap her there (ready-made lines until her brain is in), in this order, round again
const EVEE_GUIDE := [
	"Hi, pilot. It's Aurora. Tap me any time and I'll tell you what to do next.",
	"First, pick up work: open HUB, then the Mission Board. Take a job and it shows on your map.",
	"Check your gear before you go: HANGAR for your ship, your mech and your weapons.",
	"Low on repair kits or ammo? SUPPLIES has both.",
	"Ready? Hit LAUNCH. In flight, open the map and tap GO to fly to your mission.",
	"Boarding a ship: shoot it down to 50% power first, then fly up to it and BOARD.",
	"Inside a ship, the guards carry the key cards. The door lights show which card a door needs.",
]
const EVEE_COMES := true
const EVEE_COME_LINE := "All right, I'll be there right away."
const EVEE_HANGUP_S := 2.2      # she hangs up this long after answering
const EVEE_WALK_S := 3.2        # her walk over
const EVEE_WALK_FROM := 0.38    # how big she starts, far off
const EVEE_WALK_RISE := 0.16    # how far up the floor her feet start (share of the screen)
const EVEE_STEP_HZ := 1.8       # steps a second
const EVEE_STEP_BOB := 7.0      # px up and down a step
## v13.379 (owner: "the AI brain activated ... pull from Echo Vision"): characters answer through Echo Vision's brain
## relay (myechovision worker/brain-proxy.js, the one Chronicle Clash's village chat uses). It holds the model key;
## the game sends no key. The relay must list this game's site in its ALLOW setting. Off or unreachable = the rule
## engine answers.
# v13.580 (owner: Aurora "knows about the game ... she won't tell you about the code, but she'll tell you things about
# the game"): what she is told about how things work, added to her brain's instructions. Keep it true to the build.
const GAME_GUIDE := """What you know and may explain, using the names on the pilot's screens (never talk about code, files or how the game was made):
STATION: the top tabs are HUB, LOUNGE, HANGAR, SUPPLIES and PILOT. Jobs are on the Mission Board in the HUB. HANGAR is where the ship and mech are equipped, repaired and rearmed. PILOT holds MY QUARTERS (set the home point, contacts, standing with each faction) and FACTION. The green LAUNCH button takes off.
FLYING: the left stick moves, the right stick looks. GO TO or the map sets a course. TRANSFORM changes between ship and mech. GROUND turns walking on and off. JUMP and RUN move the mech faster. FIRE, MISSILE, MINE and NUKE are the weapons. SUPER is the special: it fills as you fight, and indoors it only strikes enemies you can see. SHIELD, SHIELD REPAIR and HULL REPAIR keep you alive. CLOAK hides you but takes weapons offline. COCKPIT switches the view. TRACTOR pulls in loot and pods. CUTTER cuts and mines.
SPACE: each system is a 10 by 10 map of squares A to J and 1 to 10. Trade lanes join the stations, planets and gates. Nebula clouds hide things; rock fields inside them damage ships. Jump and warp gates lead to other systems.
BOARDING A SHIP: fly into its hangar bay. Doors need key cards: yellow, then orange, then red (stations add purple). Guards and officers carry them: defeat the one holding a card to take it. Each locked door has a scanner box framed in the colour of the card it needs; stand next to it and it shows green for granted or red for denied. Big doors are for the mech; small pilot doors are too low, so press EJECT and go in on foot. Lifts change decks. The line at the top of the screen names the room, the objective and the card still needed. The ship map (MAP) shows rooms seen so far; tap a room to set a waypoint. After the objective, get back to the bay you came in by.
MECHS: new mech frames are sold only at the mech dealers of certain systems; the dealer page says where each one is sold. An owned mech can be worn anywhere.
WHICH WAY: aboard a ship or station, if the pilot asks where they are, which way to go, or is lost, read out "directions_right_now" from RIGHT NOW as it is (it comes from the map and the way they are facing). Never guess a direction yourself.
PROBLEMS: if the pilot says something is broken, stuck or the screen went black, ask them to tell you what went wrong in their own words, starting with "report a problem", or to tap the REPORT button at the bottom of your own window: that writes up what the game is doing so they can copy it and paste it to the builder.
If you do not know something, say you are not sure rather than guess."""
const AI_BRAIN_ON := true
const AI_BRAIN_URL := "https://echo-brain.houawan-ych.workers.dev"
const AI_BRAIN_MODEL := "openai/gpt-oss-120b"
const AI_BRAIN_TIMEOUT := 14.0      # seconds before the rule engine answers instead
const AURORA_WORDS := 90            # v13.592 (owner: "that Aurora I can freely talk to and ask questions"): how long her answers may run
const AURORA_CHARS := 640           # her reply is cut here (the others at 320)
const AURORA_MAX_TOKENS := 900
const AI_BRAIN_MAX_TOKENS := 500    # (a thinking model: room to think, then one or two short lines)
const ASST_TOP := 70.0         # v5.7 (owner): her head comes up to just under the menu bar
const ASST_GEM_DOWN := 0.185     # v13.581: her chest crystal, this share of her body height below the top of her head
const ASST_HUB_X := 0.8          # v13.581 (owner: "on the main hub she covers some good animation; she should start on the right side of your screen")
const ASST_SCREEN_X := 0.42    # where she stands on arrival (v8.5: left of the right-hand panel)
const ASST_KEY := Color(0.08, 0.75, 0.1)   # the green to remove
# v11.14 (owner): a faction's crew stand in its station rooms like Aurora (scripts/crew.gd). Clips in
# assets/crew/<faction>/<file>_{idle,talk,walk_fwd,walk_side}.ogv (magenta screen), <file>_greet.mp3, <file>_face.png.
# home = their own room; also = the rooms they visit in turn (they move every CREW_VISIT_S seconds).
## v13.341 (owner: "the Fixer in the lounge: an existing character who walks toward the camera like Aurora; you pay him,
## your standing resets, that faction's missions come back"): Garrick's clips play him, in every station's lounge.
const FIXER_IN_LOUNGE := true
const FIXER_SCALE := 1.15         # v13.343 (owner: "a little more whole scale"): his height against the room's standing people
const FIXER_FEET := 0.93          # his floor line when the room has none of its own (share of the picture's height)
const FIXER_VIEW := [0.4, 0.8]    # where in view he may stand (share of the screen: right of the device, left of the phone)
## picked by eye: [where (share of the loop), head line, feet line (shares of the picture's height)], sized by the
## room's perspective (the people standing on that floor: 0.74 tall at the front, 0.28 at the back)
const FIXER_SPOT := {"unity_pilots_lounge": [0.665, 0.28, 0.8]}   # the open floor in front of the stairs, nobody near
const FIXER_CLEAR := 0.035        # this far (share of the room's loop) from anyone counts as clear
const FIXER := {"id": "fixer", "file": "garrick", "clips": "orion", "name": "The Fixer", "role": "Records cleaned · cash only", "female": false, "fixer": true,
	"line": "Records can be changed, for a price."}
const CREW := {
	"orion": [
		{"id": "orion_lyra", "file": "lyra", "name": "Lyra Ashwind", "role": "Mission Officer", "home": "mission_center", "also": ["command", "main_hub"], "female": true,
			"line": "The Imperium moved two wings into Dreadholm. I have work, if you have the nerve."},
		{"id": "orion_sable", "file": "sable", "name": "Sable Venn", "role": "Hangar Pilot", "home": "shipyard", "also": ["pilots_lounge", "mech_dealer"], "female": true,
			"line": "You flew that bucket in here? Fine. Let's make it worth something, pilot."},
		{"id": "orion_iri", "file": "iri", "name": "Iri Valen", "role": "Quartermaster", "home": "supplies", "also": ["medical_bay", "pilots_lounge"], "female": true,
			"line": "Missiles, shields, repair kits. Pay first. Cry later."},
		{"id": "orion_garrick", "file": "garrick", "name": "Garrick Holt", "role": "Armory Sergeant", "home": "weapons", "also": ["main_hub", "pilots_lounge"], "female": false,
			"line": "Pick a gun that fits your hands, not your ego."},
		{"id": "orion_vael", "file": "vael", "name": "Vael Korrin", "role": "Recon Scout", "home": "pilots_lounge", "also": ["main_hub", "shipyard"], "female": false,
			"line": "Back from the deep clouds. Something out there is hiding a lot of guns."},   # v11.25 (owner's new character; name to be confirmed)
	],
}
const CREW_VISIT_S := 600.0         # how often the crew change rooms (s of real time)
const CREW_SCREEN_X := 0.62         # where they stand on arrival (share of the screen, between the page and the calls)
const CREW_HEIGHT := 0.66           # their full-body clip's height (share of the screen)
const CREW_FEET := 0.98             # their feet line (share of the screen)
const CREW_ASPECT := 2.0 / 3.0      # clip width / height
const CREW_BODY_SHARE := 0.9        # v11.60: how much of the clip's height the person fills (head to feet)
const CREW_FOOT_PAD := 0.03         # v11.60: the clip's empty strip under their feet (share of its height)
const CREW_WALK_EVERY := [14.0, 26.0]   # s between their walks to the side
const CREW_WALK_SPAN := 0.035       # how far a walk takes them (share of the loop)
const CREW_WALK_TIME := 4.0         # the side-walk clip's length (s)
const LOC_ROOMS := {"aurelion_aurelioncitadel": ["hangar", "hub", "lounge", "supplies"], "aurelion_aurelionprime": ["hangar", "hub", "lounge", "supplies"], "aurelion_aurelionshipyard": ["hangar", "hub", "lounge", "supplies"], "aurelion_calyx": ["hangar", "hub", "lounge", "supplies"], "aurelion_covenantwatchpost": ["hangar", "hub", "lounge", "supplies"], "aurelion_diplomaticandtradehub": ["hangar", "hub", "lounge", "supplies"], "aurelion_lumen": ["hangar", "hub", "lounge", "supplies"], "aurelion_solarionrelay": ["hangar", "hub", "lounge", "supplies"], "aurelion_thornwild": ["hangar", "hub", "lounge", "supplies"], "aurelion_verdance": ["hangar", "hub", "lounge", "supplies"], "dreadholm_academy": ["hangar", "hub", "lounge", "supplies"], "dreadholm_covenantembassy": ["hangar", "hub", "lounge", "supplies"], "dreadholm_dreadgiant": ["hangar", "hub", "lounge", "supplies"], "dreadholm_munitions": ["hangar", "hub", "lounge", "supplies"], "dreadholm_unitylisteningpost": ["hangar", "hub", "lounge", "supplies"], "dreadholm_vassal": ["hangar", "hub", "lounge", "supplies"], "sepheron_elyzawatchpost": ["hangar", "hub", "lounge", "supplies"], "sepheron_librarystation": ["hangar", "hub", "lounge", "supplies"], "sepheron_orionembassy": ["hangar", "hub", "lounge", "supplies"], "sepheron_sanctorum": ["hangar", "hub", "lounge", "supplies"], "sepheron_sealedvaultstation": ["hangar", "hub", "lounge", "supplies"], "sepheron_sepheron": ["hangar", "hub", "lounge", "supplies"], "sepheron_sepheronobservatory": ["hangar", "hub", "lounge", "supplies"], "sepheron_vaultmoon": ["hangar", "hub", "lounge", "supplies"], "sepheron_veilgiant": ["hangar", "hub", "lounge", "supplies"], "solara_haven": ["hangar", "hub", "lounge", "supplies"], "solara_havenstation": ["hangar", "hub", "lounge", "supplies"], "solara_imperiumwatchpost": ["hangar", "hub", "lounge", "supplies"], "solara_liberatorfreeport": ["hangar", "hub", "lounge", "supplies"], "solara_libertyhub": ["hangar", "hub", "lounge", "supplies"], "solara_newterra": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_brightside": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_datafarm": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_elyzadepot": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_forge": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_grandexchange": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_orionwatchpost": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_portis": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_solgiant": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_synthari": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_syntharimainshipyard": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_synthariresearchlabstation": ["hangar", "hub", "lounge", "supplies"], "synthari_capital_synthariwarpgatehub": ["hangar", "hub", "lounge", "supplies"], "vantara_refugeehavenstation": ["hangar", "hub", "lounge", "supplies"], "vantara_resistanceheadquarters": ["hangar", "hub", "lounge", "supplies"], "vantara_savagerswatchpost": ["hangar", "hub", "lounge", "supplies"], "vantara_unityembassy": ["hangar", "hub", "lounge", "supplies"], "vantara_vantara": ["hangar", "hub", "lounge", "supplies"], "vantara_vantarashipyard": ["hangar", "hub", "lounge", "supplies"], "vega_edenprime": ["hangar", "hub", "lounge", "supplies"], "vega_frontierexchange": ["hangar", "hub", "lounge", "supplies"], "vega_liberatorfreeport": ["hangar", "hub", "lounge", "supplies"], "vega_savagersden": ["hangar", "hub", "lounge", "supplies"], "vega_vegaminor": ["hangar", "hub", "lounge", "supplies"], "veranthos_bastion": ["hangar", "hub", "lounge", "supplies"], "veranthos_concord": ["hangar", "hub", "lounge", "supplies"], "veranthos_customsstation": ["hangar", "hub", "lounge", "supplies"], "veranthos_diplomaticsummitstation": ["hangar", "hub", "lounge", "supplies"], "veranthos_fleetheadquarters": ["hangar", "hub", "lounge", "supplies"], "veranthos_halcyon": ["hangar", "hub", "lounge", "supplies"], "veranthos_imperiumwatchpost": ["hangar", "hub", "lounge", "supplies"], "veranthos_liberatorrelay": ["hangar", "hub", "lounge", "supplies"], "veranthos_meridian": ["hangar", "hub", "lounge", "supplies"], "veranthos_senatestation": ["hangar", "hub", "lounge", "supplies"], "veranthos_veranthosprime": ["hangar", "hub", "lounge", "supplies"]}   # v12.4: a place's own room set (tools/rooms/install_loc.py)
const LOC_ROOM_OF := {"main_hub": "hub", "command": "hub", "mission_center": "hub", "shipyard": "hangar", "mech_dealer": "hangar",
	"supplies": "supplies", "weapons": "supplies", "medical_bay": "supplies", "pilots_lounge": "lounge"}   # v12.4: a game page -> the place's GPT room (private quarters keep the faction room)
const LOC_ROOM_ALIAS := {"vega_vegasecundus": "vega_vegaminor", "aurelion_solarionfreeport": "aurelion_solarionrelay", "synthari_capital_elyzafreeport": "synthari_capital_elyzadepot", "vantara_unityrelay": "vantara_unityembassy"}   # (the checklist's name for a place -> the game's)
const ROOM_FACTIONS := ["liberator", "savagers", "orion", "covenant", "imperium", "solarion", "elyza", "unity"]
const ROOM_OF := {"hub": "main_hub", "ships": "shipyard", "mechs": "mech_dealer", "repair": "medical_bay", "board": "mission_center",
	"missions": "mission_center", "bounty": "mission_center", "ship": "private_quarters", "faction": "command", "surface": "main_hub",
	"lounge": "pilots_lounge", "supplies": "supplies", "command": "command", "loadout": "mech_dealer", "market": "supplies"}   # v9.5: SUPPLIES and COMMAND have their own links
# v11.84 (owner: "Freelancer used GLB characters ... we have them and rigs, we just need a toon shader"): the 3D crowd.
# Per room: count, share walking, and the floor at the back and front of the room as [feet line, body height] in shares
# of the strip's height (read off the picture's own people). Rooms not listed have no 3D crowd.
const CROWD3D_ROOMS := {
	"planet_dreadholm_main_hub": {"count": 22, "walkers": 0.65, "back": [0.66, 0.22], "front": [0.88, 0.44], "crew": "orion"},   # v12.9: Orion's capital: the Orion crew. v12.10 (owner: "match size more accurate"): sizes from the painted people (YOLO, upper fit)
}
const CROWD3D_CREWS := {"orion": {"pack": "crowd3d_orion", "folder": "res://assets/crowd3d_orion", "suffix": "_Rigged", "models": ["HL_Orion_02_WhiteDragonSoldier", "HL_Orion_03_DarkHairedPilot", "HL_Orion_04_LavenderElfOfficer", "HL_Orion_05_BrunetteCommander", "HL_Orion_06_WhiteDragonCommander", "HL_Orion_07_BlondFlightPilot", "HL_Orion_08_LavenderCommandOfficer", "HL_Orion_09_DragonWomanTechnician", "HL_Orion_10_BlondArmoredPilot", "HL_Orion_11_VioletMechTechnician", "HL_Orion_12_FemaleMedic", "HL_Orion_13_MaleMedic", "HL_Orion_14_RedHairedPilot", "HL_Orion_15_DarkHairedArmoredOfficer", "HL_Orion_16_SilverPonytailOfficer", "HL_Orion_17_VioletMissionSpecialist", "HL_Orion_18_MagmaOfficer"]}}   # v12.9: a faction's own crowd (its own pack)
const CROWD3D_TALL := {"WhiteDragonSoldier": 1.06, "DarkHairedPilot": 1.0, "LavenderElfOfficer": 0.93, "BrunetteCommander": 0.93, "WhiteDragonCommander": 0.97,
	"BlondFlightPilot": 1.0, "LavenderCommandOfficer": 0.93, "DragonWomanTechnician": 0.95, "BlondArmoredPilot": 1.0, "VioletMechTechnician": 0.92, "FemaleMedic": 0.93,
	"MaleMedic": 1.0, "RedHairedPilot": 0.92, "DarkHairedArmoredOfficer": 1.0, "SilverPonytailOfficer": 0.93, "VioletMissionSpecialist": 0.93, "MagmaOfficer": 1.02}   # v12.10: real heights (the models all come 1 m tall)
## v12.11: the owner's placements from the Crowd Placer tool (room -> people), and that room's floor size line
## [a, b] (a person's height = a * feet + b, shares of the strip's height). Empty: the random crowd as before.
const PILOT_OUTFITS := false   # v13.67 (owner: "we don't need a character select ... you are only playing as one character, from Freelancer ... drop it, maybe that could come later; for now a good playable game"): no PILOT CREATOR at the start, no PILOT tab / gear store. Kept in code: true brings it back.
const DEV_TOOLS := true   # v12.11 (owner: "an editing tool for me ... take it off later before the launch"): Crowd Edit on every room. SET false FOR LAUNCH.
const CROWD3D_PLACED := {}
const CROWD3D_PLACED_FIT := {}
const CROWD3D_MAX_MODELS := 8   # different people drawn in one room at most (each costs 3 small views: phones)
const CROWD3D_WALK := 1.3   # m/s: normal walking speed
const ROOM_FRONT := 0.188       # where the front view's middle sits along the loop (you face it on arrival)
const ROOM_ZOOM := 1.14         # the loop is this much taller than the screen: room to look up and down a little
const ROOM_TILT_DEG := 30.0     # v13.125: phone tilted this far up or down = the most the room looks up or down (it never flips)
const PLAN_MAP_ZOOM_MAX := 16.0   # v13.582 (owner: "zoom in on map. Closer."): was 8.75 (v13.581), 5.0 before.  # v13.126: the fleet deck plan zooms in this far (pinch / wheel)
const ROOM_STICK := 0.09        # share of the loop the right stick turns per second at full tilt
const ROOM_DRIFT := 0.0025      # a slow drift once you leave it alone a while (share per second)
const ROOM_DRIFT_AFTER := 8.0   # s untouched before it drifts
const WEAPON_SET_2 := false   # v14.1 (owner: "get rid of the 2nd weapon set"): no SWAP, no Back Pack / Weapon Set 2 in the garage
const BAY_SLOT_ZOOM := 2.3     # v13.97 (owner: Armored Core): how far the hangar camera zooms in on a picked slot
const ROOM_WASH := 0.12         # a light dark wash so the panels read
const BOARD_DRAG_START := 12.0   # v11.3: px a finger moves on a board list before it scrolls instead of tapping
const ROOM_SEAM_PICK := {"unity_main_hub": 0.8363}   # v11.6 (owner): the seam Aurora covers, picked by eye (the woman cut in two); other rooms use room_seams.gd's worst
const HUB_BOARD_ASPECT := 1.5   # v11.4 (owner): the MISSION BOARD is a big landscape window, 3 wide for 2 tall
const ASST_ROOM_STAND := {"pilots_lounge": [0.24, 0.93]}   # v11.4 (owner): rooms where everyone sits: Aurora's head and feet lines (share of the room picture's height)
## v13.338 (owner: "one universal layout: the work device on the left, phone size or maximised to a tablet; my phone
## on the right; credits and LAUNCH always in the same place"): every page in the one device.
const HUB_DEVICES := true
const HUB_DEVICE_BEZEL := Color(0.08, 0.1, 0.13, 0.98)   # the device's dark frame
const HUB_DEVICE_BEZEL_W := 6
const HUB_DEVICE_ROUND := 18
const HUB_PHONE_BEZEL := 6.0   # v13.339: your phone's frame round the call and its comms bar
const HUB_DEVICE_BOTTOM := 100.0   # the device ends this far above the bottom: the message line, then the button row
const HUB_DEVICE_SPILL := 1.08   # a page this much wider than the phone opens on the tablet
const HUB_PANEL_ASPECT := 2.0 / 3.0   # v11.2 (owner): the one panel is a 2 x 3 portrait window (width = height x this)
const HUB_GLASS := Color(0.02, 0.07, 0.15, 0.82)   # v11.11 (owner): darker blue see-through glass (v11.2 light blue was hard to read)
const HUB_DARK_GLASS := Color(0.02, 0.07, 0.14, 0.88)   # v11.11: the call screens
const CALL_PORTRAIT_TALL := 1.25   # v11.11 (owner): the caller's ID portrait, 4 wide for 5 tall
const HUB_PANEL_FRAC := 0.4    # v8.5 (owner, hub spec): the one floating panel on the right takes this share of the width
const ROOM_SPLIT := 0.30        # the left window takes this share of the width; the right window (the page) the rest
const HUB_BG_WASH := 0.38        # dark wash over the faction picture so text reads (0 = none)
const HUB_PANEL_ALPHA := 0.5     # the big content panel: see-through so the faction art stays visible
const HUB_BUTTON_ALPHA := 0.72   # menu and action buttons
const HUB_HEADER_BAND := 0.45    # darkness of the strip behind the title and the credits
# radar: normal range, and zoom-out when you are far from everything
const RADAR_RANGE := 1600.0
const RADAR_OVERVIEW := 6.0   # v1.7o: s the radar stays zoomed out after launching with a job (station, bases, target)
const RADAR_FIT := 1.15               # zoomed out, the farthest place sits this far inside the rim
const RADAR_ZOOM_SPEED := 2.5
# missiles pick a new target when theirs is gone, and firing one wakes the target's wing
const MISSILE_RETARGET := 900.0
const MISSILE_ALERT := 700.0
# galaxy map (flat, fog of war)
const MAP_FOG := Color(0.02, 0.03, 0.06)
const MAP_ZOOM_STEP := 1.6       # v1.9e: each + / - on the galaxy chart zooms this much ...
const MAP_ZOOM_MAX := 10.0       # ... up to this (v10.6: was 5; pinch right in to see a system's star and planets)
const MAP_ORRERY_DETAIL := 260.0  # v10.6: a charted tile at least this wide shows the system itself (star, orbits, planets)
const MAP_BOX_DETAIL := 110.0    # px: a charted tile at least this wide shows its box (counts, station names)

# ---------------------------------------------------------------- Job S (v1.4p): GPS-style navigation map and radar
const NAV_ORIENT_DEFAULT := "north"     # "north" (north-up, never rotates) | "heading" (the map turns round the ship)
const NAV_TILT_DEFAULT := "angled"      # "angled" (GPS tilt) | "flat" (straight down)
const NAV_TILT := 0.454                 # radians the angled view leans back (26 degrees)
const NAV_DEPTH := 2.6                  # angled view: camera distance, x the map's half height (bigger = less depth)
const NAV_GRID_MAJOR_PX := 110.0        # bold grid lines are between this and 5x this apart on screen
const NAV_GRID_ALPHA := [0.62, 0.16, 0.5]   # major lines, faintest minor lines, micro-ticks
const NAV_GRID_WIDTH := [2.0, 1.0]      # major, minor (pixels)
const NAV_GRID_MAX_LINES := 90          # per layer and direction
const NAV_GRID_MAX_TICKS := 1400
const NAV_ZOOM := [0.6, 40.0]           # how far the map zooms out / in (1 = the whole system fits)
const NAV_ZOOM_STEP := 1.5              # one press of + or -, one wheel notch
const NAV_HEADING_ANCHOR := 0.74        # heading-up: the player arrow sits this far down the map
const NAV_HEADING_SPAN := 5200.0        # heading-up: metres across the map at zoom 1
const NAV_HIT_RADIUS := 40.0            # how close a tap must land to pick an object (pixels)
const NAV_TAP_SLOP := 14.0              # a press that moves less than this is a tap, more is a drag
const NAV_ROUTE_WIDTH := 6.0
const NAV_PIN_PULSE := 0.18
const NAV_SIDES := {"planet": 16, "star": 12, "orbit": 18, "ring": 16}   # polygon circles: 12 to 20 straight sides
const NAV_TYPE_PICTURES := {            # info-card picture per type, used when the object has no picture of its own
	"planet": "res://assets/nav/planet.jpg", "moon": "res://assets/nav/moon.jpg", "station": "res://assets/nav/station.jpg",
	"gate": "res://assets/nav/gate.jpg", "warp_gate": "res://assets/nav/warp_gate.jpg", "belt": "res://assets/nav/asteroids.jpg", "nebula": "res://assets/nav/nebula.jpg",
	"star": "res://assets/nav/star.jpg", "enemy": "res://assets/nav/ship_hostile.jpg", "traffic": "res://assets/nav/ship_trader.jpg",
	"ship": "res://assets/nav/ship_friendly.jpg"}
const NAV_STATION_SERVICES := ["Equipment", "Ship Dealer", "Repair / Resupply", "Navigation"]   # a dockable station with no "services" list
const RADAR_HIT_RADIUS := 22.0          # a tap this close to a radar blip picks it
const RADAR_HEADING_ANCHOR := 0.42      # heading-up radar: your arrow sits this far below the centre (x radius)

# ---------------------------------------------------------------- Job Q (v1.4n): comms split, big racks, restock, burst thrust
# comms console: contacts on the right edge, message log on the left edge, the middle of the screen stays clear
const COMMS_PANEL_W := [200.0, 270.0]   # min / max width of each side panel
const COMMS_PANEL_FRAC := 0.21          # of the screen width
const COMMS_ROW_H := 46.0               # one contact row
const COMMS_IDLE_CLOSE := 20.0          # seconds untouched before the console tucks itself away
# every ship carries the same racks
const MISSILE_LOAD := 100
const HEAVY_LOAD := 50
const MINE_LOAD := 20      # v1.9u (owner): at least 20 mines on every ship (was 3-10)
# flight: stick forward builds up to FORWARD_MULT x ship speed (Cadet: 100 m/s); THRUST is an instant burst at
# BURST_MULT x ship speed (Cadet: 120 m/s) in the stick's direction, straight UP with the stick centred
const FORWARD_MULT := 100.0 / 46.0
const FORWARD_RATE := 0.9               # how quickly stick-forward speed builds (lower = more gradual)
const BURST_MULT := 120.0 / 46.0
const BURST_RATE := 9.0                 # how hard a held burst holds its line
# v1.8r (owner): GROUND mode, down on a planet, for the mech and the ship alike. Gravity is on: you come down and stand
# on the ground (no damage: the ship lands as if on wheels). Stick = walk / roll that way, centred = stop. THRUST on the
# ground with the stick centred = a jump; with the stick pushed = a burst that way. In the air THRUST does nothing: you fall.
const GROUND_GRAVITY := 32.0            # m/s2
const GROUND_FALL_MAX := 90.0           # m/s: the fastest it comes down
const GROUND_WALK := 0.5                # share of the ship's speed on the ground
const GROUND_GRIP := 6.0                # how fast it takes the stick's speed on the ground (centred = stops this fast)
const GROUND_AIR_STEER := 1.5           # ...and in the air (a little steering while you fall)
const GROUND_STICK := 6.0                # m: a drop smaller than this underfoot and it stays on the ground (slopes)
const GROUND_JUMP := 40.0               # m/s up
const GROUND_DASH_MULT := 3.2           # a burst: x the ground pace
const GROUND_DASH_TIME := 0.45          # s
const GROUND_THRUST_CD := 0.6           # s between jumps / bursts
const GROUND_THRUST_ENERGY := 18.0      # energy a jump or burst takes
const MECH_BURST_MULT := 3.2            # mech dash (x its walking pace), also used straight up

# ---------------------------------------------------------------- ships
# model: key understood by ShipFactory. "cadet_glb" etc. load real GLBs when present under assets/ships/.
const SHIPS := {
	"cadet": {"name": "Cadet", "class": "Starter fighter", "price": 0, "hull": 100, "shield": 60, "speed": 46.0,
		"turn": 1.7, "guns": 2, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "cadet", "desc": "Unity-issue trainer. Light, nimble, forgiving. Twin cannons on top."},
	"ranger": {"name": "Ranger", "class": "Patrol fighter", "price": 1500, "hull": 160, "shield": 95, "speed": 50.0,
		"turn": 1.55, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "ranger", "desc": "Faster frame, thicker plating. A long cannon on top and one on each wing."},
	"hauler": {"name": "Hauler", "class": "Armed cargo ship", "price": 2500, "hull": 320, "shield": 110, "speed": 38.0,
		"turn": 1.0, "guns": 2, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD + 10, "model": "hauler", "desc": "A cargo ship you can own. The toughest hull on sale, a big rack, and slow."},
	"raven": {"name": "F-42 Raven", "class": "Attack gunship", "price": 14000, "hull": 600, "shield": 330, "speed": 47.0,   # v13.661 (owner's Tripo ship; belongs to no faction). First-pass numbers
		"turn": 1.2, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "raven", "desc": "Belongs to no faction. Two gatling guns by the nose and two big turbine engines on top. The toughest gunship you can buy."},
	"lancer": {"name": "Lancer", "class": "Heavy fighter", "price": 4000, "hull": 240, "shield": 140, "speed": 42.0,
		"turn": 1.25, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD + 6, "model": "lancer", "desc": "Four cannons: two on the wings, two beside the nose. Heavy shield. Slow to turn."},
	"elyza": {"name": "Elyza Fighter", "class": "Folding-wing fighter", "price": 3500, "hull": 190, "shield": 130, "speed": 50.0,   # v1.5p
		"turn": 1.5, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "elyza_fighter", "desc": "Elyza design. Flies with its armoured arms out; they swing in when it warps."},
	"elyza_starfighter": {"name": "Elyza Starfighter", "class": "Elyza faction fighter", "price": 3400, "hull": 180, "shield": 130, "speed": 52.0,   # v11.32
		"turn": 1.55, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "elyza_starfighter", "faction": "Elyza", "desc": "Elyza faction fighter, from the Elyza fleet sheet. Small and quick."},
	"elyza_fighter_l2": {"name": "Elyza Fighter Mk II", "class": "Elyza Level 2 fighter", "price": 7000, "hull": 360, "shield": 260, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "elyza_fighter_l2", "faction": "Elyza", "desc": "Elyza Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"elyza_fighter_l3": {"name": "Elyza Fighter Mk III", "class": "Elyza Level 3 fighter", "price": 12000, "hull": 540, "shield": 390, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "elyza_fighter_l3", "faction": "Elyza", "desc": "Elyza Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"unity_starfighter": {"name": "Unity Starfighter", "class": "Unity faction fighter", "price": 3000, "hull": 190, "shield": 120, "speed": 50.0,   # v11.32
		"turn": 1.5, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "unity_starfighter", "faction": "Unity", "desc": "Unity faction fighter, from the Unity fleet sheet. Small and quick."},
	"unity_fighter_l2": {"name": "Unity Fighter Mk II", "class": "Unity Level 2 fighter", "price": 7000, "hull": 380, "shield": 240, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "unity_fighter_l2", "faction": "Unity", "desc": "Unity Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"unity_fighter_l3": {"name": "Unity Fighter Mk III", "class": "Unity Level 3 fighter", "price": 12000, "hull": 570, "shield": 360, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "unity_fighter_l3", "faction": "Unity", "desc": "Unity Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"solarion_starfighter": {"name": "Solarion Starfighter", "class": "Solarion faction fighter", "price": 3600, "hull": 170, "shield": 140, "speed": 53.0,   # v11.32
		"turn": 1.6, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "solarion_starfighter", "faction": "Solarion", "desc": "Solarion faction fighter, from the Solarion fleet sheet. Small and quick."},
	"solarion_fighter_l2": {"name": "Solarion Fighter Mk II", "class": "Solarion Level 2 fighter", "price": 7000, "hull": 340, "shield": 280, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "solarion_fighter_l2", "faction": "Solarion", "desc": "Solarion Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"solarion_fighter_l3": {"name": "Solarion Fighter Mk III", "class": "Solarion Level 3 fighter", "price": 12000, "hull": 510, "shield": 420, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "solarion_fighter_l3", "faction": "Solarion", "desc": "Solarion Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"imperium_starfighter": {"name": "Imperium Starfighter", "class": "Imperium faction fighter", "price": 3800, "hull": 220, "shield": 120, "speed": 47.0,   # v11.32
		"turn": 1.4, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "imperium_starfighter", "faction": "Imperium", "desc": "Imperium faction fighter, from the Imperium fleet sheet. Small and quick."},
	"imperium_fighter_l2": {"name": "Imperium Fighter Mk II", "class": "Imperium Level 2 fighter", "price": 7000, "hull": 440, "shield": 240, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "imperium_fighter_l2", "faction": "Imperium", "desc": "Imperium Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"imperium_fighter_l3": {"name": "Imperium Fighter Mk III", "class": "Imperium Level 3 fighter", "price": 12000, "hull": 660, "shield": 360, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "imperium_fighter_l3", "faction": "Imperium", "desc": "Imperium Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"covenant_starfighter": {"name": "Covenant Starfighter", "class": "Covenant faction fighter", "price": 3500, "hull": 175, "shield": 145, "speed": 51.0,   # v11.32
		"turn": 1.55, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "covenant_starfighter", "faction": "Covenant", "desc": "Covenant faction fighter, from the Covenant fleet sheet. Small and quick."},
	"covenant_fighter_l2": {"name": "Covenant Fighter Mk II", "class": "Covenant Level 2 fighter", "price": 7000, "hull": 350, "shield": 290, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "covenant_fighter_l2", "faction": "Covenant", "desc": "Covenant Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"covenant_fighter_l3": {"name": "Covenant Fighter Mk III", "class": "Covenant Level 3 fighter", "price": 12000, "hull": 525, "shield": 435, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "covenant_fighter_l3", "faction": "Covenant", "desc": "Covenant Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"orion_starfighter": {"name": "Orion Starfighter", "class": "Orion faction fighter", "price": 3300, "hull": 185, "shield": 125, "speed": 50.0,   # v11.32
		"turn": 1.5, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "orion_starfighter", "faction": "Orion", "desc": "Orion faction fighter, from the Orion fleet sheet. Small and quick."},
	"orion_fighter_l2": {"name": "Orion Fighter Mk II", "class": "Orion Level 2 fighter", "price": 7000, "hull": 370, "shield": 250, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "orion_fighter_l2", "faction": "Orion", "desc": "Orion Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"orion_fighter_l3": {"name": "Orion Fighter Mk III", "class": "Orion Level 3 fighter", "price": 12000, "hull": 555, "shield": 375, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "orion_fighter_l3", "faction": "Orion", "desc": "Orion Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"savagers_starfighter": {"name": "Savagers Starfighter", "class": "Savagers faction fighter", "price": 2800, "hull": 210, "shield": 90, "speed": 49.0,   # v11.32
		"turn": 1.45, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "savagers_starfighter", "faction": "Savagers", "desc": "Savagers faction fighter, from the Savagers fleet sheet. Small and quick."},
	"savagers_fighter_l2": {"name": "Savagers Fighter Mk II", "class": "Savagers Level 2 fighter", "price": 7000, "hull": 420, "shield": 180, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "savagers_fighter_l2", "faction": "Savagers", "desc": "Savagers Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"savagers_fighter_l3": {"name": "Savagers Fighter Mk III", "class": "Savagers Level 3 fighter", "price": 12000, "hull": 630, "shield": 270, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "savagers_fighter_l3", "faction": "Savagers", "desc": "Savagers Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
	"liberator_starfighter": {"name": "Liberator Starfighter", "class": "Liberator faction fighter", "price": 3200, "hull": 195, "shield": 115, "speed": 51.0,   # v11.32
		"turn": 1.5, "guns": 3, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "liberator_starfighter", "faction": "Liberator", "desc": "Liberator faction fighter, from the Liberator fleet sheet. Small and quick."},
	"liberator_fighter_l2": {"name": "Liberator Fighter Mk II", "class": "Liberator Level 2 fighter", "price": 7000, "hull": 390, "shield": 230, "speed": 52.0,   # v11.68
		"turn": 1.45, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD, "mines": MINE_LOAD, "model": "liberator_fighter_l2", "faction": "Liberator", "desc": "Liberator Level 2 fighter, from the owner's fighter sheet. Tougher and better armed."},
	"liberator_fighter_l3": {"name": "Liberator Fighter Mk III", "class": "Liberator Level 3 fighter", "price": 12000, "hull": 585, "shield": 345, "speed": 49.0,   # v11.68
		"turn": 1.3, "guns": 4, "missiles": MISSILE_LOAD, "heavy": HEAVY_LOAD + 2, "mines": MINE_LOAD + 6, "model": "liberator_fighter_l3", "faction": "Liberator", "desc": "Liberator Level 3 heavy fighter, from the owner's fighter sheet. The biggest of the line."},
}
# v1.3c: all three are the owner's models with weapons mounted (tools/shipkit/make_fleet3.py). Guns = cannons you can see.
const RAVEN_LEN := 17.0         # v13.661: m, gun tips to tail
const SHIP_NOZZLES := {"raven": [3.46, 0.78, 4.5, 1.25]}   # v13.661: a ship with two big engines: where they are (m from its middle: side, up, back) and how wide
const TANK_WALKER_LEN := 34.0   # v13.662: m, muzzle to stern (the body about 22: a mech stands about 14)
const TANK_BARREL_Y := 0.66   # v13.662: how far up its turret the barrel sits
const TANK_WALKERS := [0, 1]    # v13.662: tank walkers with a ground mission's mechs: [each point, the last point]
const TANK_WALKER_SIDES := ["Unity", "Imperium", "Orion", "Liberator", "Savagers", "Covenant", "Elyza", "Solarion"]   # (the alien enemies bring creatures and machines of their own)
const FLEET_FIGHTERS_FOR_SALE := ["elyza_starfighter", "unity_starfighter", "solarion_starfighter", "imperium_starfighter", "covenant_starfighter", "orion_starfighter", "savagers_starfighter", "liberator_starfighter"]   # v11.32
const FLEET_FIGHTERS_L2L3 := ["elyza_fighter_l2", "elyza_fighter_l3", "unity_fighter_l2", "unity_fighter_l3", "solarion_fighter_l2", "solarion_fighter_l3", "imperium_fighter_l2", "imperium_fighter_l3", "covenant_fighter_l2", "covenant_fighter_l3", "orion_fighter_l2", "orion_fighter_l3", "savagers_fighter_l2", "savagers_fighter_l3", "liberator_fighter_l2", "liberator_fighter_l3"]   # v11.68 (owner's fighter sheet: Level 1 is not made yet)
const SHIP_ORDER := ["cadet", "ranger", "hauler", "elyza", "lancer", "raven", "elyza_starfighter", "unity_starfighter", "solarion_starfighter", "imperium_starfighter", "covenant_starfighter", "orion_starfighter", "savagers_starfighter", "liberator_starfighter", "elyza_fighter_l2", "elyza_fighter_l3", "unity_fighter_l2", "unity_fighter_l3", "solarion_fighter_l2", "solarion_fighter_l3", "imperium_fighter_l2", "imperium_fighter_l3", "covenant_fighter_l2", "covenant_fighter_l3", "orion_fighter_l2", "orion_fighter_l3", "savagers_fighter_l2", "savagers_fighter_l3", "liberator_fighter_l2", "liberator_fighter_l3"]   # (v11.32: + FLEET_FIGHTERS_FOR_SALE)   # v11.8 (owner): the two freighters are gone (bad designs; the new heavy freighter replaces them)
# v9.8 (owner): the remodelled Cadet's Harrier-style side engines (Nacelle_L / Nacelle_R in the model)
const NACELLE_MIN_SPEED := 4.0     # m/s: below this the engines rest pointing back
const NACELLE_TURN_DEG_S := 220.0  # how fast they swing (degrees per second)

# ---------------------------------------------------------------- weapons (per gun)
const WEAPONS := {
	"pulse1": {"name": "Pulse Laser Mk I", "short": "Pulse I", "model": "wpn_shell_smg", "price": 0, "damage": 8.0, "rate": 4.0, "speed": 420.0, "range": 520.0, "color": Color(0.45, 0.9, 1.0)},
	"pulse2": {"name": "Pulse Laser Mk II", "short": "Pulse II", "model": "wpn_gunnar_rifle", "price": 600, "damage": 12.0, "rate": 4.5, "speed": 440.0, "range": 540.0, "color": Color(0.5, 1.0, 0.8)},
	"ion": {"name": "Ion Repeater", "short": "Ion", "model": "wpn_teal_gatling", "price": 1200, "damage": 9.0, "rate": 7.5, "speed": 470.0, "range": 480.0, "color": Color(0.7, 0.6, 1.0)},
	"plasma": {"name": "Plasma Driver", "short": "Plasma", "model": "wpn_blue_quad_cannon", "price": 2600, "damage": 26.0, "rate": 2.4, "speed": 340.0, "range": 560.0, "sound": "weapon_plasma", "color": Color(1.0, 0.6, 0.25)},
	"warden": {"name": "Warden Gun", "short": "Warden", "model": "wpn_warden_gun", "price": 3800, "damage": 18.0, "rate": 3.6, "speed": 460.0, "range": 560.0, "color": Color(1.0, 0.85, 0.45)},
	"bone_rifle": {"name": "Crystal-Bone Rifle", "short": "Bone Rifle", "model": "wpn_crystal_bone_rifle", "price": 5200, "damage": 40.0, "rate": 1.6, "speed": 620.0, "range": 780.0, "sound": "rifle_heavy", "color": Color(0.85, 0.95, 1.0)},
	"arm_cannon": {"name": "Mech-Arm Cannon", "short": "Arm Cannon", "model": "wpn_mech_arm_cannon", "price": 7000, "damage": 34.0, "rate": 2.2, "speed": 400.0, "range": 600.0, "sound": "heavy_cannon", "color": Color(0.6, 1.0, 0.4)},
	# v1.9h: the owner's rail guns and heavy mounts (hl_wepmount, hl_hevwepm). "heavy" = shoulder mounts only. PROVISIONAL stats.
	"rail_carbine": {"name": "Rail Carbine", "short": "Rail Carb", "model": "wpn_rail_carbine", "price": 2000, "damage": 16.0, "rate": 3.0, "speed": 700.0, "range": 650.0, "sound": "hl2_rifle_semi", "color": Color(0.6, 0.85, 1.0)},
	"twin_cannon": {"name": "Twin Cannon", "short": "Twin Cannon", "model": "wpn_twin_cannon", "price": 3200, "damage": 14.0, "rate": 5.0, "speed": 420.0, "range": 520.0, "sound": "heavy_cannon", "color": Color(1.0, 0.75, 0.4)},
	"rail_rifle": {"name": "Rail Rifle", "short": "Rail Rifle", "model": "wpn_rail_rifle", "price": 4400, "damage": 30.0, "rate": 1.8, "speed": 760.0, "range": 760.0, "sound": "weapon_kinetic", "color": Color(0.55, 0.8, 1.0)},
	"charge_cannon": {"name": "Charge Cannon", "short": "Charge Cnn", "model": "wpn_charge_cannon", "price": 4800, "damage": 38.0, "rate": 1.6, "speed": 380.0, "range": 580.0, "sound": "heavy_cannon", "color": Color(1.0, 0.5, 0.3)},
	"rail_lance": {"name": "Rail Lance", "short": "Rail Lance", "model": "wpn_rail_lance", "price": 6200, "damage": 52.0, "rate": 1.1, "speed": 820.0, "range": 840.0, "sound": "railgun", "color": Color(0.7, 0.9, 1.0)},
	"hv_cannon": {"name": "Heavy Cannon Turret", "short": "Hvy Cannon", "model": "wpn_hv_cannon_turret", "price": 9000, "damage": 60.0, "rate": 1.4, "speed": 420.0, "range": 640.0, "sound": "heavy_cannon", "color": Color(1.0, 0.55, 0.2), "heavy": true, "share": 0.2},
	# v1.9u (owner): the NEXUS PRISM blasters. Five colours, each splits its damage between shield and hull its own way
	# ("shield" = the share that hits the shield; the rest goes straight to the hull, past any shield). Shield damage is
	# lost once the shield is down, so pick the colour for the job. Levels Mk I-V raise damage (BLASTER_LEVEL_DMG each).
	"nx_blue": {"name": "Nexus Blue Shieldbreaker", "short": "NX Blue", "model": "wpn_shell_smg", "price": 700, "damage": 16.0, "rate": 4.0, "speed": 460.0, "range": 560.0, "color": Color(0.3, 0.6, 1.0), "shield": 1.0, "sound": "blaster_blue", "family": "nexus",
		"desc": "Shield only: 100% shield, no hull damage."},
	"nx_green": {"name": "Nexus Green Arc Splitter", "short": "NX Green", "model": "wpn_gunnar_rifle", "price": 800, "damage": 14.0, "rate": 4.2, "speed": 460.0, "range": 560.0, "color": Color(0.3, 1.0, 0.45), "shield": 0.75, "sound": "blaster_green", "family": "nexus",
		"desc": "75% shield, 25% hull."},
	"nx_yellow": {"name": "Nexus Yellow Balancer", "short": "NX Yellow", "model": "wpn_warden_gun", "price": 900, "damage": 13.0, "rate": 4.2, "speed": 460.0, "range": 560.0, "color": Color(1.0, 0.88, 0.25), "shield": 0.5, "sound": "blaster_yellow", "family": "nexus",
		"desc": "50% shield, 50% hull."},
	"nx_red": {"name": "Nexus Red Ripper", "short": "NX Red", "model": "wpn_twin_cannon", "price": 1000, "damage": 14.0, "rate": 4.0, "speed": 460.0, "range": 560.0, "color": Color(1.0, 0.25, 0.2), "shield": 0.25, "sound": "blaster_red", "family": "nexus",
		"desc": "25% shield, 75% hull."},
	"nx_purple": {"name": "Nexus Purple Phase Piercer", "short": "NX Purple", "model": "wpn_rail_carbine", "price": 1400, "damage": 12.0, "rate": 3.6, "speed": 480.0, "range": 580.0, "color": Color(0.75, 0.3, 1.0), "shield": 0.0, "sound": "blaster_purple", "family": "nexus",
		"desc": "Hull only: passes through shields, 100% hull."},
	"hv_rail": {"name": "Heavy Rail Launcher", "short": "Hvy Rail", "model": "wpn_hv_rail_launcher", "price": 11000, "damage": 90.0, "rate": 0.8, "speed": 900.0, "range": 900.0, "sound": "railgun", "color": Color(0.6, 0.9, 1.0), "heavy": true, "share": 0.22},
}
# v1.9g: three more guns from the owner's models (stats PROVISIONAL: CombatEcon will put every gun in its tier table)
# v1.9w (owner's three-level slot sheet): every ship is a LEVEL. Level 1 Core Interceptor: 4 core slots (front gun,
# light missile bay, super missile bay, mine bay), 1 wing slot a side, 2 ability modules. Level 2 Strike Fighter: a
# second front gun (5 core), 2 wing slots a side, 4 modules. Level 3 Capital Variant: a third (belly) gun (6 core),
# 3 wing slots a side, 6 modules. Wing slot ids: 0/1 left inner/tip, 2/3 right inner/tip, 4/5 left/right middle.
# Core ids: -1 front gun, -5 second front gun, -6 belly gun, -2 light bay, -3 super bay, -4 mine bay.
const SHIP_LEVEL := {"raven": 3, "cadet": 1, "hauler": 1, "ranger": 2, "elyza": 2, "lancer": 2, "elyza_fighter_l2": 2, "elyza_fighter_l3": 3, "unity_fighter_l2": 2, "unity_fighter_l3": 3, "solarion_fighter_l2": 2, "solarion_fighter_l3": 3, "imperium_fighter_l2": 2, "imperium_fighter_l3": 3, "covenant_fighter_l2": 2, "covenant_fighter_l3": 3, "orion_fighter_l2": 2, "orion_fighter_l3": 3, "savagers_fighter_l2": 2, "savagers_fighter_l3": 3, "liberator_fighter_l2": 2, "liberator_fighter_l3": 3}   # (level 3: the new heavy freighter, when it comes in)
const LEVELS := {
	1: {"name": "Core Interceptor", "art": "res://assets/ui/ship_lv1.png", "icon": "res://assets/ui/ship_lv1.png", "mech_name": "Scout Frame", "mech_art": "res://assets/ui/mech_cut1.png", "mech_icon": "res://assets/ui/mech_lv1.png", "mech_uv": {-1: Vector2(0.503, 0.308), -2: Vector2(0.410, 0.395), -3: Vector2(0.598, 0.395), -4: Vector2(0.503, 0.479), 0: Vector2(0.134, 0.466), 2: Vector2(0.874, 0.466)}, "guns": [-1], "wings": [0, 2], "modules": 2,
		"uv": {-1: Vector2(0.488, 0.362), -2: Vector2(0.371, 0.521), -3: Vector2(0.605, 0.521), -4: Vector2(0.488, 0.67), 0: Vector2(0.163, 0.815), 2: Vector2(0.81, 0.815)}},
	2: {"name": "Strike Fighter", "art": "res://assets/ui/ship_lv2.png", "icon": "res://assets/ui/ship_lv2.png", "mech_name": "Assault Frame", "mech_art": "res://assets/ui/mech_cut2.png", "mech_icon": "res://assets/ui/mech_lv2.png", "mech_uv": {-1: Vector2(0.448, 0.163), -5: Vector2(0.552, 0.163), -2: Vector2(0.390, 0.311), -3: Vector2(0.606, 0.311), -4: Vector2(0.500, 0.423), 0: Vector2(0.169, 0.486), 1: Vector2(0.126, 0.574), 2: Vector2(0.823, 0.486), 3: Vector2(0.866, 0.574)}, "guns": [-1, -5], "wings": [0, 1, 2, 3], "modules": 4,
		"uv": {-1: Vector2(0.435, 0.263), -5: Vector2(0.563, 0.263), -2: Vector2(0.381, 0.509), -3: Vector2(0.616, 0.509), -4: Vector2(0.5, 0.741),
			0: Vector2(0.284, 0.728), 1: Vector2(0.137, 0.824), 2: Vector2(0.719, 0.728), 3: Vector2(0.86, 0.824)}},
	3: {"name": "Capital Variant", "art": "res://assets/ui/ship_lv3.png", "icon": "res://assets/ui/ship_lv3.png", "mech_name": "Heavy Frame", "mech_art": "res://assets/ui/mech_cut3.png", "mech_icon": "res://assets/ui/mech_lv3.png", "mech_uv": {-1: Vector2(0.442, 0.118), -5: Vector2(0.563, 0.118), -2: Vector2(0.358, 0.282), -3: Vector2(0.642, 0.282), -4: Vector2(0.442, 0.477), -6: Vector2(0.563, 0.477), 0: Vector2(0.196, 0.430), 4: Vector2(0.171, 0.511), 1: Vector2(0.148, 0.583), 2: Vector2(0.804, 0.430), 5: Vector2(0.829, 0.511), 3: Vector2(0.857, 0.583)}, "guns": [-1, -5, -6], "wings": [0, 1, 2, 3, 4, 5], "modules": 6,
		"uv": {-1: Vector2(0.49, 0.235), -5: Vector2(0.596, 0.235), -2: Vector2(0.442, 0.546), -3: Vector2(0.65, 0.546), -4: Vector2(0.49, 0.818), -6: Vector2(0.596, 0.818),
			0: Vector2(0.312, 0.715), 4: Vector2(0.246, 0.805), 1: Vector2(0.154, 0.877), 2: Vector2(0.78, 0.715), 5: Vector2(0.848, 0.805), 3: Vector2(0.936, 0.877)}},
}
# v2.7 (owner: no more top view): every hangar is a front view with a round pad; the ship and the mech stand on it and
# turn. Each faction has its own bay; others use the two spares. The number is where the pad's centre sits (share of
# the picture's height from the top).
const BAYS := {"unity": 0.75, "orion": 0.71, "solarion": 0.72, "liberator": 0.69, "imperium": 0.63, "elyza": 0.65,
	"blue": 0.86, "scarlet": 0.92,
	# v3.0 (owner): more station hangars (space outside)
	"arctides": 0.7, "phenom": 0.71, "gadversee": 0.72, "solrath": 0.73, "cybermorph": 0.73, "kaijurai": 0.7,
	# v2.8 (owner): planet hangars (doors open on the world), used when you dock on a planet
	"p_imperium": 0.65, "p_unity": 0.765, "p_orion": 0.71, "p_liberator": 0.69, "p_savagers": 0.69, "p_covenant": 0.72, "p_elyza": 0.66, "p_solarion": 0.73, "p_kaijurai": 0.76, "p_phenom": 0.76, "p_cybermorph": 0.76, "p_arctides": 0.76, "p_solrath": 0.76}
const BAY_SPARES := ["blue", "scarlet"]
const SHIP_ON_PAD := 0.8      # the ship's width as a share of the bay picture's height
const SHIP_BAY_VIEW := Vector3(0.0, 0.22, -1.0)   # v4.5 (owner): the ship on the pad seen front-on (nose to you), a little from above
const MECH_ON_PAD := 0.62     # the mech's height as a share of the bay picture's height
const BAY_SPIN := 0.0          # v3.5 (owner): it stands still; press and drag to turn it (was a slow spin)
const BAY_SPIN_WAIT := 4.0     # s it waits after you drag it or pick a slot
const BAY_TAGS_FACING := 0.93  # the slot name tags show while it faces you (cos of its turn)
const MOUNT_MID_AT := 0.62   # v1.9w: the middle wing slot (level 3) sits this far out along the wing, on top
# v13.516 (owner, Dec 15 2026, Bible "ABILITIES AND UNLOCKS"): the abilities screen (START menu, Metroid status-screen
# style). You start with warp, flight and the basic gun; the rest is normal gear or comes from a faction. Once you have
# one you keep it. "from" = where you get it. ABILITY_TEST_ALL: the owner's test mode keeps every ability on.
const ABILITY_TEST_ALL := true
const ABILITY_GROUPS := ["MOVEMENT", "WEAPONS", "DEFENSE", "SPECIAL"]
const ABILITY_ORDER := ["warp", "flight", "boost", "engine_kill", "run", "flash", "star_jump",
	"gun", "missiles", "super_missiles", "mines", "tractor", "cutter", "sword", "super_beam", "nukes",
	"shield", "shield_repair", "hull_repair", "power_shield", "heat_shield", "cold_shield", "cloak", "transform"]
const ABILITIES := {
	"warp": {"name": "Warp", "group": "MOVEMENT", "from": "You start with it", "start": true},
	"flight": {"name": "Flight", "group": "MOVEMENT", "from": "You start with it", "start": true},
	"boost": {"name": "Boost", "group": "MOVEMENT", "from": "Normal gear"},
	"engine_kill": {"name": "Engine Kill", "group": "MOVEMENT", "from": "Normal gear"},
	"run": {"name": "Run", "group": "MOVEMENT", "from": "Orion"},
	"flash": {"name": "Flash Skip", "group": "MOVEMENT", "from": "Phenom: beat the Phenom story arc"},
	"star_jump": {"name": "Star Jump", "group": "MOVEMENT", "from": "Elyza: needs the Heat Shield and star crystals"},
	"gun": {"name": "Basic Gun", "group": "WEAPONS", "from": "You start with it", "start": true},
	"missiles": {"name": "Missiles", "group": "WEAPONS", "from": "Normal gear"},
	"super_missiles": {"name": "Super Missiles", "group": "WEAPONS", "from": "Normal gear (with racks)"},
	"mines": {"name": "Mines", "group": "WEAPONS", "from": "Normal gear"},
	"tractor": {"name": "Tractor Beam", "group": "WEAPONS", "from": "Normal gear"},
	"cutter": {"name": "Cutter", "group": "WEAPONS", "from": "Savagers"},
	"sword": {"name": "Boomerang Sword", "group": "WEAPONS", "from": "Liberator"},
	"super_beam": {"name": "Super Beam", "group": "WEAPONS", "from": "Unity: a special artifact"},
	"nukes": {"name": "Nukes", "group": "WEAPONS", "from": "Imperium only: after the arc, high Imperium level, rank 10"},
	"shield": {"name": "Shield", "group": "DEFENSE", "from": "Normal gear"},
	"shield_repair": {"name": "Shield Repair", "group": "DEFENSE", "from": "Normal gear"},
	"hull_repair": {"name": "Hull Repair", "group": "DEFENSE", "from": "Normal gear"},
	"power_shield": {"name": "Power Shield", "group": "DEFENSE", "from": "Solarion"},
	"heat_shield": {"name": "Heat Shield", "group": "DEFENSE", "from": "Solarion (always on)", "passive": true},
	"cold_shield": {"name": "Cold Shield", "group": "DEFENSE", "from": "The frozen star system (faction to pick)", "passive": true},
	"cloak": {"name": "Cloak", "group": "SPECIAL", "from": "Covenant: an ancient relic, rank 7"},
	"transform": {"name": "Mech Transform", "group": "SPECIAL", "from": "Cybermorph: buy a mech or win one"},
}

# v1.9w: ABILITY MODULES (names from the owner's sheet; effects PROVISIONAL). One of each kind at a time.
const MODULE_ORDER := ["power_cell", "shield_generator", "sensor_array", "control_unit", "processor_unit", "maintenance_port", "heat_shield"]
const MODULES := {
	"power_cell": {"name": "Power Cell", "price": 800, "icon": "res://assets/ui/mod_power_cell.png", "energy_regen": 0.3, "desc": "Energy recharges 30% faster."},
	"shield_generator": {"name": "Shield Generator", "price": 1000, "icon": "res://assets/ui/mod_shield_generator.png", "shield": 0.2, "desc": "Shields 20% stronger."},
	"sensor_array": {"name": "Sensor Array", "price": 900, "icon": "res://assets/ui/mod_sensor_array.png", "radar": 0.3, "desc": "Radar reaches 30% farther."},
	"control_unit": {"name": "Control Unit", "price": 1100, "icon": "res://assets/ui/mod_control_unit.png", "turn": 0.15, "desc": "The ship turns 15% faster."},
	"processor_unit": {"name": "Processor Unit", "price": 1200, "icon": "res://assets/ui/mod_processor_unit.png", "lock": 0.25, "desc": "Missiles lock 25% faster."},
	"heat_shield": {"name": "Heat Shield", "price": 6000, "icon": "res://assets/ui/mod_shield_generator.png", "desc": "Special armour: the heat inside a star can't hurt you."},   # v1.9z (owner)
	"maintenance_port": {"name": "Maintenance Port", "price": 1400, "icon": "res://assets/ui/mod_maintenance_port.png", "repair": 0.01, "desc": "Repairs 1% of the hull a second when you are not under fire."},
}
# v2.2 (owner): the shop's weapon pictures, cut from his hangar concept (and his blaster, one per Nexus colour)
const WEAPON_ICON := {"pulse1": "laser_cannon", "pulse2": "beam_laser", "ion": "triple_beam_laser", "plasma": "heavy_cannon",
	"warden": "light_cannon", "bone_rifle": "sniper_railgun", "arm_cannon": "light_cannon", "rail_carbine": "railgun",
	"twin_cannon": "twin_cannon", "rail_rifle": "sniper_railgun", "charge_cannon": "heavy_cannon", "rail_lance": "railgun",
	"hv_cannon": "heavy_cannon", "hv_rail": "dual_railgun", "nx_blue": "nx_blue", "nx_green": "nx_green", "nx_yellow": "nx_yellow",
	"nx_red": "nx_red", "nx_purple": "nx_purple", "missile_pod": "missile_pod", "rocket_rack": "homing_missile_rack",
	"hv_missile_box": "quad_missile_pod", "hv_rocket_arm": "homing_missile_rack", "hv_quad": "quad_missile_pod",
	"light_missile": "missile_pod", "heavy_missile": "homing_missile_rack"}
# v2.2 (owner: "that's a mech rifle"): the mech carries its own weapons, from his mech weapon pictures (his Nexus colours
# included); the ship's Nexus blasters are his concept laser cannon in each colour
const MECH_WEAPON_ICON := {"nx_blue": "coil_blue", "nx_green": "twin_green", "nx_yellow": "rifle_yellow", "nx_red": "blaster_red",
	"nx_purple": "sniper_purple", "pulse1": "cannon_blue", "pulse2": "triple_laser", "ion": "minigun", "plasma": "dish_cannon",
	"warden": "cannon_blue", "bone_rifle": "sniper_rail", "arm_cannon": "dish_cannon", "rail_carbine": "dual_rail",
	"twin_cannon": "dual_rail", "rail_rifle": "sniper_rail", "charge_cannon": "dish_cannon", "rail_lance": "sniper_rail",
	"hv_cannon": "dish_cannon", "hv_rail": "dual_rail", "missile_pod": "missile_rack", "rocket_rack": "missile_rack",
	"hv_missile_box": "quad_missile", "hv_rocket_arm": "missile_rack", "hv_quad": "quad_missile",
	"light_missile": "missile_rack", "heavy_missile": "quad_missile"}
static func weapon_icon(id: String, mech := false) -> String:
	if mech and MECH_WEAPON_ICON.has(id): return "res://assets/ui/mech_weapons/%s.png" % MECH_WEAPON_ICON[id]
	return "res://assets/ui/weapons/%s.png" % WEAPON_ICON[id] if WEAPON_ICON.has(id) else ""
const NEXUS_BLASTERS := ["nx_blue", "nx_green", "nx_yellow", "nx_red", "nx_purple"]   # v1.9u
const BLASTER_LEVELS := 5          # v1.9u: Mk I-V
const BLASTER_LEVEL_DMG := 0.25    # +25% damage per level above Mk I
const BLASTER_UPGRADE_K := 1.0     # upgrading to the next level costs the gun's price x its current level
const WEAPON_ORDER := ["pulse1", "nx_blue", "nx_green", "nx_yellow", "nx_red", "nx_purple", "pulse2", "ion", "rail_carbine", "plasma", "twin_cannon", "warden", "rail_rifle", "charge_cannon", "bone_rifle", "rail_lance", "arm_cannon", "hv_cannon", "hv_rail"]
const WING_GUN_LEN := 2.6        # v1.9g: m, the length the gun models are built at ...
const WING_GUN_SHARE := 0.3      # ... then sized on the wing to this share of the ship's length ...
const WING_POD_SHARE := 0.12     # ... and a missile pod to this
const MECH_GUN_SHARE := 0.3      # v13.297: a gun on the showroom mech is this share of the mech's height ...
const MECH_POD_SHARE := 0.14     # ... a missile pod this
const MECH_TOP_LIFT := 0.06     # v13.301: a front gun sits this share of the mech's height over its shoulder joint ...
const MECH_TOP_OUT := 1.7       # ... at this times the shoulder joint's distance out from the middle (over the shoulder armour)
const MECH_BACK := 0.08         # the third front gun: this share of the height behind the shoulders
const MECH_ARM_OUT := 0.02      # an arm gun: this share of the mech's height out from the arm bone (on its outer armour)
# v1.9e (owner: "equip a weapon on the wing, like a blaster, as well as missiles"): each hardpoint carries a gun or a
# missile pod. A pod on a mount carries more light missiles and adds locks (so a bigger volley). PROVISIONAL numbers.
const MOUNT_SHOULDER_AT := 0.3   # v1.9e (owner): the shoulder mount sits this far out along the wing (share of half the span), on top ...
const MOUNT_TIP_AT := 0.92       # ... the tip mount this far out, underneath ...
const MOUNT_DROP := 0.5          # ... and this far (m) above / below the wing
const MOUNT_PODS := {
	"missile_pod": {"name": "Missile Pod", "short": "Pod", "model": "wpn_missile_pod", "price": 900, "ammo": 6, "locks": 2, "desc": "A wing pod: +6 light missiles carried and +2 locks per volley."},
	# v1.9h: the owner's missile mounts (the rocket rack's loose caps put back on). "heavy" = shoulder mounts only. PROVISIONAL.
	"rocket_rack": {"name": "Rocket Rack", "short": "Rack", "model": "wpn_rocket_rack", "price": 1500, "ammo": 9, "locks": 3},
	"hv_missile_box": {"name": "Heavy Missile Box", "short": "Hvy Box", "model": "wpn_hv_missile_box", "price": 3000, "ammo": 12, "locks": 3, "heavy": true, "share": 0.16},
	"hv_rocket_arm": {"name": "Heavy Rocket Arm", "short": "Hvy Arm", "model": "wpn_hv_rocket_arm", "price": 3600, "ammo": 12, "locks": 4, "heavy": true, "share": 0.17},
	"hv_quad": {"name": "Quad Launcher Turret", "short": "Quad Turret", "model": "wpn_hv_quad_launcher", "price": 5200, "ammo": 16, "locks": 4, "heavy": true, "share": 0.18},
	"hv_missile_turret": {"name": "Missile Turret", "short": "Msl Turret", "model": "wpn_hv_missile_turret", "price": 6000, "ammo": 16, "locks": 5, "heavy": true, "share": 0.18},
}
# v1.9i (owner): mechs are playable AND fought. Every faction has its own mech; a bigger copy is its boss. A mech is
# three parts you swap like a ship's wings: ARMS (both, always a pair), CORE (the upper body) and LEGS (the lower body).
# Buying a frame gives you all three of its parts. Part stats (PROVISIONAL): core "armor" = share of damage it stops
# in mech form, arms "arm" = x gun damage in mech form, legs "speed" = x walking / flying pace in mech form.
# Faction picks are guesses from the colours; the owner decides.
## v12.84 (owner: "every mech has identical base stats, so the look is pure style and builds come from weapons and
## abilities"): every frame's core / arms / legs give the same numbers; a frame is a look. (v12.88: the 25 Tripo
## bodies added in v12.84 are taken out again, owner: "those mechs look dumb ... get rid of it".)
const MECH_BASE := {"armor": 0.15, "arm": 1.0, "speed": 1.0}   # (every MECHS entry below carries these same numbers)
const MECHS := {
	"blackgold": {"name": "Black-Gold Frame", "short": "Black-Gold", "model": "mech_player", "price": 0, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"tannavy": {"name": "Tan-Navy Assault Frame", "short": "Tan-Navy", "model": "mech_tan", "price": 9000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"orange": {"name": "Red-Eye Cannon Frame", "short": "Red-Eye", "model": "mf_orange", "price": 12000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"rifle": {"name": "Gatling Rifle Frame", "short": "Gatling", "model": "mf_rifle", "price": 11000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"minigun_a": {"name": "White Minigun Frame", "short": "White Gun", "model": "mf_minigun_a", "price": 13000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"minigun_b": {"name": "Teal Minigun Frame", "short": "Teal Gun", "model": "mf_minigun_b", "price": 13500, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"teal": {"name": "Teal Guardian Frame", "short": "Guardian", "model": "mf_teal", "price": 14000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"white": {"name": "White Lancer Frame", "short": "Lancer", "model": "mf_white", "price": 15000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"headless": {"name": "Headless Frame", "short": "Headless", "model": "mf_headless", "price": 12500, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"mecblu": {"name": "Blue-White Frame", "short": "Blue-White", "model": "mf_mecblu", "price": 16000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"acmec": {"name": "Missile Wing Frame", "short": "Missile Wg", "model": "mf_acmec", "price": 18000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	"mecbrn": {"name": "Cockpit Brute Frame", "short": "Brute", "model": "mf_mecbrn", "price": 17000, "armor": 0.15, "arm": 1.0, "speed": 1.0},
	# v13.575 (owner: "all those are new mechs that need to go into the game. You can purchase them in different areas of
	# the universe ... you figure it out, you place them where you want"): his 15 Tripo mechs of Dec 22-23 (names are
	# guesses from their looks). "sold_in": the star systems whose mech dealers sell it (none = everywhere).
	"t23_01": {"name": "Ivory Warlord", "short": "Warlord", "model": "mf_t23_01", "price": 32000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["empire_major", "obsidrath"]},
	"t23_02": {"name": "Seraph Wing", "short": "Seraph", "model": "mf_t23_02", "price": 28000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["sanctum_major", "radiant"]},
	"t23_03": {"name": "Valkyrie Lancer", "short": "Valkyrie", "model": "mf_t23_03", "price": 30000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["solara", "aurelion"]},
	"t23_04": {"name": "Gilded Sovereign", "short": "Sovereign", "model": "mf_t23_04", "price": 42000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["aurentum", "crystara"]},
	"t23_05": {"name": "Gold Viper", "short": "Viper", "model": "mf_t23_05", "price": 34000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["plundros", "korrath"]},
	"t23_06": {"name": "White Bastion", "short": "Bastion", "model": "mf_t23_06", "price": 36000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["federis", "solara"]},
	"t23_07": {"name": "Sylph", "short": "Sylph", "model": "mf_t23_07", "price": 26000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["velanthos", "crystara"]},
	"t23_08": {"name": "Jade Brute", "short": "Jade Brute", "model": "mf_t23_08", "price": 33000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["raptian_major", "dreadholm"]},
	"t23_09": {"name": "Panda Trooper", "short": "Panda", "model": "mf_t23_09", "price": 27000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["kellova", "crossma_major"]},
	"t23_10": {"name": "Pearl Templar", "short": "Templar", "model": "mf_t23_10", "price": 38000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["sanctum_major", "valdris"]},
	"t23_11": {"name": "Violet Ringbearer", "short": "Ringbearer", "model": "mf_t23_11", "price": 40000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["void_system", "noctyra"]},
	"t23_12": {"name": "Cobalt Juggernaut", "short": "Juggernaut", "model": "mf_t23_12", "price": 37000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["techanis", "synthari_capital"]},
	"t23_13": {"name": "Steel Ravager", "short": "Ravager", "model": "mf_t23_13", "price": 31000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["kronos", "cybernet"]},
	"t23_14": {"name": "Tiger Hauler", "short": "Tiger", "model": "mf_t23_14", "price": 29000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["exodus_point", "vantara"]},
	"t23_15": {"name": "Steel Ravager Mk II", "short": "Ravager II", "model": "mf_t23_15", "price": 35000, "armor": 0.15, "arm": 1.0, "speed": 1.0, "sold_in": ["genesis", "rimgate"]},
}
const MECH_ORDER := ["blackgold", "tannavy", "rifle", "orange", "headless", "minigun_a", "minigun_b", "teal", "white", "mecblu", "mecbrn", "acmec",
	"t23_01", "t23_02", "t23_03", "t23_04", "t23_05", "t23_06", "t23_07", "t23_08", "t23_09", "t23_10", "t23_11", "t23_12", "t23_13", "t23_14", "t23_15"]
const MECH_PART_NAMES := {"head": "Head", "arms": "Arms", "core": "Core (upper body)", "legs": "Legs (lower body)"}
const FACTION_MECH := {"Savagers": "orange", "Imperium": "rifle", "Unity": "white", "Liberator": "minigun_a", "Elyza": "mecblu",
	"Covenant": "teal", "Solarion": "mecbrn", "Orion": "minigun_b", "Cybermorph": "headless", "Solrath": "acmec", "Kaijurai": "tannavy"}
const MECH_BOSS_SCALE := 1.8       # a faction's boss mech is its own mech this much bigger ...
const MECH_BOSS_COUNT := 1         # ... and one of the mechs at a ground mission's last point is the boss
## v13.575: is mech `fid` sold by the dealer in star system `sys`? (a mech with no "sold_in" is sold everywhere)
static func mech_sold_here(fid: String, sys: String) -> bool:
	var si: Array = MECHS[fid].get("sold_in", [])
	return si.is_empty() or sys in si
## ... and the names of the systems that sell it, for the shop row
static func mech_sold_names(fid: String) -> String:
	var out: Array = []
	for sy in MECHS[fid].get("sold_in", []): out.append(str(SYSTEMS[sy]["name"]) if SYSTEMS.has(sy) else str(sy))
	return "  ·  ".join(out)
## the model key a faction's mechs wear (its own frame, else the tan assault mech)
static func faction_mech_model(faction: String) -> String:
	return str(MECHS[FACTION_MECH.get(faction, "tannavy")]["model"])
# v1.9k (owner): far planets no longer pop; a captured bounty shows the way home; music varies by system and danger
const BOARD_FONT := 20            # v1.9k: mission and bounty board row text
const OBJECTIVE_FONT := 17        # v1.9k: the job line at the top of the flight screen
const OBJECTIVE_TAP_W := 760.0    # its tap area (centred)
const OBJECTIVE_TAP_H := 40.0
const MAN_TIME := 1.1              # v1.9l: a SPECIAL manoeuvre (climb, dive, burst, roll), seconds
const MAN_UTURN_TIME := 0.9        # the U-turn (a second tap in a climb or dive)
const MAN_BOOST := 70.0            # m/s the burst adds
const MAN_PITCH_DEG := 55.0        # how far the nose goes up (down) in a climb (dive)
const MAN_SETTLE := 6.0            # how fast it levels out after
## v1.9m (owner): difficulty tiers, easiest to hardest. The board frames each job's picture (and each bounty face)
## in its tier's colour. A job's tier comes from its pay, so harder, better-paid work shows a higher colour.
const TIER_COLORS := [Color(0.25, 0.55, 1.0), Color(0.25, 0.85, 0.35), Color(1.0, 0.9, 0.2), Color(1.0, 0.55, 0.15), Color(0.95, 0.2, 0.2),
	Color(0.65, 0.3, 0.95), Color(0.04, 0.04, 0.05), Color(0.97, 0.97, 1.0), Color(0.72, 0.75, 0.8), Color(1.0, 0.78, 0.25)]
const TIER_NAMES := ["BLUE", "GREEN", "YELLOW", "ORANGE", "RED", "PURPLE", "BLACK", "WHITE", "SILVER", "GOLD"]
const TIER_PAY_STEP := 400        # each 400 cr of pay = one tier up (1..10)
static func tier_of_pay(pay: int) -> int: return clampi(int(ceil(float(pay) / TIER_PAY_STEP)), 1, TIER_COLORS.size())
## v1.9n (owner): SILVER (tier 9): an enemy faction's fleet invades. 3 heavy battleships (the target), 2 warships, a
## destroyer and a Star Command Station that keeps launching fighters (fewer once it is down). Allies fly with you.
# v11.13 (owner: "too hard, just one battleship"): 1 battleship, no warships or destroyer, 12 fighters (was 3 / 2 / 1 / 20)
const INVASION := {"battleships": 1, "warships": 0, "destroyers": 0, "fighters": 12, "wave": 3, "wave_every": 9.0, "station_down_slow": 3.0,
	"ally_fighters": 6, "ally_frigates": 1, "arrive": 2600.0, "spread": 900.0, "dist": 7000.0}   # dist: how far out from the station the fleet comes in
## v12.58 (owner): the final armada: 3 battleships (90 fighters each), 5 warships (30 each), the mothership (endless
## high-level fighters); a faction's military station stands in for the mothership
## v12.89 (owner: "too much going on ... tone it down to 2 battleships and a mothership"): the enemy has 2 battleships
## (75 Level 2 fighters each) and the mothership (200 Level 3 fighters); at most 30 of their fighters fly at once.
## Your alliance's battleship carries 50 fighters, at most 10 out at a time.
const ARMADA := {"battleships": 2, "warships": 0, "destroyers": 0, "fighters": 6, "wave": 4, "wave_every": 8.0, "station_down_slow": 3.0,
	"ally_fighters": 10, "ally_frigates": 0, "arrive": 4200.0, "spread": 1400.0, "dist": 8000.0, "bs_hangar": 75, "ws_hangar": 0, "ally_battleships": 1,
	"ms_hangar": 200, "ms_out": 15, "fighters_max": 30, "bs_mix": [0.0, 1.0, 0.0], "ms_mix": [0.0, 0.0, 1.0],
	"ally_hangar": 50, "ally_out": 10, "ally_launch_every": 2.5}
const MOTHERSHIP_SCALE := 1.6
const ARMADA_ORBIT_GAP := 2200.0   # v12.62 (owner): the final battle is right outside the planet: this far past its air
const ALLY_BATTLESHIP_K := 4.0     # the alliance battleship's hull (x a frigate's)
## v12.58 (owner: "no mission with the enemy factions: you lessen the shield and go in"): an enemy world's sector
## may have one of their battleships in the sky, there to be boarded; and relics come out of their wrecks
const WILD_BATTLESHIP_CHANCE := 0.4
const RELIC_DROP := [1, 3]
const RELIC_BIG_K := 3
## v12.67 (owner's spec): the loadout system (scripts/loadout.gd): weapon sets on mounts, modular armor, limits
const LOADOUT_ON := true
const LOADOUT_SWAP_TIME := 0.5     # the swap animation; no firing while it plays
const LOADOUT_OVERWEIGHT_K := 1.5  # speed lost per share of the capacity you're over
const LOADOUT_MIN_SPEED := 0.45    # (never slower than this)
const LOADOUT_COOL := 22.0         # heat (of 100) a weapon sheds a second
const LOADOUT_UNLOCK_HEAT := 35.0  # an overheated weapon fires again once it's this cool
const LOADOUT_ARMOR_K := 600.0     # damage taken x 1 / (1 + armor / this)
const MAX_SYSTEM_PLANETS := 3   # (moons don't count)
const LIVING_PALETTES := ["terran", "jungle", "ocean", "city"]   # v12.66: only a system's main world (or one placed by hand) lives
const LIFELESS_PALETTES := ["desert", "ice", "dead", "lava", "toxic", "crystal"]
const MOON_RADIUS_K := 0.3    # a gas giant's moon, x its radius
## v12.91 (owner: "the planet's size decides its map: bigger has 3 tile maps, smaller has one; only three sizes, unless
## you got gas planets like Jupiter or Saturn"): small = 1 tile, medium = 2 x 2, large = 3 x 3; a gas giant is bigger
## still, with no ground (its moon has the dock). Radius in metres, as the system has it (already grown).
const PLANET_SIZES := {"small": {"grid": 1, "radius": [2400.0, 3800.0]}, "medium": {"grid": 2, "radius": [4400.0, 7100.0]},
	"large": {"grid": 3, "radius": [7400.0, 8800.0]}, "giant": {"grid": 0, "radius": [9600.0, 12000.0]}}
const PLANET_SIZE_FIXED := {"new_terra": "large", "eden_prime": "medium"}   # the hand-made worlds keep their maps
const PLANET_TILE_MIX := {"forest": ["forest", "mountains", "coast", "ocean"], "jungle": ["jungle", "coast", "volcanic"], "ocean": ["ocean", "coast"],
	"ice": ["ice", "mountains"], "desert": ["desert", "canyon", "mountains"], "volcanic": ["volcanic", "wasteland", "canyon"], "barren": ["barren", "canyon", "wasteland"],
	"crystal": ["crystal", "barren", "mountains"], "toxic": ["toxic", "wasteland", "barren"], "machine": ["machine", "industrial", "wasteland"],
	"city": ["city", "industrial", "coast", "forest"]}   # a bigger world's other sectors: its own ground and its neighbours
## v12.91 (owner: "we can't have those planets too close, they'd collide; a good distance so they don't disturb each
## other's gravity"): every world has its own orbit round the star, at least ORBIT_GAP map squares from the next one
const ORBIT_GAP := 1.5   # map squares (100 km each)
const ORBIT_MIN := 1.2   # the first orbit, this far from the star at least
const MOON_ORBIT_K := 2.6     # how far out it sits, x the giant's radius   # v12.65 (owner): a system has at most three planets (its main world and two more)
const AUTOPILOT_LANES := true
const AUTOPILOT_DOCK := true    # v12.62: a course you set ends docked (station, planet, platform, a world's dock)   # v12.62: GO TO takes the trade lanes when they're quicker
const LANE_LOOK_YAW := 2.6      # v12.62: cockpit look-round in a trade lane (radians at full stick)
const LANE_LOOK_PITCH := 1.1
const ATLAS_PRICE := 800   # v12.61: a planet's atlas (the whole planet map charted)
const PLANET_INV_CALM := 2.5   # seconds of an empty sky before the invasion's paid
const INVASION_DRAW := {"fighter": 2200.0, "capital": 9000.0, "lod_bias": 0.5, "capital_lod_bias": 0.08}   # m drawn to; lod_bias < 1 = simpler meshes sooner
const CAPITAL_MISSILE_DAMAGE := 120.0   # a light missile on a capital ship (heavy x3.5; a mine as a heavy)
const CAPITAL_SPECIAL_DAMAGE := 1500.0  # the special beam's hull damage on a capital ship at full charge
const ALLY_FIGHTER := {"hull": 260.0, "speed": 52.0, "turn": 1.4, "damage": 6.0, "rate": 1.5, "range": 460.0, "hit_r": 7.0}
## v13.526 (owner, Dec 18: "you can hire like a team to go with you ... a police escort ... or mercenaries ... or
## factions ... if you keep getting killed, they might even help you for free"): HIRE AN ESCORT in the pilots' lounge.
## It flies with you from when you launch until you dock again (or go down). n ships, hull and gun power x the ally
## fighter's. police: the law: the first time anyone shoots at them, two more police ships come in (backup).
## merc: the hardest hitters, nobody backs them up. faction: the station's own guards, but hiring them sides you with
## them: their rival likes you a little less (ESCORT_RIVAL_REP).
const ESCORTS := {
	"police": {"name": "POLICE ESCORT", "n": 2, "hull_k": 1.2, "dmg_k": 1.0, "price": 600, "backup": 2,
		"say": "The law flies with you. Shoot at them and their whole force comes."},
	"merc": {"name": "MERCENARIES", "n": 2, "hull_k": 2.0, "dmg_k": 2.2, "price": 1600, "backup": 0,
		"say": "Hard hitters, no questions asked. Nobody comes to back them up."},
	"faction": {"name": "%s GUARDS", "n": 3, "hull_k": 1.4, "dmg_k": 1.3, "price": 900, "backup": 0,
		"say": "This station's own guards. Their enemies become yours."},
}
const STATION_VISIT_GUARDS := 24  # v13.528: a station visit keeps the guards nearest you (cards carriers always): all five decks' worth (83) ran phones out of memory
const ESCORT_RIVAL_REP := -6.0     # v13.526: your standing with the guards' rival when you hire them
const ESCORT_PITY_DEATHS := 3      # v13.526: go down this many times in a row and the station's guards fly with you for free
const ALLY_FRIGATE := {"hull": 7000.0, "speed": 8.0, "damage": 10.0, "rate": 2.5, "range": 1300.0, "hit_r": 60.0}
const PRISONER_HOME_STANDING := -70.0   # v1.9o: your standing with a faction after you bring one of theirs home as a prisoner (hostile)
const CHASER_WING := 3                  # the freed pilot comes after you with this many ships in all
const BOLT_HEAD := 7.0            # the glowing head (m; was 5.5): bolts flying straight away from the camera still read
const BOLT_LEN := 30.0            # v10.6 (owner: Freelancer lasers from every gun): a laser bolt's streak (m; was 14)
const BOLT_CORE_W := 0.6
const BOLT_HALO_W := 1.5
const GUN_MEET_K := 0.85           # the guns' streams meet this share of their range ahead (was 0.45, min 250 m) ...
const GUN_MEET_MIN := 600.0
const GUN_MEET_MAX := 1100.0       # ... or at the locked target
const GUN_FLASH_SIZE := 4.6        # each gun's muzzle flash (was 3.2)
const GUN_BEAM_LEN := 70.0        # v10.6: the blink of a beam each gun throws as it fires (m) ...
const GUN_BEAM_W := 0.7
const GUN_BEAM_TIME := 0.09        # ... gone in this long (s)
const MECH_SHOULDER := 0.0       # v13.393 (owner: "be in front of camera, only when it moves it will shift around like the ship"); was 4.5 since v13.68
#   (was 4.5)       # v13.68 (owner: "the player flush to the right or left side ... to see what's happening in the middle", "for the mech as well"): the mech's chase camera sits this far to the right, so the mech stands left of centre and the middle stays clear (it still looks at the point ahead of the mech, so the crosshair is where the guns go)
const CAM_UP := 3.6               # v10.6 (owner: see every gun fire): the chase camera sits this high (was 2.2)
const CAM_SWAY_K := 0.09          # v10.4 (owner): the chase camera trails sliding moves: metres per m/s of climb / slide
const CAM_SWAY_UP := 3.2          # ... at most this far (climbing lifts the ship up the screen, diving drops it)
const CAM_SWAY_SIDE := 2.6        # ... and this far sideways
const CAM_SWAY_EASE := 2.4        # how fast it catches up (per second); level off and the ship settles back
const CAM_PIVOT_UP := 1.2        # v1.9p: the chase camera's line of sight starts this high above the ship (m)
const CAM_PIVOT_UP_MECH := 4.0   # ... and above a mech
const CAM_CLEAR := 1.2           # it stays this far off the ground / a wall
const CAM_CLIP_STEPS := 8        # ground samples along the line
const CAM_FPV_DIST := 3.0        # pulled in closer than this: the ship is hidden (you look from it)
const SPACE_CAM_FAR := 1200000.0    # m: the space camera sees this far (v9.0: the whole 500 km tile; was 32 km)
const PLANET_SHELL_RANGE := 12000.0   # m: past this a planet's haze and cloud shells are not drawn (no depth fight far away)
const EPIC_RANK := 4               # a fight with a pilot of this rank or up (or a boss) plays the EPIC battle music
const BOUNTY_THANKS := "[smile]Great job, {pilot}. {target} is in our cells now. Here's your {pay} credits. We've got plenty of work, so choose another one."
const MISSION_ICON_DIR := "res://assets/missions/"   # <kind>.png (patrol, elite, escort, convoy, ground, land_escort, outlaws); a labelled tile until a picture arrives
const MISSILE_PRICE := 10
const MISSILE_DAMAGE := 45.0 # light missile minimum; it does LIGHT_MISSILE_HULL_FRAC of the target's hull when bigger
const LIGHT_MISSILE_HULL_FRAC := 0.3
const HEAVY_MISSILE_PRICE := 50
const HEAVY_MISSILE_DAMAGE := 120.0
# v1.5w (owner): the SUPER (heavy) missile is the bigger hitter everywhere: a bigger hitbox and a bigger explosion in
# space fights (and a bigger crater in the block ground: BLOCK_BLAST heavy 20 m vs missile 12 m).
const MISSILE_HIT_RADIUS := 9.0        # m: a regular missile goes off this close to its target
const HEAVY_MISSILE_HIT_RADIUS := 14.0 # m: the super missile's bigger hitbox
const BLAST_HEAVY_MISSILE := [30.0, 12, 10, 3, 0.15]   # its explosion ([flash size, fireballs, debris, later pops, gap])
# v1.5x (owner): the super missile hits A LOT harder (one = 3 to 4 regular missiles) and takes much longer to lock
# (you send off 1 or 2). Mines are as strong as a super missile; two kinds, both with a blast radius: BLAST (the
# old one) and MAGNETIC (it pulls the ships it hits in and holds them stuck for a few seconds).
const HEAVY_MISSILE_MULT := 3.5        # a super missile = this many full regular missiles
const HEAVY_LOCK_STEP := 1.6           # s per super-missile lock (v11.12: was 2.5, so four locks build in a fight)
const MAG_MINE_HOLD := 3.5             # s a magnetic mine holds the ships it caught
const MAG_MINE_PULL := 4.0             # how hard it drags them in to the blast point
const MINE_PRICE := 60
const MINE_DAMAGE := 70.0
const MINE_RADIUS := 45.0
const ENERGY_MAX := 100.0
const ENERGY_REGEN := 9.0 # per second
const ENERGY_PER_GUN := 1.5 # per shot per gun
const SHIELD_BOOST_COOLDOWN := 3.0
const MAX_SHIELD_CHARGES := 5
const MAX_ENERGY_CELLS := 5
const WARP_WHOOM_AT := 2.55   # v13.534: seconds into the new warp sound (take 1) where its whoom hits; it starts this long before the jump
const GUN_SOUNDS_AT_ONCE := 4   # v13.534: how many different guns are heard at once (was 2)
const WARP_CHARGE := 5.0 # seconds of spool; you can keep flying while it charges (SUPERSEDES: warp needed a full stop)
const AP_PLANET_APPROACH := 500.0   # v13.238: GO TO a planet: the approach point this far out past the air over its gate
const AP_PLANET_ROUND := 1.3       # v13.238: going round a planet in the way, this many times its air out
const AP_PLANET_CLEAR := 1.1       # v13.238: a run (and warp) must stay this many times its air out from a planet
const AP_PLANET_STEP := 30.0       # v13.238: degrees round the planet per step (each leg stays clear of the air)
const AP_SLOW_DIST := 700.0          # v13.238: the autopilot slows down this close to a dock
const AP_DOCK_SPEED := 18.0          # v13.238: m/s it creeps in at, at the end
const ATMO_OUTER := 1.15  # planet radius x: outer atmosphere (haze, glow, rumble, surface data starts loading) (v10.6: was 1.3; planets x2, the air keeps its old depth in metres)
const ATMO_INNER := 1.01  # planet radius x: entry sphere (commits to the surface) (v10.6: was 1.02; planets x2, so it stays ~80 m up and the docking band stays clear)
const WARP_EASE := 2.2   # v9.0: the autopilot's warp speed is at most (distance left) / this many seconds
const WARP_MULT := 65.0 # x ship speed (v9.0 owner, Freelancer-size systems: ~3 km/s for the Cadet; was 6)
const THRUST_MULT := 2.0 # afterburner x ship speed
const CRUISE := 0.55     # default cruise (x ship speed) with the left stick centred; full back = stop
# The sun (see docs/DESIGN.md §15): a sphere far out toward the system's edge, with a billboard glow on it.
const SUN_DIST := 80000.0        # from the system centre: far past the gate (~4,200) and everything else
const SUN_RADIUS := 20000.0      # the sphere: ~5x the biggest planet (v9.0: planets grew x3; was 5,500). Touching it destroys the ship
const SUN_WARN := 1.5            # heat warning inside this many radii
const SUN_BLOOM_RANGE := 25000.0 # the screen bloom builds over this distance from the surface
const SUN_SHIELD_SECS := 3.0     # on the sun's surface without a heat shield: shields are gone in this long...
const SUN_HULL_SECS := 8.0       # ...then the hull
const SUN_DRAW_MAX := 11000.0    # the picture of the sun is drawn no farther than this (scaled to look right), so the camera range stays short
const THRUST_ENERGY := 14.0 # per second
const ENERGY_BOOST_COOLDOWN := 3.0
# The six cockpit systems. AUTO = the ship triggers it when needed; MANUAL = tap the panel.
const SYSTEMS_UI := [
	{"id": "shield", "label": "SHIELD\nRECHARGE", "side": "left"},
	{"id": "hull", "label": "HULL\nREPAIR", "side": "left"},
	{"id": "energy", "label": "ENERGY\nRECHARGE", "side": "left"},
	{"id": "guns", "label": "FIRE\nWEAPONS", "side": "right"},
	{"id": "missile", "label": "FIRE\nMISSILE", "side": "right"},
	{"id": "mine", "label": "DEPLOY\nMINE", "side": "right"},
]
const MAX_REPAIRS := 5
# Weapon slots (top-right buttons). Later the hub lets you fit any of these into a slot.
const SLOT_ITEMS := {
	"light_missile": {"label": "LIGHT", "sub": "MISSILE", "icon": "missile"},
	"heavy_missile": {"label": "HEAVY", "sub": "MISSILE", "icon": "heavy"},
	"mine": {"label": "MINE", "sub": "", "icon": "mine"},
	"nuke": {"label": "NUKE", "sub": "", "icon": "heavy"},   # v11.25 (owner): fitted with SELECT (the pause menu)
}
# v11.25 (owner): the NUKE: 3x a super missile's hit, twice its blast, and a second, bigger blast after it.
# v11.26 (owner): INVESTIGATE ENEMY DISTURBANCE: a hidden enemy in one of the system's nebula clouds. Their fighters
# keep coming (topped up to the number) until you destroy the battleship, or the hidden station.
# v11.31 (owner: "not a space station: a big high-level ship, and a cruiser"): "base" is now a FLAGSHIP (a huge
# destroyer) with a CRUISER escort; both must go before the fighters stop. Stand-in models until each faction has its own.
const DISTURBANCE := {"ship": {"capital": "inv_battleship", "role": "battleship", "fighters": 10}, "base": {"capital": "inv_flagship", "role": "flagship", "escort": "inv_warship", "fighters": 15},
	"arrive": 3000.0, "refill_every": 4.0, "wave": 4}
const NUKE_MAX := 50   # v11.33 (owner: "I need fifty nukes")
const NUKE_PRICE := 400               # expensive (a super missile is 50); the hard jobs pay for them
const NUKE_MULT := 3.0
const NUKE_SEEK := 3000.0              # v12.29 (owner: heat-seeking): with no target picked it grabs the nearest ship ahead within this (m) ...
const NUKE_SEEK_CONE := 0.5            # ... inside this cone (cos of the half-angle: 60 degrees)
const NUKE_BLAST_K := 2.0             # x the super missile's blast radius
const NUKE_FLEET_SPLASH := [0.5, 0.25] # v13.313 (owner): a fleet ship in the blast takes this share of one direct nuke hit (first, second blast)
const NUKE_SECOND := [0.7, 3.0, 1.5]  # the second blast: after s, x the super radius, x the super splash damage
const NUKE_TILES := 6                  # v11.85 (owner): the blast ball is 6 x NUKE_TILES^2 hard square tiles, each a small pyramid point
const NUKE_SMOKE := 10                 # purple smoke puffs inside
const NUKE_ARCS := 6                   # streams of electricity twisting round inside
const NUKE_TURN := PI                  # v11.85 (owner): a slow half turn over the whole blast
const NUKE_SWIRL_R := 4.5              # m: the 4 light streams round a fired nuke
const NUKE_SWIRL_HZ := 2.2             # turns a second
const NUKE_FX_TIMES := [0.5, 1.3, 0.9]   # s: grows to the first blast, grows on to the second, fades out together (still growing)
const NUKE_FX_SIZE := 1.6              # v11.66 (owner: "the nuke needs to be bigger"): the fireball is drawn this much past its blast radius
const FX_SPARKS := 70                  # v11.66 (owner: "sparks, particles, amazing effects"): per normal ship blast (more for big ones)
const FX_EMBERS := 36
const FX_SMOKE := 10
const FX_DEBRIS := 14
const FX_FIRE := 18                    # v11.67 (owner, Freelancer): fire puffs in the billowing fireball
const FX_LIGHTS := 3                   # quick explosion lights alive at once
const FX_PIECES := 4                   # burning pieces a ship breaks into
const FX_PIECE_LIFE := [1.6, 3.2]      # s each piece tumbles and burns before it pops
const FX_BURST_MAX := 8                # bursts alive at once (phones)
const FX_BURST_RANGE := 6000.0         # m: only bursts this close are made (x the blast size)
const BLAST_NUKE := [80.0, 26, 22, 6, 0.12]
const BLAST_NUKE_2 := [140.0, 34, 28, 8, 0.1]
const MINES_MAX := 50                 # v11.25 (owner): every ship carries 30 mines; v11.33 (owner): fifty
const DEFAULT_SLOTS := ["light_missile", "heavy_missile", "mine"]
# Loot pods dropped by destroyed ships; the tractor beam pulls them in.
# Three-part damage: each side section (wing / arm) has this share of the unit's hull as its own health.
const SECTION_SHARE := 0.4
const LOOT_RANGE := 700.0
const TRACTOR_TIME := 4.0
const HOSTAGE_SHOW_AT := 160.0        # v13.178 (owner): m: the hostage appears when you get this close (they're hidden till then)
const HOSTAGE_TRACTOR_REACH := 160.0  # m: TRACTOR pulls the hostage's pod from this close
const HOSTAGE_TALK_AT := 45.0         # v13.182 (owner): walk up, they talk and turn into a blue pod
const HOSTAGE_STOW_AT := 14.0         # m: the pod reaches you: in the hold
const ESCAPE_WINGS := 3                # v13.657 (owner: "that big ship should still be out there with tons of enemies waiting for you"): wings of fighters that come for you as you leave with the hostage / the captain
const ESCAPE_WING_SIZE := 3            # fighters in each
const ESCAPE_WING_OUT := 1400.0        # m from the ship they start
const DISRUPT_JAM := 8.0               # s the warp drive is jammed after a disruptor missile hits
const BODY_FALL := 0.45                # v13.656: s a shot guard takes to drop
const BODY_LIE := 12.0                 # s he lies there before he is cleared away (memory)
const HOSTAGE_FOLLOW_GAP := 14.0      # v13.656 (owner: "the hostage should be on a follow"): m behind you she keeps
const HOSTAGE_SPEED := FOOT_SPEED * 1.15   # she keeps up with the pilot on foot
const HOSTAGE_STUCK := 1.2             # s held up by a wall before she is brought to your side
const HOSTAGE_LOST_AT := 220.0        # m: further than this (or another floor: a lift), she is brought to your side
# v6.9 (owner): the SPECIAL is now an electric storm: every hostile in tractor range is shocked: shields gone, frozen in
# place for a few seconds, and hit about as hard as a heavy (super) missile. Same rules for when it is ready (half hull,
# then critical); until then a tap is still an evasive move.
const RADAR_HEADING_UP := true      # v6.9 (owner: why is it pointing down?): the radar turns round you; you always point up
const CLOAK_DRAIN := 7.0            # v8.3 (owner): energy per second while cloaked (it drops when the power runs out)
const CLOAK_ZAP := 1.4             # v10.6 (owner): seconds of electric crackle round the ship as the cloak comes on (and off)
const CLOAK_COCKPIT_ALPHA := 0.5   # v11.49 (owner): the cockpit view while cloaked: half see-through, ice-blue
const CLOAK_RADAR := 0.3            # v10.6 (owner: "it's draining your radar"): the radar shows only this share of its range while cloaked
const CLOAK_ALPHA := 0.82            # v8.3: how see-through the ship goes
const ROLL_DEFLECT := true           # v8.3 (owner, Star Fox): a barrel roll knocks incoming fire away
const SUPER_FROM_DEALT := 1800.0     # v7.5 (owner): damage you deal that fills the super meter once
const SUPER_FROM_TAKEN := 450.0      # v7.5: damage you take that fills it once (fighting back pays more than soaking)
const LIGHTNING_RANGE_MULT := 1.0    # x the tractor's reach (Data.LOOT_RANGE)
const LIGHTNING_STUN := 3.0          # s frozen, shields down
const LIGHTNING_DAMAGE := 120.0      # = HEAVY_MISSILE_DAMAGE
const LIGHTNING_COLOR := Color(0.6, 0.85, 1.0)
const REPAIR_AMOUNT := 0.4 # fraction of max hull

# ---------------------------------------------------------------- Job U (v1.4q): the true Savagers ships
# length in metres and the turn (degrees) that points each model's nose at -Z like every other ship
const SAVAGER_SKIRMISH_LEN := 11.0
const SAVAGER_SKIRMISH_YAW := 180.0   # v1.4s: the mirrored copy is straight
const SAVAGER_GUNBOAT_LEN := 13.0
const SAVAGER_GUNBOAT_YAW := 180.0
const SAVAGER_CARRIER_LEN := 130.0
const SAVAGER_CARRIER_YAW := 180.0
const SCRAPFANG_LEN := 9.0
const REDCLAW_LEN := 11.0
const IRONHOWL_LEN := 14.0
const WARBOAR_LEN := 18.0
const SAVAGER_CRUISER_LEN := 40.0
const SAVAGER_CRUISER_YAW := 180.0
# ---------------------------------------------------------------- v11.32 (owner: "the battleships were a success ... the
# little ships are great. Separate them under the names, put them in the game, sell the little ships as faction fighters")
# The all-factions flagship sheet (HL_AllFactions_FlagshipSheet_v1, split by tools/assetkit): per faction a battleship,
# a cruiser and a frigate (Elyza: no frigate on the sheet) and a starfighter. Faction names are a guess from the colours.
# v13.169 (owner: "an Imperial ship in the cloud was humongous ... we need a universal scale for every ship: capital
# ships roughly the same size for every faction, the classes tone down from there"): ONE length per class, for every
# faction and every model set (the old flagship sheet's battleships flew 1360 m next to 612 m fleet capitals)
# v13.178 (owner: "the ship should be bigger, 4x all ships except fighters and bombers"): every big class x BIG_SHIP_K
const BIG_SHIP_K := 4.0
const SHIP_CLASS_LEN := {"Capital": 612.0 * BIG_SHIP_K, "Cruiser": 288.0 * BIG_SHIP_K, "Destroyer": 230.0 * BIG_SHIP_K, "Resupply": 200.0 * BIG_SHIP_K, "TroopTransport": 170.0 * BIG_SHIP_K, "Frigate": 150.0 * BIG_SHIP_K, "Escort": 110.0 * BIG_SHIP_K, "Scout": 45.0, "Bomber": 30.0}
const FLEET_BATTLESHIP_LEN: float = SHIP_CLASS_LEN["Capital"]   # v11.89 was 1360 (owner: battleships 4x); v13.169: the universal capital length
#   # m (v11.36 owner: "only as big as a station": = STATION_WIDTH)
const FLEET_CRUISER_LEN: float = SHIP_CLASS_LEN["Cruiser"]   # v13.169 (was 360)
const FLEET_FRIGATE_LEN: float = SHIP_CLASS_LEN["Frigate"]   # v13.169 (was 186)
const FLEET_STARFIGHTER_LEN := 11.0
const FLEET_YAW := 0.0                 # the light copies already face -Z (top views checked)
const FLEET_STARFIGHTER_YAW := 0.0
# v13.143 (owner: "every fleet has a limited amount of ships it sends out versus a limited amount it carries"): a
# hostile fleet ship launches its fighters in waves when you come near or call it; fly far off and they go home,
# and the ship gets its shield, hull and hangar back.
const FLEET_HANGAR := {"Capital": 24, "Cruiser": 12, "Destroyer": 8, "Resupply": 4, "TroopTransport": 6, "Frigate": 6, "Escort": 4, "Scout": 0, "Bomber": 0}
const FLEET_WAVE := {"Capital": 8, "Cruiser": 6, "Destroyer": 4, "Resupply": 2, "TroopTransport": 3, "Frigate": 3, "Escort": 2}
const FLEET_LAUNCH_DIST := 3000.0   # m from the hull: a hostile ship launches a wave
const FLEET_RECALL_DIST := 9000.0   # m: further off, its fighters fly home and it regenerates
const FLEET_DOCK_REACH := 250.0   # v13.144: m from a friendly fleet ship's hull: BOARD (once it granted access)
const FLEET_BOARDABLE := ["Capital", "Cruiser", "Destroyer", "Resupply", "TroopTransport", "Frigate"]   # the big ships: REQUEST BOARDING
const FLEET9_FIT_LEN := 100.0   # v13.140: the 9-class fleet models fit to this, then the stand-in scales them to the class length
const FLEET9_LEN_K := {}   # v13.169: the class lengths are SHIP_CLASS_LEN now (was Capital 0.45, Cruiser 0.8 of the catalogue length)   # v13.141 (owner: "that capital ship is way too big"): the models are bulkier than the old prism, so the big classes fly shorter
const FLEET9_YAW := 0.0        # v13.140: the light copies already face -Z (topview checked)
## v13.360 (owner: "use the owner's lengths in the game for the nine new fleet ships ... nose-to-tail length, not wingspan"):
## the Covenant, Savagers and Solarion fleet models fly at these lengths (metres, nose to tail); Unity / Imperium and every
## other ship keep SHIP_CLASS_LEN. Places and routes are unchanged.
## v13.383 (owner brief "FLEET GLBs BATCH 2 (22 FACTIONS)"): the hostile factions' 9-ship fleets. Game faction -> the
## file name (assets/ships/hostile/HL_<file>_<Class>.glb, one download pack per faction: hostile_<faction>). Split from
## the owner's Tripo lineups (kept on his PC, not in the repo), nose -Z, light copies at the owner's lengths.
## The factions holding systems fly them there; HOSTILE_UNPLACED hold none yet (the galaxy layout waits for the owner).
const HOSTILE_FLEET_FILES := {"Arctides": "Arctides", "Celeste": "CelestineChoir", "Cybermorph": "Cybermorph", "Exile": "ExiledFleet", "Gadversee": "Gadversee", "Kaijurai": "Kaijurai", "Nether": "NetherCourt", "Nexus": "NexusCollective", "Unknown": "Unknown", "Voidborn": "Voidborn", "Yezer": "YezerDominion", "Zard": "ZardBrood", "CorsairPirates": "CorsairPirates", "Creators": "Creators", "DriftTamers": "DriftTamers", "EnforcerSyndicate": "EnforcerSyndicate", "HeartWardens": "HeartWardens", "HollowRequiem": "HollowRequiem", "Hollowfang": "Hollowfang", "IronHalo": "IronHalo", "RogueDrones": "RogueDrones"}
const HOSTILE_STANDIN := {"cybermorph_cruiser": "Frigate"}   # v13.650: a class with no model of its own yet, for the boarding jobs only: [its id]: whose hull it wears (at its own size)
# v13.651 (owner, Dec 28 2026): the Coronae and the Cybermorphs out in space (scripts/hunters.gd)
const CORONA_SHIELD_SHARE := 0.6      # a gun with at least this much of its power made for shields hurts them (Nexus Blue 1.0, Green 0.75)
const CORONA_IN_SUN := 2              # "there's a couple in there ... inside like every sun"
const CORONA_ROUND_SUN := 5           # "in star systems with no faction you can find a lot of those things around the sun or around planets"
const CORONA_ROUND_WORLD := 6
const CORONA_SUN_AT := 1.05           # star radii from its middle
const CORONA_WORLD_OFF := 7000.0      # m over the world
const CORONA_SWARM := 30              # its battleship lets out this many ("20 or 30 chasing you") ...
const CORONA_OUT := 20                # ... with no more than this flying at once (phones)
const CORONA_SEE_AT := 30000.0        # m: they are put there from this far
const CORONA_WAKE := 6500.0           # m: this near, they see you
const HUNTER_ROLL_EVERY := 60.0       # s: how often chance is asked ("very very random, you don't know when they come")
const CORONA_CHANCE := 0.025          # ... a Corona battleship out of the sun
const CYBER_CHANCE := 0.025           # ... a Cybermorph raid (a faction's system)
const CYBER_WAVE := 14                # a raid's fighters
const CYBER_OUT := 8
const HUNTER_CHASE_TIME := 180.0      # s they stay after you, then they turn back (never in the Cybermorphs' own space, or during an attack)
const HUNTER_LEASH := 1500.0          # m: further than this, they warp in after you
const DISRUPT_AFTER := 5.0            # s at warp with them on your tail before the first cruise disruptor
const DISRUPT_FLY := 2.0              # s it takes to reach you
const DISRUPT_EVERY := 18.0
const RAID_STAND_OFF := 2600.0        # m past the station's or world's edge
const RAID_COMES := 14.0              # s from the sun (or out of warp) to there
const RAID_HOLDS := 300.0             # s the station holds out alone
const RAID_NEAR := 16000.0
const RAID_REP := 6.0                 # standing with its owner when you drive them off (no pay)
const HOSTILE_DROP_CLASSES := ["Cruiser", "Resupply"]   # v13.389 (owner: "drop the enemy cruiser and the enemy resupply"): the enemy fleets fly 7 classes, not 9
const HOSTILE_FIGHTER_SCOUTS := true   # v13.389 (owner: "the fighters for the enemy should become the scouts"): an enemy faction's pilots fly its scout
## v13.513 (owner, 14 Dec 2026: "that's where the 9 go, do a sign, put them in" and "the 9 should have more than one adjacent
## to it that it controls"): each new fleet's home square in the unknown and the one square next to it that it holds
## (taken from an uncharted or void square, a neutral stop, or a big enemy's space). The Galaxy Atlas in Drive lists them.
const NEW_FLEET_SPACE := {"J11": ["CorsairPirates", "home"], "K11": ["CorsairPirates", "held"], "H3": ["Creators", "home"], "I2": ["Creators", "held"], "F9": ["DriftTamers", "home"], "G8": ["DriftTamers", "held"], "E4": ["EnforcerSyndicate", "home"], "E3": ["EnforcerSyndicate", "held"], "F5": ["HeartWardens", "home"], "E5": ["HeartWardens", "held"], "H9": ["HollowRequiem", "home"], "H10": ["HollowRequiem", "held"], "D5": ["Hollowfang", "home"], "C4": ["Hollowfang", "held"], "G4": ["IronHalo", "home"], "H5": ["IronHalo", "held"], "I9": ["RogueDrones", "home"], "J10": ["RogueDrones", "held"]}
const HOSTILE_UNPLACED := []   # v13.513 (owner, 14 Dec: "that's where the 9 go ... more than one adjacent to it that it controls"): all placed, see NEW_FLEET_SPACE
const HOSTILE_NAME := {"Arctides": "Arctides", "Celeste": "Celestine Choir", "Cybermorph": "Cybermorph", "Exile": "Exiled Fleet", "Gadversee": "Gadversee", "Kaijurai": "Kaijurai", "Nether": "Nether Court", "Nexus": "Nexus Collective", "Unknown": "Unknown", "Voidborn": "Voidborn", "Yezer": "Yezer Dominion", "Zard": "Zard Brood", "CorsairPirates": "Corsair Pirate", "Creators": "Creators", "DriftTamers": "Drift Tamer", "EnforcerSyndicate": "Enforcer Syndicate", "HeartWardens": "Heart Warden", "HollowRequiem": "Hollow Requiem", "Hollowfang": "Hollowfang", "IronHalo": "Iron Halo", "RogueDrones": "Rogue Drone"}
const BOARD_STANDIN_CLEAR := Vector2(0.5, 0.3)   # v13.567: a mission ship's stand-in keeps you this far out (half width, half height, as shares of its half length)
const STANDIN_REAL_BOX := true   # v13.569: a ship's stand-in is as solid as its real model will be (assets/fleet_tokens/hull_boxes.json)
const FLEET_UNSTICK_GAP := 80.0   # v13.567: how far outside a hull a player caught inside it is set down
const FLEET9_OWNER_FACTIONS := ["Covenant", "Savagers", "Solarion", "Liberator", "Orion", "Elyza", "Solrath",
	"Arctides", "Celeste", "Cybermorph", "Exile", "Gadversee", "Kaijurai", "Nether", "Nexus", "Unknown", "Voidborn", "Yezer", "Zard", "CorsairPirates", "Creators", "DriftTamers", "EnforcerSyndicate", "HeartWardens", "HollowRequiem", "Hollowfang", "IronHalo", "RogueDrones"]   # v13.368: + Liberator, Orion, Elyza; v13.381: + Solrath (hostile); v13.383: + batch 2
const FLEET9_OWNER_LEN := {"Capital": 1360.0, "Cruiser": 360.0, "Destroyer": 260.0, "Resupply": 220.0, "TroopTransport": 180.0,
	"Frigate": 150.0, "Escort": 110.0, "Scout": 45.0, "Bomber": 30.0}
const FLEET_LAUNCH_MIX := {"battleship": [0.4, 0.35, 0.25], "cruiser": [0.6, 0.4, 0.0], "frigate": [1.0, 0.0, 0.0]}   # v11.68: share of starfighter / Level 2 / Level 3 a carrier launches
const HOME_BATTLESHIPS := 3   # v11.87 (owner): battleships patrolling a faction's home system (every other system: 1)
const FACTION_FLEET := {
	"Elyza": {"battleship": "elyza_battleship", "cruiser": "elyza_cruiser", "frigate": "", "starfighter": "elyza_starfighter", "fighter_l2": "elyza_fighter_l2", "fighter_l3": "elyza_fighter_l3"},
	"Unity": {"battleship": "unity_battleship", "cruiser": "unity_cruiser", "frigate": "unity_frigate", "starfighter": "unity_starfighter", "fighter_l2": "unity_fighter_l2", "fighter_l3": "unity_fighter_l3"},
	"Solarion": {"battleship": "solarion_battleship", "cruiser": "solarion_cruiser", "frigate": "solarion_frigate", "starfighter": "solarion_starfighter", "fighter_l2": "solarion_fighter_l2", "fighter_l3": "solarion_fighter_l3"},
	"Imperium": {"battleship": "imperium_battleship", "cruiser": "imperium_cruiser", "frigate": "imperium_frigate", "starfighter": "imperium_starfighter", "fighter_l2": "imperium_fighter_l2", "fighter_l3": "imperium_fighter_l3"},
	"Covenant": {"battleship": "covenant_battleship", "cruiser": "covenant_cruiser", "frigate": "covenant_frigate", "starfighter": "covenant_starfighter", "fighter_l2": "covenant_fighter_l2", "fighter_l3": "covenant_fighter_l3"},
	"Orion": {"battleship": "orion_battleship", "cruiser": "orion_cruiser", "frigate": "orion_frigate", "starfighter": "orion_starfighter", "fighter_l2": "orion_fighter_l2", "fighter_l3": "orion_fighter_l3"},
	"Savagers": {"battleship": "savagers_battleship", "cruiser": "savagers_cruiser", "frigate": "savagers_frigate", "starfighter": "savagers_starfighter", "fighter_l2": "savagers_fighter_l2", "fighter_l3": "savagers_fighter_l3"},
	"Liberator": {"battleship": "liberator_battleship", "cruiser": "liberator_cruiser", "frigate": "liberator_frigate", "starfighter": "liberator_starfighter", "fighter_l2": "liberator_fighter_l2", "fighter_l3": "liberator_fighter_l3"},
}
# v11.33 (owner: "it should only take like 35 nukes to blow up one of those battleships; they carry 90 fighters but
# only 15 at a time, to prevent lag; once those are gone, or the battleship is, no more come out; a cruiser holds 30"):
# [fighters carried, most out at once]; nukes = how many direct nuke hits destroy it (its whole hull and shield).
const FLEET_CARRIER := {"battleship": [90, 15], "cruiser": [30, 5], "frigate": [0, 0]}   # (v11.38 owner: a cruiser launches 5 at a time)
# v11.38 (owner: battleships out on patrol in the star systems): each system of a fleet faction has its battleship and
# cruiser out, this far from the station (m), each on its own loop of this radius; peaceful unless provoked or your
# standing with the faction is orange / red. They replace the capital's looping display fleet (FLEET_GUARD_ON).
const FLEET_PATROL_AT := {"battleship": 12800.0, "cruiser": 7800.0}   # v11.89: 4x / 3x with the ships
const FLEET_PATROL_LOOP := {"battleship": 5600.0, "cruiser": 2700.0}
const JUNCTION_GUARD_ROLES := ["battleship", "cruiser"]   # v13.318 (owner): the capital ship over each trade-lane crossing, in turn
const JUNCTION_GUARD_LIFT := 700.0     # m above or below the crossing (clear of the lanes and the lane rings)
const JUNCTION_GUARD_LOOP := 1800.0    # m: its slow loop round the crossing
const FLEET_GUARD_ON := false
# v11.42 (owner: "I want to go inside the battleship as a mech"): BOARDING. A boardable faction's battleship has parts
# you can shoot off: the SHIELD TOWER on top (its power: down = the shield is off and the open side hangar lets you in),
# the BRIDGE at the front (down = it stops moving) and the TURRETS on its back (all down = its guns stop). With the
# shield down, fly into the side hangar as a MECH: inside (scripts/boarding.gd) their mechs come three at a time, ten
# in all, then the boss; grab the bounty it drops, blow the reactor core (= the battleship is destroyed, like the 35
# nukes) and get out through the hangar before the countdown ends. Solarion first (the owner is in their space).
const BOARDABLE := ["Elyza", "Unity", "Solarion", "Imperium", "Covenant", "Orion", "Savagers", "Liberator"]   # (owner, by voice: "now we could do everyone": every fleet faction; one shared inside in its own colours and mechs)
const BOARD_BAY_REACH := 360.0   # v11.89: 4x with the battleship
#         # m from the side hangar's opening: in you go (as a mech)
const BOARD_MECHS := [3, 10]           # [most at once, in all]
const BOARD_ESCAPE := 90.0             # s to get out after the core blows
const ESCAPE_CLOCK_FONT := 72         # v13.220: the big escape countdown (top centre)
const ESCAPE_CLOCK_RED := 10.0         # s: pulsing and beeping from here
const ESCAPE_CLOCK_WARN := 60.0        # v13.234 (owner): the clock turns red in the last minute (yellow before)
const ESCAPE_FILM_S := 11.0            # v13.220: the escape film: the ship goes up while yours flies clear (s) (v13.234: 8 -> 11, the Death Star finale)
const ESCAPE_FILM_BLASTS := 22          # v13.234: little blasts running over the hull first
const ESCAPE_FILM_RAYS_AT := 4.4        # s: beams of light break out through the hull
const ESCAPE_FILM_BOOM_AT := 6.0        # s: the reactor goes: flash, fireball, shock rings
const ESCAPE_FILM_RAYS := 12
const ESCAPE_FILM_RING_R := 14.0        # the shock ring races out to this many ship radii
const ESCAPE_FILM_SCATTER := 36       # v13.236: fireballs flung out in every direction at the big blast
const ESCAPE_FILM_RING_TILT := 55.0   # v13.236: degrees the fire rings lean off face-on to the camera
const ESCAPE_FILM_FIRE_RING := 28     # v13.236: fire blasts round each step of the ring of fire
const ESCAPE_FILM_RING_S := 3.5         # s: how long the ring takes to fade out
const ESCAPE_FILM_CAM := 30.0         # m: the camera riding ahead of your ship, looking back at it
const ESCAPE_FILM_AWAY := 9000.0       # m from the station when there is no boarded ship out there (tests)
const FLEET_ESCAPE := BOARD_ESCAPE + 300.0   # v13.136 (owner: "the time limit to escape needs 5 min more"): s to get out of a fleet ship
const BOARD_PAY := 9000                # cr for the battleship (v11.70: paid once the wave outside is down)
const BOARD_WAVE := 20                 # v11.70 (owner): the ships waiting outside when you get out
const BOARD_WAVE_AT := [1800.0, 3200.0]   # m from you
const BOARD_BOUNTY_PAY := 3000         # cr for the bounty pilot
const BOARD_GRAB := 26.0               # m: walk the mech up to the bounty pilot to take him
const BOARD_PARTS := {   # part: [enemy kind, where on the hull (x: -1 port .. 1 starboard, y: -1 keel .. 1 top, z: -1 nose .. 1 tail)]
	"tower": ["ship_tower", Vector3(0.0, 1.0, 0.1)],
	"bridge": ["ship_bridge", Vector3(0.0, 0.35, -0.82)],
	"turret_l": ["ship_turret", Vector3(-0.75, 0.75, -0.3)],
	"turret_r": ["ship_turret", Vector3(0.75, 0.75, -0.3)],
}
const BOARD_BAY_AT := Vector3(1.0, 0.0, 0.15)   # the open side hangar (starboard, amidships)

# v11.41 (owner: rival battleships that see each other fight, the fighters swarm out, only while you are near enough to
# see it, "that's how we prevent lag"): in a fleet faction's system (not its capital) the rival's battleship raids now
# and then; seen within FLEET_CLASH_SIGHT of each other while you are within FLEET_CLASH_WATCH, they close to
# FLEET_CLASH_RANGE and trade fire, and launch fighters (the same hangars: 15 out of 90) that dogfight each other.
const FLEET_CLASH_CHANCE := 0.35
const FLEET_CLASH_APART := 16800.0   # v11.89: 4x
#     # m between the two loops' centres
const FLEET_CLASH_SIGHT := 6000.0      # m: the battleships see each other
const FLEET_CLASH_WATCH := 9000.0      # m: you must be this close for the battle to run (out of sight it holds still)
const FLEET_CLASH_RANGE := 1300.0      # m: they close to this and hold, trading fire
const FLEET_CLASH_SPEED_K := 2.0       # x their patrol speed while closing
const FLEET_CLASH_DMG_K := 1.5         # x a turret shot, battleship on battleship (a battle lasts a few minutes)
const FLEET_NPC_HIT := 0.55            # a fighter's shot at a rival ship lands this often
const FLEET_NUKES_TO_KILL := {"battleship": 35, "cruiser": 15, "frigate": 6}
const FLEET_LAUNCH_EVERY := 1.6        # s between launches from one carrier
const FLEET_LAUNCH_WAKE := 9000.0      # m: they launch once you are this close (and fly home when you are further)
const FLEET_LAND_GAP := 60.0           # m from the hull: a fighter flying home lands (v11.39)
# Each faction's battleship (with its cruiser, frigate and two starfighters) patrols round the main station of the
# faction's capital system, not hostile; scan it and 3D VIEW it. They follow one loop, one behind the other.
const FLEET_GUARD_ORBIT := 2600.0      # m from the station
const FLEET_GUARD_SPEED := 30.0        # m/s
const FLEET_GUARD_GAP := [0.0, 0.12, 0.18, 0.01, 0.01]   # radians behind the battleship: battleship, cruiser, frigate, fighters
const FLEET_GUARD_SIDE := [0.0, 0.0, 0.0, 170.0, -170.0]  # m out (+) or in (-) from the loop (the fighters fly beside the battleship)
# ---------------------------------------------------------------- Job V (v1.4r): faction population + reputation
# Faction rosters (data only; the faction records themselves are in scripts/factions.gd).
# THE RULE for every roster (each faction, later each star system or planet): six characters in slots 1..6, and the
# higher the slot the stronger: a better fighter, tougher, harder guns, a little faster, bigger reward.
# Slot 01 is the common soldier (many at once). Slots 02..06 are NAMED, persistent people: never two of the same one at
# once. "bounty": true = can be hunted from a station's BOUNTY board; "sys" = where that bounty hides.
# Source of truth for the Savagers: the owner's "SAVAGERS - Faction Roster, Voice Personas & Fighter Assignments v1".
# Sex, species, name, voice and ship come from THIS data, never from the picture. Voice chat is not built yet: the
# voice_* / *_emotion fields are kept ready for it.
const RANK_HULL_STEP := 0.3      # hull, wings and shield: x (1 + step x (rank - 1))
const RANK_DAMAGE_STEP := 0.18   # gun damage
const RANK_SPEED_STEP := 0.03    # top speed
const RANK_REWARD_STEP := 0.5    # kill reward
const BOUNTY_REWARD := 600       # paid on return: this x rank
const ALT_FIGHTER_CHANCE := 0.25 # how often a character flies an alternate fighter instead of the primary one
const ROSTER_PATROL_SIZE := 2    # ships per patrol in a roster faction's own space (other space keeps 2)
const INCURSION_CHANCE := 0.4    # per visit to a rival's system: one small raiding party is there
const INCURSION_SIZE := 2
const INCURSION_NAMED_CHANCE := 0.15   # that the party is led by slot 02 instead of two common soldiers
const BOUNTY_FACE_PX := 112       # portrait size on the bounty board
const PILOT_POD_LIFE := 100000.0  # a captured-pilot pod never times out
# reputation: one number per rival pair (-100 .. +100). A faction's standing = its base + its side of that number.
const REP_BANDS := [["purple", 75.0], ["blue", 40.0], ["green", 5.0], ["yellow", -20.0], ["orange", -60.0], ["red", -1000.0]]   # standing at or above
const REP_INFO := {
	"purple": {"name": "TRUSTED", "color": Color(0.7, 0.45, 1.0), "hostile": false, "note": "Allied. Best support and access; may fight beside you."},
	"blue": {"name": "FRIENDLY", "color": Color(0.35, 0.65, 1.0), "hostile": false, "note": "Welcomes you. Good mission access."},
	"green": {"name": "ACCEPTED", "color": Color(0.4, 0.95, 0.55), "hostile": false, "note": "Peaceful. Normal access."},
	"yellow": {"name": "CAUTIOUS", "color": Color(1.0, 0.9, 0.35), "hostile": false, "note": "Watching you. Will warn, will not attack on sight."},
	"orange": {"name": "HOSTILE", "color": Color(1.0, 0.6, 0.2), "hostile": true, "note": "Patrols attack on sight."},
	"red": {"name": "HUNTED", "color": Color(1.0, 0.3, 0.25), "hostile": true, "note": "Attacks on sight and sends hunters when you enter their space."},
	"gray": {"name": "ENEMY", "color": Color(0.62, 0.64, 0.68), "hostile": true, "note": "Permanent enemy. No diplomacy."},
}
const REP_LIMIT := 100.0
const REP_REPAIR_UNTIL := 5.0     # v11.55 (owner): Repair Reputation at an ally station lifts you back to this (green), no further
const REP_REPAIR_STEP := 10.0     # standing gained per repair
const REP_REPAIR_BASE := 1500.0   # credits for one step at the green line ...
const REP_REPAIR_SCALE := 40.0    # ... and +100 % for every this many points below it
const REP_FIXER_PER_POINT := 150.0   # v13.321 (owner: "someone in the bar I can pay to fix the reputation, back to neutral;
                                     # you pay more the worse it is"): cr per point below neutral ...
const REP_FIXER_PER_HEAT := 2500.0   # v13.356: what each level of WANTED (the police heat) adds to the Fixer's price
const REP_FIXER_SCALE := 50.0        # ... x (1 + points below / this): the deeper the hole, the dearer each point
const REP_KILL := 1.5            # standing lost with a faction per ship of theirs you destroy, x the pilot's rank
const REP_BOUNTY := 6.0          # extra standing lost when you hand in one of their named pilots
const REP_RIVAL_SHARE := 1.0     # the rival gains this share of what the faction lost (one shared number per pair)
const REP_HUNTER_SIZE := 3       # RED: a hunter group this big meets you when you enter their space
const REP_HUNTER_DIST := 1100.0
# stations and the light beacon
const STATION_MODEL_SCALE := {"savagers_cross_station": 1.45, "HL_STATION_CrossShaped_01": 1.45, "worlds_end_emporium": 1.6, "hollow_requiem": 2.2}   # x the standard station width
# v1.9d Station3D-Retopo v1: the owner's 3D stations (assets/stations3d/<key>.glb with _lod1 / _lod2, one pack each,
# fetched when you enter the system). System -> {catalog station name: model key}; "*" = the system's main station.
# Aurelion and Veranthos keep their station slots; neutral ones are each system's own station; the Living Asteroid
# Base is the Savagers' Raider Outpost (Ravage Major: "built on a chunk of a cracked moon"). Ogden's trading post
# file has not arrived yet, so Ogden keeps its stand-in.
const STATION3D := {
	# (owner: capitals have 2 stations: the Shipyard, Diplomatic Summit and Customs models are kept in art/stations3d)
	"aurelion": {"*": "st3d_aurelion_citadel", "Diplomatic and Trade Hub": "st3d_aurelion_tradehub"},
	"veranthos": {"*": "st3d_veranthos_senate", "Fleet Headquarters": "st3d_veranthos_fleethq"},
	"voidtex": {"*": "st3d_voidtex_crosswind"}, "beta_7": {"*": "st3d_beta7_pathfinder"}, "perimeter": {"*": "st3d_perimeter_picket"},
	"sigma_19": {"*": "st3d_sigma19_deepcut"}, "omega": {"*": "st3d_omega_emporium"}, "foggiest": {"*": "st3d_foggiest_greywhistle"},
	"radiant": {"*": "st3d_radiant_dawnchoir"}, "ravage_major": {"*": "st3d_savagers_asteroid"},
}
const STATION3D_ROAMERS := {"cybernet": [["st3d_cyber_hexdominator", "Hexdominator"], ["st3d_cyber_shardstorm", "Shardstorm"]]}   # roaming Cybermorph battleships: [model key, name]
const STATION3D_SCALE := {"st3d_aurelion_citadel": 1.6, "st3d_veranthos_senate": 1.6, "st3d_veranthos_summit": 1.6}   # (v11.90: every station is 4x now, STATION_GROW)   # x the standard station width (PROVISIONAL; others 1.0)
const STATION3D_DEFAULT_YAW := 180.0  # the file's front (-Z) turned to face the docking approach (+Z)
const STATION3D_YAW := {}             # per-model exceptions (degrees)
const STATION3D_LOD := [10400.0, 28000.0]   # m: LOD0 out to this, LOD1 out to the next, LOD2 beyond
const STATION3D_HIT := 0.42           # bump sphere radius = this x the station's width (a simple collision hull)
const ROAMER_ORBIT := 1700.0          # m: the roaming battleships loop round the main station this far out ...
const ROAMER_SPEED := 22.0            # ... at this speed (m/s) ...
const ROAMER_BOB := 120.0             # ... rising and falling this much
const ROAMER_SCALE := 1.4             # x the standard station width
# v1.9q RETOPO import (owner, Oct 24): 38 stations (12k tris) and 15 planetary buildings (8k tris), static PBR GLBs with
# their file names kept as delivered: assets/stations3d/HL_Station_<Faction>_<Style>_retopo.glb (one pack each, fetched
# when you enter the system) and assets/buildings3d/HL_<Faction>_<CommandCenter|Hangar>_v01_retopo.glb (one pack per
# faction). Textures are imported at 1024 px for phones (the files themselves are untouched).
# Placed by style: Capital = the faction's homeworld (its main station), Military = a frontline / defence system,
# Trade = a hub system, Outpost = a fringe system. Applied after STATION3D, so it wins where both name a slot.
# System -> {"*": main station | catalog station name: second station | "+Name": a station added to the system}.
const RETOPO_STATIONS := {
	"sepheron": {"*": "HL_Station_Covenant_Capital_retopo"},          # Covenant capital
	"valdris": {"*": "HL_Station_Covenant_Military_retopo"},          # borders the Phenom home and Imperium
	"sanctum_major": {"*": "HL_Station_Covenant_Trade_retopo"},       # Sanctuary Station (links to Sigma-19)
	# (v13.01 station rebuild, owner: "st3d_aurelion_citadel for Aurelion ... so exterior and interior match": the Elyza capital
	#  slot is left to STATION3D's st3d_aurelion_citadel; the file HL_Station_Elyza_Capital_retopo is kept, unused here.)
	"velanthos": {"*": "HL_Station_Elyza_Military_retopo"},           # borders the Solrath home and Unity
	"crystara": {"*": "HL_Station_Elyza_Trade_retopo"},               # Elyza's inner hub (4 jump links)
	"malachar": {"*": "HL_Station_Imperium_Capital_retopo"},          # Imperium capital
	"obsidrath": {"*": "HL_Station_Imperium_Military_retopo"},        # Armory, borders the Phenom home and Covenant
	"empire_major": {"*": "HL_Station_Imperium_Trade_retopo"},        # Imperial Customs Station
	"vantara": {"*": "HL_Station_Liberator_Capital_retopo"},          # Liberator capital
	"exodus_point": {"*": "HL_Station_Liberator_Military_retopo"},    # borders the Gadversee home
	"solara": {"*": "st3d_veranthos_customs"},                        # v11.91 (owner): Liberty Hub, Unity, the starting system
	"dreadholm": {"*": "st3d_veranthos_summit"},                      # Orion capital (v11.86 owner: the domed ring; the cobra station is kept for the coming Zards faction)
	"korrath": {"*": "HL_Station_Orion_Military_retopo"},             # Garrison, borders two Savagers systems
	"raptian_major": {"*": "HL_Station_Savagers_Capital_retopo"},     # Savagers capital
	"plundros": {"*": "HL_Station_Savagers_Military_retopo"},         # borders the Cybermorph home and Liberator
	"synthari_capital": {"*": "HL_Station_Solarion_Capital_retopo"},  # Solarion capital
	"techanis": {"*": "HL_Station_Solarion_Military_retopo"},         # borders the Arctides home and Unity
	"crossma_major": {"*": "HL_Station_Solarion_Trade_retopo"},       # Crossma Freeport (4 jump links)
	"kellova": {"*": "HL_Station_Solarion_Outpost_retopo"},           # Cargo Depot on the far edge
	# v13.01 station rebuild (owner: "Use st3d_veranthos_senate for Veranthos ... so exterior and interior represent the same
	# station"): Veranthos' main station is no longer the generic Unity capital shape; STATION3D's st3d_veranthos_senate shows.
	# (HL_Station_Unity_Capital_retopo stays in the build, unused here, for rollback.)
	"federis": {"*": "HL_Station_Unity_Military_retopo"},             # borders two Solarion systems
	"aurentum": {"*": "HL_Station_Unity_Trade_retopo"},               # has the Trade Dock
	"void_system": {"*": "HL_Station_Solrath_Capital_retopo", "Gate Anchor": "HL_Station_Solrath_Military_retopo"},
	"kronos": {"*": "HL_Station_Arctides_Capital_retopo", "+Arctides Military Station": "HL_Station_Arctides_Military_retopo"},
	"cynthara": {"*": "HL_Station_Gadversee_Capital_retopo", "+Gadversee Military Station": "HL_Station_Gadversee_Military_retopo"},
	"cybernet": {"*": "HL_Station_Cybermorphs_Capital_retopo", "Signal Relay": "HL_Station_Cybermorphs_Military_retopo"},
	"noctyra": {"*": "HL_Station_Phenom_Capital_retopo", "+Phenom Military Station": "HL_Station_Phenom_Military_retopo"},
	"genesis": {"*": "HL_Station_Kaijurai_Capital_retopo", "+Kaijurai Military Station": "HL_Station_Kaijurai_Military_retopo"},
	"rimgate": {"*": "HL_Station_Unclaimed_Capital_retopo"},          # neutral: between the Elyza and Unity capitals
	"farreach_outpost": {"*": "HL_Station_Unclaimed_Military_retopo"},  # neutral: borders the void and Elyza
	"void_1": {"*": "HL_Station_Unknown_Capital_retopo"},             # unknown space (the void systems)
	"void_3": {"*": "HL_Station_Unknown_Military_retopo"},
}
const RETOPO_STYLE_SCALE := {"Capital": 1.6, "Military": 1.15, "Trade": 1.3, "Outpost": 0.9}   # x the standard station width
const RETOPO_ADDED_DIST := 9600.0   # v11.90: 4x with the stations
#    # m: an added station sits this far from the main one
# Planetary buildings: homeworld system -> faction. Its Command Center and Hangar stand on the system's main planet.
const RETOPO_BUILDINGS := {"sepheron": "Covenant", "aurelion": "Elyza", "malachar": "Imperium", "vantara": "Liberator",
	"dreadholm": "Orion", "raptian_major": "Savagers", "synthari_capital": "Solarion", "void_system": "Solrath", "veranthos": "Unity"}
# v11.91 (owner's Tripo bases, approved Nov 4): which bases stand on which world (system id -> [[file, name, side]]).
# side: "hostile" (attackable nest, gun batteries beside it) / "friendly" / "neutral".
const PLANET_BASES := {
	"solara": [["HL_Base_Unity_ResearchDome", "New Terra Research Dome", "neutral"]],
	"veranthos": [["HL_Base_Unity_Capitol", "Veranthos Capitol", "neutral"], ["HL_Base_Unity_Hangar", "Senate Hangar", "neutral"]],
	"dreadholm": [["HL_Base_Orion_RingSpire", "Ring Spire", "friendly"], ["HL_Base_Orion_FieldDepot", "Magma Field Depot", "friendly"]],
	"raptian_major": [["HL_Base_Savagers_ScrapYard", "Scrap Yard", "hostile"], ["HL_Base_Savagers_WarCamp", "War Camp", "hostile"]],
	"noctyra": [["HL_Base_Phenom_CrystalGate", "Crystal Gate", "hostile"]],
	"genesis": [["HL_Base_Kaijurai_SpikeHive", "Spike Hive", "hostile"]],
	"synthari_capital": [["HL_Base_Solarion_SunTemple", "Sun Temple", "neutral"], ["HL_Base_Solarion_TradeYard", "Trade Yard", "neutral"]],
	"vantara": [["HL_Base_Liberator_Outpost", "Liberator Outpost", "friendly"]],
	"sepheron": [["HL_Base_Covenant_Sanctum", "Covenant Sanctum", "friendly"]],
	"malachar": [["HL_Base_Imperium_Bastion", "Imperium Bastion", "hostile"]],
	"aurelion": [["HL_Base_Elyza_CrystalCourt", "Crystal Court", "neutral"]],
}
const BASE_WIDTH := 260.0        # m across
const BASE_PAD_R := 230.0        # v11.92: m: the flat land pad under a base (blends out to 1.8x); its parts stand on its edge
const BASE_PAD_MIN_H := 8.0      # m: a pad never sits lower than this (above the sea: an island in the ocean)
const BUNKER_WIDTH := 120.0     # v11.96: m: a bunker entrance (a facility without a faction base over it)
## v12.88 (owner: "those garages, those are facilities on the planet terrain"): what a facility's main building can be,
## [file in assets/bases3d, width x BUNKER_WIDTH]: the bunker tower or one of the three Tripo garages (HL_MECH_* files
## that were not mechs: tools/tripo_import.py, then shipkit repack to ~20-34k tris and 1024 px textures).
const FACILITY_ONE_ASSET := "HL_Asset_BunkerPillar"   # v13.384: every planet facility is this one building (no gun-battery wings); "" = the old compound
const FACILITY_ONE_W := 170.0   # m across, the same at every facility
const FACILITY_MAIN := [["HL_Asset_BunkerPillar", 1.0], ["HL_FAC_Garage_ArticulatedLegs", 1.5], ["HL_FAC_Garage_HeavyRectangular", 1.7], ["HL_FAC_Garage_WarframeBlock", 1.4]]
const DOCK_FILM := 4.6           # v13.391 (owner: "a good cut scene when we dock, so that it already loads"): s of the docking film (0 = the old quick fly-in)
const DOCK_FILM_CUT := 0.5       #   share of it on shot A (the camera beside the lane), then shot B (behind your ship into the bay)
const DOCK_FILM_FADE := 0.9      #   s the screen closes at the end
const DOCK_FILM_ALONG := 70.0   #   shot A's camera waits by the docking door: m out from it along your run
const DOCK_FILM_SIDE := 45.0     #   m to the side of the lane
const DOCK_FILM_UP := 12.0       #   m up
const DOCK_FILM_LOOK := 0.0      #   it looks at your ship (0) or this far toward the door
const DOCK_FILM_FOV_A := 30.0    #   its lens (narrow far out, widening as you come in)
const DOCK_FILM_BACK := 24.0     #   shot B: m behind your ship (closing in as you go through the doors)
const DOCK_FILM_FOV := 62.0
const DOCK_ROOM_WAIT := 1.5      # s more (most) behind the black for the room picture on a slow phone
const DOOR_FILM_IN := 2.2       # v13.333 (owner: "a camera cutscene to hide the loading"): s the camera sweeps in to a door before it closes
const DOOR_FILM_OUT := 2.6      # s it pulls back out to your ship when you come out
const DOOR_FADE := 0.5          # s the screen takes to close
const DOOR_FILM_STOP := 70.0    # m short of the door the camera stops
const FACILITY_EXIT_CHASE := true   # v13.333 (owner, "maybe"): out of a base you broke into, its ships come after you (false: switch off)
const FACILITY_CHASERS := 4
const FACILITY_LOAD_WAIT := 150.0  # v13.314: s the INFILTRATE loading screen waits for the downloads before giving up (back to the world)
const BASE_INSIDE_K := 0.8         # v13.314: this deep inside a base's box (x/z share) and you're put back outside
const BASE_OUT_GAP := 30.0         # m outside its edge, and half that above the ground
const FACILITY_NEAR := 140.0    # m from a facility: INFILTRATE shows (v12.33 owner: "close to the facility, standing next to it"; was 420)
const FACILITY_HIGH := 70.0     # m above it at most
# v12.2 (owner): the super's colours: primary when few hostiles are on you, primary and secondary when many
const SUPER_PRIMARY := [Color(1.0, 0.15, 0.15), Color(0.2, 0.45, 1.0), Color(1.0, 0.9, 0.15)]
const SUPER_SECONDARY := [Color(0.7, 0.2, 1.0), Color(0.2, 1.0, 0.35), Color(1.0, 0.55, 0.1)]
const SUPER_MANY := 4          # this many hostiles engaged or more: all six colours
const SUPER_CYCLE_HZ := 1.6    # how fast the colours run through the beam
const SUPER_WAVE_R := 120.0    # how far the shock rings burst out
const SIDESTEP_SPEED := 160.0   # v12.2: m/s added sideways by SIDESTEP
const SIDESTEP_CD := 1.2
# v13.663 (owner: "I have a missing slot there, that's supposed to be the flash skip"; Bible: "a quick lightning dash forward or
# to the side ... goes in the empty slot on the move bar"): FLASH SKIP, the button under TRACTOR.
const FLASH_TIME := 0.16
const FLASH_CD := 0.8
const FLASH_SPEED := 260.0         # m/s on your feet or in the mech (about 40 m; inside a ship too)
const FLASH_SPEED_SHIP := 1100.0   # m/s flying the ship (about 175 m)
const UI_GLOW_S := 9.0             # s a button glows when Aurora points at it
# the flight console's buttons: id -> [the name on it, what it does]. Aurora reads these and can make each one glow.
const UI_TIPS := {
	"fire": ["FIRE", "turns your guns on; tap again to turn them off."],
	"slot_0": ["MISSILE 1", "fires the weapon in slot 1, your light missiles unless you swapped it in the START menu."],
	"slot_1": ["MISSILE 2", "fires the weapon in slot 2, super missiles unless you swapped it in the START menu."],
	"slot_2": ["MINE", "drops the weapon in slot 3, a mine unless you swapped it in the START menu."],
	"thrust": ["THRUST", "hold it for a burst of speed. In the mech it is BOOST, and on the ground it is JUMP; push the stick as well to dash."],
	"flash": ["FLASH SKIP", "a quick lightning dash the way the left stick leans, forward if you leave it alone."],
	"tractor": ["TRACTOR", "pulls in loot, pods and hostages."],
	"cutter": ["CUTTER", "cuts through orange wreckage: set one point, then a second across it."],
	"form": ["TRANSFORM", "changes between ship and mech."],
	"shield": ["SHIELD REPAIR", "uses a charge to refill your shield."],
	"repair": ["HULL REPAIR", "uses a repair kit to mend your hull."],
	"spare_l": ["SHIELD", "holds up a shield: shots from in front stop on it, and in the ship you can ram fighters with it."],
	"kill": ["ENGINE KILL", "cuts the engine so you drift and can turn freely."],
	"stop": ["STOP", "brings you to a full stop."],
	"warp": ["WARP", "starts the warp drive in the ship. In the mech this button is RUN."],
	"cloak": ["CLOAK", "hides you, but your weapons and warp go offline."],
	"view": ["COCKPIT", "switches between the cockpit and the view from behind."],
	"ground": ["GROUND", "lands you and turns walking on or off."],
	"sidestep": ["SWORD", "swings your sword; hold it to lock on."],
	"special": ["SUPER", "your special move. It fills as you fight and is locked inside a ship."],
	"goto": ["GO TO", "flies you to your waypoint."],
	"radar": ["MAP", "the radar in the middle; tap it to open the map."],
	"log": ["COMMS", "opens your contacts so you can call someone."],
	"start": ["START", "pauses the game: weapon slots and abilities."],
}
# v12.15 (owner): the mech's LASER SHIELD (the spare button) and SWORD (SIDESTEP in the mech)
const LSHIELD_COLOR := Color(1.0, 0.78, 0.25, 0.55)   # v13.143 (owner): gold plates (was a blue glow)
const LSHIELD_SIZE := Vector2(6.4, 8.0)               # m wide, tall (v13.143: a little smaller)
const LSHIELD_SIDES := 6       # v13.143 (owner): a low-poly 6-sided shield of plates with gaps, one mesh
const LSHIELD_GAP := 0.07      # share of the radius left open between the plates
const LSHIELD_DIST := 4.2                              # m out from the mech's middle
const LSHIELD_Y := 0.5
const LSHIELD_MECH_H := 13.0      # v13.169: the mech the shield is sized for; the pilot gets it scaled to his own height
const LSHIELD_PILOT_Y := 0.55     # out of the mech: its middle at his chest (share of his height above his feet)
const PILOT_FEET_BELOW := 6.0     # the pilot rig's feet sit this far under the player node (as the mech's do)
const LSHIELD_COVER := 0.35                            # shots coming from within ~70 deg of where it faces are stopped
const LSHIELD_SWING := 6.0                             # how fast it swings front <-> left (1 / s)
const LSHIELD_AFTER_SHOT := 0.6                        # s it stays on the left after a shot
const SWORD_DASH_SPEED := 160.0                        # m/s the lock-on dash (v12.51: was 300, too fast)
const SWORD_DASH_TIME := 0.45
const SWORD_COMBO := 4                                 # slashes in a forward dash
## v12.25 (owner: "a building mold ... materials just like Minecraft ... a button on the top that says BUILD"): BUILD
## (top bar; the mech on a planet) swaps FIRE for PLACE and shows the material slots. The sword cuts wood (it doesn't set
## it alight) and breaks stone and harder rock into them; only building materials are kept: no sand or dirt, and no
## water or lava. A placed block goes where the crosshair meets the ground or another block (it falls if nothing holds it).
## v12.31 (owner: "I don't want the Minecraft build ... take that out ... more focused on just the gameplay and the
## destruction"): BUILD mode is off: no BUILD button, no material slots, nothing collected. The sword still cuts.
const BUILD_ON := false
## v12.32 (owner: "never a situation where I'm in a pitch black area"): light you carry (space.gd _update_lamp)
const LEVEL_LIGHTS := 6      # v12.35: level lamps on at once inside a ship / base (the nearest; WebGL can't take ~120)
const LAMP_BOARD := 1.2        # always on you inside a ship or base
const LAMP_SURFACE := 0.35     # on a world (night, caves)
const LAMP_SHIELD := 2.6       # more with the shield up (blue)
const LAMP_FLASH := 3.5        # the sword's flash on a swing / hit
const LAMP_RANGE := 55.0
const LAMP_UP := 5.0
const LAMP_BOLT_LIGHTS := 6    # your laser bolts that carry a light at once (phones: kept few)
const LAMP_BOLT_ENERGY := 2.2
const LAMP_BOLT_RANGE := 22.0
const LAMP_FIRES := 4          # lights on the nearest burning blocks
const LAMP_FIRE_ENERGY := 2.4
const LAMP_FIRE_RANGE := 30.0
const BUILD_MATS := ["stone", "wood", "obsidian", "gold", "diamond"]
const BUILD_SLOTS := 9               # slots on the bar (the rest wait for new materials)
const BUILD_REACH := 60.0            # m along the crosshair
const BUILD_MAT_COLOR := {"stone": Color(0.55, 0.56, 0.6), "wood": Color(0.45, 0.3, 0.18), "obsidian": Color(0.16, 0.12, 0.22), "gold": Color(1.0, 0.8, 0.2), "diamond": Color(0.55, 0.95, 1.0)}
const SWORD_CUTS := ["stone", "wood", "obsidian", "gold", "diamond", "leaf", "leaf2", "vine", "frond", "glow", "bloom"]   # what the blade cuts (it bounces off dirt and sand)
const SWORD_HARVEST_MAX := 6         # layers one slash takes
const SWORD_COMBO_GAP := 0.11                          # s between them
const SWORD_SIDE_SPEED := 120.0   # (v12.51: was 220, too far)
const SWORD_SIDE_TIME := 0.32
const SWORD_SPIN_TIME := 0.7
const SWORD_SPIN_HITS := 3
const SWORD_SEEK_MAX := 6.0                            # s the lock-on dash may run
const SWORD_SEEK_GAP := 0.14                           # s between spinning hits
const SWORD_HOLD := 0.35                               # s held before it starts locking on
const SWORD_LOCK_EVERY := 0.3                          # s per extra lock
const SWORD_MAX_LOCKS := 3   # (v12.55 owner: "lock on 3 targets")
const SWORD_LOCK_RANGE := 700.0
const SWORD_LOCK_CONE := 0.35                          # ahead (dot)
const SWORD_REACH := 16.0                              # m the blade reaches
const DODGE_TIME := 0.42      # v12.55: s the dodging roll (and the ship's evade) keeps you from being hit
const DODGE_DIST := 42.0      # m the roll carries you sideways
const EVADE_HIDE := 0.22      # s the ship vanishes in its evade
const SHIP_BURST_SPEED := 520.0   # m/s the ship's light burst
const SHIP_BURST_TIME := 0.35
const BOOMER_SPEED := 260.0   # m/s the thrown sword
const BOOMER_REACH := 180.0   # m out (no locks) before it turns back
const BOOMER_LIFE := 4.0      # s at most
const SWORD_FLIP_TIME := 0.6                           # v12.51 (owner): the somersault jump attack (forward held, or in the speed run)
const SWORD_FLIP_DIST := 40.0                          # m it carries you (more if you're already running faster)
const SWORD_FLIP_HEIGHT := 14.0                        # m over the deck at the top
const SWORD_BACKFLIP_DIST := 26.0                      # v13.158: m the backflip attack carries you back
const SWORD_COMBO_TIMES := [0.38, 0.38, 0.55]          # v13.158: s per swing of the tap combo (the third, the finisher)
const SWORD_LUNGE_MULT := 2.5                          # v13.158: a target this many reaches away is lunged at
const SWORD_CONE := 0.2
const SWORD_DMG_MULT := 1.0                            # x a light missile hit
const SWORD_BLADE_LEN := 9.0
const SWORD_HAND := Vector3(3.2, 1.0, -1.0)            # where the blade sits on the mech
const SHIP_DECK_LEVEL := 2                             # v12.18: an enemy battleship's deck plan size (1-4; +1 on a mission ship)
const BOARD_MAX_SPEED := 110.0                         # m/s top speed inside a battleship (a ship can't punch through the walls)
const BUNKER_WALK_W := 0.85   # v12.3: a bunker's walkway sections, in bunker widths (long side)
const FORT_RADIUS := 1.45     # v12.2: a bunker fort's corners sit this many bunker widths from its middle
const FORT_GATE_W := 0.9      # the gate tower, in bunker widths
const FORT_TOWER_W := 0.55    # a corner tower
const FORT_WALL_H := 0.32     # the walls' height, in bunker widths
const DISTURBANCE_STATION_GAP := 40000.0   # v12.6: a disturbance cloud's edge stays this far from every station (m)
const BORDER_GLITCH_OUT := 1.6    # v12.4 (owner): crossing a border: static, the lines zoom up and fade, white (s)
const BORDER_GLITCH_BACK := 1.1   # the static comes back and the picture fixes itself on the other side (s)
const BORDER_MARGIN := 0.25   # v12.3: map squares kept clear inside the border squares (nothing but clouds out there)
const UNKNOWN_KAIJU_MULT := 3.0   # v12.3 (owner: "high level areas ... like level 3 fighters"): Kaijurai in the uncharted areas are 3x as tough
const STATION_INFIL_LEVEL := 3   # v11.99: an alien station is infiltrated as a level 3 facility
## v13.239: the facilities' own three floors (tools/trace/facility_v1), by difficulty; a site picks one by its name
# v13.315 (owner: "Capital City: the towers ... a dock on top of each building, you eject from the top and enter; one
# building loaded at a time, any building you enter could be a different one"): the city towers' ten floors
# (tools/trace/tower_v1), one picked per tower; you land on its roof and INFILTRATE (pack "towers")
const TOWER_DECKS := ["res://assets/facilities/tower_nt_1.json", "res://assets/facilities/tower_nt_2.json", "res://assets/facilities/tower_nt_3.json",
	"res://assets/facilities/tower_nt_4.json", "res://assets/facilities/tower_nt_5.json", "res://assets/facilities/tower_nt_6.json"]
const TOWER_ROOF_HIGH := 60.0   # m over a tower's roof at most to INFILTRATE it
const FACILITY_DECKS := {1: ["res://assets/facilities/facility_d1_a.json", "res://assets/facilities/facility_d1_b.json", "res://assets/facilities/facility_d1_c.json", "res://assets/facilities/facility_d1_d.json", "res://assets/facilities/facility_d1_e.json"], 2: ["res://assets/facilities/facility_d2_a.json", "res://assets/facilities/facility_d2_b.json", "res://assets/facilities/facility_d2_c.json", "res://assets/facilities/facility_d2_d.json", "res://assets/facilities/facility_d2_e.json"], 3: ["res://assets/facilities/facility_d3_a.json", "res://assets/facilities/facility_d3_b.json", "res://assets/facilities/facility_d3_c.json", "res://assets/facilities/facility_d3_d.json", "res://assets/facilities/facility_d3_e.json"], 4: ["res://assets/facilities/facility_d4_a.json", "res://assets/facilities/facility_d4_b.json", "res://assets/facilities/facility_d4_c.json", "res://assets/facilities/facility_d4_d.json", "res://assets/facilities/facility_d4_e.json"], 5: ["res://assets/facilities/facility_d5_b.json", "res://assets/facilities/facility_d5_c.json", "res://assets/facilities/facility_d5_d.json", "res://assets/facilities/facility_d5_f.json", "res://assets/facilities/facility_d5_h.json", "res://assets/facilities/facility_d5_k.json", "res://assets/facilities/facility_d5_l.json", "res://assets/facilities/facility_d5_m.json", "res://assets/facilities/facility_d5_n.json", "res://assets/facilities/facility_d5_p.json"]}   # (v13.244: the facility maps built so far (30 of 30); a download pack per level)
const NUKE_FILM_S := 10.0          # v13.241: the mushroom cloud film over a blown base (s)
const NUKE_FILM_HEIGHT := 4.5      # its column: this many base half-widths high
const NUKE_FILM_RING := 14.0       # its shock ring races out to this many half-widths
const NUKE_FILM_BACK := 9.0        # the camera holds this many half-widths back
const START_DOCKED := true         # v13.258 (owner): a returning pilot opens the game in their quarters, docked where they left off
const NO_STATION_STANDIN := true   # v13.258 (owner): no small stand-in station while a station's own model loads
const ENEMY_BASE_SHIELDS := true   # v13.257 (owner): every hostile base on a world is shielded (shoot its generator, then INFILTRATE), no job needed
const SHIELD_SHELLS := true        # v13.256 (owner): shielded bases and boardable ships wear a blue shell the shape of the model
const SHELL_GROW_BASE := 5.0       # m: how far the shell stands off a base's walls
const SHELL_GROW_SHIP := 7.0       # m: off a battleship's hull
const SHELL_GROW_PLAYER := 0.7     # v13.362: off your own ship or mech (its shield skin, lit when hit)
const BOUNTY_ON_PLANET := true    # v13.261 (owner): some bounty targets have gone to ground on the system's world
const BOUNTY_PLANET_SHARE := 0.5   # the share of bounties that are down on the planet
const BOUNTY_PLANET_MECHS := [2, 3]
## v13.384 (owner, Dec 2: "battling two battleships, one after the next ... they should be apart and higher in the air,
## above the city"; "too many red targets at once ... lag"): an invasion's battleships over a world sit side by side this
## far apart (m, centre to centre) and this high over the ground at the point; each keeps at most this many of its
## fighters out at once, and a wave on a world has at most BOUNTY_PLANET_LIVE fighters in the air (the rest come later).
const PLANET_BS_GAP := 3600.0
const PLANET_BS_ALT := 1800.0
const PLANET_CARRIER_OUT := 2
const BOUNTY_PLANET_LIVE := 6    # v13.267 (owner: "very laggy"): fighters of a planet bounty's wave in the air at once (the rest come as reinforcements)   # their mechs on the ground at the first / last point
const CREW_ROUTINES := true        # v13.262 (owner: "the Sims engine"): crew walk between work spots on their deck
const CREW_GENERIC := 4           # crew at work on a deck whose faction has no crew pictures yet (its own people in gear)
const CREW_ARMED := 0.2           # the share of them who pull a gun on an alarm
const CREW_ROUTE_DEPTH := 5        # their work spots are up to this many doors from their own room
const CREW_WORK := [6.0, 14.0]     # seconds they work at a spot
const CREW_DOOR_STEP := 22.0      # m: they line up this far in front of a door, then walk through it
const CREW_REACH := 10.0           # m: a door or spot reached
const CREW_COWER_Y := 0.6          # on an alarm they crouch (their standee this tall)
const CREW_PLEA_R := 90.0          # m: they plead when you come this close on an alarm
const PART_PRICE_K := 0.3      # v13.268: one part on its own costs this share of its whole frame / ship
const PART_PRICE_MIN := 250
const PART_CARDS := true
const WEAPON_SIDE_PICS := true   # v13.269 (owner: "weapons from the side"): weapon cards show their 3D model from the side
const PART_SHIPS := ["cadet", "ranger", "lancer", "elyza", "hauler"]   # v13.268: the ships whose parts are always on sale (plus any you own)        # v13.268 (owner): parts shown as picture cards (EQUIP / BUY & EQUIP / UNEQUIP)
const WARP_OLD_BULGE := false   # v13.533: the old plain glow ball behind the ship while the warp spools (replaced by the booster flame)
const MECH_HEADS := true        # v13.266 (owner): the mech's head is its own part (another frame's head on yours)
## v13.570 (owner: "we're not gonna customize mechs or ship parts ... shelf that idea, shelf those codes"): part swapping
## is SHELVED: every mech and ship is its whole self. The code stays (mech_parts.gd, ship_parts.gd, the part cards);
## true brings it all back. (The older tests of it switch it on for themselves.)
static var PART_SWAPPING := false
const SHIP_PARTS := true        # v13.266 (owner): swap your ship's cockpit, body, wings and tail for those of other ships you own
const FACTION_PANELS := true    # v13.265 (owner): each faction's ships, stations and facilities wear their own wall panels
const MAP_ICONS := true         # v13.264 (owner): the deck plan's icons (lifts, card pads, terminals, the way out) and their key
const PILOT_PARKOUR := true      # v13.263 (owner: "Titanfall: wall-running and grapple, the booster only a certain amount")
const WALLRUN_REACH := 7.0       # m: a wall this close at the pilot's side can be run
const WALLRUN_MIN := 6.0         # m/s: running (the pilot runs about 7 m/s)
const WALLRUN_TIME := 1.8        # s on one wall
const WALLRUN_GRAV := 0.12       # gravity while on the wall (a slow slide)
const WALLJUMP_PUSH := 26.0      # m/s off the wall
const JET_BURST := 22.0          # m/s up per booster burst in the air
const JET_BURST_COST := 0.34     # share of the booster pack a burst uses (about three, then land or run a wall)
const JET_REFILL := 2.5          # s on the ground (or a wall) to refill it
const GRAPPLE_RANGE := 160.0     # m
const GRAPPLE_SPEED := 70.0      # m/s pulled in
const GRAPPLE_TIME := 3.0        # s at most
const RAID_BASES := true            # v13.241 (owner): planet RAID jobs: a bunker base placed when you take the job
const RAID_MIN_DOCK := 3000.0       # m: a raid base is at least this far from every port on the world
const RAID_EDGE := 600.0            # m in from its tile's edges
const RAID_HP := [0.0, 6000.0, 9000.0, 12000.0, 16000.0]        # the base's hull by level (half of it down: its shield generator is gone)
const RAID_SHIELD := [0.0, 3000.0, 4500.0, 6000.0, 8000.0]      # its shield by level
const RAID_GUARDS := [0, 4, 6, 8, 10]                           # its guard mechs by level (the higher levels bring a boss)
const FACILITY_PAY := 3500      # cr x difficulty for clearing a facility
const BASE_PART_WIDTH := 45.0    # m: a gun battery / generator beside a hostile base
const BASE_SPOTS := [Vector2(700.0, 500.0), Vector2(-750.0, 450.0), Vector2(150.0, 900.0), Vector2(-500.0, -800.0)]   # (4: up to 4 facilities a world)   # sector-local x, z (clear of the Command Center and Hangar)
const BUILDING_KINDS := ["CommandCenter", "Hangar"]   # Imperium, Liberator and Solrath have no Hangar file yet
const BUILDING_WIDTH := {"CommandCenter": 170.0, "Hangar": 140.0}   # m across (the landing pad is 180 m)
const BUILDING_SPOT := {"CommandCenter": Vector2(-150.0, -420.0), "Hangar": Vector2(180.0, -400.0)}   # m from the sector centre (x east, z south)
const BUILDING_YAW := {"CommandCenter": 180.0, "Hangar": 180.0}   # the file's front (-Z) turned to face the sector centre
const BUILDING_SINK := 2.0            # m pushed into the ground so no corner floats on a slope
const BUILDING_SEARCH_STEP := 160.0   # m between candidate sites when looking for flat ground ...
const BUILDING_SEARCH_STEPS := 6      # ... this many steps each way round the wanted spot
const BUILDING_GAP := 40.0            # m kept clear between the two buildings
const BUILDING_PROBES := [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]   # footprint samples (x half-width)
const BUILDING_FLAT_OK := 45.0        # m: the test accepts this much rise under a footprint (hilly worlds)
const STATION_WALK := true         # v13.167: WALK THE STATION on every station (its calm deck; the alarm flips the same deck)
const HULL_MAX_TRIS := 120000   # v13.236: a real-shape hull takes up to this many triangles (a heavier model uses its lighter LOD)
const HULL_SHAPES := true          # v13.167: stations and fleet ships collide by their real shape (false: the old outer box)
const RETOPO_BOX_PAD := 8.0           # m: the ship's own size added to a model's collision box
static func is_st3d(model: Variant) -> bool:
	var m := str(model)
	return m.begins_with("st3d_") or m.begins_with("HL_Station_")
## Station width multiplier for a 3D station model (the RETOPO set by its style, the older set from STATION3D_SCALE).
const STATION_GROW := 8.0   # v11.90 (owner: every station 4x, with the 4x battleships): was 2.0
#  # v10.6 (owner: "stations need to be bigger, twice the size"): every 3D station model
static func st3d_scale(key: String) -> float:
	if STATION3D_SCALE.has(key): return float(STATION3D_SCALE[key]) * STATION_GROW
	if key.begins_with("HL_Station_"):
		for st in RETOPO_STYLE_SCALE:
			if key.find("_%s_" % st) >= 0: return float(RETOPO_STYLE_SCALE[st]) * STATION_GROW
	return STATION_GROW
static func building_file(faction: String, kind: String) -> String:
	return "res://assets/buildings3d/HL_%s_%s_v01_retopo.glb" % [faction, kind]
const BEACON_SYSTEMS := ["solara"]   # extra systems with a light beacon in their nebula (every roster-faction hideout system has one)
const BEACON_FACTIONS := ["Savagers"]
const BEACON_SIZE := 150.0           # width of the beacon station
const BEACON_LAMP_Y := 0.33          # lamp height on the model (model is 1.0 wide, centred)
const BEACON_LIGHT_COLOR := Color(1.0, 0.93, 0.72)
const BEACON_LIGHT_RANGE := 1100.0   # how far the lamp lights ships, rocks and the station itself
const BEACON_LIGHT_ENERGY := 6.0
const BEACON_GLOW_SIZE := 620.0      # the bright halo that lights up the cloud around it
const BEACON_GLOW_ALPHA := 0.9
const BEACON_CORE_SIZE := 120.0      # the bright star at the lamp itself
const BEACON_PULSE := 0.25           # share of the brightness that breathes
const BEACON_PULSE_RATE := 0.7       # breaths per second (x TAU)
const BEACON_PUFFS := 7              # lit cloud puffs round the lamp
const BEACON_PUFF_ALPHA := 0.22
const BEACON_HAZE_CLEAR := 0.75      # next to the lamp the nebula haze on screen thins by this share and takes the lamp's colour
const BUOYS_PER_CLOUD := 12         # v10.4 (owner: beacons in the clouds to show direction): buoys in a line through every cloud
const BUOY_LIGHTS_INSIDE_ONLY := true   # v13.568: buoy lights are hidden until you are inside their cloud
const BUOY_REACH := 0.92             # the line starts / ends this share of the cloud's radius out from its middle
const BUOY_GLOW := 380.0             # the halo of a buoy light (m); far off it never shrinks below a small dot (shader)
const BUOY_SIZE := 45.0              # the owner's beacon model under each buoy light (m wide)
const BUOY_LOW_GLB := "res://assets/structures/light_beacon_buoy_low.glb"   # v13.389 (owner: "fix the lag"): the far copy (1,500 triangles, colours baked in)
const BUOY_NEAR := 4000.0            # v13.389: buoys closer than this (m) are the full model
const LANE_RING_NEAR := 9000.0       # v13.389: lane rings closer than this (m) are the full ring; the rest a light copy
const LANE_RING_FAR_SEGS := 8        # v13.389: pieces round the light ring
const LOD_SWAP_EVERY := 0.4          # v13.389: s between near / far checks
const BUOY_PULSE_RATE := 0.5         # how fast the pulse runs along the line toward the way out
const BUOY_LIGHT_RANGE := 900.0      # next to a buoy its light thins the haze ...
const BUOY_HAZE := 0.6               # ... by up to this share of the big beacon's effect
const BEACON_SENSOR_HELP := 0.7      # ... and the sensors get this share of their range back
static var ROSTERS: Dictionary = RosterData.merged(ROSTERS_CORE)   # v1.4w: Savagers (below) + the seven casts in roster_data.gd
const ROSTERS_CORE := {
	"Savagers": {"leader": "Dreadmaw", "pilots": [
		{"character_id": "savagers_01_soldier", "id": "savagers_01", "slot": 1, "rank": 1, "unit": "SV-01", "name": "Soldier", "type": "Level 1 Grunt", "role": "Common Soldier",
			"sex": "male", "species": "Human", "persona": "obedient, aggressive, low-rank thug, disposable but dangerous in groups",
			"voice_id": "savagers_01_soldier", "voice_sex": "male", "voice_persona": "male, filtered helmet voice", "normal_emotion": "alert / rough / militarized", "damaged_emotion": "panicked / angry / breathless", "critical_emotion": "panicked / desperate",
			"fighter_primary": "scrapfang", "fighter_alternates": [], "spawn_weight": 70.0, "named_unique": false, "bounty": false,
			"voice": 0.8, "female": false, "hurt": "...Still breathing..."},
		{"character_id": "savagers_02_jackal", "id": "savagers_02", "slot": 2, "rank": 2, "unit": "SV-02", "name": "Jackal", "type": "Level 2 Raider", "role": "Raider",
			"sex": "male", "species": "Hyena Alien", "persona": "mocking, feral, reckless, enjoys chasing prey",
			"voice_id": "savagers_02_jackal", "voice_sex": "male", "voice_persona": "male", "normal_emotion": "raspy / taunting / laughing", "damaged_emotion": "enraged / snarling", "critical_emotion": "snarling / cornered",
			"fighter_primary": "scrapfang", "fighter_alternates": ["redclaw"], "spawn_weight": 12.0, "named_unique": true, "bounty": true, "sys": "derelicta",
			"voice": 0.7, "female": false, "hurt": "...I'll chew through you..."},
		{"character_id": "savagers_03_razor", "id": "savagers_03", "slot": 3, "rank": 3, "unit": "SV-03", "name": "Razor", "type": "Level 3 Assault Raider", "role": "Assault Raider",
			"sex": "female", "species": "Human", "persona": "arrogant, violent, bold, intimidation-driven",
			"voice_id": "savagers_03_razor", "voice_sex": "female", "voice_persona": "female", "normal_emotion": "sharp / cocky / aggressive", "damaged_emotion": "furious / wounded", "critical_emotion": "furious / desperate",
			"fighter_primary": "redclaw", "fighter_alternates": ["scrapfang"], "spawn_weight": 6.0, "named_unique": true, "bounty": true, "sys": "plundros",
			"voice": 1.15, "female": true, "hurt": "...That all you got?.."},
		{"character_id": "savagers_04_veil", "id": "savagers_04", "slot": 4, "rank": 4, "unit": "SV-04", "name": "Veil", "type": "Level 4 Ace Pilot", "role": "Ace Pilot",
			"sex": "female", "species": "Human", "persona": "cool, focused, dangerous, observant, calculating",
			"voice_id": "savagers_04_veil", "voice_sex": "female", "voice_persona": "female, low, precise outlaw pilot", "normal_emotion": "calm / low / precise", "damaged_emotion": "cold anger / strained", "critical_emotion": "strained / desperate",
			"fighter_primary": "redclaw", "fighter_alternates": ["ironhowl"], "spawn_weight": 5.0, "named_unique": true, "bounty": true, "sys": "scavaris",
			"voice": 0.95, "female": true, "hurt": "...Not finished..."},
		{"character_id": "savagers_05_brakk", "id": "savagers_05", "slot": 5, "rank": 5, "unit": "SV-05", "name": "Brakk", "type": "Level 5 Lieutenant", "role": "Enforcer Lieutenant",
			"sex": "male", "species": "Human-Hybrid", "persona": "brutal, tactical, loyal to the boss, intimidating",
			"voice_id": "savagers_05_brakk", "voice_sex": "male", "voice_persona": "male", "normal_emotion": "deep / stern / commanding", "damaged_emotion": "furious / forceful", "critical_emotion": "furious / forceful",
			"fighter_primary": "ironhowl", "fighter_alternates": ["redclaw"], "spawn_weight": 5.0, "named_unique": true, "bounty": false,
			"voice": 0.6, "female": false, "hurt": "...Hold the line, dogs..."},
		{"character_id": "savagers_06_dreadmaw", "id": "savagers_06", "slot": 6, "rank": 6, "unit": "SV-06", "name": "Dreadmaw", "type": "Level 6 Gang Boss", "role": "Savager Boss",
			"sex": "male", "species": "Boar Alien", "persona": "ruthless, territorial, cunning, domineering, dangerous strategist",
			"permanent_features": "boar face, scar across one eye, permanent eyepatch",
			"voice_id": "savagers_06_dreadmaw", "voice_sex": "male", "voice_persona": "male", "normal_emotion": "deep / gravelly / mocking threat", "damaged_emotion": "berserk rage / wounded but dominant", "critical_emotion": "berserk rage",
			"fighter_primary": "warboar", "fighter_alternates": ["ironhowl"], "spawn_weight": 2.0, "named_unique": true, "bounty": true, "sys": "raptian_major",
			"voice": 0.5, "female": false, "hurt": "...Space belongs to the Savages..."},
	]},
}

## The roster that flies in this system: its faction's (a per-system roster can be added here later). Empty = none yet.
static func roster(system: Dictionary) -> Array:
	return ROSTERS.get(str(system.get("faction", "")), {}).get("pilots", [])

## One roster character by character_id or by portrait id ("savagers_04_veil" or "savagers_04"), with its faction added.
static func roster_pilot(id: String) -> Dictionary:
	for f in ROSTERS:
		for p in ROSTERS[f]["pilots"]:
			if p["id"] == id or p["character_id"] == id:
				var d: Dictionary = (p as Dictionary).duplicate()
				d["faction"] = f
				d["leader"] = ROSTERS[f]["leader"]
				# v1.5l: characters 2, 3, 4 and 6 of every faction with ships are wanted (BOUNTY_SLOTS); they hide in their own space
				if not d.get("bounty", false) and int(d.get("slot", 0)) in BOUNTY_SLOTS and f in BOUNTY_FACTIONS and ENEMIES.has(str(d.get("fighter_primary", ""))):
					var owned: Array = faction_systems(f)
					if not owned.is_empty():
						d["bounty"] = true
						d["sys"] = owned[int(d["slot"]) % owned.size()]
				d["portrait_clean"] = "res://assets/enemy_pilots/%s_clean.jpg" % p["id"]
				d["portrait_damaged"] = "res://assets/enemy_pilots/%s_damaged.jpg" % p["id"]
				return d
	return {}

## v1.5a: the shortest way from one system to another through the gates, as a list of system ids (both ends in it).
## [] = no way. Every gate works both ways, so each system's own gate list is enough.
static func gate_route(from: String, to: String) -> Array:
	if not SYSTEMS.has(from) or not SYSTEMS.has(to): return []
	if from == to: return [from]
	var key := from + ">" + to
	if _route_cache.has(key): return _route_cache[key]   # (asked every frame by the HUD while a mission is on)
	var prev := {from: ""}
	var queue: Array = [from]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for g in SYSTEMS[cur].get("gates", []):
			var nx: String = str(g.get("to", ""))
			if nx == "" or prev.has(nx) or not SYSTEMS.has(nx): continue
			prev[nx] = cur
			if nx == to:
				var out: Array = [to]
				while out[0] != from: out.push_front(prev[out[0]])
				_route_cache[key] = out
				return out
			queue.append(nx)
	_route_cache[key] = []
	return []
static var _route_cache := {}

static func bounties() -> Array:
	var out: Array = []
	for f in ROSTERS:
		for p in ROSTERS[f]["pilots"]:
			var d := roster_pilot(p["id"])
			if d.get("bounty", false): out.append(d)
	return out

## v1.5l: the bounties a station posts: the targets of its owner's enemies (its rival nation, the permanent enemies,
## and the Savagers, who are outlaws everywhere), never its own people.
static func bounties_for(owner: String) -> Array:
	# v1.8c (owner): a board only posts its owner's rivals. A rival with no wanted pilots: the Savagers pirates instead.
	var riv := Factions.rival(owner)
	var out: Array = bounties().filter(func(p): return str(p["faction"]) == riv and riv != owner)
	if out.is_empty() and owner != "Savagers": out = bounties().filter(func(p): return str(p["faction"]) == "Savagers")
	return out

## v1.5l: where a faction's people hide: the systems it owns (a permanent enemy: its home system), in a fixed order.
static var _owned_cache := {}
static func faction_systems(f: String) -> Array:
	if _owned_cache.has(f): return _owned_cache[f]
	var out: Array = []
	for id in SYSTEMS:
		if str(SYSTEMS[id].get("faction", "")) == f or str(SYSTEMS[id].get("enemy_faction", "")) == f: out.append(id)
	out.sort()
	_owned_cache[f] = out
	return out

static func rank_mult(rank: int, step: float) -> float: return 1.0 + step * float(maxi(1, rank) - 1)
static func bounty_reward(id: String) -> int: return BOUNTY_REWARD * int(roster_pilot(id).get("rank", 1))

# ---------------------------------------------------------------- enemies
const ENEMIES := {
	"ship_tower": {"name": "Shield Tower", "class": "shield generator", "model": "none", "scale": 1.0, "hull": 1600.0, "shield": 0.0, "speed": 0.0, "turn": 0.0, "damage": 0.0, "rate": 0.5, "reward": 700, "capital": true, "hit_r": 22.0, "range": 0.0, "radius": 20.0},   # v11.42
	"ship_bridge": {"name": "Bridge", "class": "bridge and drive", "model": "none", "scale": 1.0, "hull": 1300.0, "shield": 0.0, "speed": 0.0, "turn": 0.0, "damage": 0.0, "rate": 0.5, "reward": 600, "capital": true, "hit_r": 20.0, "range": 0.0, "radius": 18.0},
	"ship_turret": {"name": "Turret", "class": "gun turret", "model": "none", "scale": 1.0, "hull": 520.0, "shield": 0.0, "speed": 0.0, "turn": 0.0, "damage": 7.0, "rate": 1.4, "reward": 250, "capital": true, "hit_r": 13.0, "range": 1100.0, "radius": 12.0},
	"raid_base": {"name": "Shield Generator", "class": "reactor", "model": "none", "scale": 1.0, "hull": 6000.0, "shield": 3000.0, "speed": 0.0, "turn": 0.0, "damage": 0.0, "rate": 0.5, "reward": 0, "capital": true, "hit_r": 90.0, "range": 0.0, "radius": 80.0},   # v13.241: a raid base's shield generator (the whole base is its hit area)
	"ship_core": {"name": "Reactor Core", "class": "reactor", "model": "none", "scale": 1.0, "hull": 1800.0, "shield": 0.0, "speed": 0.0, "turn": 0.0, "damage": 0.0, "rate": 0.5, "reward": 0, "capital": true, "hit_r": 26.0, "range": 0.0, "radius": 24.0},
	"elyza_battleship": {"name": "Elyza Battleship", "class": "battleship", "faction": "Elyza", "model": "elyza_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"elyza_cruiser": {"name": "Elyza Cruiser", "class": "cruiser", "faction": "Elyza", "model": "elyza_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"elyza_starfighter": {"name": "Elyza Starfighter", "class": "fighter", "faction": "Elyza", "model": "elyza_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"elyza_fighter_l2": {"name": "Elyza Fighter Mk II", "class": "fighter", "faction": "Elyza", "model": "elyza_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"elyza_fighter_l3": {"name": "Elyza Fighter Mk III", "class": "fighter", "faction": "Elyza", "model": "elyza_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"unity_battleship": {"name": "Unity Battleship", "class": "battleship", "faction": "Unity", "model": "unity_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"unity_cruiser": {"name": "Unity Cruiser", "class": "cruiser", "faction": "Unity", "model": "unity_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"unity_frigate": {"name": "Unity Frigate", "class": "frigate", "faction": "Unity", "model": "unity_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"unity_starfighter": {"name": "Unity Starfighter", "class": "fighter", "faction": "Unity", "model": "unity_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"unity_fighter_l2": {"name": "Unity Fighter Mk II", "class": "fighter", "faction": "Unity", "model": "unity_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"unity_fighter_l3": {"name": "Unity Fighter Mk III", "class": "fighter", "faction": "Unity", "model": "unity_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"solarion_battleship": {"name": "Solarion Battleship", "class": "battleship", "faction": "Solarion", "model": "solarion_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"solarion_cruiser": {"name": "Solarion Cruiser", "class": "cruiser", "faction": "Solarion", "model": "solarion_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"solarion_frigate": {"name": "Solarion Frigate", "class": "frigate", "faction": "Solarion", "model": "solarion_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"solarion_starfighter": {"name": "Solarion Starfighter", "class": "fighter", "faction": "Solarion", "model": "solarion_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"solarion_fighter_l2": {"name": "Solarion Fighter Mk II", "class": "fighter", "faction": "Solarion", "model": "solarion_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"solarion_fighter_l3": {"name": "Solarion Fighter Mk III", "class": "fighter", "faction": "Solarion", "model": "solarion_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"imperium_battleship": {"name": "Imperium Battleship", "class": "battleship", "faction": "Imperium", "model": "imperium_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"imperium_cruiser": {"name": "Imperium Cruiser", "class": "cruiser", "faction": "Imperium", "model": "imperium_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"imperium_frigate": {"name": "Imperium Frigate", "class": "frigate", "faction": "Imperium", "model": "imperium_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"imperium_starfighter": {"name": "Imperium Starfighter", "class": "fighter", "faction": "Imperium", "model": "imperium_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"imperium_fighter_l2": {"name": "Imperium Fighter Mk II", "class": "fighter", "faction": "Imperium", "model": "imperium_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"imperium_fighter_l3": {"name": "Imperium Fighter Mk III", "class": "fighter", "faction": "Imperium", "model": "imperium_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"covenant_battleship": {"name": "Covenant Battleship", "class": "battleship", "faction": "Covenant", "model": "covenant_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"covenant_cruiser": {"name": "Covenant Cruiser", "class": "cruiser", "faction": "Covenant", "model": "covenant_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"covenant_frigate": {"name": "Covenant Frigate", "class": "frigate", "faction": "Covenant", "model": "covenant_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"covenant_starfighter": {"name": "Covenant Starfighter", "class": "fighter", "faction": "Covenant", "model": "covenant_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"covenant_fighter_l2": {"name": "Covenant Fighter Mk II", "class": "fighter", "faction": "Covenant", "model": "covenant_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"covenant_fighter_l3": {"name": "Covenant Fighter Mk III", "class": "fighter", "faction": "Covenant", "model": "covenant_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"orion_battleship": {"name": "Orion Battleship", "class": "battleship", "faction": "Orion", "model": "orion_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"orion_cruiser": {"name": "Orion Cruiser", "class": "cruiser", "faction": "Orion", "model": "orion_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"orion_frigate": {"name": "Orion Frigate", "class": "frigate", "faction": "Orion", "model": "orion_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"orion_starfighter": {"name": "Orion Starfighter", "class": "fighter", "faction": "Orion", "model": "orion_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"orion_fighter_l2": {"name": "Orion Fighter Mk II", "class": "fighter", "faction": "Orion", "model": "orion_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"orion_fighter_l3": {"name": "Orion Fighter Mk III", "class": "fighter", "faction": "Orion", "model": "orion_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"savagers_battleship": {"name": "Savagers Battleship", "class": "battleship", "faction": "Savagers", "model": "savagers_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"savagers_cruiser": {"name": "Savagers Cruiser", "class": "cruiser", "faction": "Savagers", "model": "savagers_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"savagers_frigate": {"name": "Savagers Frigate", "class": "frigate", "faction": "Savagers", "model": "savagers_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"savagers_starfighter": {"name": "Savagers Starfighter", "class": "fighter", "faction": "Savagers", "model": "savagers_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"savagers_fighter_l2": {"name": "Savagers Fighter Mk II", "class": "fighter", "faction": "Savagers", "model": "savagers_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"savagers_fighter_l3": {"name": "Savagers Fighter Mk III", "class": "fighter", "faction": "Savagers", "model": "savagers_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	"liberator_battleship": {"name": "Liberator Battleship", "class": "battleship", "faction": "Liberator", "model": "liberator_battleship", "scale": 1.0, "hull": 5000.0, "shield": 1800.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3200, "capital": true, "hit_r": 153.0, "range": 2800.0, "radius": 189.0, "carrier": "battleship"},   # v11.32   # v13.169: hit_r / radius to the universal class length
	"liberator_cruiser": {"name": "Liberator Cruiser", "class": "cruiser", "faction": "Liberator", "model": "liberator_cruiser", "scale": 1.0, "hull": 2600.0, "shield": 900.0, "speed": 24.0, "turn": 0.09, "damage": 7.5, "rate": 2.2, "reward": 1200, "capital": true, "hit_r": 76.8, "range": 2400.0, "radius": 91.2, "carrier": "cruiser"},   # v13.169: hit_r / radius to the universal class length
	"liberator_frigate": {"name": "Liberator Frigate", "class": "frigate", "faction": "Liberator", "model": "liberator_frigate", "scale": 1.0, "hull": 1800.0, "shield": 600.0, "speed": 30.0, "turn": 0.11, "damage": 6.5, "rate": 2.0, "reward": 800, "capital": true, "hit_r": 43.5, "range": 2100.0, "radius": 53.2, "carrier": "frigate"},   # v13.169: hit_r / radius to the universal class length
	"liberator_starfighter": {"name": "Liberator Starfighter", "class": "fighter", "faction": "Liberator", "model": "liberator_starfighter", "radius": 7.0, "hull": 80.0, "shield": 50.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 230, "missiles": true},
	"liberator_fighter_l2": {"name": "Liberator Fighter Mk II", "class": "fighter", "faction": "Liberator", "model": "liberator_fighter_l2", "radius": 8.0, "hit_r": 9.0, "hull": 160.0, "shield": 100.0, "speed": 53.0, "turn": 1.45, "damage": 12.0, "rate": 1.8, "reward": 460, "missiles": true, "level": 2},   # v11.68
	"liberator_fighter_l3": {"name": "Liberator Fighter Mk III", "class": "fighter", "faction": "Liberator", "model": "liberator_fighter_l3", "radius": 11.0, "hit_r": 12.0, "hull": 240.0, "shield": 150.0, "speed": 50.0, "turn": 1.3, "damage": 18.0, "rate": 1.9, "reward": 690, "missiles": true, "level": 3},   # v11.68
	# v1.9n (owner): the SILVER fleet invasion's big ships (capital = slow, turrets all round, a big hit box; missiles,
	# mines and the special do set damage to them, not a share of their hull)
	"inv_battleship": {"name": "Battleship", "model": "savager_carrier", "scale": 18.832, "hull": 4500.0, "shield": 1500.0, "speed": 14.0, "turn": 0.05, "damage": 9.0, "rate": 3.0, "reward": 3000, "capital": true, "hit_r": 1167.600, "range": 5200.0, "radius": 1318.000},   # v13.171 (owner: "the enemy battleships the same size too"): the stand-in at the universal class length (SHIP_CLASS_LEN; v13.178 x4)
	"inv_flagship": {"name": "Flagship", "model": "savager_carrier", "scale": 18.832, "hull": 7000.0, "shield": 2500.0, "speed": 10.0, "turn": 0.04, "damage": 10.0, "rate": 3.4, "reward": 5000, "capital": true, "hit_r": 1098.400, "range": 6000.0, "radius": 1255.200},   # v11.31: the huge destroyer   # v13.171 (owner: "the enemy battleships the same size too"): the stand-in at the universal class length (SHIP_CLASS_LEN; v13.178 x4)
	"inv_warship": {"name": "Warship", "model": "savager_cruiser", "scale": 28.800, "hull": 4500.0, "shield": 1500.0, "speed": 20.0, "turn": 0.08, "damage": 8.0, "rate": 2.4, "reward": 1500, "capital": true, "hit_r": 547.200, "range": 4400.0, "radius": 604.800},   # v13.171 (owner: "the enemy battleships the same size too"): the stand-in at the universal class length (SHIP_CLASS_LEN; v13.178 x4)
	"inv_destroyer": {"name": "Destroyer", "model": "savager_cruiser", "scale": 23.000, "hull": 3000.0, "shield": 1000.0, "speed": 28.0, "turn": 0.1, "damage": 7.0, "rate": 2.0, "reward": 1000, "capital": true, "hit_r": 460.000, "range": 4000.0, "radius": 492.800},   # v13.171 (owner: "the enemy battleships the same size too"): the stand-in at the universal class length (SHIP_CLASS_LEN; v13.178 x4)
	# v12.68: the uncharted zones' own people and beasts (no faction): wildlife, pirates, rogue drones, derelicts
	"void_ray": {"name": "Void Ray", "class": "wildlife", "model": "void_ray", "radius": 10.0, "hull": 120.0, "shield": 0.0, "speed": 40.0, "turn": 1.1, "damage": 5.0, "rate": 2.4, "reward": 180, "zone": "wildlife"},
	"void_ray_alpha": {"name": "Void Ray Alpha", "class": "wildlife", "model": "void_ray", "scale": 1.8, "radius": 16.0, "hull": 420.0, "shield": 0.0, "speed": 38.0, "turn": 1.0, "damage": 8.0, "rate": 2.2, "reward": 520, "zone": "wildlife"},
	"pirate_raider": {"name": "Pirate Raider", "class": "pirate", "model": "enemy", "hull": 80.0, "shield": 35.0, "speed": 47.0, "turn": 1.4, "damage": 6.0, "rate": 1.7, "reward": 210, "zone": "pirates"},
	"pirate_corsair": {"name": "Pirate Corsair", "class": "pirate", "model": "enemy2", "hull": 120.0, "shield": 60.0, "speed": 49.0, "turn": 1.4, "damage": 7.0, "rate": 1.9, "reward": 300, "missiles": true, "zone": "pirates"},
	"pirate_gunboat": {"name": "Pirate Gunboat", "class": "pirate", "model": "savager_ironhowl", "hull": 260.0, "shield": 90.0, "speed": 40.0, "turn": 1.1, "damage": 9.0, "rate": 1.5, "reward": 480, "zone": "pirates"},
	"rogue_drone": {"name": "Rogue Drone", "class": "drone", "model": "rogue_drone", "radius": 5.0, "hull": 45.0, "shield": 20.0, "speed": 54.0, "turn": 1.8, "damage": 4.0, "rate": 1.4, "reward": 90, "zone": "drones"},
	"rogue_drone_heavy": {"name": "Rogue Drone Warden", "class": "drone", "model": "rogue_drone", "scale": 2.0, "radius": 10.0, "hull": 200.0, "shield": 120.0, "speed": 42.0, "turn": 1.2, "damage": 8.0, "rate": 1.6, "reward": 380, "zone": "drones"},
	"derelict_sentry": {"name": "Derelict Sentry", "class": "drone", "model": "rogue_drone", "scale": 1.4, "radius": 7.0, "hull": 140.0, "shield": 60.0, "speed": 30.0, "turn": 1.0, "damage": 6.0, "rate": 2.0, "reward": 260, "zone": "derelict"},
	"derelict_hulk": {"name": "Derelict Hulk", "class": "derelict", "model": "fleet2", "radius": 24.0, "hull": 600.0, "shield": 0.0, "speed": 0.0, "turn": 0.0, "damage": 0.0, "rate": 999.0, "reward": 300, "passive": true, "zone": "derelict"},
	# v12.68: the Level 3 ships (model keys l3_*: the Tripo HL_SHIP_L3 models when they are in, a stand-in until then)
	"l3_tripo": {"name": "Level 3 Ship", "class": "level 3", "model": "", "level": 5, "radius": 16.0, "hull": 950.0, "shield": 550.0, "speed": 55.0, "turn": 1.4, "damage": 12.0, "rate": 1.25, "reward": 4200, "missiles": true, "l3": true},   # v12.70: the body of any Tripo L3 ship from a sheet (its model comes with it)
	"l3_tamer": {"name": "Leviathan Tamer (L3)", "class": "level 3", "model": "l3_tamer", "level": 5, "radius": 14.0, "hull": 900.0, "shield": 500.0, "speed": 56.0, "turn": 1.5, "damage": 12.0, "rate": 1.3, "reward": 4000, "l3": true, "zone": "wildlife"},
	"l3_corsair_king": {"name": "Corsair King (L3)", "class": "level 3", "model": "l3_corsair_king", "level": 5, "radius": 24.0, "hit_r": 24.0, "hull": 1000.0, "shield": 550.0, "speed": 58.0, "turn": 1.5, "damage": 13.0, "rate": 1.2, "reward": 4500, "missiles": true, "l3": true, "zone": "pirates"},
	"l3_sentinel": {"name": "Ancient Sentinel (L3)", "class": "level 3", "model": "l3_sentinel", "level": 5, "radius": 14.0, "hull": 1100.0, "shield": 700.0, "speed": 52.0, "turn": 1.4, "damage": 12.0, "rate": 1.2, "reward": 4500, "l3": true, "zone": "drones"},
	"l3_relic": {"name": "Relic Hull (L3)", "class": "level 3", "model": "l3_relic", "radius": 16.0, "hull": 500.0, "shield": 0.0, "speed": 0.0, "turn": 0.0, "damage": 0.0, "rate": 999.0, "reward": 3000, "passive": true, "l3": true, "zone": "derelict"},
	"kaiju_hive": {"name": "Kaijurai Hive", "class": "hive station", "faction": "Kaijurai", "model": "kaijurai_ravager", "scale": 1.0, "hull": 9000.0, "shield": 3000.0, "speed": 0.0, "turn": 0.0, "damage": 10.0, "rate": 1.6, "reward": 3500, "capital": true, "hit_r": 90.0, "range": 1300.0, "radius": 40.0},   # v10.8: a placeholder hive (the Ravager, grown) until a real one is made
	"inv_command": {"name": "Star Command Station", "model": "station", "scale": 1.0, "hull": 12000.0, "shield": 4000.0, "speed": 0.0, "turn": 0.0, "damage": 10.0, "rate": 2.0, "reward": 4000, "capital": true, "hit_r": 72.0, "range": 1400.0, "radius": 80.0},
	"raider": {"name": "Raider", "hull": 60.0, "shield": 30.0, "speed": 44.0, "turn": 1.3, "damage": 5.0, "rate": 1.6, "reward": 150},
	"corsair": {"name": "Corsair", "model": "enemy2", "hull": 90.0, "shield": 50.0, "speed": 48.0, "turn": 1.4, "damage": 6.0, "rate": 1.9, "reward": 220, "missiles": true},
	# v1.4w: stand-in fighters from the owner's Imperium and Liberator ship sets (light for slots 1-3, heavy for 4-6)
	"imperium_fighter": {"name": "Imperium Fighter", "class": "fighter", "faction": "Imperium", "model": "imperium_fighter", "hull": 75.0, "shield": 40.0, "speed": 47.0, "turn": 1.4, "damage": 6.0, "rate": 1.7, "reward": 200},
	"imperium_gunship": {"name": "Imperium Gunship", "class": "gunship", "faction": "Imperium", "model": "imperium_gunship", "radius": 9.0, "hull": 130.0, "shield": 70.0, "speed": 42.0, "turn": 1.1, "damage": 7.5, "rate": 2.0, "reward": 360, "missiles": true},
	"liberator_fighter": {"name": "Liberator Fighter", "class": "fighter", "faction": "Liberator", "model": "liberator_fighter", "hull": 65.0, "shield": 40.0, "speed": 49.0, "turn": 1.5, "damage": 5.5, "rate": 1.7, "reward": 190},
	"liberator_heavy": {"name": "Liberator Strike Fighter", "class": "heavy fighter", "faction": "Liberator", "model": "liberator_heavy", "radius": 9.0, "hull": 110.0, "shield": 60.0, "speed": 45.0, "turn": 1.25, "damage": 7.0, "rate": 1.9, "reward": 330, "missiles": true},
	# v1.5c: Covenant (a main faction: its people fly its patrols), Cybermorph and Solrath (permanent enemies: home patrols), Liberator cross fighter
	"covenant_fighter": {"name": "Covenant Fighter", "class": "fighter", "faction": "Covenant", "model": "covenant_fighter", "hull": 70.0, "shield": 50.0, "speed": 49.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 210},
	"covenant_interceptor": {"name": "Covenant Interceptor", "class": "interceptor", "faction": "Covenant", "model": "covenant_interceptor", "hull": 65.0, "shield": 50.0, "speed": 52.0, "turn": 1.6, "damage": 6.0, "rate": 1.8, "reward": 230},
	"covenant_lance": {"name": "Covenant Lance", "class": "heavy fighter", "faction": "Covenant", "model": "covenant_lance", "radius": 9.0, "hull": 115.0, "shield": 75.0, "speed": 46.0, "turn": 1.25, "damage": 7.0, "rate": 1.9, "reward": 340, "missiles": true},
	"cybermorph_fighter": {"name": "Cybermorph Frame Fighter", "class": "fighter", "faction": "Cybermorph", "model": "cybermorph_fighter", "hull": 80.0, "shield": 40.0, "speed": 48.0, "turn": 1.4, "damage": 6.5, "rate": 1.7, "reward": 230},
	"cybermorph_star": {"name": "Cybermorph Star Drone", "class": "drone", "faction": "Cybermorph", "model": "cybermorph_star", "hull": 55.0, "shield": 30.0, "speed": 54.0, "turn": 1.7, "damage": 5.0, "rate": 1.5, "reward": 170},
	"ph_savagers": {"name": "Savagers Fighter", "class": "fighter", "faction": "Savagers", "model": "placeholder_savagers", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_liberator": {"name": "Liberator Fighter", "class": "fighter", "faction": "Liberator", "model": "placeholder_liberator", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_unity": {"name": "Unity Fighter", "class": "fighter", "faction": "Unity", "model": "placeholder_unity", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_imperium": {"name": "Imperium Fighter", "class": "fighter", "faction": "Imperium", "model": "placeholder_imperium", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_elyza": {"name": "Elyza Fighter", "class": "fighter", "faction": "Elyza", "model": "placeholder_elyza", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_covenant": {"name": "Covenant Fighter", "class": "fighter", "faction": "Covenant", "model": "placeholder_covenant", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_solarion": {"name": "Solarion Fighter", "class": "fighter", "faction": "Solarion", "model": "placeholder_solarion", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_orion": {"name": "Orion Fighter", "class": "fighter", "faction": "Orion", "model": "placeholder_orion", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_cybermorph": {"name": "Cybermorph Fighter", "class": "fighter", "faction": "Cybermorph", "model": "placeholder_cybermorph", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_solrath": {"name": "Solrath Fighter", "class": "fighter", "faction": "Solrath", "model": "placeholder_solrath", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_nexus": {"name": "Nexus Fighter", "class": "fighter", "faction": "Nexus", "model": "placeholder_cybermorph", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_nexus_heavy": {"name": "Nexus Heavy", "class": "heavy fighter", "faction": "Nexus", "model": "placeholder_cybermorph", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_unknown": {"name": "Unknown Fighter", "class": "fighter", "faction": "Unknown", "model": "placeholder_phenom", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_unknown_heavy": {"name": "Unknown Heavy", "class": "heavy fighter", "faction": "Unknown", "model": "placeholder_phenom", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_exile": {"name": "Exile Fighter", "class": "fighter", "faction": "Exile", "model": "placeholder_savagers", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_exile_heavy": {"name": "Exile Heavy", "class": "heavy fighter", "faction": "Exile", "model": "placeholder_savagers", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_celeste": {"name": "Celeste Fighter", "class": "fighter", "faction": "Celeste", "model": "placeholder_elyza", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_celeste_heavy": {"name": "Celeste Heavy", "class": "heavy fighter", "faction": "Celeste", "model": "placeholder_elyza", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_zard": {"name": "Zard Fighter", "class": "fighter", "faction": "Zard", "model": "placeholder_kaijurai", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_zard_heavy": {"name": "Zard Heavy", "class": "heavy fighter", "faction": "Zard", "model": "placeholder_kaijurai", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_voidborn": {"name": "Voidborn Fighter", "class": "fighter", "faction": "Voidborn", "model": "placeholder_solrath", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_voidborn_heavy": {"name": "Voidborn Heavy", "class": "heavy fighter", "faction": "Voidborn", "model": "placeholder_solrath", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_nether": {"name": "Nether Fighter", "class": "fighter", "faction": "Nether", "model": "placeholder_gadversee", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_nether_heavy": {"name": "Nether Heavy", "class": "heavy fighter", "faction": "Nether", "model": "placeholder_gadversee", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_yezer": {"name": "Yezer Fighter", "class": "fighter", "faction": "Yezer", "model": "placeholder_arctides", "hull": 80.0, "shield": 50.0, "speed": 49.0, "turn": 1.45, "damage": 7.0, "rate": 1.7, "reward": 230, "missiles": true, "placeholder": true},   # v12.78
	"ph_yezer_heavy": {"name": "Yezer Heavy", "class": "heavy fighter", "faction": "Yezer", "model": "placeholder_arctides", "scale": 1.5, "radius": 10.0, "hull": 220.0, "shield": 120.0, "speed": 42.0, "turn": 1.1, "damage": 10.0, "rate": 1.5, "reward": 520, "missiles": true, "placeholder": true},
	"ph_gadversee": {"name": "Gadversee Fighter", "class": "fighter", "faction": "Gadversee", "model": "placeholder_gadversee", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_arctides": {"name": "Arctides Fighter", "class": "fighter", "faction": "Arctides", "model": "placeholder_arctides", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_phenom": {"name": "Phenom Fighter", "class": "fighter", "faction": "Phenom", "model": "placeholder_phenom", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"ph_kaijurai": {"name": "Kaijurai Fighter", "class": "fighter", "faction": "Kaijurai", "model": "placeholder_kaijurai", "hull": 75.0, "shield": 45.0, "speed": 48.0, "turn": 1.45, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true, "placeholder": true},
	"elyza_fighter": {"name": "Elyza Fighter", "class": "fighter", "faction": "Elyza", "model": "elyza_fighter", "radius": 8.0, "hull": 80.0, "shield": 55.0, "speed": 50.0, "turn": 1.5, "damage": 6.5, "rate": 1.7, "reward": 240, "missiles": true},   # v1.5p
	"solrath_blade_a": {"name": "Solrath Blade", "class": "fighter", "faction": "Solrath", "model": "solrath_blade_a", "hull": 70.0, "shield": 45.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 220},
	"solrath_blade_b": {"name": "Solrath Shard", "class": "interceptor", "faction": "Solrath", "model": "solrath_blade_b", "hull": 65.0, "shield": 45.0, "speed": 52.0, "turn": 1.6, "damage": 6.0, "rate": 1.8, "reward": 230},
	"solrath_batwing": {"name": "Solrath Batwing", "class": "heavy fighter", "faction": "Solrath", "model": "solrath_batwing", "radius": 9.0, "hull": 120.0, "shield": 65.0, "speed": 45.0, "turn": 1.25, "damage": 7.0, "rate": 1.9, "reward": 340, "missiles": true},
	"solrath_spire": {"name": "Solrath Spire", "class": "gunship", "faction": "Solrath", "model": "solrath_spire", "radius": 10.0, "hull": 150.0, "shield": 80.0, "speed": 41.0, "turn": 1.1, "damage": 8.0, "rate": 2.0, "reward": 420, "missiles": true},
	# v13.381: the Solrath fleet's small ships, fought for credits and loot in their systems (models from HL_Solrath_Fleet.glb)
	"solrath_scout": {"name": "Solrath Scout", "class": "scout", "faction": "Solrath", "model": "solrath_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"solrath_bomber": {"name": "Solrath Bomber", "class": "bomber", "faction": "Solrath", "model": "solrath_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"solrath_escort": {"name": "Solrath Escort", "class": "escort", "faction": "Solrath", "model": "solrath_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"solrath_frigate": {"name": "Solrath Frigate", "class": "frigate", "faction": "Solrath", "model": "solrath_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	# v13.383: batch 2: each hostile faction's small fleet ships, fought for credits and loot (models from its HL_<Faction>_Fleet.glb)
	"arctides_scout": {"name": "Arctides Scout", "class": "scout", "faction": "Arctides", "model": "arctides_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"arctides_bomber": {"name": "Arctides Bomber", "class": "bomber", "faction": "Arctides", "model": "arctides_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"arctides_escort": {"name": "Arctides Escort", "class": "escort", "faction": "Arctides", "model": "arctides_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"arctides_frigate": {"name": "Arctides Frigate", "class": "frigate", "faction": "Arctides", "model": "arctides_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"celeste_scout": {"name": "Celestine Choir Scout", "class": "scout", "faction": "Celeste", "model": "celeste_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"celeste_bomber": {"name": "Celestine Choir Bomber", "class": "bomber", "faction": "Celeste", "model": "celeste_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"celeste_escort": {"name": "Celestine Choir Escort", "class": "escort", "faction": "Celeste", "model": "celeste_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"celeste_frigate": {"name": "Celestine Choir Frigate", "class": "frigate", "faction": "Celeste", "model": "celeste_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"cybermorph_scout": {"name": "Cybermorph Scout", "class": "scout", "faction": "Cybermorph", "model": "cybermorph_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"cybermorph_bomber": {"name": "Cybermorph Bomber", "class": "bomber", "faction": "Cybermorph", "model": "cybermorph_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"cybermorph_escort": {"name": "Cybermorph Escort", "class": "escort", "faction": "Cybermorph", "model": "cybermorph_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	# v13.651: what comes for stations and suns (scripts/hunters.gd). The Coronae wear stand-in hulls made of light until they have their own: "shield" is all
	# the life they have, and only a gun that destroys shields takes it. No reward: nobody pays for them
	"corona_ray": {"name": "Corona Ray", "class": "fighter", "model": "unknown_scout_ship", "radius": 16.0, "hull": 10.0, "shield": 90.0, "speed": 72.0, "turn": 1.7, "damage": 6.0, "rate": 1.5, "reward": 0, "glow": 150.0},
	"corona_battleship": {"name": "Corona Battleship", "class": "sunship", "model": "unknown_capital_ship", "scale": 1.0, "hull": 10.0, "shield": 7000.0, "speed": 10.0, "turn": 0.05, "damage": 12.0, "rate": 2.4, "reward": 0, "capital": true, "hit_r": 520.0, "range": 3200.0, "radius": 700.0, "glow": 3000.0},
	"cybermorph_dreadnought": {"name": "Cybermorph Dreadnought", "class": "battleship", "faction": "Cybermorph", "model": "cybermorph_capital_ship", "scale": 1.0, "hull": 7000.0, "shield": 3500.0, "speed": 12.0, "turn": 0.05, "damage": 12.0, "rate": 3.0, "reward": 0, "capital": true, "hit_r": 520.0, "range": 3200.0, "radius": 700.0},
	"cybermorph_frigate": {"name": "Cybermorph Frigate", "class": "frigate", "faction": "Cybermorph", "model": "cybermorph_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"exile_scout": {"name": "Exiled Fleet Scout", "class": "scout", "faction": "Exile", "model": "exile_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"exile_bomber": {"name": "Exiled Fleet Bomber", "class": "bomber", "faction": "Exile", "model": "exile_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"exile_escort": {"name": "Exiled Fleet Escort", "class": "escort", "faction": "Exile", "model": "exile_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"exile_frigate": {"name": "Exiled Fleet Frigate", "class": "frigate", "faction": "Exile", "model": "exile_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"gadversee_scout": {"name": "Gadversee Scout", "class": "scout", "faction": "Gadversee", "model": "gadversee_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"gadversee_bomber": {"name": "Gadversee Bomber", "class": "bomber", "faction": "Gadversee", "model": "gadversee_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"gadversee_escort": {"name": "Gadversee Escort", "class": "escort", "faction": "Gadversee", "model": "gadversee_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"gadversee_frigate": {"name": "Gadversee Frigate", "class": "frigate", "faction": "Gadversee", "model": "gadversee_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"kaijurai_scout": {"name": "Kaijurai Scout", "class": "scout", "faction": "Kaijurai", "model": "kaijurai_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"kaijurai_bomber": {"name": "Kaijurai Bomber", "class": "bomber", "faction": "Kaijurai", "model": "kaijurai_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"kaijurai_escort": {"name": "Kaijurai Escort", "class": "escort", "faction": "Kaijurai", "model": "kaijurai_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"kaijurai_frigate": {"name": "Kaijurai Frigate", "class": "frigate", "faction": "Kaijurai", "model": "kaijurai_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"nether_scout": {"name": "Nether Court Scout", "class": "scout", "faction": "Nether", "model": "nether_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"nether_bomber": {"name": "Nether Court Bomber", "class": "bomber", "faction": "Nether", "model": "nether_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"nether_escort": {"name": "Nether Court Escort", "class": "escort", "faction": "Nether", "model": "nether_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"nether_frigate": {"name": "Nether Court Frigate", "class": "frigate", "faction": "Nether", "model": "nether_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"nexus_scout": {"name": "Nexus Collective Scout", "class": "scout", "faction": "Nexus", "model": "nexus_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"nexus_bomber": {"name": "Nexus Collective Bomber", "class": "bomber", "faction": "Nexus", "model": "nexus_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"nexus_escort": {"name": "Nexus Collective Escort", "class": "escort", "faction": "Nexus", "model": "nexus_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"nexus_frigate": {"name": "Nexus Collective Frigate", "class": "frigate", "faction": "Nexus", "model": "nexus_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"unknown_scout": {"name": "Unknown Scout", "class": "scout", "faction": "Unknown", "model": "unknown_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"unknown_bomber": {"name": "Unknown Bomber", "class": "bomber", "faction": "Unknown", "model": "unknown_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"unknown_escort": {"name": "Unknown Escort", "class": "escort", "faction": "Unknown", "model": "unknown_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"unknown_frigate": {"name": "Unknown Frigate", "class": "frigate", "faction": "Unknown", "model": "unknown_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"voidborn_scout": {"name": "Voidborn Scout", "class": "scout", "faction": "Voidborn", "model": "voidborn_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"voidborn_bomber": {"name": "Voidborn Bomber", "class": "bomber", "faction": "Voidborn", "model": "voidborn_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"voidborn_escort": {"name": "Voidborn Escort", "class": "escort", "faction": "Voidborn", "model": "voidborn_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"voidborn_frigate": {"name": "Voidborn Frigate", "class": "frigate", "faction": "Voidborn", "model": "voidborn_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"yezer_scout": {"name": "Yezer Dominion Scout", "class": "scout", "faction": "Yezer", "model": "yezer_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"yezer_bomber": {"name": "Yezer Dominion Bomber", "class": "bomber", "faction": "Yezer", "model": "yezer_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"yezer_escort": {"name": "Yezer Dominion Escort", "class": "escort", "faction": "Yezer", "model": "yezer_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"yezer_frigate": {"name": "Yezer Dominion Frigate", "class": "frigate", "faction": "Yezer", "model": "yezer_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"zard_scout": {"name": "Zard Brood Scout", "class": "scout", "faction": "Zard", "model": "zard_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"zard_bomber": {"name": "Zard Brood Bomber", "class": "bomber", "faction": "Zard", "model": "zard_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"zard_escort": {"name": "Zard Brood Escort", "class": "escort", "faction": "Zard", "model": "zard_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"zard_frigate": {"name": "Zard Brood Frigate", "class": "frigate", "faction": "Zard", "model": "zard_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"corsairpirates_scout": {"name": "Corsair Pirate Scout", "class": "scout", "faction": "CorsairPirates", "model": "corsairpirates_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"corsairpirates_bomber": {"name": "Corsair Pirate Bomber", "class": "bomber", "faction": "CorsairPirates", "model": "corsairpirates_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"corsairpirates_escort": {"name": "Corsair Pirate Escort", "class": "escort", "faction": "CorsairPirates", "model": "corsairpirates_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"corsairpirates_frigate": {"name": "Corsair Pirate Frigate", "class": "frigate", "faction": "CorsairPirates", "model": "corsairpirates_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"creators_scout": {"name": "Creators Scout", "class": "scout", "faction": "Creators", "model": "creators_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"creators_bomber": {"name": "Creators Bomber", "class": "bomber", "faction": "Creators", "model": "creators_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"creators_escort": {"name": "Creators Escort", "class": "escort", "faction": "Creators", "model": "creators_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"creators_frigate": {"name": "Creators Frigate", "class": "frigate", "faction": "Creators", "model": "creators_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"drifttamers_scout": {"name": "Drift Tamer Scout", "class": "scout", "faction": "DriftTamers", "model": "drifttamers_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"drifttamers_bomber": {"name": "Drift Tamer Bomber", "class": "bomber", "faction": "DriftTamers", "model": "drifttamers_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"drifttamers_escort": {"name": "Drift Tamer Escort", "class": "escort", "faction": "DriftTamers", "model": "drifttamers_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"drifttamers_frigate": {"name": "Drift Tamer Frigate", "class": "frigate", "faction": "DriftTamers", "model": "drifttamers_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"enforcersyndicate_scout": {"name": "Enforcer Syndicate Scout", "class": "scout", "faction": "EnforcerSyndicate", "model": "enforcersyndicate_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"enforcersyndicate_bomber": {"name": "Enforcer Syndicate Bomber", "class": "bomber", "faction": "EnforcerSyndicate", "model": "enforcersyndicate_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"enforcersyndicate_escort": {"name": "Enforcer Syndicate Escort", "class": "escort", "faction": "EnforcerSyndicate", "model": "enforcersyndicate_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"enforcersyndicate_frigate": {"name": "Enforcer Syndicate Frigate", "class": "frigate", "faction": "EnforcerSyndicate", "model": "enforcersyndicate_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"heartwardens_scout": {"name": "Heart Warden Scout", "class": "scout", "faction": "HeartWardens", "model": "heartwardens_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"heartwardens_bomber": {"name": "Heart Warden Bomber", "class": "bomber", "faction": "HeartWardens", "model": "heartwardens_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"heartwardens_escort": {"name": "Heart Warden Escort", "class": "escort", "faction": "HeartWardens", "model": "heartwardens_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"heartwardens_frigate": {"name": "Heart Warden Frigate", "class": "frigate", "faction": "HeartWardens", "model": "heartwardens_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"hollowrequiem_scout": {"name": "Hollow Requiem Scout", "class": "scout", "faction": "HollowRequiem", "model": "hollowrequiem_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"hollowrequiem_bomber": {"name": "Hollow Requiem Bomber", "class": "bomber", "faction": "HollowRequiem", "model": "hollowrequiem_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"hollowrequiem_escort": {"name": "Hollow Requiem Escort", "class": "escort", "faction": "HollowRequiem", "model": "hollowrequiem_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"hollowrequiem_frigate": {"name": "Hollow Requiem Frigate", "class": "frigate", "faction": "HollowRequiem", "model": "hollowrequiem_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"hollowfang_scout": {"name": "Hollowfang Scout", "class": "scout", "faction": "Hollowfang", "model": "hollowfang_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"hollowfang_bomber": {"name": "Hollowfang Bomber", "class": "bomber", "faction": "Hollowfang", "model": "hollowfang_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"hollowfang_escort": {"name": "Hollowfang Escort", "class": "escort", "faction": "Hollowfang", "model": "hollowfang_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"hollowfang_frigate": {"name": "Hollowfang Frigate", "class": "frigate", "faction": "Hollowfang", "model": "hollowfang_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"ironhalo_scout": {"name": "Iron Halo Scout", "class": "scout", "faction": "IronHalo", "model": "ironhalo_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"ironhalo_bomber": {"name": "Iron Halo Bomber", "class": "bomber", "faction": "IronHalo", "model": "ironhalo_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"ironhalo_escort": {"name": "Iron Halo Escort", "class": "escort", "faction": "IronHalo", "model": "ironhalo_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"ironhalo_frigate": {"name": "Iron Halo Frigate", "class": "frigate", "faction": "IronHalo", "model": "ironhalo_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"roguedrones_scout": {"name": "Rogue Drone Scout", "class": "scout", "faction": "RogueDrones", "model": "roguedrones_scout_ship", "radius": 14.0, "hull": 120.0, "shield": 70.0, "speed": 58.0, "turn": 1.5, "damage": 6.5, "rate": 1.8, "reward": 380, "missiles": true},
	"roguedrones_bomber": {"name": "Rogue Drone Bomber", "class": "bomber", "faction": "RogueDrones", "model": "roguedrones_bomber_ship", "radius": 11.0, "hull": 160.0, "shield": 80.0, "speed": 44.0, "turn": 1.15, "damage": 9.0, "rate": 2.2, "reward": 460, "missiles": true},
	"roguedrones_escort": {"name": "Rogue Drone Escort", "class": "escort", "faction": "RogueDrones", "model": "roguedrones_escort_ship", "radius": 34.0, "hull": 900.0, "shield": 400.0, "speed": 40.0, "turn": 0.9, "damage": 10.0, "rate": 2.0, "reward": 1400, "missiles": true},
	"roguedrones_frigate": {"name": "Rogue Drone Frigate", "class": "frigate", "faction": "RogueDrones", "model": "roguedrones_frigate_ship", "radius": 46.0, "hull": 1500.0, "shield": 600.0, "speed": 34.0, "turn": 0.7, "damage": 11.0, "rate": 2.2, "reward": 2200, "missiles": true},
	"liberator_cross": {"name": "Liberator Cross Fighter", "class": "light fighter", "faction": "Liberator", "model": "liberator_cross", "hull": 55.0, "shield": 35.0, "speed": 52.0, "turn": 1.6, "damage": 5.0, "rate": 1.6, "reward": 160},
	# v1.4y: the owner's Kaijurai and Phenom sets (permanent enemies: no roster, no reputation; they fly their home systems' patrols)
	"kaijurai_dart": {"name": "Kaijurai Dart Fighter", "class": "fighter", "faction": "Kaijurai", "model": "kaijurai_dart", "hull": 70.0, "shield": 40.0, "speed": 49.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 210, "missiles": true},
	"kaijurai_heavy": {"name": "Kaijurai Heavy Fighter", "class": "heavy fighter", "faction": "Kaijurai", "model": "kaijurai_heavy", "radius": 9.0, "hull": 120.0, "shield": 65.0, "speed": 45.0, "turn": 1.25, "damage": 7.0, "rate": 1.9, "reward": 340, "missiles": true},
	"kaijurai_gunship": {"name": "Kaijurai Gunship", "class": "gunship", "faction": "Kaijurai", "model": "kaijurai_gunship", "radius": 10.0, "hull": 150.0, "shield": 80.0, "speed": 41.0, "turn": 1.1, "damage": 8.0, "rate": 2.0, "reward": 420, "missiles": true},
	# v6.2: the second Kaijurai set (enemy space; stronger still there, Data.ENEMY_SPACE_POWER)
	"kaijurai_fang": {"name": "Kaijurai Fang", "class": "fighter", "faction": "Kaijurai", "model": "kaijurai_fang", "radius": 9.0, "hull": 110.0, "shield": 60.0, "speed": 50.0, "turn": 1.5, "damage": 7.0, "rate": 1.6, "reward": 260, "missiles": true},
	"kaijurai_hound": {"name": "Kaijurai Hound", "class": "kaiju cruiser", "faction": "Kaijurai", "model": "kaijurai_hound", "radius": 26.0, "hull": 1600.0, "shield": 400.0, "speed": 46.0, "turn": 1.25, "damage": 10.0, "rate": 2.2, "reward": 2400, "kaiju": true},
	"kaijurai_stalker": {"name": "Kaijurai Stalker", "class": "kaiju cruiser", "faction": "Kaijurai", "model": "kaijurai_stalker", "radius": 30.0, "hull": 1900.0, "shield": 450.0, "speed": 45.0, "turn": 1.2, "damage": 10.0, "rate": 2.2, "reward": 2800, "kaiju": true},
	"kaijurai_reaper": {"name": "Kaijurai Reaper", "class": "kaiju destroyer", "faction": "Kaijurai", "model": "kaijurai_reaper", "radius": 36.0, "hull": 2400.0, "shield": 550.0, "speed": 44.0, "turn": 1.15, "damage": 11.0, "rate": 2.2, "reward": 3400, "kaiju": true},
	"kaijurai_ravager": {"name": "Kaijurai Ravager", "class": "destroyer", "faction": "Kaijurai", "model": "kaijurai_ravager", "radius": 40.0, "hull": 3000.0, "shield": 800.0, "speed": 42.0, "turn": 1.0, "damage": 12.0, "rate": 1.8, "reward": 4000, "missiles": true},
	"phenom_fighter": {"name": "Phenom Fighter", "class": "fighter", "faction": "Phenom", "model": "phenom_fighter", "hull": 70.0, "shield": 45.0, "speed": 49.0, "turn": 1.5, "damage": 6.0, "rate": 1.7, "reward": 210},
	"phenom_interceptor": {"name": "Phenom Interceptor", "class": "interceptor", "faction": "Phenom", "model": "phenom_interceptor", "hull": 65.0, "shield": 45.0, "speed": 52.0, "turn": 1.6, "damage": 6.0, "rate": 1.8, "reward": 230},
	"phenom_scout": {"name": "Phenom Scout", "class": "scout", "faction": "Phenom", "model": "phenom_scout", "hull": 55.0, "shield": 40.0, "speed": 53.0, "turn": 1.6, "damage": 5.0, "rate": 1.6, "reward": 180},
	"phenom_heavy": {"name": "Phenom Heavy Fighter", "class": "heavy fighter", "faction": "Phenom", "model": "phenom_heavy", "radius": 9.0, "hull": 120.0, "shield": 70.0, "speed": 45.0, "turn": 1.25, "damage": 7.0, "rate": 1.9, "reward": 340, "missiles": true},
	# v1.4r: the Savagers fighter ladder (strike craft only: no battleships as a pilot's ride)
	"scrapfang": {"name": "Scrapfang Light Fighter", "class": "light fighter", "faction": "Savagers", "model": "savager_scrapfang", "hull": 60.0, "shield": 30.0, "speed": 46.0, "turn": 1.4, "damage": 5.0, "rate": 1.6, "reward": 150},
	"redclaw": {"name": "Redclaw Interceptor", "class": "interceptor", "faction": "Savagers", "model": "savager_redclaw", "hull": 80.0, "shield": 45.0, "speed": 50.0, "turn": 1.5, "damage": 6.0, "rate": 1.8, "reward": 220},
	"ironhowl": {"name": "Ironhowl Heavy Fighter", "class": "heavy fighter", "faction": "Savagers", "model": "savager_ironhowl", "radius": 9.0, "hull": 115.0, "shield": 60.0, "speed": 44.0, "turn": 1.2, "damage": 7.0, "rate": 2.0, "reward": 320, "missiles": true},
	"warboar": {"name": "Warboar Command Fighter", "class": "command fighter", "faction": "Savagers", "model": "savager_warboar", "radius": 11.0, "hull": 160.0, "shield": 90.0, "speed": 42.0, "turn": 1.1, "damage": 8.0, "rate": 2.2, "reward": 500, "missiles": true},
	# assault mech: two arm guns + a chest cannon; flies with the raiders/corsairs
	"mech": {"name": "Assault Mech", "hull": 120.0, "shield": 40.0, "speed": 40.0, "turn": 1.2, "damage": 6.0, "rate": 1.4, "reward": 280, "model": "mech_tan", "mech": true, "missiles": true},
	# v1.9i: a faction's boss mech (its own mech, MECH_BOSS_SCALE bigger; the model comes from FACTION_MECH)
	"tank_walker": {"name": "Tank Walker", "hull": 420.0, "shield": 120.0, "speed": 26.0, "turn": 0.7, "damage": 14.0, "rate": 0.7, "reward": 900, "model": "tank_walker", "mech": true, "missiles": true, "radius": 13.0, "hit_r": 13.0},   # v13.662: first-pass numbers
	"mech_boss": {"name": "Boss Mech", "hull": 620.0, "shield": 220.0, "speed": 34.0, "turn": 1.0, "damage": 11.0, "rate": 1.3, "reward": 2600, "model": "mech_tan", "mech": true, "missiles": true, "boss": true, "radius": 14.0},
	# Cybermorph (v1.4k): Lockon. Placed in no system yet: no concept sheet or model (the mech body is a stand-in for tests).
	"lockon": {"name": "Lockon", "faction": "Cybermorph", "hull": 220.0, "shield": 80.0, "speed": 42.0, "turn": 1.2, "damage": 7.0, "rate": 1.4, "reward": 600,
		"model": "mech_tan", "mech": true, "missiles": true, "signature": "lockon", "stand_in": true},
}

# ---------------------------------------------------------------- star systems
# Positions in metres-ish world units. The player spawns at `spawn` (station launch) or at the gate exit.
# Every system in the game: the hand-made ones below (CORE_SYSTEMS) plus all the rest of the 11 x 11 map, built by
# SystemBuilder from the map tables. sys["gates"] lists every gate; sys["gate"] is the first one.
static var SYSTEMS: Dictionary = StationNames.apply(ArtRefs.apply(SystemBuilder.all(CORE_SYSTEMS)))   # v1.4k: concept-art references on stations and planets
const CORE_SYSTEMS := {
	"solara": {
		"name": "Solara", "star": Color(1.0, 0.86, 0.6), "sky_tint": Color(0.10, 0.06, 0.16), "ambient": Color(0.42, 0.40, 0.55),
		"sun_dir": Vector3(-0.4, -0.35, -1.0),
		"station": {"id": "liberty_hub", "name": "Liberty Hub", "pos": Vector3(0, 0, -260), "kind": "station", "model": "wheel_station",
			"desc": "Unity trade and patrol hub. Repairs, outfitting and a ship dealer.", "color": Color(0.72, 0.78, 0.9)},
		"planet": {"id": "new_terra", "name": "New Terra", "pos": Vector3(1500, -260, -2500), "radius": 1000.0, "kind": "planet",
			"desc": "Temperate colony world. Orbital landing field at Port Meridian.", "palette": "terran"},
		"gate": {"id": "aquila_gate", "name": "Aquila Warp Gate", "pos": Vector3(-300, 40, -4200), "to": "vega"},
		"asteroids": {"name": "Solara Belt", "center": Vector3(-950, 0, -1700), "radius": 380.0, "count": 150, "ice": false},
		"nebula": {"name": "Violet Reach", "center": Vector3(-350, 60, -3050), "radius": 480.0, "color": Color(0.55, 0.25, 0.85)},
		"enemy": "raider",
		"patrols": [Vector3(520, 30, -1000), Vector3(-760, 0, -1500), Vector3(-200, 60, -3400)],
		"traffic": [["liberty_hub", "new_terra"]],
	},
	"vega": {
		"name": "Vega", "star": Color(0.7, 0.85, 1.0), "sky_tint": Color(0.03, 0.08, 0.14), "ambient": Color(0.38, 0.46, 0.58),
		"sun_dir": Vector3(0.5, -0.3, -1.0),
		"station": {"id": "frontier_exchange", "name": "Frontier Exchange", "pos": Vector3(780, 0, -950), "kind": "station",
			"desc": "Independent frontier market on the edge of charted space.", "color": Color(0.92, 0.72, 0.4)},
		"planet": {"id": "eden_prime", "name": "Eden Prime", "pos": Vector3(-1700, 320, -2300), "radius": 880.0, "kind": "planet",
			"desc": "Lush jungle world. Landing at the Verdant Terrace spaceport.", "palette": "jungle"},
		"gate": {"id": "solara_gate", "name": "Solara Warp Gate", "pos": Vector3(0, 0, 0), "to": "solara"},
		"asteroids": {"name": "Vega Ice Field", "center": Vector3(950, -40, -2650), "radius": 420.0, "count": 160, "ice": true},
		"nebula": {"name": "Azure Veil", "center": Vector3(-350, 0, -1450), "radius": 440.0, "color": Color(0.2, 0.55, 0.95)},
		"enemy": "corsair",
		"patrols": [Vector3(250, 0, -1700), Vector3(900, -20, -2300), Vector3(-450, 150, -800)],
		"traffic": [["frontier_exchange", "eden_prime"]],
	},
}
const SYSTEM_LINKS := [["solara", "vega"]]

# ---------------------------------------------------------------- people you meet (placeholder original characters)
# mood: friendly | neutral | enraged. Names/lines are stand-ins until the Homelancer bible assigns canon characters.
# Radio contacts. "face" = portrait set in assets/portraits/<face>_<expression>.png (normal, serious, angry, sad, smile);
# "voice" = mumble pitch (higher = lighter voice). A line may start with [expression] to pick the face for that line.
const CHARACTERS := {
	"assistant": {"name": "Aurora", "role": "Your companion (aboard)", "color": Color(0.55, 0.85, 1.0),   # v5.0 (owner): rides in your ship; no "system" = reachable anywhere
		"face": "evee", "voice": 1.3, "female": true,
		"lines": {"friendly": ["[smile]I'm right here, pilot. What do you need?"]}},
	"tutor": {"name": "Kim", "role": "Tech Officer", "color": Color(0.4, 0.75, 1.0),   # v1.7r: the owner's tutorial guide (name to come); no "system" = reachable anywhere
		"face": "tutor", "voice": 1.35, "female": true,
		"lines": {"friendly": ["[smile]Need help? Tap CALL with nothing targeted and I'll walk you through it."]}},
	"vale": {"name": "Cmdr. Vale", "role": "Liberty Hub Control", "system": "solara", "color": Color(0.35, 0.8, 1.0),
		"face": "vale", "voice": 1.3, "female": true,
		"lines": {"friendly": ["[smile]Vale here. Keep your shields up and your credits spent.", "[normal]Liberty Hub is always open to you, pilot."]}},
	"oduya": {"name": "Port Master Oduya", "role": "New Terra Port", "system": "solara", "color": Color(0.45, 1.0, 0.6),
		"face": "oduya", "voice": 1.4, "female": true,
		"lines": {"friendly": ["[smile]Landing beacon's lit whenever you need it. Repairs are on the house.", "[normal]New Terra thanks you for keeping the lanes clear."]}},
	"rennick": {"name": "Capt. Rennick", "role": "Cargo hauler Bright Margin", "system": "solara", "color": Color(1.0, 0.8, 0.4),
		"face": "rennick", "voice": 0.85, "female": false,
		"lines": {"friendly": ["[serious]Rennick here. Appreciate the escort — raiders have been bold lately.", "[smile]If you hear of work on the Vega run, I'm hauling."]}},
	"voss": {"name": "Shade", "role": "Hoard's lieutenant · Raiders", "system": "solara", "color": Color(1.0, 0.3, 0.3),
		"face": "voss", "voice": 0.72, "female": false,
		"lines": {"enraged": ["[angry]You killed my wingmate. I'll be waiting in the belt, cadet.", "[smile]Every raider in Solara knows your ship now.", "[serious]Call me again and I'll trace the signal to your hull."]}},
	"amari": {"name": "Chief Amari", "role": "Frontier Exchange", "system": "vega", "color": Color(1.0, 0.72, 0.35),
		"face": "amari", "voice": 1.35, "female": true,
		"lines": {"friendly": ["[smile]Welcome to the frontier. Out here, we pay for what you bring back.", "[serious]Corsairs run the ice field. Watch your flank."]}},
	"kessler": {"name": "Hoard", "role": "Corsair warlord of Vega", "system": "vega", "color": Color(0.75, 0.4, 1.0),
		"face": "kessler", "voice": 0.62, "female": false,
		"lines": {"enraged": ["[angry]That was my crew, Unity dog. Vega will be your grave.", "[smile]Run back through your gate while you still can.", "[serious]Some secrets should never die. Neither should grudges. There's a price on your ship."]}},
}
# Enemy pilots who hail you (faces from the enemy dossiers). Each enemy ship gets one of its faction's pilots.
const PILOTS := {
	"raider": [
		{"name": "Scar Jackal", "unit": "R-11", "face": "jackal", "voice": 0.85, "female": true,
			"lines": ["[serious]Hunt. Dismantle. Leave nothing.", "[angry]Target acquired. Your hull will be scrap.", "[smile]Pursue. Isolate. Terminate. Repeat."]},
		{"name": "Ember Wraith", "unit": "A-21", "face": "wraith", "voice": 1.25, "female": true,
			"lines": ["[smile]Beauty is just another weapon.", "[angry]Silence is a kinder world. Let me show you.", "[serious]Turn around, pilot. Last warning."]},
	],
	"corsair": [
		{"name": "Iron Revenant", "unit": "X-12", "face": "revenant", "voice": 0.55, "female": false,
			"lines": ["[serious]Death remains the most efficient protocol.", "[angry]Those who resist become data.", "[smile]Steel remembers what you forget."]},
		{"name": "Frost Banshee", "unit": "W-09", "face": "banshee", "voice": 1.3, "female": true,
			"lines": ["[serious]Silence finds you before the cold does.", "[smile]Cold erases louder than bullets.", "[angry]You won't hear me coming."]},
	],
}
const ENEMY_LEADER := {"raider": "voss", "corsair": "kessler"}

# Generic enemy pilots: the rank and file who fly UNDER the named squad leaders above (they never replace them).
# Portraits AX-01..06 from the "enemy comms portraits" sheet, two states each: assets/enemy_pilots/<id>_normal.jpg and
# <id>_damaged.jpg (cracked mask). They live in the "enemies" content pack, not the core download.
# "hurt" = the line they say once their mask has cracked (from the reference sheet).
const GENERIC_PILOTS := [
	{"id": "ax01", "unit": "AX-01", "type": "Standard", "voice": 0.9, "female": false, "hurt": "...Still in the fight..."},
	{"id": "ax02", "unit": "AX-02", "type": "Recon", "voice": 1.1, "female": false, "hurt": "Target... acquired..."},
	{"id": "ax03", "unit": "AX-03", "type": "Desert", "voice": 0.8, "female": false, "hurt": "...Cover me..."},
	{"id": "ax04", "unit": "AX-04", "type": "Arctic", "voice": 1.2, "female": true, "hurt": "We're not done yet..."},
	{"id": "ax05", "unit": "AX-05", "type": "Jungle", "voice": 0.75, "female": false, "hurt": "...Hold the line..."},
	{"id": "ax06", "unit": "AX-06", "type": "Elite", "voice": 1.0, "female": true, "hurt": "You'll regret this..."},
]
const GENERIC_HURT := 0.5   # NORMAL above this share of total health, DAMAGED at or below (latched: never flips back)
# Short combat chatter by event. Named leaders keep their own personality lines (PILOTS / CHARACTERS).
const CHATTER := {
	"target_acquired": ["Target acquired.", "Contact. Engaging.", "Eyes on the target."],
	"taking_fire": ["Taking fire!", "I'm hit!", "He's on me!"],
	"shields_failing": ["Shields failing!", "Shields are down!"],
	"wing_damaged": ["Wing damaged!", "Lost a wing — still flying!"],
	"arm_damaged": ["Arm's gone!", "Lost an arm — still fighting!"],
	"regroup": ["Regroup on me!", "Form up — regroup!"],
	"retreat": ["I'm pulling out!", "Retreat — falling back!"],
	"missile_incoming": ["Missile incoming!", "Missile lock — break!"],
	"leader_down": ["Leader's down!", "We lost the leader!"],
	"reinforcements": ["Reinforcements inbound.", "More of us coming — hold on."],
	"enemy_transforming": ["He's transforming!", "Target's changing shape!"],
	"enemy_warp": ["He's spooling warp — stop him!", "Warp signature! Don't let him jump!"],
	"critical_damage": ["Critical damage!", "Hull critical — I can't hold!"],
}

# ---------------------------------------------------------------- v9.2 (owner): the hub lockdown (Breakout)
# Dock where your standing is HOSTILE or worse: the alarm goes off, no launching until you fight through to the hangar.
# v9.6 (owner's rules): force fields (open only while a guard fires), hits by rank, zones, laser blade duels, waves.
const BREAKOUT_ON := true
## v12.30 (owner: "a mini game is better than the panorama"): the lockdown is a 3D on-foot escape through destructible
## graybox rooms (StationEscape / VoxRoom); then their fleet chases you and that station won't let you dock.
const ESCAPE_3D := true
const ESCAPE_IN_SPACE := true   # v12.38: the breakout runs in the real mech game (boarding), with the whole HUD
const ESCAPE_TIME := 300.0
## v12.39 EJECT / ENTER (owner): on foot at human size on a world
const PILOT_H := 3.8           # v13.279 (owner: "one universal size for the pilot, people-sized everywhere: planets, ships, even the stations a little smaller"): every pilot, crew member, guard and city person is this tall (a mech is 3-4 times bigger)
const FOOT_H := PILOT_H        # m tall (on foot on a planet; was 1.8)
const FOOT_CAM_K := FOOT_H / 1.8   # the on-foot camera was set for a 1.8 m pilot: its distances scale with him
# v13.400 (owner: "I like the first option": the Metal Gear Solid 4/5 camera for the pilot on foot):
# [right, up from the head, back, look up/down from the head], in FOOT_CAM_K units (a 1.8 m man)
const FOOT_CAM_RUN := [0.55, 0.9, 4.6, -0.5]   # moving: floats behind, above and a little right, so you see the room
const FOOT_CAM_AIM := [0.75, 0.15, 2.0, 0.0]   # aiming: tight over the right shoulder
const FOOT_CAM_AIM_FOV := 40.0
const FOOT_CAM_AIM_HOLD := 1.2                # s it stays in over the shoulder after you stop firing
const FOOT_CAM_EASE := 6.0                     # how fast it moves between the two
const FOOT_SPEED := 7.0 * FOOT_CAM_K   # m/s at most (a stride as long as he is tall)
const SPRINT_K := 1.8          # v12.45: SPEED RUN top speed at the start (x the walk)
const SPEED_BOOST_K := 4.0     # ... and fully built up (Metroid's speed booster)
const RAM_SHIELD_DRAIN := 6.0   # v13.75 (owner): the ship's swirling RAM SHIELD: energy a second
const RAM_SHIELD_MIN := 10.0
const HEAT_COVER := 0.55       # v13.147 (owner: "a heat shield, only the front of the ship"): share of the ship's length the gold field covers, from the nose
const HEAT_SCALE := 1.1        # the field is the ship's own shape, this much bigger
const SWIRL_POINTS := 22       # sparks in each of the two swirling strands
const SWIRL_TURNS := 1.3       # turns each strand makes round the ship from nose to tail
const SWIRL_SPEED := 1.6       # how fast they swirl (rad/s; 4x in a barrel roll)
const RAM_WARP_SPEED := 1500.0  # v13.77 (owner): warp with the ram shield up runs at this (m/s), about half the normal warp    # ... energy needed to raise it
const CUTTER_WRECKS := true    # v13.73 (owner): the breakout's short cuts are blocked by cuttable wreckage (not sealed doors)
const CUTTER_RANGE := 160.0    # m: how far the cutter reaches
const CUTTER_SPAN := 0.6       # a cut must cross this share of the wreck to cut it through
const RUSH_CHARGE := 0.9       # v13.72 (owner): WARP on foot / in the mech charges this long, then you RUSH
const RUSH_SPEED := 160.0      # m/s: the rush (the jump attack's burst feel; the ship's warp is far faster)
const RUSH_FOOT_K := 0.3       # ... on foot at human size, this share of it
const MECH_COAST_DRAG := 0.25   # v13.142: the mech with its engine killed on the ground slides on, losing speed this slowly
const RUSH_REACH := 8.0        # m past an enemy's own size: run into it and it is smashed
const SPEED_BUILD := 1.6       # s of running to build it up
const JETPACK_SPEED := 22.0    # m/s flying on foot with GROUND off
const JETPACK_BOOST_K := 1.8   # THRUST boost
const EJECT_MAX_SPEED := 6.0   # slow enough to get out
const EJECT_MAX_ALT := 14.0    # m over the ground at most
const EJECT_STEP := 9.0        # m to the side you step out
const ENTER_REACH := 16.0      # m from your mech / ship to ENTER      # s to reach the launch bay
const RECALL_ALT := 60.0        # v13.299 (owner: "call your ship and it flies to you"): m over the ground it flies at
const RECALL_SPEED := 140.0     # m/s across
const RECALL_CLIMB := 30.0      # m/s up and down
const PARK_LAND_SIDE := 12.0    # m beside you it lands (inside ENTER_REACH)
const PARK_BEAM_H := 400.0      # m: the beam over your parked ship / mech while you're on foot
const PARK_BEAM_COLOR := Color(0.35, 0.85, 1.0)
const PARK_TELL_AT := [150.0, 400.0, 1000.0, 2500.0]   # m: Aurora says how far your ship is as you pass each
const PARK_TELL_RESET := 60.0   # m: back by it, she starts over
const ESCAPE_CAM := [0.5, 0.84, 0.5, 6.0]   # v13.69 (owner): the breakout camera, in pilot heights: right of him, eye height, behind; it looks at the point this many heights ahead (the guns' aim)
const ESCAPE_PILOT_H := PILOT_H # m: the breakout pilot (was 13, drawn at the mech's size; v13.279 owner: people-sized, a little smaller in the stations too)
const ESCAPE_CHASERS := 20
## v12.46 (owner: "Metal Gear: guards walking around ... Freeze, you're under arrest ... only then you're locked down"):
## the breakout hub. Guards patrol their rooms; one that sees you (same room, in front of him, near enough; or right on
## you) arrests you: ALERT, the hangar door locks until you hit the console in the SECURITY OFFICE. Die and you're back
## at the start, unseen. The guards are soldiers (the station faction's GLB soldier), not mechs.
const BREAKOUT_SHELL_SHOWN := false   # v12.49 (owner: "it was there just as a guide ... bulky, blocking the view"): the station model only shapes the layout
const LANDING_FILM_MIN := 4.0   # v12.52: s the landing film runs at least ...
const LANDING_FILM_MAX := 14.0  # ... and at most (while the ground under you is built)
## v12.52: Aurora's notes on a sector you've been to before (by biome key)
const PLANET_HINTS := {
	"ocean": "Mostly open water: land is scarce, watch your altitude.", "coast": "Coastline and city: friendly ground, good for a pad.",
	"canyon": "Deep red canyons: tight walls, easy to clip a wing.", "forest": "It's lush: dense forest, plenty of cover, trees burn.",
	"jungle": "Thick jungle: big trees, low visibility, things hide in there.", "desert": "Dry dunes and heat: no water, long sight lines.",
	"ice": "Ice and snow: slick ground, cold sinks your shields slower but it's empty out there.", "tundra": "Cold, open tundra.",
	"mountains": "High mountains: sheer drops, the air's thin up top.", "lava": "Lava fields: hot ground, don't land in the bright stuff.",
	"volcanic": "Volcanic: lava pockets under the crust, mind where you dig.", "crystal": "Crystal fields: they glow and they're worth credits.",
	"barren": "Barren rock and craters: no air to speak of, nothing grows.", "moon": "A moon: craters and dust, low cover.",
	"swamp": "Swamp: wet, low ground, bad footing.", "city": "Capital city: their people, their guns. Mind your manners.",
	"industrial": "Industrial sprawl: refineries and pipe runs, lots of hard cover.", "wasteland": "Wasteland: scorched and empty, raiders like it here.",
	"toxic": "Toxic air: don't hang around outside the cockpit.", "machine": "Machine world: the ground itself is built. Odd readings.",
	"clouds": "A gas world: endless cloud, nowhere solid to land."}
const LIFT_SPEED := 18.0        # v12.51: m/s a lift platform moves
const GUARD_H := PILOT_H        # m: station guards, the pilot's own size (was 13)
const FLEET_MECH := true         # v13.128 (owner): aboard a fleet ship in your mech; EJECT for the low pilot rooms
const SHIP_PILOT_H := PILOT_H    # m: the pilot (and the crew) inside a fleet ship (v13.137 owner: "mechs are 3 to 4 times bigger than pilots")
const SHIP_ENTER_REACH := 60.0   # m: this close to the parked mech, ENTER
const SHIP_PILOT_GUN := "HL_WPN_DarkGunSet_02"   # v13.134: the pilot's gun inside a fleet ship (a GLB mech long gun, scaled to him)
const CUTTER_FIND_CHANCE := 0.5  # v13.133: a fleet ship holds your next cutter (lv 1-3) this often
const SHIP_EJECT_STEP := 26.0    # m: the pilot steps out this far to the mech's side
const GUARD_HP := 70.0          # a soldier: far less than a mech
# v13.148 (owner: "I have a lot of characters, use them as placeholders ... keyholders ... on a solid board, the size of
# a pilot; they have a profile picture in case we talk"): a faction's named crew as standees (a cut-out on a stand) aboard
# its ships. "card" = the key card level he carries (0 = crew walking round; "captain" = the capture target). Names are
# placeholders until the owner names them. Pictures: assets/crew_standees/<faction>_<id>.png, faces assets/portraits/imp_<id>_normal.png
const FACTION_CREW := {"Imperium": [   # v13.150 (owner: "3 keyholders per ship, a captain for each one"): a pool; each ship takes its own
	{"id": "officer_m", "name": "Imperium Lieutenant", "face": "imp_officer_m"},
	{"id": "officer_f", "name": "Imperium Commander", "face": "imp_officer_f"},
	{"id": "warlord", "name": "Imperium Warlord", "face": "imp_warlord"},
	{"id": "sergeant", "name": "Imperium Sergeant", "face": "imp_sergeant"},
	{"id": "elf", "name": "Imperium Sorceress", "face": "imp_elf"},
	{"id": "captain", "name": "Imperium Captain", "face": "imp_captain"},
	{"id": "comms", "name": "Imperium Comms Officer", "face": "imp_comms"},
	{"id": "zealot", "name": "Imperium Zealot", "face": "imp_zealot"},
	{"id": "highlord", "name": "Imperium High Lord", "face": "imp_highlord", "capital": true}]}   # (the capital ship's captain)
# v13.151 (owner: "I have mechs for different factions, levels 1 2 3 ... a placeholder with a hit box board behind it,
# mixed into the ships"): the faction mech pictures as mech-size standees guarding the big (mech) rooms aboard. Files
# assets/crew_standees/mech_<faction>_l<level>.png (the levels are a guess from the pictures). How many per ship class:
const FLEET_MECH_GUARDS := {   # v13.154 (owner: "the higher the fleet vessel, the higher the level of mech; small ships mostly level 1
	# with one or two stronger; it gets harder up to the capital ships"): the mech guards aboard each class, by level
	"Scout": [1], "Bomber": [1], "Escort": [1, 1], "Frigate": [1, 1, 2], "TroopTransport": [1, 1, 2, 2], "Resupply": [1, 1, 2],
	"Destroyer": [1, 2, 2, 3], "Cruiser": [2, 2, 2, 3, 3], "Capital": [2, 2, 3, 3, 3, 3]}
const MECH_LEVEL_HP := [1.0, 1.6, 2.4]   # a mech guard's health by level (L1 = the regular mech)
## v13.540 (owner: the mechs and crew "weren't walking, they were just sliding"): false = real 3D mechs and soldiers
## walking on real clips instead of the v13.148/151 picture standees
const STANDEES := false
const MECH_STANDEE_K := [1.0, 1.15, 1.35]   # v13.153: a mech standee's height by level (L1 the regular mech)
# v13.155 (owner: "write them a script for when you get the passwords"): what each crew member says when you TALK to him
# for his door code. {door} = the door colour, {code} = this run's code. One line is picked at random.
const CREW_LINES := {
	"officer_m": ["{door} doors? Fine. {code}. And you didn't hear it from me, guest.",
		"Lieutenant's honour, it's {code}. Touch nothing you can't pay for."],
	"officer_f": ["The {door} code is {code}. Command trusts our guests. I don't.",
		"{code}. Walk straight through, and I'll know if you wander."],
	"warlord": ["...{code}. The {door} doors. Go, before I change my mind.",
		"You have the nerve to ask me? {code}. Remember whose ship this is."],
	"highlord": ["My ship welcomes you. The {door} seal answers to {code}. Do not make me regret it.",
		"Children always want the keys. {code}. Mind where you step."],
	"sergeant": ["Code's {code}. {door} doors. Wipe your boots.",
		"Hah. {code}. If the Lieutenant asks, you found it on the floor."],
	"elf": ["The {door} wards open to {code}. Speak it softly.",
		"So curious. {code}. The ship will remember you."],
	"captain": ["{door} doors: {code}. My crew, my rules. Behave.",
		"{code}. You get one walk-through, pilot. Make it count."],
	"comms": ["Transmitting... {door} access, {code}. Logged under 'guest'.",
		"Code {code}. Channel's open if you get lost. Don't get lost."],
	"zealot": ["The {door} door yields to {code}. The Throne sees you.",
		"{code}. Walk in the light of the Imperium, stranger."],
	"": ["The {door} doors? Code's {code}. Don't tell anyone I told you.",
		"{code}. Now move along before my sergeant sees us talking.",
		"Fine. {code}. You owe me a drink."]}
const CREW_WALKERS := 2   # v13.150: crew from the pool (not this ship's keyholders) walking round each ship
const STANDEE_BASE := Color(0.12, 0.13, 0.16)   # the stand under a cut-out
const SHIP_MAP_PLAN_PIC := false   # v13.395 (owner: "the blueprint isn't accurate to the gameplay map"): the plan picture under the ship map (off: the map draws the real decks)
const SHIP_MAP_WALL_K := 0.0022   # v13.395: the map's wall lines this share of the ship's size wide (a few pixels)
const SHIP_MAP_DOOR_BAR := 6.0     # m: a card door's bar across its doorway on the ship map
const TIDY_JOG := 12.0          # v13.397: hall pieces whose sides miss by up to this (m) are lined up
const TIDY_MIN_DOOR := 12.0     # v13.397: a doorway piece is narrowed to its openings only if that leaves at least this (m)
const POLY_CELL := 24.0         # v13.395: a shaped room's solid corners are blocked on a grid no coarser than this (m) (was up to 85 m in a capital's hangar)
const DOOR_LANE_PAST := 24.0     # v13.395: a doorway's clear lane runs this far (m) past the point where it meets the room's open floor
const BOARD_MECH_PAD := 5.0    # v13.395 (owner: "I got stuck ... the mech was a little too big"): the mech's own room round it against walls aboard (it used the ship's 8 m: a 16 m hall fit it only dead centre)
# v13.398 (owner: our ship insides "look like a bunch of cardboard boxes put together ... use Kenney's kit"): ships whose decks
# are dressed with the Kenney Space Station Kit (CC0, kenney.nl). The deck plan, map, doors, keys and collision stay as they are.
const KIT_SHIPS := []   # v13.597: the Imperium capital is the tabletop's finished rooms now
#const KIT_SHIPS_WAS := ["imperium_capital", "unity_capital"]   # v13.402: + Unity capital (the owner's panel art on its walls)
const KIT_TILE_MECH := 25.0      # one kit tile in a mech room / hall (m): walls stack in rows of this height
const KIT_TILE_PILOT := 6.0      # one kit tile in a pilot room (m)
const KIT_FLOOR_K := 2.0         # floor tiles are this many wall tiles wide
const KIT_WALL_DEPTH_K := 0.35   # wall piece thickness, as a part of a tile
const KIT_PROP_EVERY := 3        # a prop every this many wall tiles along a room's walls (not halls)
const KIT_DOOR_CLEAR_K := 1.6    # no prop within this many tiles of a doorway
const KIT_VIEW_MECH := 1400.0    # a room's dressing draws only within this distance (phones)
const KIT_VIEW_PILOT := 260.0
const KIT_HALL_DEPTH_K := 0.12   # a hall's wall pieces are this thin (part of a tile)
const KIT_METALLIC := 0.15       # the kit's own materials are fully metal (black with nothing to reflect)
const KIT_ROUGH := 0.6
const KIT_PROP_W := 1.4
# v13.399 (owner: "that purple don't look like no space station to me ... Odyssey 2 does"): the Odyssey 2 hall's look on kit decks
const ODY_GLOW := Color(0.75, 0.95, 1.0)     # the light strips (cool white)
const ODY_WARM := Color(1.0, 0.86, 0.55)     # the light over a doorway
const ODY_GLOW_ENERGY := 2.2
const ODY_STRIP_W := 0.08         # a light strip's width, as a part of a tile
const ODY_FLOOR_IN := 0.12        # the floor strip sits this far (tiles) off the wall
const ODY_CEIL_IN := 0.25         # ... the ceiling strip this far
const ODY_BAR_EVERY_HALL := 2.0   # a light bar across a hall's roof every this many tiles
const ODY_BAR_EVERY_ROOM := 4.0   # a light panel over a room every this many tiles
const ODY_BAR_HALL_W := 0.45      # a hall's light bar spans this share of its width
const ODY_PANEL_K := 1.6          # a room's light panel is this many tiles long
const ODY_JAMB_W := 0.22          # a striped door frame is this many tiles wide
const ODY_HAZARD_M := 3.0         # m: one yellow-black stripe pair
const ODY_DECK := Color(0.1, 0.11, 0.13)
const ODY_CEIL := Color(0.78, 0.8, 0.83)
const ODY_FLOOR_DARK := 0.22      # the kit's floor tiles darkened to this
const ODY_FLOOR_ROUGH := 0.12
const ODY_FLOOR_METAL := 0.45
const ODY_WALL_WHITE := 0.35      # the kit's wall panels pulled this far toward white
const ODY_WALL_ROUGH := 0.35
const ODY_AMBIENT := Color(0.92, 0.92, 0.92)
const ODY_AMBIENT_ENERGY := 0.85
# v13.399 (owner: "remember how I taught you how to extrude walls?"): the wall's cross-section, swept along every wall run.
# [inward (part of PROFILE_DEPTH x tile), height (part of the room's height)], from the roof down to the deck:
# down a little, out to the side, down, angled out like a stair, down, sloped back, down to the deck.
const PROFILE_WALLS := true
const WALL_PANEL_K := 0.75        # v13.402: one panel of the owner's wall art is this many kit tiles high
const WALL_TINT := Color(0.82, 0.84, 0.86)
const WALL_TINT_PILOT := Color(0.55, 0.57, 0.6)   # v13.404 (Syndrome reference): pilot halls and rooms are darker
const SYN_PIPES := true
const SHIP_SKIN := {"unity": "clean", "imperium": "imperial"}   # v13.408: Imperium = grey-black Imperial (his grey sheets, yellow taken out) until his own sheet   # v13.406 (owner: "Unity should look more like this"): white and blue for Unity
const CARD_SCENE_T := 2.4   # v13.416: seconds of the key-card door scene (on foot at a card door)
const IMPERIAL_STRIP := {"other": 6.66, "medical": 5.24, "engine": 6.66, "hangar": 2.59, "command": 5.97, "armory": 5.34, "quarters": 3.55, "cargo": 6.66}   # v13.409: the owner's Imperial wall strips: width / height of each
const IMPERIAL_MECH := {"other": 2.05, "hangar": 1.74, "cargo": 1.57, "engine": 1.35}   # v13.410: the owner's mech-size Imperial walls: width / height
const IMPERIAL_MECH_TILE := 48.0   # one mech-size deck / roof tile covers this much
const SHIP_SKIN_DEFAULT := "grime"     # the Syndrome-style sheets ("like a facility ... a scary one") for the rest for now
const CLEAN_LAMP := Color(0.75, 0.95, 1.0)
# v13.408 (owner, on Syndrome's halls: "not square ... look how unique the shape is ... the way it lines up to the glass")
const HALL_KICK := 0.9            # m: the slanted kick panel along the floor
const HALL_SLANT := 1.8           # m: the slanted upper wall into the roof
const HALL_PANE := 2.4            # m: one panel of the upper slant
const HALL_GLASS_EVERY := 3       # every 3rd panel of the upper slant is glass
const HALL_FRAME_EVERY := 4.5     # m between heavy frames across a hall
const HALL_FRAME_D := 0.6         # m: a frame's depth
const HALL_FRAME_S := 0.35        # m: how far a frame stands in from the walls
const SYN_GLASS := Color(0.25, 0.45, 0.6)
const FRAME_CLEAN := Color(0.62, 0.65, 0.7)
const FRAME_GRIME := Color(0.28, 0.27, 0.26)
const CLEAN_BAY_H := 1.0   # v13.407: the clean bay strip fills the whole wall height in big rooms (no stacked wallpaper)
const SYN_SHRINK := true          # v13.405 (owner: "Yes pilots room shrink"): big pilot rooms become Syndrome-sized spaces
const SYN_ROOM := 22.0            # m: the room left in the middle (across the short way)
const SYN_ROOM_ASPECT := 1.4      # ... a long room keeps a bit of its length
const SYN_HALL := 5.0             # m: the halls from its doors (the pilot is 3.8 m tall)
const SYN_CEIL := 7.5             # m: the low roof (raised to clear the tallest door)
const SYN_STRIP_M := 30.0         # m: one length of the wall strip
const SYN_LAMP_EVERY := 9.0       # m between dim roof lamps
const SYN_WALL_TINT := Color(0.85, 0.83, 0.8)
const SYN_DIM := Color(0.85, 0.72, 0.5)            # dim amber light strips in pilot spaces
const SYN_DIM_ENERGY := 1.1
const SYN_LIGHT_SPREAD := 2.0                      # roof lights this many times further apart in pilot spaces
const SYN_PIPE := Color(0.32, 0.34, 0.37)
const SYN_PIPE2 := Color(0.55, 0.36, 0.2)          # a copper line in each bundle
const SYN_CLAMP := Color(0.18, 0.19, 0.21)
# the pipe bundle under the roof ledge: [height (share of the room), radius (tiles), out from the ledge (tiles), material]
const SYN_BUNDLE := [[0.86, 0.045, 0.0, "pipe"], [0.82, 0.03, 0.1, "pipe2"], [0.78, 0.04, 0.02, "pipe"], [0.74, 0.025, 0.12, "pipe"]]
const SYN_CLAMP_EVERY := 1.4                       # tiles between clamps
const SYN_CLAMP_D := 0.24
const FLOOR_SHEET_M := 32.0     # v13.403: the deck-plate sheet covers this many metres
const FLOOR_TINT := Color(0.9, 0.9, 0.95)
const CEIL_SHEET_M := 40.0
const CEIL_TINT := Color(0.8, 0.82, 0.86)
const KIT_PROPS := false   # v13.402: the Kenney props scaled to mech size read as big orange blobs: off until real ones are made
const PROFILE := [[0.0, 1.0], [0.0, 0.9], [0.35, 0.9], [0.35, 0.72], [0.85, 0.6], [0.85, 0.32], [0.45, 0.2], [0.45, 0.0]]
const PROFILE_LIGHTS := [2]        # the ledges that get a light line under them (index into PROFILE)
const PROFILE_DEPTH := 0.6         # the wall's deepest point, in tiles, in a room
const PROFILE_DEPTH_HALL := 0.22   # ... in a hall (the mech still needs the width)
const PROFILE_RIB_EVERY := 2.0     # an upright rib every this many tiles
const PROFILE_RIB_W := 0.28        # a rib's width (tiles)
const PROFILE_RIB_OUT := 1.05      # how far a rib stands out (part of the depth)
const PROFILE_RIB_TOP := 0.9       # how high a rib runs (part of the room's height)
const PROFILE_PANEL_M := 12.0      # m: one wall panel between seams
const PROFILE_WHITE := Color(0.9, 0.92, 0.94)
const PROFILE_RIB_COL := Color(0.32, 0.34, 0.37)          # a prop along a mech room's wall is this many tiles wide
const KIT_ISLAND_EVERY := 7.0    # islands of props out on a big room's floor, one every this many tiles
const KIT_ISLAND_W := 2.2        # an island piece is this many tiles wide
const KIT_ISLAND_WALL := 3.0     # an island keeps this many tiles off the room's walls
const KIT_ISLAND_DOOR := 6.0     # ... and this many from a doorway
const BOARD_PERSON_GAP := 2.2  # v13.597: on foot aboard: how near the pilot and a guard can stand, middle to middle (m)
const BOARD_MECH_GAP := 4.5    # ... and a guard mech
const BOARD_PILOT_PAD := 1.6   # v13.156: the pilot's own room round him against walls aboard (the ship's 8 m shut him out of pilot doors)
const ROOM_SPAWN_AREA := 9000.0   # v13.156: one guard per this much floor (u²) in a room, when its door first opens
const ROOM_SPAWN_MAX := 4         # ... at most this many per room
const ROOM_SPAWN_CAP := 40        # ... and no more once this many are aboard (phones)
const TOWER_LAZY_GUARDS := true    # v13.345: a tower's guards come in as its doors open, not all at the start
const TOWER_SPAWN_CAP := 16       # v13.345 (owner: a tower went white on his phone): a city tower holds fewer (its ten floors are big)
const STEALTH_CAUTION_TIME := 40.0   # v13.144 (owner, Metal Gear): s of searching before it goes back to NEUTRAL
const STEALTH_SEARCH_R := 900.0      # guards this near where you were go and search there
const STEALTH_SNEAK_DIST := 45.0     # m: hit a guard from behind this close and nobody knows
const STEALTH_RADIO_TIME := 2.5      # s a hit guard takes to radio it in (down before that: no ALERT)
const STEALTH_RADAR_RANGE := 600.0   # m from you to the radar's edge
const DOOR_MASTER := {1: "1234", 2: "2341", 3: "3412"}   # v13.144: the owner's master codes (yellow, orange, red doors); never shown in the game
## v13.574 (owner): the Tripo door devices at card doors, and the other Tripo props
const SCANNER_MODELS_MECH := ["hl_prop_devices_01", "hl_prop_devices_02"]    # standing units, by the big (mech) doors
const SCANNER_MODELS_PILOT := ["hl_prop_devices_03", "hl_prop_devices_04"]   # wall panels, by the pilot doors
const SCANNER_H := 10.0             # a door device's height (game units; a pilot stands about 9)
const SCANNER_MECH_K := 2.4         # ... times this by a mech door, so it reads from the cockpit
const SCANNER_MECH_DOOR_W := 30.0   # a doorway at least this wide is a mech door
const SCANNER_FRAME_GAP := 1.2      # the colour frame stands this far off the device
const SCANNER_FRAME_T := 0.22       # ... and its lines are this thick
const SCANNER_SIGN_PX := 0.045      # the sign's size (Label3D pixel size)
const SCANNER_NEAR := 70.0          # within this (x KEYPAD_MECH_K in a mech) the device answers: granted / denied
const SCANNER_OK_COL := Color(0.3, 1.0, 0.45)
const SCANNER_NO_COL := Color(1.0, 0.22, 0.2)
const PROPS_WAIT := 15.0            # longest boarding waits (s) for the props pack
const PROP_METAL := 0.15            # the Tripo props' metal (their own metal map read near-black)
const PROP_GLOW := 0.3              # ... and how much their picture glows (screens stay readable in a dim room)
const KEYPAD_R := 9.0                # the floor pad by a card door (step on it: the keypad)
const KEYPAD_OFF := 14.0             # how far past the doorway's edge it sits
const KEYPAD_SIDE := 24.0            # how far out from the wall
const KEYPAD_MECH_K := 3.6          # the mech (3-4x a pilot) reaches the pad from this many times further
const KEYPAD_REACH := 60.0           # v13.169 (owner: "tap the computer screen or target it"): the door computer works from this near (x KEYPAD_MECH_K in a mech)
const KEYPAD_SEE := 400.0            # the door computers show up as targets from this near (in sight)
const TALK_REACH := 45.0             # m: a card carrier this near can be talked to
const AURORA_TALK_DUCK_DB := -14.0           # v13.603: the game's sound while the page's Aurora speaks (silent while she listens)
const CARD_GAP_MIN := 3.9                  # m: v13.602: a slot between two solid things narrower than this is closed (the pilot is 3.2 m across)
# v13.601 (owner: "we need a smarter group ... better fighting instinct"): guards aboard fight as a squad (scripts/guard_tactics.gd)
const GUARD_TAC_RUN := 15.0                 # m/s: a guard changing spot (the pilot runs about 23)
const GUARD_TAC_MOVE_EVERY := [1.6, 3.2]    # s: he picks a new spot this often
const GUARD_TAC_PAUSE := 0.9                # s he stays at a spot and fires before the next move
const GUARD_TAC_MIN_STEP := 7.0             # m: a new spot is at least this far from where he stands
const GUARD_TAC_APART := 9.0                # m between two guards' spots
const GUARD_TAC_RANGE := {"rush": [9.0, 20.0], "left": [14.0, 30.0], "right": [14.0, 30.0], "hold": [26.0, 48.0]}   # m from you, by job
const GUARD_TAC_AIMED := 0.985              # cos: your crosshair is on him
const GUARD_TAC_SIDESTEP := 7.0             # m
const GUARD_TAC_DODGE_EVERY := [1.4, 2.6]   # s between two sidesteps
const GUARD_TAC_HURT := 0.5                 # share of his health: below it a hit sends him behind something
const GUARD_TAC_DUCK := 2.2                 # s out of sight
const GUARD_TAC_DUCK_AGAIN := 5.0           # s before he ducks again
const GUARD_SEE := 260.0        # m: how far a guard sees you (in front of him, in his room)
const GUARD_SEE_COS := 0.35     # his view cone (cos of the half angle)
const GUARD_NEAR := 70.0        # m: this close he notices you whichever way he faces
const GUARD_PATROL := 70.0      # m: the loop a guard walks round his post
const SPEED_CHARGE_K := 1.0     # v12.46 (owner: "charge before it runs fast"): while charging you run at the plain SPRINT_K pace
const GHOST_EVERY := 0.07       # s between the speed run's shadow runners
const GHOST_LIFE := 0.35        # s each one fades over
const GHOST_SCALE := 1.12      # v13.143 (owner: "the shadow should coat your body"): the clone wraps you, a little bigger, and rides with you
const GHOST_TRAIL := 0.6       # m it slips back behind you as it fades
# v11.15 (owner): a faction's own lockdown art: every guard is its helmeted soldier, and ONE boss (the marshal who
# comes to arrest you, laser blade) holds the hangar; the rooms before it end with no boss. boss_rush = how often he
# closes in for a blade duel instead of firing.
const BREAKOUT_ART := {
	"orion": {"guard": "res://assets/characters/orion/orion_guard_full.webp", "guard_portrait": "res://assets/characters/orion/orion_guard_portrait.webp",
		"boss": "res://assets/characters/orion/orion_warden_full.webp", "boss_portrait": "res://assets/characters/orion/orion_warden_portrait.webp",
		"boss_name": "Marshal Kade Voss", "one_boss": true, "boss_rush": 0.55,
		"anim": "res://assets/characters/orion/anim", "anim_pack": "anim_orion", "layers": true},   # v11.17: the owner's clips as sprite sheets (tools/crew/clip_sheet.py)
}
## v11.56 (owner): a battleship's inside: exactly 3 military rooms in its faction's own style (pictures:
## assets/rooms_battleship/<faction>/hangar.jpg, spine.jpg, generator.jpg; until they are in, a station room lit red).
## Alarm, waves pour in from all sides; clear one room to open the next; the generator core is the goal; then back out.
const BS_INTERIOR_ROOMS := ["bs_hangar", "bs_spine", "bs_generator"]
const BS_INTERIOR_TITLES := {"bs_hangar": "Breach hangar", "bs_spine": "Reactor spine", "bs_generator": "Generator core"}
const BS_INTERIOR_FALLBACK := {"bs_hangar": "shipyard", "bs_spine": "command", "bs_generator": "mech_dealer"}
const BS_INTERIOR_WAVES := [[5], [5, 8], [6, 10]]   # crew / soldiers per wave, room by room; then the room's boss
const BS_ESCAPE_TIME := 4.0                          # s: the run back to the hangar before you fly out
const BOARD_HP_OPEN := 0.5                           # v11.66 (owner): a battleship's hull at half (or less): its shield is gone for good, board it
const BOARD_SHIELD_DELAY := 15.0                     # v11.66 (owner: "the shield recovery takes a while"): s after the last hit before a battleship's shield starts back
const BOARD_SHIELD_REGEN := 0.01                     # ... then this share of the shield a second (other capitals: 0.02)
const BOARD_NEAR := 2800.0   # v11.89: 4x
#                           # v11.60: BOARD shows within this many metres of a battleship's hull (shield broken)
const REP_INFILTRATE := 15.0                         # standing lost with a faction whose battleship you infiltrate (owner: allies too)
const BREAKOUT_ROOMS := ["main_hub", "pilots_lounge", "shipyard"]   # the way to the hangar, one fight each
const BREAKOUT_WAVES := [[5], [5], [5, 10]]     # guards per wave, room by room (the hangar: five, then ten); then the boss
const BREAKOUT_MAX_ON_FLOOR := 5                # guards on the floor at once (the rest wait to walk in)
# the floor's zones, one guard each: [x from, x to, depth 0 = back .. 1 = front] (fractions of the screen)
const BREAKOUT_ZONES := [[0.08, 0.30, 0.0], [0.40, 0.60, 0.0], [0.70, 0.92, 0.0], [0.14, 0.38, 0.75], [0.62, 0.86, 0.75]]
const BREAKOUT_BOSS_ZONE := [0.38, 0.62, 0.45]
const BREAKOUT_SOLDIER_SLOTS := [1, 1, 1, 1, 5]   # roster slots of the guards (01 common trooper, 05 elite guard)
const BREAKOUT_LEADER_SLOTS := [2, 3, 4]         # the named member who leads each room, in turn ...
const BREAKOUT_FINAL_LEADER := 6                 # ... and the faction's leader holds the hangar
const BREAKOUT_HP := 100.0             # yours, full again in every room
const BREAKOUT_DMG_BASE := 4.0         # a shot that finds you: base + per rank of the shooter
const BREAKOUT_DMG_PER_RANK := 2.0
const BREAKOUT_BLADE_DMG := 14.0       # a blade strike you misread
const BREAKOUT_FIRE_RATE := 3.0        # your shots a second while the sight is on someone (one hit each)
const BREAKOUT_AIM_TIME := 0.9         # s a guard aims (the red line, field down) before it fires: time to duck or side-step
const BREAKOUT_FIRE_TIME := 0.7        # s it stays open after the shot
const BREAKOUT_CALM := [1.4, 3.4]      # s a guard patrols behind its field between shots
const BREAKOUT_WALK := 0.07            # how fast guards pace their zone (screen widths a second)
const BREAKOUT_RUSH_CHANCE := 0.18     # a guard runs at you instead of firing: blades
const BREAKOUT_RUSH_TIME := 1.1
const BREAKOUT_DUEL_WINDUP := 1.0      # s from the blade going up to the strike landing
const BREAKOUT_DUEL_RECOVER := 0.6
const BREAKOUT_CLEAR_PAUSE := 1.6
const BREAKOUT_DOWN_PAUSE := 2.2
const BREAKOUT_SIREN_SECONDS := 4.0
# v11.19 (owner: "4 layers ... they try to get closer and closer; at the front they catch you"): the LAYERS fight
# (a faction's BREAKOUT_ART "layers"): no force fields and no blade duels. Soldiers run in at the back, run sideways,
# and step up one layer at a time; each shot is a muzzle flash and a real laser bolt flying at you that you dodge
# (duck / side-step); one that stays at the front layer for BREAKOUT_CATCH_TIME catches you (arrested).
const BREAKOUT_LAYER_DEPTH := [0.0, 0.34, 0.67, 1.0]   # 4 layers, back to front
const BREAKOUT_LAYER_FEET := [0.60, 0.70, 0.81, 0.96]  # where their feet are on each layer (share of the screen)
const BREAKOUT_LAYER_SCALE := [0.50, 0.70, 0.95, 1.30] # how big they are there
const BREAKOUT_RUN := 0.22             # how fast they run sideways (screen widths a second)
const BREAKOUT_ADVANCE_TIME := 1.4     # s to step up one layer
const BREAKOUT_LAYER_WAIT := [1.6, 3.6] # s on a layer between moves (a shot or a step up)
const BREAKOUT_ADVANCE_CHANCE := 0.5   # each move: step up (else fire)
const BREAKOUT_CATCH_TIME := 3.2       # s at the front layer before they catch you
const BREAKOUT_TURN := 0.32          # v11.21 (owner: "360"): the LAYERS fight's view turns this share of the room a second (left stick)
const BREAKOUT_VIEW := 0.3           # share of the room's loop on screen
const BREAKOUT_FALL_SPEED := 2.0     # v11.23 (owner: "they fall down slow"): the fall clips play this much faster
const BREAKOUT_DEAD_SHOW := 2.4      # s a fallen one stays before it fades
const BREAKOUT_BOLT_TIME := 0.75       # s a laser bolt takes to reach you (time to dodge)

## v13.536 (owner: "the map should have different floor levels to choose from ... fog of war ... or get the map data
## like Metroid"): the ship map's floor tabs, fog (only rooms you've been in, until that deck's map room is reached)
const SHIP_MAP_FOG := true
const SHIP_MAP_ROOM_COL := Color(0.3, 1.0, 0.55)

## v13.537: the retro looks to choose from (space.set_retro)
const RETRO_LOOKS := {
	"ps2": {"scale": 0.5, "fog": 0.0015, "far": 1400.0},
	"ps1": {"scale": 0.33, "fog": 0.003, "far": 900.0},
	"mgs": {"scale": 1.0, "fog": 0.0022, "far": 1200.0, "tint": Color(0.80, 0.92, 0.95), "sat": 0.6, "contrast": 1.12, "ambient": 0.45},
}

## v13.538: the Imperium Capital's room models loaded in the background while you fly to it (this many at once)
const IMP2_WARM_AT_ONCE := 2

## v13.541 (owner: "wall panels no good. Use this panels" + his grey/yellow panel sheet): every ship and station wall
## is laid with this sheet (world-space, one copy per WALL_SHEET_SIZE units, about three pilots tall)
const WALL_SHEET := "res://assets/holodeck/panels/hl_wall_panels_01.jpg"
const WALL_SHEET_SIZE := 42.0
## v13.541 (owner: "the pilot rooms are tall narrow areas, that's bad ship design"): a pilot room's ceiling comes down to
## people height (the Imperium Capital's were 30-42 u = 8-11 pilots tall)
const PILOT_CEIL_H := 12.0

## v13.542 (owner: "the whole wall should just be this small section"; "the floor continually disappears"): pieces cut
## from the owner's sheet, each laid where it belongs (assets/holodeck/panels/hl_panel.gdshader)
const PANEL_WALL := "res://assets/holodeck/panels/hl_wall_panel_A.jpg"     # his crop: one wall panel, yellow kick strip
const PANEL_FLOOR := "res://assets/holodeck/panels/hl_floor_sq3.jpg"   # v13.543: a big square plate (owner: "bigger square tiles, not a bunch of little squares")
const PANEL_CEIL := "res://assets/holodeck/panels/hl_ceiling_sq1.jpg"   # v13.543: a big square framed panel
const PANEL_BAND_MECH := 34.0    # one wall band in mech rooms (5 bands to a 170 u deck)
const PANEL_BAND_PILOT := 12.0   # pilot rooms: one band, floor to the people-height ceiling
const PANEL_FLOOR_TILE := 48.0
const PANEL_CEIL_TILE := 48.0
## v13.543 (owner: "a variety ... not a checkerboard"; "the doors ... don't we have door images?")
const PANEL_WALL_ALTS := ["res://assets/holodeck/panels/hl_w1_vent_panel.jpg", "res://assets/holodeck/panels/hl_w2_plain_yellowtop.jpg", "res://assets/holodeck/panels/hl_w3_console.jpg"]
const PANEL_ALT_CHANCE := 0.3
const PANEL_DOOR := "res://assets/holodeck/panels/hl_door_hatch.jpg"   # the double-leaf hatch
# v13.550: the owner's own sheets (art/panels/owner_*_sheet_02.png), cut into atlases: 12 wall panels (4 x 3) and 9
# ceiling tiles (3 x 3); his 4 doors, one picked per door
const RIB_COL := Color(0.2, 0.215, 0.24)   # v13.566: hall ribs (the Imperium's dark gunmetal)
const CEIL_BEAM_COL := Color(0.92, 0.93, 0.95)   # v13.551: the ceiling beams' metal
const CEIL_BEAM_TEX_K := 1.0 / 120.0  # one ceiling-sheet repeat (3 x 3 tiles) every 120 units on the beams
const CEIL_LIGHT_GLOW := 0.8                     # the light panels between them (soft, no blown-out white)
const BRIDGE_ROOMS := ["upper2_4"]   # v13.560: the Imperium capital's bridge (kit BRIDGE_ROOMS): its own name, a full-height ceiling
const BRIDGE_WALL := "res://assets/holodeck/panels/hl_bridge_wall.jpg"      # v13.562: the owner's bridge art
const BRIDGE_CEIL := "res://assets/holodeck/panels/hl_bridge_ceiling.jpg"
const BRIDGE_FLOOR := "res://assets/holodeck/panels/hl_bridge_floor.jpg"
const BRIDGE_VIEW := "res://assets/skies/nebulax.jpg"   # what the bridge's viewscreen shows
const KIT_DOOR_H_MECH := 14.0     # v13.558: the room models' door openings (plan metres; tools/kit/imperium_kit_room.py)
const KIT_DOOR_H_PILOT := 4.2
const DOOR_TINT := Color(0.55, 0.66, 0.82)        # v13.557: door leaves read as doors (blue steel on warm grey walls)
const DOOR_FRAME_COL := Color(0.13, 0.14, 0.16)   # and a dark frame round every doorway
const PANEL_WALL_ATLAS := ["res://assets/holodeck/panels/hl_wall_atlas.jpg", 4, 3]
const PANEL_CEIL_ATLAS := ["res://assets/holodeck/panels/hl_ceil_atlas.jpg", 3, 2]   # v13.556: his 6 tiles without built-in lights (owner: "too many lights on top")
const PANEL_DOORS := ["res://assets/holodeck/panels/hl_door_v1.jpg", "res://assets/holodeck/panels/hl_door_v2.jpg", "res://assets/holodeck/panels/hl_door_v3.jpg", "res://assets/holodeck/panels/hl_door_v4.jpg"]

## v13.544: the loading icon's picture (the owner may draw one; "" = the built-in cyan spinner)
const LOADING_ICON := ""
## v13.546: the owner's manga sheets shown behind the loading line (one at random per load)
const LOADING_ART := ["res://assets/ui/loading/manga_01.jpg", "res://assets/ui/loading/manga_02.jpg", "res://assets/ui/loading/manga_03.jpg", "res://assets/ui/loading/manga_04.jpg", "res://assets/ui/loading/manga_05.jpg", "res://assets/ui/loading/manga_06.jpg", "res://assets/ui/loading/manga_07.jpg", "res://assets/ui/loading/manga_08.jpg", "res://assets/ui/loading/manga_09.jpg", "res://assets/ui/loading/manga_10.jpg", "res://assets/ui/loading/manga_11.jpg", "res://assets/ui/loading/manga_12.jpg"]
const START_ROOM_WAIT := 25.0     # v13.568: longest the start waits (s) for the quarters picture before opening the room anyway
const KIT_STEEL_COL := Color(0.3, 0.32, 0.36)   # v13.568: the room models' "gunmetal" props (was near-black: read as a hole on a phone)
const REACTOR_GLOW := [0.9, 1.6]    # v13.568: glow of the generator's column and of its bands (was 14: burnt out to white)
const BOARD_ARRIVAL_ALERT_R := 420.0   # v13.568: boarding an enemy ship, guards within this far of where you come aboard attack at once (0 = they patrol until they see you)
const BOARD_ARRIVAL_DELAY := 2.5      # ... after this many seconds
const DOOR_POCKET := true          # v13.571: door leaves part in the middle and slide into the wall, the part past the jamb not drawn (false: they slide out and stand beside the doorway)
const V2_SILL_LIFT := 0.12         # v13.568: a doorway piece's deck sits this far above the room floors (no flicker)
const BOARD_LOAD_HOLD := 1.2      # v13.568: seconds the finished loading screen holds (spinner turning, the deck drawing behind it) before the fade in
const LOADING_ART_SECS := 15.0   # v13.547 (owner: "randomly shuffle through the images ... maybe fifteen seconds")
