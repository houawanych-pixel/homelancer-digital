extends Node
## Content packs (autoload "Packs"): content that is not needed to start playing is NOT inside the main game
## download. Each pack is a small .pck next to the web build (packs/<name>.pck), fetched in the background or when
## the player goes somewhere that needs it, then mounted with ProjectSettings.load_resource_pack().
## Rule for growing the universe: every new planet / star system / big model set gets its own pack here, so adding
## content never makes the first load bigger. In the editor and desktop test runs the files are already in res://,
## so every pack counts as ready immediately.

signal pack_ready(name: String)

# folders: whole asset folders in the pack. match: only files whose name starts with this. probe: a file that exists
# once the pack is mounted. The main export leaves these folders out (export_presets.cfg exclude_filter).
const PACKS := {
	"assistant": {"folders": ["res://assets/assistant"], "probe": "res://assets/assistant/idle_a.ogv"},
	"crew_orion_lyra": {"folders": ["res://assets/crew/orion"], "match": "lyra_", "probe": "res://assets/crew/orion/lyra_idle.ogv"},   # v11.14: Orion's crew (one pack each)
	"crew_orion_sable": {"folders": ["res://assets/crew/orion"], "match": "sable_", "probe": "res://assets/crew/orion/sable_idle.ogv"},
	"crew_orion_iri": {"folders": ["res://assets/crew/orion"], "match": "iri_", "probe": "res://assets/crew/orion/iri_idle.ogv"},
	"crew_orion_vael": {"folders": ["res://assets/crew/orion"], "match": "vael_", "probe": "res://assets/crew/orion/vael_idle.ogv"},
	"crew_orion_garrick": {"folders": ["res://assets/crew/orion"], "match": "garrick_", "probe": "res://assets/crew/orion/garrick_idle.ogv"},   # v3.7: the owner's station assistant (green screen, keyed in the game)
	"room_savagers_main_hub": {"folders": ["res://assets/rooms/savagers"], "match": "main_hub.", "probe": "res://assets/rooms/savagers/main_hub.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_shipyard": {"folders": ["res://assets/rooms/savagers"], "match": "shipyard.", "probe": "res://assets/rooms/savagers/shipyard.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_mech_dealer": {"folders": ["res://assets/rooms/savagers"], "match": "mech_dealer.", "probe": "res://assets/rooms/savagers/mech_dealer.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_weapons": {"folders": ["res://assets/rooms/savagers"], "match": "weapons.", "probe": "res://assets/rooms/savagers/weapons.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_supplies": {"folders": ["res://assets/rooms/savagers"], "match": "supplies.", "probe": "res://assets/rooms/savagers/supplies.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_mission_center": {"folders": ["res://assets/rooms/savagers"], "match": "mission_center.", "probe": "res://assets/rooms/savagers/mission_center.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_medical_bay": {"folders": ["res://assets/rooms/savagers"], "match": "medical_bay.", "probe": "res://assets/rooms/savagers/medical_bay.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_command": {"folders": ["res://assets/rooms/savagers"], "match": "command.", "probe": "res://assets/rooms/savagers/command.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_private_quarters": {"folders": ["res://assets/rooms/savagers"], "match": "private_quarters.", "probe": "res://assets/rooms/savagers/private_quarters.jpg"},   # v3.8: the owner's 360 room
	"room_savagers_pilots_lounge": {"folders": ["res://assets/rooms/savagers"], "match": "pilots_lounge.", "probe": "res://assets/rooms/savagers/pilots_lounge.jpg"},   # v3.8: the owner's 360 room
	"room_orion_main_hub": {"folders": ["res://assets/rooms/orion"], "match": "main_hub.", "probe": "res://assets/rooms/orion/main_hub.jpg"},   # the owner's 360 room
	"room_orion_shipyard": {"folders": ["res://assets/rooms/orion"], "match": "shipyard", "probe": "res://assets/rooms/orion/shipyard4.jpg"},   # v11.40: + shipyard4 (the owner's hangar C, moving)   # the owner's 360 room
	"room_orion_mech_dealer": {"folders": ["res://assets/rooms/orion"], "match": "mech_dealer.", "probe": "res://assets/rooms/orion/mech_dealer.jpg"},   # the owner's 360 room
	"room_orion_weapons": {"folders": ["res://assets/rooms/orion"], "match": "weapons", "probe": "res://assets/rooms/orion/weapons2.jpg"},   # v11.42: + weapons2 (moving weapons mall)   # the owner's 360 room
	"room_orion_supplies": {"folders": ["res://assets/rooms/orion"], "match": "supplies.", "probe": "res://assets/rooms/orion/supplies.jpg"},   # the owner's 360 room
	"room_orion_mission_center": {"folders": ["res://assets/rooms/orion"], "match": "mission_center.", "probe": "res://assets/rooms/orion/mission_center.jpg"},   # the owner's 360 room
	"room_orion_medical_bay": {"folders": ["res://assets/rooms/orion"], "match": "medical_bay.", "probe": "res://assets/rooms/orion/medical_bay.jpg"},   # the owner's 360 room
	"room_orion_command": {"folders": ["res://assets/rooms/orion"], "match": "command.", "probe": "res://assets/rooms/orion/command.jpg"},   # the owner's 360 room
	"room_orion_private_quarters": {"folders": ["res://assets/rooms/orion"], "match": "private_quarters", "probe": "res://assets/rooms/orion/private_quarters2.jpg"},   # v11.46: + private_quarters2 (moving, empty)   # the owner's 360 room
	"room_orion_pilots_lounge": {"folders": ["res://assets/rooms/orion"], "match": "pilots_lounge.", "probe": "res://assets/rooms/orion/pilots_lounge.jpg"},   # the owner's 360 room
	"room_orion_planet_dreadholm_main_hub": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_main_hub.", "probe": "res://assets/rooms/orion/planet_dreadholm_main_hub.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_command": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_command.", "probe": "res://assets/rooms/orion/planet_dreadholm_command.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_mech_dealer": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_mech_dealer.", "probe": "res://assets/rooms/orion/planet_dreadholm_mech_dealer.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_medical_bay": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_medical_bay.", "probe": "res://assets/rooms/orion/planet_dreadholm_medical_bay.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_mission_center": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_mission_center.", "probe": "res://assets/rooms/orion/planet_dreadholm_mission_center.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_pilots_lounge": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_pilots_lounge.", "probe": "res://assets/rooms/orion/planet_dreadholm_pilots_lounge.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_private_quarters": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_private_quarters.", "probe": "res://assets/rooms/orion/planet_dreadholm_private_quarters.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_shipyard": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_shipyard.", "probe": "res://assets/rooms/orion/planet_dreadholm_shipyard.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_supplies": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_supplies.", "probe": "res://assets/rooms/orion/planet_dreadholm_supplies.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_orion_planet_dreadholm_weapons": {"folders": ["res://assets/rooms/orion"], "match": "planet_dreadholm_weapons.", "probe": "res://assets/rooms/orion/planet_dreadholm_weapons.jpg"},   # v11.72: the owner's Dreadholm planet room
	"room_covenant_main_hub": {"folders": ["res://assets/rooms/covenant"], "match": "main_hub.", "probe": "res://assets/rooms/covenant/main_hub.jpg"},   # the owner's 360 room
	"room_covenant_shipyard": {"folders": ["res://assets/rooms/covenant"], "match": "shipyard.", "probe": "res://assets/rooms/covenant/shipyard.jpg"},   # the owner's 360 room
	"room_covenant_mech_dealer": {"folders": ["res://assets/rooms/covenant"], "match": "mech_dealer.", "probe": "res://assets/rooms/covenant/mech_dealer.jpg"},   # the owner's 360 room
	"room_covenant_weapons": {"folders": ["res://assets/rooms/covenant"], "match": "weapons.", "probe": "res://assets/rooms/covenant/weapons.jpg"},   # the owner's 360 room
	"room_covenant_supplies": {"folders": ["res://assets/rooms/covenant"], "match": "supplies.", "probe": "res://assets/rooms/covenant/supplies.jpg"},   # the owner's 360 room
	"room_covenant_mission_center": {"folders": ["res://assets/rooms/covenant"], "match": "mission_center.", "probe": "res://assets/rooms/covenant/mission_center.jpg"},   # the owner's 360 room
	"room_covenant_medical_bay": {"folders": ["res://assets/rooms/covenant"], "match": "medical_bay.", "probe": "res://assets/rooms/covenant/medical_bay.jpg"},   # the owner's 360 room
	"room_covenant_command": {"folders": ["res://assets/rooms/covenant"], "match": "command.", "probe": "res://assets/rooms/covenant/command.jpg"},   # the owner's 360 room
	"room_covenant_private_quarters": {"folders": ["res://assets/rooms/covenant"], "match": "private_quarters.", "probe": "res://assets/rooms/covenant/private_quarters.jpg"},   # the owner's 360 room
	"room_covenant_pilots_lounge": {"folders": ["res://assets/rooms/covenant"], "match": "pilots_lounge.", "probe": "res://assets/rooms/covenant/pilots_lounge.jpg"},   # the owner's 360 room
	"room_imperium_main_hub": {"folders": ["res://assets/rooms/imperium"], "match": "main_hub.", "probe": "res://assets/rooms/imperium/main_hub.jpg"},   # the owner's 360 room
	"room_imperium_shipyard": {"folders": ["res://assets/rooms/imperium"], "match": "shipyard.", "probe": "res://assets/rooms/imperium/shipyard.jpg"},   # the owner's 360 room
	"room_imperium_mech_dealer": {"folders": ["res://assets/rooms/imperium"], "match": "mech_dealer.", "probe": "res://assets/rooms/imperium/mech_dealer.jpg"},   # the owner's 360 room
	"room_imperium_weapons": {"folders": ["res://assets/rooms/imperium"], "match": "weapons.", "probe": "res://assets/rooms/imperium/weapons.jpg"},   # the owner's 360 room
	"room_imperium_supplies": {"folders": ["res://assets/rooms/imperium"], "match": "supplies.", "probe": "res://assets/rooms/imperium/supplies.jpg"},   # the owner's 360 room
	"room_imperium_mission_center": {"folders": ["res://assets/rooms/imperium"], "match": "mission_center.", "probe": "res://assets/rooms/imperium/mission_center.jpg"},   # the owner's 360 room
	"room_imperium_medical_bay": {"folders": ["res://assets/rooms/imperium"], "match": "medical_bay.", "probe": "res://assets/rooms/imperium/medical_bay.jpg"},   # the owner's 360 room
	"room_imperium_command": {"folders": ["res://assets/rooms/imperium"], "match": "command.", "probe": "res://assets/rooms/imperium/command.jpg"},   # the owner's 360 room
	"room_imperium_private_quarters": {"folders": ["res://assets/rooms/imperium"], "match": "private_quarters.", "probe": "res://assets/rooms/imperium/private_quarters.jpg"},   # the owner's 360 room
	"room_imperium_pilots_lounge": {"folders": ["res://assets/rooms/imperium"], "match": "pilots_lounge.", "probe": "res://assets/rooms/imperium/pilots_lounge.jpg"},   # the owner's 360 room
	"room_solarion_main_hub": {"folders": ["res://assets/rooms/solarion"], "match": "main_hub.", "probe": "res://assets/rooms/solarion/main_hub.jpg"},   # the owner's 360 room
	"room_solarion_shipyard": {"folders": ["res://assets/rooms/solarion"], "match": "shipyard.", "probe": "res://assets/rooms/solarion/shipyard.jpg"},   # the owner's 360 room
	"room_solarion_mech_dealer": {"folders": ["res://assets/rooms/solarion"], "match": "mech_dealer.", "probe": "res://assets/rooms/solarion/mech_dealer.jpg"},   # the owner's 360 room
	"room_solarion_weapons": {"folders": ["res://assets/rooms/solarion"], "match": "weapons.", "probe": "res://assets/rooms/solarion/weapons.jpg"},   # the owner's 360 room
	"room_solarion_supplies": {"folders": ["res://assets/rooms/solarion"], "match": "supplies.", "probe": "res://assets/rooms/solarion/supplies.jpg"},   # the owner's 360 room
	"room_solarion_mission_center": {"folders": ["res://assets/rooms/solarion"], "match": "mission_center.", "probe": "res://assets/rooms/solarion/mission_center.jpg"},   # the owner's 360 room
	"room_solarion_medical_bay": {"folders": ["res://assets/rooms/solarion"], "match": "medical_bay.", "probe": "res://assets/rooms/solarion/medical_bay.jpg"},   # the owner's 360 room
	"room_solarion_command": {"folders": ["res://assets/rooms/solarion"], "match": "command.", "probe": "res://assets/rooms/solarion/command.jpg"},   # the owner's 360 room
	"room_solarion_private_quarters": {"folders": ["res://assets/rooms/solarion"], "match": "private_quarters.", "probe": "res://assets/rooms/solarion/private_quarters.jpg"},   # the owner's 360 room
	"room_solarion_pilots_lounge": {"folders": ["res://assets/rooms/solarion"], "match": "pilots_lounge.", "probe": "res://assets/rooms/solarion/pilots_lounge.jpg"},   # the owner's 360 room
	"room_elyza_main_hub": {"folders": ["res://assets/rooms/elyza"], "match": "main_hub.", "probe": "res://assets/rooms/elyza/main_hub.jpg"},   # the owner's 360 room
	"room_elyza_shipyard": {"folders": ["res://assets/rooms/elyza"], "match": "shipyard.", "probe": "res://assets/rooms/elyza/shipyard.jpg"},   # the owner's 360 room
	"room_elyza_mech_dealer": {"folders": ["res://assets/rooms/elyza"], "match": "mech_dealer.", "probe": "res://assets/rooms/elyza/mech_dealer.jpg"},   # the owner's 360 room
	"room_elyza_weapons": {"folders": ["res://assets/rooms/elyza"], "match": "weapons.", "probe": "res://assets/rooms/elyza/weapons.jpg"},   # the owner's 360 room
	"room_elyza_supplies": {"folders": ["res://assets/rooms/elyza"], "match": "supplies.", "probe": "res://assets/rooms/elyza/supplies.jpg"},   # the owner's 360 room
	"room_elyza_mission_center": {"folders": ["res://assets/rooms/elyza"], "match": "mission_center.", "probe": "res://assets/rooms/elyza/mission_center.jpg"},   # the owner's 360 room
	"room_elyza_medical_bay": {"folders": ["res://assets/rooms/elyza"], "match": "medical_bay.", "probe": "res://assets/rooms/elyza/medical_bay.jpg"},   # the owner's 360 room
	"room_elyza_command": {"folders": ["res://assets/rooms/elyza"], "match": "command.", "probe": "res://assets/rooms/elyza/command.jpg"},   # the owner's 360 room
	"room_elyza_private_quarters": {"folders": ["res://assets/rooms/elyza"], "match": "private_quarters.", "probe": "res://assets/rooms/elyza/private_quarters.jpg"},   # the owner's 360 room
	"room_elyza_pilots_lounge": {"folders": ["res://assets/rooms/elyza"], "match": "pilots_lounge.", "probe": "res://assets/rooms/elyza/pilots_lounge.jpg"},   # the owner's 360 room
	"room_unity_main_hub": {"folders": ["res://assets/rooms/unity"], "match": "main_hub.", "probe": "res://assets/rooms/unity/main_hub.jpg"},   # the owner's 360 room
	"room_unity_shipyard": {"folders": ["res://assets/rooms/unity"], "match": "shipyard.", "probe": "res://assets/rooms/unity/shipyard.jpg"},   # the owner's 360 room
	"room_unity_mech_dealer": {"folders": ["res://assets/rooms/unity"], "match": "mech_dealer.", "probe": "res://assets/rooms/unity/mech_dealer.jpg"},   # the owner's 360 room
	"room_unity_weapons": {"folders": ["res://assets/rooms/unity"], "match": "weapons.", "probe": "res://assets/rooms/unity/weapons.jpg"},   # the owner's 360 room
	"room_unity_supplies": {"folders": ["res://assets/rooms/unity"], "match": "supplies.", "probe": "res://assets/rooms/unity/supplies.jpg"},   # the owner's 360 room
	"room_unity_mission_center": {"folders": ["res://assets/rooms/unity"], "match": "mission_center.", "probe": "res://assets/rooms/unity/mission_center.jpg"},   # the owner's 360 room
	"room_unity_medical_bay": {"folders": ["res://assets/rooms/unity"], "match": "medical_bay.", "probe": "res://assets/rooms/unity/medical_bay.jpg"},   # the owner's 360 room
	"room_unity_command": {"folders": ["res://assets/rooms/unity"], "match": "command.", "probe": "res://assets/rooms/unity/command.jpg"},   # the owner's 360 room
	"room_unity_private_quarters": {"folders": ["res://assets/rooms/unity"], "match": "private_quarters.", "probe": "res://assets/rooms/unity/private_quarters.jpg"},   # the owner's 360 room
	"room_unity_pilots_lounge": {"folders": ["res://assets/rooms/unity"], "match": "pilots_lounge.", "probe": "res://assets/rooms/unity/pilots_lounge.jpg"},   # the owner's 360 room
	"room_hostile_elyza_command": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "command.", "probe": "res://assets/rooms_hostile/elyza/command.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_main_hub": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "main_hub.", "probe": "res://assets/rooms_hostile/elyza/main_hub.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_mech_dealer": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "mech_dealer.", "probe": "res://assets/rooms_hostile/elyza/mech_dealer.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_medical_bay": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "medical_bay.", "probe": "res://assets/rooms_hostile/elyza/medical_bay.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_mission_center": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "mission_center.", "probe": "res://assets/rooms_hostile/elyza/mission_center.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_pilots_lounge": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "pilots_lounge.", "probe": "res://assets/rooms_hostile/elyza/pilots_lounge.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_shipyard": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "shipyard.", "probe": "res://assets/rooms_hostile/elyza/shipyard.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_supplies": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "supplies.", "probe": "res://assets/rooms_hostile/elyza/supplies.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_elyza_weapons": {"folders": ["res://assets/rooms_hostile/elyza"], "match": "weapons.", "probe": "res://assets/rooms_hostile/elyza/weapons.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_command": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "command.", "probe": "res://assets/rooms_hostile/liberator/command.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_main_hub": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "main_hub.", "probe": "res://assets/rooms_hostile/liberator/main_hub.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_mech_dealer": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "mech_dealer.", "probe": "res://assets/rooms_hostile/liberator/mech_dealer.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_medical_bay": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "medical_bay.", "probe": "res://assets/rooms_hostile/liberator/medical_bay.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_mission_center": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "mission_center.", "probe": "res://assets/rooms_hostile/liberator/mission_center.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_pilots_lounge": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "pilots_lounge.", "probe": "res://assets/rooms_hostile/liberator/pilots_lounge.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_shipyard": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "shipyard.", "probe": "res://assets/rooms_hostile/liberator/shipyard.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_supplies": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "supplies.", "probe": "res://assets/rooms_hostile/liberator/supplies.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_liberator_weapons": {"folders": ["res://assets/rooms_hostile/liberator"], "match": "weapons.", "probe": "res://assets/rooms_hostile/liberator/weapons.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_command": {"folders": ["res://assets/rooms_hostile/orion"], "match": "command.", "probe": "res://assets/rooms_hostile/orion/command.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_main_hub": {"folders": ["res://assets/rooms_hostile/orion"], "match": "main_hub.", "probe": "res://assets/rooms_hostile/orion/main_hub.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_mech_dealer": {"folders": ["res://assets/rooms_hostile/orion"], "match": "mech_dealer.", "probe": "res://assets/rooms_hostile/orion/mech_dealer.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_medical_bay": {"folders": ["res://assets/rooms_hostile/orion"], "match": "medical_bay.", "probe": "res://assets/rooms_hostile/orion/medical_bay.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_mission_center": {"folders": ["res://assets/rooms_hostile/orion"], "match": "mission_center.", "probe": "res://assets/rooms_hostile/orion/mission_center.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_pilots_lounge": {"folders": ["res://assets/rooms_hostile/orion"], "match": "pilots_lounge.", "probe": "res://assets/rooms_hostile/orion/pilots_lounge.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_shipyard": {"folders": ["res://assets/rooms_hostile/orion"], "match": "shipyard.", "probe": "res://assets/rooms_hostile/orion/shipyard.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_supplies": {"folders": ["res://assets/rooms_hostile/orion"], "match": "supplies.", "probe": "res://assets/rooms_hostile/orion/supplies.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_orion_weapons": {"folders": ["res://assets/rooms_hostile/orion"], "match": "weapons.", "probe": "res://assets/rooms_hostile/orion/weapons.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_command": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "command.", "probe": "res://assets/rooms_hostile/savagers/command.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_main_hub": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "main_hub.", "probe": "res://assets/rooms_hostile/savagers/main_hub.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_mech_dealer": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "mech_dealer.", "probe": "res://assets/rooms_hostile/savagers/mech_dealer.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_medical_bay": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "medical_bay.", "probe": "res://assets/rooms_hostile/savagers/medical_bay.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_mission_center": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "mission_center.", "probe": "res://assets/rooms_hostile/savagers/mission_center.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_pilots_lounge": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "pilots_lounge.", "probe": "res://assets/rooms_hostile/savagers/pilots_lounge.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_shipyard": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "shipyard.", "probe": "res://assets/rooms_hostile/savagers/shipyard.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_supplies": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "supplies.", "probe": "res://assets/rooms_hostile/savagers/supplies.jpg"},   # v9.2 (owner): the room in a lockdown
	"room_hostile_savagers_weapons": {"folders": ["res://assets/rooms_hostile/savagers"], "match": "weapons.", "probe": "res://assets/rooms_hostile/savagers/weapons.jpg"},   # v9.2 (owner): the room in a lockdown
	"chars_covenant": {"folders": ["res://assets/characters/covenant"], "match": "", "probe": "res://assets/characters/covenant/covenant_01_acolyte_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"chars_elyza": {"folders": ["res://assets/characters/elyza"], "match": "", "probe": "res://assets/characters/elyza/elyza_01_soldier_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"chars_imperium": {"folders": ["res://assets/characters/imperium"], "match": "", "probe": "res://assets/characters/imperium/imperium_01_trooper_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"chars_liberator": {"folders": ["res://assets/characters/liberator"], "match": "", "probe": "res://assets/characters/liberator/liberator_01_trooper_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"anim_orion": {"folders": ["res://assets/characters/orion/anim"], "match": "", "probe": "res://assets/characters/orion/anim/guard_idle.webp"},   # v11.17: Orion's lockdown fighters, moving
	"chars_orion": {"folders": ["res://assets/characters/orion"], "match": "", "probe": "res://assets/characters/orion/orion_01_survey_trooper_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"chars_savagers": {"folders": ["res://assets/characters/savagers"], "match": "", "probe": "res://assets/characters/savagers/savagers_01_soldier_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"chars_solarion": {"folders": ["res://assets/characters/solarion"], "match": "", "probe": "res://assets/characters/solarion/solarion_01_trooper_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"chars_unity": {"folders": ["res://assets/characters/unity"], "match": "", "probe": "res://assets/characters/unity/unity_01_trooper_full.webp"},   # v9.3 (owner): the faction's cast, cut out
	"room_loc_aurelion_aurelioncitadel_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelioncitadel_hangar.", "probe": "res://assets/rooms/loc/aurelion_aurelioncitadel_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelioncitadel_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelioncitadel_hub.", "probe": "res://assets/rooms/loc/aurelion_aurelioncitadel_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelioncitadel_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelioncitadel_lounge.", "probe": "res://assets/rooms/loc/aurelion_aurelioncitadel_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelioncitadel_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelioncitadel_supplies.", "probe": "res://assets/rooms/loc/aurelion_aurelioncitadel_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionprime_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionprime_hangar.", "probe": "res://assets/rooms/loc/aurelion_aurelionprime_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionprime_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionprime_hub.", "probe": "res://assets/rooms/loc/aurelion_aurelionprime_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionprime_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionprime_supplies.", "probe": "res://assets/rooms/loc/aurelion_aurelionprime_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_haven_hangar": {"folders": ["res://assets/rooms/loc"], "match": "solara_haven_hangar.", "probe": "res://assets/rooms/loc/solara_haven_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_haven_hub": {"folders": ["res://assets/rooms/loc"], "match": "solara_haven_hub.", "probe": "res://assets/rooms/loc/solara_haven_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_haven_lounge": {"folders": ["res://assets/rooms/loc"], "match": "solara_haven_lounge.", "probe": "res://assets/rooms/loc/solara_haven_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_haven_supplies": {"folders": ["res://assets/rooms/loc"], "match": "solara_haven_supplies.", "probe": "res://assets/rooms/loc/solara_haven_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_havenstation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "solara_havenstation_hangar.", "probe": "res://assets/rooms/loc/solara_havenstation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_havenstation_hub": {"folders": ["res://assets/rooms/loc"], "match": "solara_havenstation_hub.", "probe": "res://assets/rooms/loc/solara_havenstation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_havenstation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "solara_havenstation_lounge.", "probe": "res://assets/rooms/loc/solara_havenstation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_havenstation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "solara_havenstation_supplies.", "probe": "res://assets/rooms/loc/solara_havenstation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_imperiumwatchpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "solara_imperiumwatchpost_hangar.", "probe": "res://assets/rooms/loc/solara_imperiumwatchpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_imperiumwatchpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "solara_imperiumwatchpost_hub.", "probe": "res://assets/rooms/loc/solara_imperiumwatchpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_imperiumwatchpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "solara_imperiumwatchpost_lounge.", "probe": "res://assets/rooms/loc/solara_imperiumwatchpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_imperiumwatchpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "solara_imperiumwatchpost_supplies.", "probe": "res://assets/rooms/loc/solara_imperiumwatchpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_liberatorfreeport_hangar": {"folders": ["res://assets/rooms/loc"], "match": "solara_liberatorfreeport_hangar.", "probe": "res://assets/rooms/loc/solara_liberatorfreeport_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_liberatorfreeport_hub": {"folders": ["res://assets/rooms/loc"], "match": "solara_liberatorfreeport_hub.", "probe": "res://assets/rooms/loc/solara_liberatorfreeport_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_liberatorfreeport_lounge": {"folders": ["res://assets/rooms/loc"], "match": "solara_liberatorfreeport_lounge.", "probe": "res://assets/rooms/loc/solara_liberatorfreeport_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_liberatorfreeport_supplies": {"folders": ["res://assets/rooms/loc"], "match": "solara_liberatorfreeport_supplies.", "probe": "res://assets/rooms/loc/solara_liberatorfreeport_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_libertyhub_hangar": {"folders": ["res://assets/rooms/loc"], "match": "solara_libertyhub_hangar.", "probe": "res://assets/rooms/loc/solara_libertyhub_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_libertyhub_hub": {"folders": ["res://assets/rooms/loc"], "match": "solara_libertyhub_hub.", "probe": "res://assets/rooms/loc/solara_libertyhub_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_libertyhub_lounge": {"folders": ["res://assets/rooms/loc"], "match": "solara_libertyhub_lounge.", "probe": "res://assets/rooms/loc/solara_libertyhub_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_libertyhub_supplies": {"folders": ["res://assets/rooms/loc"], "match": "solara_libertyhub_supplies.", "probe": "res://assets/rooms/loc/solara_libertyhub_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_newterra_hangar": {"folders": ["res://assets/rooms/loc"], "match": "solara_newterra_hangar.", "probe": "res://assets/rooms/loc/solara_newterra_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_newterra_hub": {"folders": ["res://assets/rooms/loc"], "match": "solara_newterra_hub.", "probe": "res://assets/rooms/loc/solara_newterra_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_newterra_lounge": {"folders": ["res://assets/rooms/loc"], "match": "solara_newterra_lounge.", "probe": "res://assets/rooms/loc/solara_newterra_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_solara_newterra_supplies": {"folders": ["res://assets/rooms/loc"], "match": "solara_newterra_supplies.", "probe": "res://assets/rooms/loc/solara_newterra_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_edenprime_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vega_edenprime_hangar.", "probe": "res://assets/rooms/loc/vega_edenprime_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_edenprime_hub": {"folders": ["res://assets/rooms/loc"], "match": "vega_edenprime_hub.", "probe": "res://assets/rooms/loc/vega_edenprime_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_edenprime_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vega_edenprime_lounge.", "probe": "res://assets/rooms/loc/vega_edenprime_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_edenprime_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vega_edenprime_supplies.", "probe": "res://assets/rooms/loc/vega_edenprime_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_frontierexchange_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vega_frontierexchange_hangar.", "probe": "res://assets/rooms/loc/vega_frontierexchange_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_frontierexchange_hub": {"folders": ["res://assets/rooms/loc"], "match": "vega_frontierexchange_hub.", "probe": "res://assets/rooms/loc/vega_frontierexchange_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_frontierexchange_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vega_frontierexchange_lounge.", "probe": "res://assets/rooms/loc/vega_frontierexchange_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_frontierexchange_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vega_frontierexchange_supplies.", "probe": "res://assets/rooms/loc/vega_frontierexchange_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_vegaminor_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vega_vegaminor_hangar.", "probe": "res://assets/rooms/loc/vega_vegaminor_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_vegaminor_hub": {"folders": ["res://assets/rooms/loc"], "match": "vega_vegaminor_hub.", "probe": "res://assets/rooms/loc/vega_vegaminor_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_vegaminor_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vega_vegaminor_lounge.", "probe": "res://assets/rooms/loc/vega_vegaminor_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_vegaminor_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vega_vegaminor_supplies.", "probe": "res://assets/rooms/loc/vega_vegaminor_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_veranthosprime_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_veranthosprime_hangar.", "probe": "res://assets/rooms/loc/veranthos_veranthosprime_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_veranthosprime_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_veranthosprime_hub.", "probe": "res://assets/rooms/loc/veranthos_veranthosprime_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_veranthosprime_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_veranthosprime_lounge.", "probe": "res://assets/rooms/loc/veranthos_veranthosprime_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_veranthosprime_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_veranthosprime_supplies.", "probe": "res://assets/rooms/loc/veranthos_veranthosprime_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionprime_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionprime_lounge.", "probe": "res://assets/rooms/loc/aurelion_aurelionprime_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionshipyard_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionshipyard_hangar.", "probe": "res://assets/rooms/loc/aurelion_aurelionshipyard_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionshipyard_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionshipyard_hub.", "probe": "res://assets/rooms/loc/aurelion_aurelionshipyard_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionshipyard_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionshipyard_lounge.", "probe": "res://assets/rooms/loc/aurelion_aurelionshipyard_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_aurelionshipyard_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_aurelionshipyard_supplies.", "probe": "res://assets/rooms/loc/aurelion_aurelionshipyard_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_calyx_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_calyx_hangar.", "probe": "res://assets/rooms/loc/aurelion_calyx_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_calyx_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_calyx_hub.", "probe": "res://assets/rooms/loc/aurelion_calyx_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_calyx_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_calyx_lounge.", "probe": "res://assets/rooms/loc/aurelion_calyx_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_calyx_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_calyx_supplies.", "probe": "res://assets/rooms/loc/aurelion_calyx_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_covenantwatchpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_covenantwatchpost_hangar.", "probe": "res://assets/rooms/loc/aurelion_covenantwatchpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_covenantwatchpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_covenantwatchpost_hub.", "probe": "res://assets/rooms/loc/aurelion_covenantwatchpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_covenantwatchpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_covenantwatchpost_lounge.", "probe": "res://assets/rooms/loc/aurelion_covenantwatchpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_covenantwatchpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_covenantwatchpost_supplies.", "probe": "res://assets/rooms/loc/aurelion_covenantwatchpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_diplomaticandtradehub_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_diplomaticandtradehub_hangar.", "probe": "res://assets/rooms/loc/aurelion_diplomaticandtradehub_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_diplomaticandtradehub_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_diplomaticandtradehub_hub.", "probe": "res://assets/rooms/loc/aurelion_diplomaticandtradehub_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_diplomaticandtradehub_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_diplomaticandtradehub_lounge.", "probe": "res://assets/rooms/loc/aurelion_diplomaticandtradehub_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_diplomaticandtradehub_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_diplomaticandtradehub_supplies.", "probe": "res://assets/rooms/loc/aurelion_diplomaticandtradehub_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_lumen_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_lumen_hangar.", "probe": "res://assets/rooms/loc/aurelion_lumen_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_lumen_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_lumen_hub.", "probe": "res://assets/rooms/loc/aurelion_lumen_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_lumen_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_lumen_supplies.", "probe": "res://assets/rooms/loc/aurelion_lumen_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_solarionrelay_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_solarionrelay_hangar.", "probe": "res://assets/rooms/loc/aurelion_solarionrelay_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_verdance_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_verdance_supplies.", "probe": "res://assets/rooms/loc/aurelion_verdance_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_bastion_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_bastion_supplies.", "probe": "res://assets/rooms/loc/veranthos_bastion_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_fleetheadquarters_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_fleetheadquarters_lounge.", "probe": "res://assets/rooms/loc/veranthos_fleetheadquarters_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_lumen_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_lumen_lounge.", "probe": "res://assets/rooms/loc/aurelion_lumen_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_solarionrelay_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_solarionrelay_hub.", "probe": "res://assets/rooms/loc/aurelion_solarionrelay_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_solarionrelay_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_solarionrelay_lounge.", "probe": "res://assets/rooms/loc/aurelion_solarionrelay_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_solarionrelay_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_solarionrelay_supplies.", "probe": "res://assets/rooms/loc/aurelion_solarionrelay_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_thornwild_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_thornwild_hangar.", "probe": "res://assets/rooms/loc/aurelion_thornwild_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_thornwild_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_thornwild_hub.", "probe": "res://assets/rooms/loc/aurelion_thornwild_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_thornwild_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_thornwild_lounge.", "probe": "res://assets/rooms/loc/aurelion_thornwild_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_thornwild_supplies": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_thornwild_supplies.", "probe": "res://assets/rooms/loc/aurelion_thornwild_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_verdance_hangar": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_verdance_hangar.", "probe": "res://assets/rooms/loc/aurelion_verdance_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_verdance_hub": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_verdance_hub.", "probe": "res://assets/rooms/loc/aurelion_verdance_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_aurelion_verdance_lounge": {"folders": ["res://assets/rooms/loc"], "match": "aurelion_verdance_lounge.", "probe": "res://assets/rooms/loc/aurelion_verdance_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_brightside_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_brightside_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_brightside_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_brightside_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_brightside_hub.", "probe": "res://assets/rooms/loc/synthari_capital_brightside_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_brightside_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_brightside_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_brightside_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_brightside_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_brightside_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_brightside_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_datafarm_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_datafarm_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_datafarm_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_datafarm_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_datafarm_hub.", "probe": "res://assets/rooms/loc/synthari_capital_datafarm_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_datafarm_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_datafarm_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_datafarm_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_datafarm_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_datafarm_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_datafarm_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_elyzadepot_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_elyzadepot_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_elyzadepot_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_elyzadepot_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_elyzadepot_hub.", "probe": "res://assets/rooms/loc/synthari_capital_elyzadepot_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_elyzadepot_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_elyzadepot_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_elyzadepot_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_elyzadepot_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_elyzadepot_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_elyzadepot_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_forge_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_forge_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_forge_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_forge_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_forge_hub.", "probe": "res://assets/rooms/loc/synthari_capital_forge_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_forge_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_forge_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_forge_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_forge_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_forge_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_forge_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_grandexchange_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_grandexchange_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_grandexchange_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_grandexchange_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_grandexchange_hub.", "probe": "res://assets/rooms/loc/synthari_capital_grandexchange_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_grandexchange_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_grandexchange_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_grandexchange_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_grandexchange_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_grandexchange_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_grandexchange_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_orionwatchpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_orionwatchpost_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_orionwatchpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_orionwatchpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_orionwatchpost_hub.", "probe": "res://assets/rooms/loc/synthari_capital_orionwatchpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_orionwatchpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_orionwatchpost_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_orionwatchpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_orionwatchpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_orionwatchpost_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_orionwatchpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_portis_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_portis_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_portis_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_portis_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_portis_hub.", "probe": "res://assets/rooms/loc/synthari_capital_portis_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_portis_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_portis_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_portis_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_portis_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_portis_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_portis_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_solgiant_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_solgiant_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_solgiant_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_solgiant_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_solgiant_hub.", "probe": "res://assets/rooms/loc/synthari_capital_solgiant_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_solgiant_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_solgiant_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_solgiant_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_solgiant_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_solgiant_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_solgiant_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthari_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthari_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_synthari_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthari_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthari_hub.", "probe": "res://assets/rooms/loc/synthari_capital_synthari_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthari_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthari_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_synthari_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthari_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthari_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_synthari_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_syntharimainshipyard_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_syntharimainshipyard_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_syntharimainshipyard_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_syntharimainshipyard_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_syntharimainshipyard_hub.", "probe": "res://assets/rooms/loc/synthari_capital_syntharimainshipyard_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_syntharimainshipyard_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_syntharimainshipyard_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_syntharimainshipyard_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_syntharimainshipyard_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_syntharimainshipyard_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_syntharimainshipyard_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariresearchlabstation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariresearchlabstation_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_synthariresearchlabstation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariresearchlabstation_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariresearchlabstation_hub.", "probe": "res://assets/rooms/loc/synthari_capital_synthariresearchlabstation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariresearchlabstation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariresearchlabstation_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_synthariresearchlabstation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariresearchlabstation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariresearchlabstation_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_synthariresearchlabstation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariwarpgatehub_hangar": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariwarpgatehub_hangar.", "probe": "res://assets/rooms/loc/synthari_capital_synthariwarpgatehub_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariwarpgatehub_hub": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariwarpgatehub_hub.", "probe": "res://assets/rooms/loc/synthari_capital_synthariwarpgatehub_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariwarpgatehub_lounge": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariwarpgatehub_lounge.", "probe": "res://assets/rooms/loc/synthari_capital_synthariwarpgatehub_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_synthari_capital_synthariwarpgatehub_supplies": {"folders": ["res://assets/rooms/loc"], "match": "synthari_capital_synthariwarpgatehub_supplies.", "probe": "res://assets/rooms/loc/synthari_capital_synthariwarpgatehub_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_refugeehavenstation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vantara_refugeehavenstation_hangar.", "probe": "res://assets/rooms/loc/vantara_refugeehavenstation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_refugeehavenstation_hub": {"folders": ["res://assets/rooms/loc"], "match": "vantara_refugeehavenstation_hub.", "probe": "res://assets/rooms/loc/vantara_refugeehavenstation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_refugeehavenstation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vantara_refugeehavenstation_lounge.", "probe": "res://assets/rooms/loc/vantara_refugeehavenstation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_refugeehavenstation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vantara_refugeehavenstation_supplies.", "probe": "res://assets/rooms/loc/vantara_refugeehavenstation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_resistanceheadquarters_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vantara_resistanceheadquarters_hangar.", "probe": "res://assets/rooms/loc/vantara_resistanceheadquarters_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_resistanceheadquarters_hub": {"folders": ["res://assets/rooms/loc"], "match": "vantara_resistanceheadquarters_hub.", "probe": "res://assets/rooms/loc/vantara_resistanceheadquarters_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_resistanceheadquarters_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vantara_resistanceheadquarters_lounge.", "probe": "res://assets/rooms/loc/vantara_resistanceheadquarters_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_resistanceheadquarters_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vantara_resistanceheadquarters_supplies.", "probe": "res://assets/rooms/loc/vantara_resistanceheadquarters_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_savagerswatchpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vantara_savagerswatchpost_hangar.", "probe": "res://assets/rooms/loc/vantara_savagerswatchpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_savagerswatchpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "vantara_savagerswatchpost_hub.", "probe": "res://assets/rooms/loc/vantara_savagerswatchpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_savagerswatchpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vantara_savagerswatchpost_lounge.", "probe": "res://assets/rooms/loc/vantara_savagerswatchpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_savagerswatchpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vantara_savagerswatchpost_supplies.", "probe": "res://assets/rooms/loc/vantara_savagerswatchpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_unityembassy_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vantara_unityembassy_hangar.", "probe": "res://assets/rooms/loc/vantara_unityembassy_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_unityembassy_hub": {"folders": ["res://assets/rooms/loc"], "match": "vantara_unityembassy_hub.", "probe": "res://assets/rooms/loc/vantara_unityembassy_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_unityembassy_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vantara_unityembassy_lounge.", "probe": "res://assets/rooms/loc/vantara_unityembassy_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_unityembassy_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vantara_unityembassy_supplies.", "probe": "res://assets/rooms/loc/vantara_unityembassy_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantara_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantara_hangar.", "probe": "res://assets/rooms/loc/vantara_vantara_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantarashipyard_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantarashipyard_hangar.", "probe": "res://assets/rooms/loc/vantara_vantarashipyard_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantarashipyard_hub": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantarashipyard_hub.", "probe": "res://assets/rooms/loc/vantara_vantarashipyard_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantarashipyard_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantarashipyard_lounge.", "probe": "res://assets/rooms/loc/vantara_vantarashipyard_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantarashipyard_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantarashipyard_supplies.", "probe": "res://assets/rooms/loc/vantara_vantarashipyard_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantara_hub": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantara_hub.", "probe": "res://assets/rooms/loc/vantara_vantara_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantara_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantara_lounge.", "probe": "res://assets/rooms/loc/vantara_vantara_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vantara_vantara_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vantara_vantara_supplies.", "probe": "res://assets/rooms/loc/vantara_vantara_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_bastion_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_bastion_hangar.", "probe": "res://assets/rooms/loc/veranthos_bastion_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_bastion_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_bastion_hub.", "probe": "res://assets/rooms/loc/veranthos_bastion_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_bastion_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_bastion_lounge.", "probe": "res://assets/rooms/loc/veranthos_bastion_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_concord_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_concord_hangar.", "probe": "res://assets/rooms/loc/veranthos_concord_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_concord_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_concord_hub.", "probe": "res://assets/rooms/loc/veranthos_concord_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_concord_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_concord_lounge.", "probe": "res://assets/rooms/loc/veranthos_concord_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_concord_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_concord_supplies.", "probe": "res://assets/rooms/loc/veranthos_concord_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_customsstation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_customsstation_hangar.", "probe": "res://assets/rooms/loc/veranthos_customsstation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_customsstation_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_customsstation_hub.", "probe": "res://assets/rooms/loc/veranthos_customsstation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_customsstation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_customsstation_lounge.", "probe": "res://assets/rooms/loc/veranthos_customsstation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_customsstation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_customsstation_supplies.", "probe": "res://assets/rooms/loc/veranthos_customsstation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_diplomaticsummitstation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_diplomaticsummitstation_hangar.", "probe": "res://assets/rooms/loc/veranthos_diplomaticsummitstation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_diplomaticsummitstation_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_diplomaticsummitstation_hub.", "probe": "res://assets/rooms/loc/veranthos_diplomaticsummitstation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_diplomaticsummitstation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_diplomaticsummitstation_lounge.", "probe": "res://assets/rooms/loc/veranthos_diplomaticsummitstation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_diplomaticsummitstation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_diplomaticsummitstation_supplies.", "probe": "res://assets/rooms/loc/veranthos_diplomaticsummitstation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_fleetheadquarters_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_fleetheadquarters_hangar.", "probe": "res://assets/rooms/loc/veranthos_fleetheadquarters_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_fleetheadquarters_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_fleetheadquarters_hub.", "probe": "res://assets/rooms/loc/veranthos_fleetheadquarters_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_fleetheadquarters_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_fleetheadquarters_supplies.", "probe": "res://assets/rooms/loc/veranthos_fleetheadquarters_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_halcyon_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_halcyon_hangar.", "probe": "res://assets/rooms/loc/veranthos_halcyon_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_halcyon_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_halcyon_hub.", "probe": "res://assets/rooms/loc/veranthos_halcyon_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_halcyon_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_halcyon_lounge.", "probe": "res://assets/rooms/loc/veranthos_halcyon_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_halcyon_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_halcyon_supplies.", "probe": "res://assets/rooms/loc/veranthos_halcyon_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_imperiumwatchpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_imperiumwatchpost_hangar.", "probe": "res://assets/rooms/loc/veranthos_imperiumwatchpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_imperiumwatchpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_imperiumwatchpost_hub.", "probe": "res://assets/rooms/loc/veranthos_imperiumwatchpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_imperiumwatchpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_imperiumwatchpost_lounge.", "probe": "res://assets/rooms/loc/veranthos_imperiumwatchpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_imperiumwatchpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_imperiumwatchpost_supplies.", "probe": "res://assets/rooms/loc/veranthos_imperiumwatchpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_liberatorrelay_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_liberatorrelay_hangar.", "probe": "res://assets/rooms/loc/veranthos_liberatorrelay_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_liberatorrelay_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_liberatorrelay_hub.", "probe": "res://assets/rooms/loc/veranthos_liberatorrelay_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_liberatorrelay_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_liberatorrelay_lounge.", "probe": "res://assets/rooms/loc/veranthos_liberatorrelay_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_liberatorrelay_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_liberatorrelay_supplies.", "probe": "res://assets/rooms/loc/veranthos_liberatorrelay_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_meridian_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_meridian_hangar.", "probe": "res://assets/rooms/loc/veranthos_meridian_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_meridian_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_meridian_hub.", "probe": "res://assets/rooms/loc/veranthos_meridian_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_meridian_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_meridian_lounge.", "probe": "res://assets/rooms/loc/veranthos_meridian_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_meridian_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_meridian_supplies.", "probe": "res://assets/rooms/loc/veranthos_meridian_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_senatestation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_senatestation_hangar.", "probe": "res://assets/rooms/loc/veranthos_senatestation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_senatestation_hub": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_senatestation_hub.", "probe": "res://assets/rooms/loc/veranthos_senatestation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_senatestation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_senatestation_lounge.", "probe": "res://assets/rooms/loc/veranthos_senatestation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_veranthos_senatestation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "veranthos_senatestation_supplies.", "probe": "res://assets/rooms/loc/veranthos_senatestation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_academy_hangar": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_academy_hangar.", "probe": "res://assets/rooms/loc/dreadholm_academy_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_academy_hub": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_academy_hub.", "probe": "res://assets/rooms/loc/dreadholm_academy_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_academy_lounge": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_academy_lounge.", "probe": "res://assets/rooms/loc/dreadholm_academy_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_academy_supplies": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_academy_supplies.", "probe": "res://assets/rooms/loc/dreadholm_academy_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_covenantembassy_hangar": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_covenantembassy_hangar.", "probe": "res://assets/rooms/loc/dreadholm_covenantembassy_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_covenantembassy_hub": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_covenantembassy_hub.", "probe": "res://assets/rooms/loc/dreadholm_covenantembassy_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_covenantembassy_lounge": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_covenantembassy_lounge.", "probe": "res://assets/rooms/loc/dreadholm_covenantembassy_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_covenantembassy_supplies": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_covenantembassy_supplies.", "probe": "res://assets/rooms/loc/dreadholm_covenantembassy_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_dreadgiant_hangar": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_dreadgiant_hangar.", "probe": "res://assets/rooms/loc/dreadholm_dreadgiant_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_dreadgiant_hub": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_dreadgiant_hub.", "probe": "res://assets/rooms/loc/dreadholm_dreadgiant_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_dreadgiant_lounge": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_dreadgiant_lounge.", "probe": "res://assets/rooms/loc/dreadholm_dreadgiant_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_dreadgiant_supplies": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_dreadgiant_supplies.", "probe": "res://assets/rooms/loc/dreadholm_dreadgiant_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_munitions_hangar": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_munitions_hangar.", "probe": "res://assets/rooms/loc/dreadholm_munitions_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_munitions_hub": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_munitions_hub.", "probe": "res://assets/rooms/loc/dreadholm_munitions_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_munitions_lounge": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_munitions_lounge.", "probe": "res://assets/rooms/loc/dreadholm_munitions_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_munitions_supplies": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_munitions_supplies.", "probe": "res://assets/rooms/loc/dreadholm_munitions_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_unitylisteningpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_unitylisteningpost_hangar.", "probe": "res://assets/rooms/loc/dreadholm_unitylisteningpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_unitylisteningpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_unitylisteningpost_hub.", "probe": "res://assets/rooms/loc/dreadholm_unitylisteningpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_unitylisteningpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_unitylisteningpost_lounge.", "probe": "res://assets/rooms/loc/dreadholm_unitylisteningpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_unitylisteningpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_unitylisteningpost_supplies.", "probe": "res://assets/rooms/loc/dreadholm_unitylisteningpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_vassal_hangar": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_vassal_hangar.", "probe": "res://assets/rooms/loc/dreadholm_vassal_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_vassal_hub": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_vassal_hub.", "probe": "res://assets/rooms/loc/dreadholm_vassal_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_vassal_lounge": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_vassal_lounge.", "probe": "res://assets/rooms/loc/dreadholm_vassal_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_dreadholm_vassal_supplies": {"folders": ["res://assets/rooms/loc"], "match": "dreadholm_vassal_supplies.", "probe": "res://assets/rooms/loc/dreadholm_vassal_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_liberatorfreeport_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vega_liberatorfreeport_hangar.", "probe": "res://assets/rooms/loc/vega_liberatorfreeport_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_liberatorfreeport_hub": {"folders": ["res://assets/rooms/loc"], "match": "vega_liberatorfreeport_hub.", "probe": "res://assets/rooms/loc/vega_liberatorfreeport_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_liberatorfreeport_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vega_liberatorfreeport_lounge.", "probe": "res://assets/rooms/loc/vega_liberatorfreeport_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_liberatorfreeport_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vega_liberatorfreeport_supplies.", "probe": "res://assets/rooms/loc/vega_liberatorfreeport_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_savagersden_hangar": {"folders": ["res://assets/rooms/loc"], "match": "vega_savagersden_hangar.", "probe": "res://assets/rooms/loc/vega_savagersden_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_savagersden_hub": {"folders": ["res://assets/rooms/loc"], "match": "vega_savagersden_hub.", "probe": "res://assets/rooms/loc/vega_savagersden_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_savagersden_lounge": {"folders": ["res://assets/rooms/loc"], "match": "vega_savagersden_lounge.", "probe": "res://assets/rooms/loc/vega_savagersden_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_vega_savagersden_supplies": {"folders": ["res://assets/rooms/loc"], "match": "vega_savagersden_supplies.", "probe": "res://assets/rooms/loc/vega_savagersden_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_elyzawatchpost_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_elyzawatchpost_hangar.", "probe": "res://assets/rooms/loc/sepheron_elyzawatchpost_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_elyzawatchpost_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_elyzawatchpost_hub.", "probe": "res://assets/rooms/loc/sepheron_elyzawatchpost_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_elyzawatchpost_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_elyzawatchpost_lounge.", "probe": "res://assets/rooms/loc/sepheron_elyzawatchpost_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_elyzawatchpost_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_elyzawatchpost_supplies.", "probe": "res://assets/rooms/loc/sepheron_elyzawatchpost_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_librarystation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_librarystation_hangar.", "probe": "res://assets/rooms/loc/sepheron_librarystation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_librarystation_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_librarystation_hub.", "probe": "res://assets/rooms/loc/sepheron_librarystation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_librarystation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_librarystation_lounge.", "probe": "res://assets/rooms/loc/sepheron_librarystation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_librarystation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_librarystation_supplies.", "probe": "res://assets/rooms/loc/sepheron_librarystation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_orionembassy_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_orionembassy_hangar.", "probe": "res://assets/rooms/loc/sepheron_orionembassy_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_orionembassy_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_orionembassy_hub.", "probe": "res://assets/rooms/loc/sepheron_orionembassy_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_orionembassy_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_orionembassy_lounge.", "probe": "res://assets/rooms/loc/sepheron_orionembassy_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_orionembassy_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_orionembassy_supplies.", "probe": "res://assets/rooms/loc/sepheron_orionembassy_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sanctorum_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sanctorum_hangar.", "probe": "res://assets/rooms/loc/sepheron_sanctorum_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sanctorum_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sanctorum_hub.", "probe": "res://assets/rooms/loc/sepheron_sanctorum_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sanctorum_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sanctorum_lounge.", "probe": "res://assets/rooms/loc/sepheron_sanctorum_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sanctorum_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sanctorum_supplies.", "probe": "res://assets/rooms/loc/sepheron_sanctorum_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sealedvaultstation_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sealedvaultstation_hangar.", "probe": "res://assets/rooms/loc/sepheron_sealedvaultstation_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sealedvaultstation_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sealedvaultstation_hub.", "probe": "res://assets/rooms/loc/sepheron_sealedvaultstation_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sealedvaultstation_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sealedvaultstation_lounge.", "probe": "res://assets/rooms/loc/sepheron_sealedvaultstation_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sealedvaultstation_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sealedvaultstation_supplies.", "probe": "res://assets/rooms/loc/sepheron_sealedvaultstation_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheron_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheron_hangar.", "probe": "res://assets/rooms/loc/sepheron_sepheron_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheron_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheron_hub.", "probe": "res://assets/rooms/loc/sepheron_sepheron_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheron_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheron_lounge.", "probe": "res://assets/rooms/loc/sepheron_sepheron_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheron_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheron_supplies.", "probe": "res://assets/rooms/loc/sepheron_sepheron_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheronobservatory_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheronobservatory_hangar.", "probe": "res://assets/rooms/loc/sepheron_sepheronobservatory_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheronobservatory_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheronobservatory_hub.", "probe": "res://assets/rooms/loc/sepheron_sepheronobservatory_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheronobservatory_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheronobservatory_lounge.", "probe": "res://assets/rooms/loc/sepheron_sepheronobservatory_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_sepheronobservatory_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_sepheronobservatory_supplies.", "probe": "res://assets/rooms/loc/sepheron_sepheronobservatory_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_vaultmoon_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_vaultmoon_hangar.", "probe": "res://assets/rooms/loc/sepheron_vaultmoon_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_vaultmoon_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_vaultmoon_hub.", "probe": "res://assets/rooms/loc/sepheron_vaultmoon_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_vaultmoon_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_vaultmoon_lounge.", "probe": "res://assets/rooms/loc/sepheron_vaultmoon_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_vaultmoon_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_vaultmoon_supplies.", "probe": "res://assets/rooms/loc/sepheron_vaultmoon_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_veilgiant_hangar": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_veilgiant_hangar.", "probe": "res://assets/rooms/loc/sepheron_veilgiant_hangar.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_veilgiant_hub": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_veilgiant_hub.", "probe": "res://assets/rooms/loc/sepheron_veilgiant_hub.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_veilgiant_lounge": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_veilgiant_lounge.", "probe": "res://assets/rooms/loc/sepheron_veilgiant_lounge.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_loc_sepheron_veilgiant_supplies": {"folders": ["res://assets/rooms/loc"], "match": "sepheron_veilgiant_supplies.", "probe": "res://assets/rooms/loc/sepheron_veilgiant_supplies.jpg"},   # v12.4: GPT room (placeholder loop)
	"room_liberator_main_hub": {"folders": ["res://assets/rooms/liberator"], "match": "main_hub.", "probe": "res://assets/rooms/liberator/main_hub.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_shipyard": {"folders": ["res://assets/rooms/liberator"], "match": "shipyard.", "probe": "res://assets/rooms/liberator/shipyard.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_mech_dealer": {"folders": ["res://assets/rooms/liberator"], "match": "mech_dealer.", "probe": "res://assets/rooms/liberator/mech_dealer.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_weapons": {"folders": ["res://assets/rooms/liberator"], "match": "weapons.", "probe": "res://assets/rooms/liberator/weapons.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_supplies": {"folders": ["res://assets/rooms/liberator"], "match": "supplies.", "probe": "res://assets/rooms/liberator/supplies.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_mission_center": {"folders": ["res://assets/rooms/liberator"], "match": "mission_center.", "probe": "res://assets/rooms/liberator/mission_center.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_medical_bay": {"folders": ["res://assets/rooms/liberator"], "match": "medical_bay.", "probe": "res://assets/rooms/liberator/medical_bay.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_command": {"folders": ["res://assets/rooms/liberator"], "match": "command.", "probe": "res://assets/rooms/liberator/command.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_private_quarters": {"folders": ["res://assets/rooms/liberator"], "match": "private_quarters.", "probe": "res://assets/rooms/liberator/private_quarters.jpg"},   # v3.5: the owner's 360 room
	"room_liberator_pilots_lounge": {"folders": ["res://assets/rooms/liberator"], "match": "pilots_lounge.", "probe": "res://assets/rooms/liberator/pilots_lounge.jpg"},   # v3.5: the owner's 360 room
	"hangar_p_kaijurai": {"folders": ["res://assets/hangars"], "match": "bay_p_kaijurai.", "probe": "res://assets/hangars/bay_p_kaijurai.jpg"},   # v2.9: the owner's planet hangar
	"hangar_p_phenom": {"folders": ["res://assets/hangars"], "match": "bay_p_phenom.", "probe": "res://assets/hangars/bay_p_phenom.jpg"},   # v2.9: the owner's planet hangar
	"hangar_p_cybermorph": {"folders": ["res://assets/hangars"], "match": "bay_p_cybermorph.", "probe": "res://assets/hangars/bay_p_cybermorph.jpg"},   # v2.9: the owner's planet hangar
	"hangar_p_arctides": {"folders": ["res://assets/hangars"], "match": "bay_p_arctides.", "probe": "res://assets/hangars/bay_p_arctides.jpg"},   # v2.9: the owner's planet hangar
	"hangar_p_solrath": {"folders": ["res://assets/hangars"], "match": "bay_p_solrath.", "probe": "res://assets/hangars/bay_p_solrath.jpg"},   # v2.9: the owner's planet hangar
	"hangar_p_imperium": {"folders": ["res://assets/hangars"], "match": "bay_p_imperium.", "probe": "res://assets/hangars/bay_p_imperium.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_unity": {"folders": ["res://assets/hangars"], "match": "bay_p_unity.", "probe": "res://assets/hangars/bay_p_unity.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_orion": {"folders": ["res://assets/hangars"], "match": "bay_p_orion.", "probe": "res://assets/hangars/bay_p_orion.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_liberator": {"folders": ["res://assets/hangars"], "match": "bay_p_liberator.", "probe": "res://assets/hangars/bay_p_liberator.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_savagers": {"folders": ["res://assets/hangars"], "match": "bay_p_savagers.", "probe": "res://assets/hangars/bay_p_savagers.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_covenant": {"folders": ["res://assets/hangars"], "match": "bay_p_covenant.", "probe": "res://assets/hangars/bay_p_covenant.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_elyza": {"folders": ["res://assets/hangars"], "match": "bay_p_elyza.", "probe": "res://assets/hangars/bay_p_elyza.jpg"},   # v2.8: the owner's planet hangar
	"hangar_p_solarion": {"folders": ["res://assets/hangars"], "match": "bay_p_solarion.", "probe": "res://assets/hangars/bay_p_solarion.jpg"},   # v2.8: the owner's planet hangar
	"hangar_arctides": {"folders": ["res://assets/hangars"], "match": "bay_arctides.", "probe": "res://assets/hangars/bay_arctides.jpg"},   # v3.0: the owner's station hangar
	"hangar_phenom": {"folders": ["res://assets/hangars"], "match": "bay_phenom.", "probe": "res://assets/hangars/bay_phenom.jpg"},   # v3.0: the owner's station hangar
	"hangar_gadversee": {"folders": ["res://assets/hangars"], "match": "bay_gadversee.", "probe": "res://assets/hangars/bay_gadversee.jpg"},   # v3.0: the owner's station hangar
	"hangar_solrath": {"folders": ["res://assets/hangars"], "match": "bay_solrath.", "probe": "res://assets/hangars/bay_solrath.jpg"},   # v3.0: the owner's station hangar
	"hangar_cybermorph": {"folders": ["res://assets/hangars"], "match": "bay_cybermorph.", "probe": "res://assets/hangars/bay_cybermorph.jpg"},   # v3.0: the owner's station hangar
	"hangar_kaijurai": {"folders": ["res://assets/hangars"], "match": "bay_kaijurai.", "probe": "res://assets/hangars/bay_kaijurai.jpg"},   # v3.0: the owner's station hangar
	"hangar_unity": {"folders": ["res://assets/hangars"], "match": "bay_unity.", "probe": "res://assets/hangars/bay_unity.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_orion": {"folders": ["res://assets/hangars"], "match": "bay_orion.", "probe": "res://assets/hangars/bay_orion.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_solarion": {"folders": ["res://assets/hangars"], "match": "bay_solarion.", "probe": "res://assets/hangars/bay_solarion.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_liberator": {"folders": ["res://assets/hangars"], "match": "bay_liberator.", "probe": "res://assets/hangars/bay_liberator.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_imperium": {"folders": ["res://assets/hangars"], "match": "bay_imperium.", "probe": "res://assets/hangars/bay_imperium.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_elyza": {"folders": ["res://assets/hangars"], "match": "bay_elyza.", "probe": "res://assets/hangars/bay_elyza.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_blue": {"folders": ["res://assets/hangars"], "match": "bay_blue.", "probe": "res://assets/hangars/bay_blue.jpg"},   # v2.7: the owner's hangar bay (front view)
	"hangar_scarlet": {"folders": ["res://assets/hangars"], "match": "bay_scarlet.", "probe": "res://assets/hangars/bay_scarlet.jpg"},   # v2.7: the owner's hangar bay (front view)
	"mechs": {"folders": ["res://assets/mechs"], "probe": "res://assets/mechs/tan_navy_mecha.scn"},
	"pilot": {"folders": ["res://assets/pilot"], "probe": "res://assets/pilot/hl_hova.glb"},   # v12.34: the owner's pilot (on foot in the station escape) and his rifle (the mech's gun)
	"kaijurai_fleet": {"folders": ["res://assets/ships/kaijurai"], "probe": "res://assets/ships/kaijurai/kaijurai_fang.glb"},   # v6.2: the second Kaijurai set
	"faction_fleet": {"folders": ["res://assets/ships/fleet"], "probe": "res://assets/ships/fleet/elyza_battleship.glb"},
	# v13.535 (owner: "the ship was not loaded yet when I got there"): the factions' fleet ships split per faction (about
	# 12-16 MB each instead of 117 MB for all of them), so a phone fetches only the fleet it needs
	"fleet_covenant": {"folders": ["res://assets/ships/fleet"], "match": "covenant_", "probe": "res://assets/ships/fleet/covenant_battleship.glb"},
	"fleet_elyza": {"folders": ["res://assets/ships/fleet"], "match": "elyza_", "probe": "res://assets/ships/fleet/elyza_battleship.glb"},
	"fleet_imperium": {"folders": ["res://assets/ships/fleet"], "match": "imperium_", "probe": "res://assets/ships/fleet/imperium_battleship.glb"},
	"fleet_liberator": {"folders": ["res://assets/ships/fleet"], "match": "liberator_", "probe": "res://assets/ships/fleet/liberator_battleship.glb"},
	"fleet_orion": {"folders": ["res://assets/ships/fleet"], "match": "orion_", "probe": "res://assets/ships/fleet/orion_battleship.glb"},
	"fleet_savagers": {"folders": ["res://assets/ships/fleet"], "match": "savagers_", "probe": "res://assets/ships/fleet/savagers_battleship.glb"},
	"fleet_solarion": {"folders": ["res://assets/ships/fleet"], "match": "solarion_", "probe": "res://assets/ships/fleet/solarion_battleship.glb"},
	"fleet_unity": {"folders": ["res://assets/ships/fleet"], "match": "unity_", "probe": "res://assets/ships/fleet/unity_battleship.glb"},
	"fleet_hl": {"folders": ["res://assets/ships/fleet"], "match": "HL_", "probe": "res://assets/ships/fleet/HL_Solrath_Bomber.glb"},
	"tabletop_imperium": {"folders": ["res://assets/ships/tabletop_imperium", "res://assets/ships/tabletop_imperium/tex"], "probe": "res://assets/ships/tabletop_imperium/S01M.res"},   # v13.597: the tabletop's finished Imperium rooms (about 7 MB), fetched when a job aboard is taken
	"imp2_main": {"folders": ["res://assets/ships/imperium_capital_v2/main", "res://assets/ships/imperium_capital_v2/tex"], "probe": "res://assets/ships/imperium_capital_v2/main/main_0.glb"},   # v13.524: the Imperium Capital v2 kit rooms, a pack per deck
	"imp2_upper": {"folders": ["res://assets/ships/imperium_capital_v2/upper"], "probe": "res://assets/ships/imperium_capital_v2/upper/upper_0.glb"},
	"imp2_lower": {"folders": ["res://assets/ships/imperium_capital_v2/lower"], "probe": "res://assets/ships/imperium_capital_v2/lower/lower_0.glb"},
	"imp2_upper2": {"folders": ["res://assets/ships/imperium_capital_v2/upper2"], "probe": "res://assets/ships/imperium_capital_v2/upper2/upper2_0.glb"},
	"imp2_lower2": {"folders": ["res://assets/ships/imperium_capital_v2/lower2"], "probe": "res://assets/ships/imperium_capital_v2/lower2/lower2_0.glb"},
	# v13.383: each batch-2 hostile faction's 9 fleet ships, a pack each (fetched in that faction's systems)
	"hostile_arctides": {"folders": ["res://assets/ships/hostile"], "match": "HL_Arctides_", "probe": "res://assets/ships/hostile/HL_Arctides_Capital.glb"},
	"hostile_celeste": {"folders": ["res://assets/ships/hostile"], "match": "HL_CelestineChoir_", "probe": "res://assets/ships/hostile/HL_CelestineChoir_Capital.glb"},
	"hostile_cybermorph": {"folders": ["res://assets/ships/hostile"], "match": "HL_Cybermorph_", "probe": "res://assets/ships/hostile/HL_Cybermorph_Capital.glb"},
	"hostile_exile": {"folders": ["res://assets/ships/hostile"], "match": "HL_ExiledFleet_", "probe": "res://assets/ships/hostile/HL_ExiledFleet_Capital.glb"},
	"hostile_gadversee": {"folders": ["res://assets/ships/hostile"], "match": "HL_Gadversee_", "probe": "res://assets/ships/hostile/HL_Gadversee_Capital.glb"},
	"hostile_kaijurai": {"folders": ["res://assets/ships/hostile"], "match": "HL_Kaijurai_", "probe": "res://assets/ships/hostile/HL_Kaijurai_Capital.glb"},
	"hostile_nether": {"folders": ["res://assets/ships/hostile"], "match": "HL_NetherCourt_", "probe": "res://assets/ships/hostile/HL_NetherCourt_Capital.glb"},
	"hostile_nexus": {"folders": ["res://assets/ships/hostile"], "match": "HL_NexusCollective_", "probe": "res://assets/ships/hostile/HL_NexusCollective_Capital.glb"},
	"hostile_unknown": {"folders": ["res://assets/ships/hostile"], "match": "HL_Unknown_", "probe": "res://assets/ships/hostile/HL_Unknown_Capital.glb"},
	"hostile_voidborn": {"folders": ["res://assets/ships/hostile"], "match": "HL_Voidborn_", "probe": "res://assets/ships/hostile/HL_Voidborn_Capital.glb"},
	"hostile_yezer": {"folders": ["res://assets/ships/hostile"], "match": "HL_YezerDominion_", "probe": "res://assets/ships/hostile/HL_YezerDominion_Capital.glb"},
	"hostile_zard": {"folders": ["res://assets/ships/hostile"], "match": "HL_ZardBrood_", "probe": "res://assets/ships/hostile/HL_ZardBrood_Capital.glb"},
	"hostile_corsairpirates": {"folders": ["res://assets/ships/hostile"], "match": "HL_CorsairPirates_", "probe": "res://assets/ships/hostile/HL_CorsairPirates_Capital.glb"},
	"hostile_creators": {"folders": ["res://assets/ships/hostile"], "match": "HL_Creators_", "probe": "res://assets/ships/hostile/HL_Creators_Capital.glb"},
	"hostile_drifttamers": {"folders": ["res://assets/ships/hostile"], "match": "HL_DriftTamers_", "probe": "res://assets/ships/hostile/HL_DriftTamers_Capital.glb"},
	"hostile_enforcersyndicate": {"folders": ["res://assets/ships/hostile"], "match": "HL_EnforcerSyndicate_", "probe": "res://assets/ships/hostile/HL_EnforcerSyndicate_Capital.glb"},
	"hostile_heartwardens": {"folders": ["res://assets/ships/hostile"], "match": "HL_HeartWardens_", "probe": "res://assets/ships/hostile/HL_HeartWardens_Capital.glb"},
	"hostile_hollowrequiem": {"folders": ["res://assets/ships/hostile"], "match": "HL_HollowRequiem_", "probe": "res://assets/ships/hostile/HL_HollowRequiem_Capital.glb"},
	"hostile_hollowfang": {"folders": ["res://assets/ships/hostile"], "match": "HL_Hollowfang_", "probe": "res://assets/ships/hostile/HL_Hollowfang_Capital.glb"},
	"hostile_ironhalo": {"folders": ["res://assets/ships/hostile"], "match": "HL_IronHalo_", "probe": "res://assets/ships/hostile/HL_IronHalo_Capital.glb"},
	"hostile_roguedrones": {"folders": ["res://assets/ships/hostile"], "match": "HL_RogueDrones_", "probe": "res://assets/ships/hostile/HL_RogueDrones_Capital.glb"},
	"towers": {"folders": ["res://assets/facilities"], "match": "tower_", "probe": "res://assets/facilities/tower_nt_1_map.jpg"},   # v13.315: the city towers' floors
	"facilities_l1": {"folders": ["res://assets/facilities"], "match": "facility_d1_", "probe": "res://assets/facilities/facility_d1_a_map.jpg"},   # v13.244: the planet facilities' floors, one pack per level (only the level you go into is fetched)
	"facilities_l2": {"folders": ["res://assets/facilities"], "match": "facility_d2_", "probe": "res://assets/facilities/facility_d2_a_map.jpg"},
	"facilities_l3": {"folders": ["res://assets/facilities"], "match": "facility_d3_", "probe": "res://assets/facilities/facility_d3_a_map.jpg"},
	"facilities_l4": {"folders": ["res://assets/facilities"], "match": "facility_d4_", "probe": "res://assets/facilities/facility_d4_a_map.jpg"},
	"facilities_l5": {"folders": ["res://assets/facilities"], "match": "facility_d5_", "probe": "res://assets/facilities/facility_d5_a_map.jpg"},
	"raven": {"folders": ["res://assets/ships/player"], "match": "raven", "probe": "res://assets/ships/player/raven.glb"},   # v13.661: the F-42 Raven
	"tank_walker": {"folders": ["res://assets/ships/walkers"], "probe": "res://assets/ships/walkers/tank_walker.glb"},   # v13.662: the four-legged tank
	"faction_fighters": {"folders": ["res://assets/ships/fighters"], "probe": "res://assets/ships/fighters/HL_Orion_Fighter_New_L2.glb"},   # v11.68: the 8 factions' Level 2 and Level 3 fighters
	"bases3d": {"folders": ["res://assets/bases3d"], "probe": "res://assets/bases3d/HL_Base_Unity_ResearchDome.glb"},   # v11.91: the owner's 15 faction bases + 3 base parts
	"chars3d_imperium": {"folders": ["res://assets/chars3d/imperium"], "probe": "res://assets/chars3d/imperium/imperium_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_unity": {"folders": ["res://assets/chars3d/unity"], "probe": "res://assets/chars3d/unity/unity_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_elyza": {"folders": ["res://assets/chars3d/elyza"], "probe": "res://assets/chars3d/elyza/elyza_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_covenant": {"folders": ["res://assets/chars3d/covenant"], "probe": "res://assets/chars3d/covenant/covenant_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_solarion": {"folders": ["res://assets/chars3d/solarion"], "probe": "res://assets/chars3d/solarion/solarion_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_orion": {"folders": ["res://assets/chars3d/orion"], "probe": "res://assets/chars3d/orion/orion_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_savagers": {"folders": ["res://assets/chars3d/savagers"], "probe": "res://assets/chars3d/savagers/savagers_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"chars3d_liberator": {"folders": ["res://assets/chars3d/liberator"], "probe": "res://assets/chars3d/liberator/liberator_atlas.jpg"},   # v13.649: the faction's twelve rigged characters (six fighters, six civilians)
	"crowd3d": {"folders": ["res://assets/crowd3d"], "probe": "res://assets/crowd3d/phenom_isara.glb"},
	"props_tripo": {"folders": ["res://assets/props_tripo"], "probe": "res://assets/props_tripo/hl_prop_devices_01.glb"},   # v13.574: the owner's Tripo terminals, consoles and door devices
	"crowd3d_orion": {"folders": ["res://assets/crowd3d_orion"], "probe": "res://assets/crowd3d_orion/HL_Orion_02_WhiteDragonSoldier_Rigged.glb"},   # v12.9: the Orion crew #02-#18 (rigged, sharing #01's walk)   # v11.84: the rigged crowd characters (toon shaded in the rooms)
	"cargo_ships": {"folders": ["res://assets/ships/cargo"], "probe": "res://assets/ships/cargo/HL_Cargo_Orion_T1_v1.glb"},   # v11.68: the lane freighters (v11.63) out of the main download   # v11.32: the 8 factions' battleships, cruisers, frigates, starfighters
	# v1.9i: one pack per extra mech frame, fetched when you buy / fit its parts or meet its faction
	"mf_orange": {"folders": ["res://assets/mech_frames"], "match": "mf_orange", "probe": "res://assets/mech_frames/mf_orange.scn"},
	"mf_rifle": {"folders": ["res://assets/mech_frames"], "match": "mf_rifle", "probe": "res://assets/mech_frames/mf_rifle.scn"},
	"mf_minigun_a": {"folders": ["res://assets/mech_frames"], "match": "mf_minigun_a", "probe": "res://assets/mech_frames/mf_minigun_a.scn"},
	"mf_minigun_b": {"folders": ["res://assets/mech_frames"], "match": "mf_minigun_b", "probe": "res://assets/mech_frames/mf_minigun_b.scn"},
	"mf_teal": {"folders": ["res://assets/mech_frames"], "match": "mf_teal", "probe": "res://assets/mech_frames/mf_teal.scn"},
	"mf_white": {"folders": ["res://assets/mech_frames"], "match": "mf_white", "probe": "res://assets/mech_frames/mf_white.scn"},
	"mf_headless": {"folders": ["res://assets/mech_frames"], "match": "mf_headless", "probe": "res://assets/mech_frames/mf_headless.scn"},
	"mf_mecblu": {"folders": ["res://assets/mech_frames"], "match": "mf_mecblu", "probe": "res://assets/mech_frames/mf_mecblu.scn"},
	"mf_acmec": {"folders": ["res://assets/mech_frames"], "match": "mf_acmec", "probe": "res://assets/mech_frames/mf_acmec.scn"},
	"mf_mecbrn": {"folders": ["res://assets/mech_frames"], "match": "mf_mecbrn", "probe": "res://assets/mech_frames/mf_mecbrn.scn"},
	"mf_t23_01": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_01", "probe": "res://assets/mech_frames/mf_t23_01.scn"},   # v13.575
	"mf_t23_02": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_02", "probe": "res://assets/mech_frames/mf_t23_02.scn"},   # v13.575
	"mf_t23_03": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_03", "probe": "res://assets/mech_frames/mf_t23_03.scn"},   # v13.575
	"mf_t23_04": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_04", "probe": "res://assets/mech_frames/mf_t23_04.scn"},   # v13.575
	"mf_t23_05": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_05", "probe": "res://assets/mech_frames/mf_t23_05.scn"},   # v13.575
	"mf_t23_06": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_06", "probe": "res://assets/mech_frames/mf_t23_06.scn"},   # v13.575
	"mf_t23_07": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_07", "probe": "res://assets/mech_frames/mf_t23_07.scn"},   # v13.575
	"mf_t23_08": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_08", "probe": "res://assets/mech_frames/mf_t23_08.scn"},   # v13.575
	"mf_t23_09": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_09", "probe": "res://assets/mech_frames/mf_t23_09.scn"},   # v13.575
	"mf_t23_10": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_10", "probe": "res://assets/mech_frames/mf_t23_10.scn"},   # v13.575
	"mf_t23_11": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_11", "probe": "res://assets/mech_frames/mf_t23_11.scn"},   # v13.575
	"mf_t23_12": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_12", "probe": "res://assets/mech_frames/mf_t23_12.scn"},   # v13.575
	"mf_t23_13": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_13", "probe": "res://assets/mech_frames/mf_t23_13.scn"},   # v13.575
	"mf_t23_14": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_14", "probe": "res://assets/mech_frames/mf_t23_14.scn"},   # v13.575
	"mf_t23_15": {"folders": ["res://assets/mech_frames"], "match": "mf_t23_15", "probe": "res://assets/mech_frames/mf_t23_15.scn"},   # v13.575
	"planets": {"folders": ["res://assets/terrain"], "probe": "res://assets/terrain/ground_albedo.jpg"},
	"ranger": {"folders": ["res://assets/ships/player"], "match": "ranger", "probe": "res://assets/ships/player/ranger.glb"},
	"hauler": {"folders": ["res://assets/ships/player"], "match": "hauler", "probe": "res://assets/ships/player/hauler.glb"},
	"lancer": {"folders": ["res://assets/ships/player"], "match": "lancer", "probe": "res://assets/ships/player/lancer.glb"},
	"enemies": {"folders": ["res://assets/enemy_pilots"], "probe": "res://assets/enemy_pilots/ax01_normal.jpg"},
	"intro": {"folders": ["res://assets/intro"], "probe": "res://assets/intro/title_movie.ogv"},
	"alarm_unity": {"folders": ["res://assets/alarm"], "match": "alarm_unity.", "probe": "res://assets/alarm/alarm_unity.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_imperium": {"folders": ["res://assets/alarm"], "match": "alarm_imperium.", "probe": "res://assets/alarm/alarm_imperium.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_elyza": {"folders": ["res://assets/alarm"], "match": "alarm_elyza.", "probe": "res://assets/alarm/alarm_elyza.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_orion": {"folders": ["res://assets/alarm"], "match": "alarm_orion.", "probe": "res://assets/alarm/alarm_orion.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_covenant": {"folders": ["res://assets/alarm"], "match": "alarm_covenant.", "probe": "res://assets/alarm/alarm_covenant.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_solarion": {"folders": ["res://assets/alarm"], "match": "alarm_solarion.", "probe": "res://assets/alarm/alarm_solarion.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_savagers": {"folders": ["res://assets/alarm"], "match": "alarm_savagers.", "probe": "res://assets/alarm/alarm_savagers.ogv"},   # v13.13: the owner's alarm clip (15 s)
	"alarm_liberator": {"folders": ["res://assets/alarm"], "match": "alarm_liberator.", "probe": "res://assets/alarm/alarm_liberator.ogv"},   # v13.13: the owner's alarm clip (15 s)
	# v1.4s: one static interface background per faction; only the one for the station you dock at is fetched
	# v2.0: her voice clips, one small pack each
	"worlds": {"folders": ["res://assets/worlds"], "probe": "res://assets/worlds/earth.jpg"},
	"structures": {"folders": ["res://assets/structures"], "probe": "res://assets/structures/jump_gate_ring.glb"},
	"ring_gate": {"folders": ["res://assets/structures"], "match": "jump_gate_ring", "probe": "res://assets/structures/jump_gate_ring.glb"},   # v1.9r: the rings on their own, fetched first
	"ring_dock": {"folders": ["res://assets/structures"], "match": "dock_arch", "probe": "res://assets/structures/dock_arch.glb"},
	"wing_guns": {"folders": ["res://assets/wing_guns"], "probe": "res://assets/wing_guns/wpn_shell_smg.glb"},   # v1.9g: the guns and pods you see on the wing mounts
	# v1.9d Station3D-Retopo v1: one pack per 3D station (its three LODs), fetched when you enter its system
	"st3d_aurelion_citadel": {"folders": ["res://assets/stations3d"], "match": "st3d_aurelion_citadel", "probe": "res://assets/stations3d/st3d_aurelion_citadel.glb"},
	"st3d_aurelion_tradehub": {"folders": ["res://assets/stations3d"], "match": "st3d_aurelion_tradehub", "probe": "res://assets/stations3d/st3d_aurelion_tradehub.glb"},
	"st3d_veranthos_customs": {"folders": ["res://assets/stations3d"], "match": "st3d_veranthos_customs", "probe": "res://assets/stations3d/st3d_veranthos_customs.glb"},   # v11.91: Liberty Hub (Solara)
	"st3d_veranthos_summit": {"folders": ["res://assets/stations3d"], "match": "st3d_veranthos_summit", "probe": "res://assets/stations3d/st3d_veranthos_summit.glb"},   # v11.86: the Orion capital (Fleet Command)
	"st3d_veranthos_senate": {"folders": ["res://assets/stations3d"], "match": "st3d_veranthos_senate", "probe": "res://assets/stations3d/st3d_veranthos_senate.glb"},
	"st3d_veranthos_fleethq": {"folders": ["res://assets/stations3d"], "match": "st3d_veranthos_fleethq", "probe": "res://assets/stations3d/st3d_veranthos_fleethq.glb"},
	"st3d_voidtex_crosswind": {"folders": ["res://assets/stations3d"], "match": "st3d_voidtex_crosswind", "probe": "res://assets/stations3d/st3d_voidtex_crosswind.glb"},
	"st3d_beta7_pathfinder": {"folders": ["res://assets/stations3d"], "match": "st3d_beta7_pathfinder", "probe": "res://assets/stations3d/st3d_beta7_pathfinder.glb"},
	"st3d_perimeter_picket": {"folders": ["res://assets/stations3d"], "match": "st3d_perimeter_picket", "probe": "res://assets/stations3d/st3d_perimeter_picket.glb"},
	"st3d_sigma19_deepcut": {"folders": ["res://assets/stations3d"], "match": "st3d_sigma19_deepcut", "probe": "res://assets/stations3d/st3d_sigma19_deepcut.glb"},
	"st3d_omega_emporium": {"folders": ["res://assets/stations3d"], "match": "st3d_omega_emporium", "probe": "res://assets/stations3d/st3d_omega_emporium.glb"},
	"st3d_foggiest_greywhistle": {"folders": ["res://assets/stations3d"], "match": "st3d_foggiest_greywhistle", "probe": "res://assets/stations3d/st3d_foggiest_greywhistle.glb"},
	"st3d_radiant_dawnchoir": {"folders": ["res://assets/stations3d"], "match": "st3d_radiant_dawnchoir", "probe": "res://assets/stations3d/st3d_radiant_dawnchoir.glb"},
	"st3d_savagers_asteroid": {"folders": ["res://assets/stations3d"], "match": "st3d_savagers_asteroid", "probe": "res://assets/stations3d/st3d_savagers_asteroid.glb"},
	"st3d_cyber_hexdominator": {"folders": ["res://assets/stations3d"], "match": "st3d_cyber_hexdominator", "probe": "res://assets/stations3d/st3d_cyber_hexdominator.glb"},
	"st3d_cyber_shardstorm": {"folders": ["res://assets/stations3d"], "match": "st3d_cyber_shardstorm", "probe": "res://assets/stations3d/st3d_cyber_shardstorm.glb"},
	# v1.9q RETOPO set: one pack per station (its file keeps the delivered name), fetched when you enter its system
	"HL_Station_Arctides_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Arctides_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Arctides_Capital_retopo.glb"},
	"HL_Station_Arctides_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Arctides_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Arctides_Military_retopo.glb"},
	"HL_Station_Covenant_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Covenant_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Covenant_Capital_retopo.glb"},
	"HL_Station_Covenant_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Covenant_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Covenant_Military_retopo.glb"},
	"HL_Station_Covenant_Trade_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Covenant_Trade_retopo", "probe": "res://assets/stations3d/HL_Station_Covenant_Trade_retopo.glb"},
	"HL_Station_Cybermorphs_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Cybermorphs_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Cybermorphs_Capital_retopo.glb"},
	"HL_Station_Cybermorphs_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Cybermorphs_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Cybermorphs_Military_retopo.glb"},
	"HL_Station_Elyza_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Elyza_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Elyza_Capital_retopo.glb"},
	"HL_Station_Elyza_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Elyza_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Elyza_Military_retopo.glb"},
	"HL_Station_Elyza_Trade_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Elyza_Trade_retopo", "probe": "res://assets/stations3d/HL_Station_Elyza_Trade_retopo.glb"},
	"HL_Station_Gadversee_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Gadversee_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Gadversee_Capital_retopo.glb"},
	"HL_Station_Gadversee_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Gadversee_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Gadversee_Military_retopo.glb"},
	"HL_Station_Imperium_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Imperium_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Imperium_Capital_retopo.glb"},
	"HL_Station_Imperium_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Imperium_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Imperium_Military_retopo.glb"},
	"HL_Station_Imperium_Trade_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Imperium_Trade_retopo", "probe": "res://assets/stations3d/HL_Station_Imperium_Trade_retopo.glb"},
	"HL_Station_Kaijurai_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Kaijurai_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Kaijurai_Capital_retopo.glb"},
	"HL_Station_Kaijurai_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Kaijurai_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Kaijurai_Military_retopo.glb"},
	"HL_Station_Liberator_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Liberator_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Liberator_Capital_retopo.glb"},
	"HL_Station_Liberator_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Liberator_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Liberator_Military_retopo.glb"},
	"HL_Station_Orion_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Orion_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Orion_Capital_retopo.glb"},
	"HL_Station_Orion_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Orion_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Orion_Military_retopo.glb"},
	"HL_Station_Phenom_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Phenom_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Phenom_Capital_retopo.glb"},
	"HL_Station_Phenom_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Phenom_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Phenom_Military_retopo.glb"},
	"HL_Station_Savagers_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Savagers_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Savagers_Capital_retopo.glb"},
	"HL_Station_Savagers_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Savagers_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Savagers_Military_retopo.glb"},
	"HL_Station_Solarion_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Solarion_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Solarion_Capital_retopo.glb"},
	"HL_Station_Solarion_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Solarion_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Solarion_Military_retopo.glb"},
	"HL_Station_Solarion_Outpost_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Solarion_Outpost_retopo", "probe": "res://assets/stations3d/HL_Station_Solarion_Outpost_retopo.glb"},
	"HL_Station_Solarion_Trade_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Solarion_Trade_retopo", "probe": "res://assets/stations3d/HL_Station_Solarion_Trade_retopo.glb"},
	"HL_Station_Solrath_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Solrath_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Solrath_Capital_retopo.glb"},
	"HL_Station_Solrath_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Solrath_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Solrath_Military_retopo.glb"},
	"HL_Station_Unclaimed_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unclaimed_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Unclaimed_Capital_retopo.glb"},
	"HL_Station_Unclaimed_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unclaimed_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Unclaimed_Military_retopo.glb"},
	"HL_Station_Unity_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unity_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Unity_Capital_retopo.glb"},
	"HL_Station_Unity_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unity_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Unity_Military_retopo.glb"},
	"HL_Station_Unity_Trade_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unity_Trade_retopo", "probe": "res://assets/stations3d/HL_Station_Unity_Trade_retopo.glb"},
	"HL_Station_Unknown_Capital_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unknown_Capital_retopo", "probe": "res://assets/stations3d/HL_Station_Unknown_Capital_retopo.glb"},
	"HL_Station_Unknown_Military_retopo": {"folders": ["res://assets/stations3d"], "match": "HL_Station_Unknown_Military_retopo", "probe": "res://assets/stations3d/HL_Station_Unknown_Military_retopo.glb"},
	# v1.9q: one pack per faction's planetary buildings (Command Center + Hangar), fetched when you land on its homeworld
	"bld_covenant": {"folders": ["res://assets/buildings3d"], "match": "HL_Covenant_", "probe": "res://assets/buildings3d/HL_Covenant_CommandCenter_v01_retopo.glb"},
	"bld_elyza": {"folders": ["res://assets/buildings3d"], "match": "HL_Elyza_", "probe": "res://assets/buildings3d/HL_Elyza_CommandCenter_v01_retopo.glb"},
	"bld_imperium": {"folders": ["res://assets/buildings3d"], "match": "HL_Imperium_", "probe": "res://assets/buildings3d/HL_Imperium_CommandCenter_v01_retopo.glb"},
	"bld_liberator": {"folders": ["res://assets/buildings3d"], "match": "HL_Liberator_", "probe": "res://assets/buildings3d/HL_Liberator_CommandCenter_v01_retopo.glb"},
	"bld_orion": {"folders": ["res://assets/buildings3d"], "match": "HL_Orion_", "probe": "res://assets/buildings3d/HL_Orion_CommandCenter_v01_retopo.glb"},
	"bld_savagers": {"folders": ["res://assets/buildings3d"], "match": "HL_Savagers_", "probe": "res://assets/buildings3d/HL_Savagers_CommandCenter_v01_retopo.glb"},
	"bld_solarion": {"folders": ["res://assets/buildings3d"], "match": "HL_Solarion_", "probe": "res://assets/buildings3d/HL_Solarion_CommandCenter_v01_retopo.glb"},
	"bld_solrath": {"folders": ["res://assets/buildings3d"], "match": "HL_Solrath_", "probe": "res://assets/buildings3d/HL_Solrath_CommandCenter_v01_retopo.glb"},
	"bld_unity": {"folders": ["res://assets/buildings3d"], "match": "HL_Unity_", "probe": "res://assets/buildings3d/HL_Unity_CommandCenter_v01_retopo.glb"},
	"sky": {"folders": ["res://assets/sky"], "probe": "res://assets/sky/solara.jpg"},
	# music: one pack per track, fetched the first time that track is wanted (scripts/music.gd)
	"mus_bloodwater_1": {"folders": ["res://assets/music"], "match": "bloodwater_1.", "probe": "res://assets/music/bloodwater_1.ogg"},
	"mus_bloodwater_2": {"folders": ["res://assets/music"], "match": "bloodwater_2.", "probe": "res://assets/music/bloodwater_2.ogg"},
	"mus_interstellar_1": {"folders": ["res://assets/music"], "match": "interstellar_1.", "probe": "res://assets/music/interstellar_1.ogg"},
	"mus_interstellar_2": {"folders": ["res://assets/music"], "match": "interstellar_2.", "probe": "res://assets/music/interstellar_2.ogg"},
	"mus_puzzle_1": {"folders": ["res://assets/music"], "match": "puzzle_1.", "probe": "res://assets/music/puzzle_1.ogg"},
	"mus_rift_1": {"folders": ["res://assets/music"], "match": "rift_1.", "probe": "res://assets/music/rift_1.ogg"},
	"mus_rift_2": {"folders": ["res://assets/music"], "match": "rift_2.", "probe": "res://assets/music/rift_2.ogg"},
	"mus_rift_3": {"folders": ["res://assets/music"], "match": "rift_3.", "probe": "res://assets/music/rift_3.ogg"},
	"mus_rift_4": {"folders": ["res://assets/music"], "match": "rift_4.", "probe": "res://assets/music/rift_4.ogg"},
	"mus_ruins_1": {"folders": ["res://assets/music"], "match": "ruins_1.", "probe": "res://assets/music/ruins_1.ogg"},
	"mus_ruins_2": {"folders": ["res://assets/music"], "match": "ruins_2.", "probe": "res://assets/music/ruins_2.ogg"},
	"mus_ruins_3": {"folders": ["res://assets/music"], "match": "ruins_3.", "probe": "res://assets/music/ruins_3.ogg"},
	"mus_ruins_4": {"folders": ["res://assets/music"], "match": "ruins_4.", "probe": "res://assets/music/ruins_4.ogg"},
	"mus_spaceways_1": {"folders": ["res://assets/music"], "match": "spaceways_1.", "probe": "res://assets/music/spaceways_1.ogg"},
	"mus_spaceways_2": {"folders": ["res://assets/music"], "match": "spaceways_2.", "probe": "res://assets/music/spaceways_2.ogg"},
	"mus_spaceways_3": {"folders": ["res://assets/music"], "match": "spaceways_3.", "probe": "res://assets/music/spaceways_3.ogg"},
	"mus_spaceways_4": {"folders": ["res://assets/music"], "match": "spaceways_4.", "probe": "res://assets/music/spaceways_4.ogg"},
	"mus_stars_1": {"folders": ["res://assets/music"], "match": "stars_1.", "probe": "res://assets/music/stars_1.ogg"},
	"mus_stars_2": {"folders": ["res://assets/music"], "match": "stars_2.", "probe": "res://assets/music/stars_2.ogg"},
	"mus_theme_1": {"folders": ["res://assets/music"], "match": "theme_1.", "probe": "res://assets/music/theme_1.ogg"},
	"mus_veranthos_1": {"folders": ["res://assets/music"], "match": "veranthos_1.", "probe": "res://assets/music/veranthos_1.ogg"},
	"mus_veranthos_2": {"folders": ["res://assets/music"], "match": "veranthos_2.", "probe": "res://assets/music/veranthos_2.ogg"},
	"mus_veranthos_3": {"folders": ["res://assets/music"], "match": "veranthos_3.", "probe": "res://assets/music/veranthos_3.ogg"},
	"mus_veranthos_4": {"folders": ["res://assets/music"], "match": "veranthos_4.", "probe": "res://assets/music/veranthos_4.ogg"},
	"mus_void_1": {"folders": ["res://assets/music"], "match": "void_1.", "probe": "res://assets/music/void_1.ogg"},
	"mus_void_2": {"folders": ["res://assets/music"], "match": "void_2.", "probe": "res://assets/music/void_2.ogg"},
	"mus_void_3": {"folders": ["res://assets/music"], "match": "void_3.", "probe": "res://assets/music/void_3.ogg"},
	"mus_void_4": {"folders": ["res://assets/music"], "match": "void_4.", "probe": "res://assets/music/void_4.ogg"},
	# -- generated sky packs (tools/galaxy/build_game_data.py) --
	"sky_open_b1": {"folders": ["res://assets/skies"], "match": "open_b1.", "probe": "res://assets/skies/open_b1.jpg"},   # v6.2: open square B1 (spare_01)
	"sky_open_d1": {"folders": ["res://assets/skies"], "match": "open_d1.", "probe": "res://assets/skies/open_d1.jpg"},   # v6.2: open square D1 (spare_02)
	"sky_open_e1": {"folders": ["res://assets/skies"], "match": "open_e1.", "probe": "res://assets/skies/open_e1.jpg"},   # v6.2: open square E1 (spare_03)
	"sky_open_g1": {"folders": ["res://assets/skies"], "match": "open_g1.", "probe": "res://assets/skies/open_g1.jpg"},   # v6.2: open square G1 (spare_04)
	"sky_open_c2": {"folders": ["res://assets/skies"], "match": "open_c2.", "probe": "res://assets/skies/open_c2.jpg"},   # v6.2: open square C2 (spare_05)
	"sky_open_g2": {"folders": ["res://assets/skies"], "match": "open_g2.", "probe": "res://assets/skies/open_g2.jpg"},   # v6.2: open square G2 (spare_06)
	"sky_open_i2": {"folders": ["res://assets/skies"], "match": "open_i2.", "probe": "res://assets/skies/open_i2.jpg"},   # v6.2: open square I2 (spare_07)
	"sky_open_k2": {"folders": ["res://assets/skies"], "match": "open_k2.", "probe": "res://assets/skies/open_k2.jpg"},   # v6.2: open square K2 (spare_08)
	"sky_open_b3": {"folders": ["res://assets/skies"], "match": "open_b3.", "probe": "res://assets/skies/open_b3.jpg"},   # v6.2: open square B3 (spare_09)
	"sky_open_d3": {"folders": ["res://assets/skies"], "match": "open_d3.", "probe": "res://assets/skies/open_d3.jpg"},   # v6.2: open square D3 (spare_10)
	"sky_open_e3": {"folders": ["res://assets/skies"], "match": "open_e3.", "probe": "res://assets/skies/open_e3.jpg"},   # v6.2: open square E3 (spare_11)
	"sky_open_h3": {"folders": ["res://assets/skies"], "match": "open_h3.", "probe": "res://assets/skies/open_h3.jpg"},   # v6.2: open square H3 (spare_12)
	"sky_open_j3": {"folders": ["res://assets/skies"], "match": "open_j3.", "probe": "res://assets/skies/open_j3.jpg"},   # v6.2: open square J3 (spare_13)
	"sky_open_a4": {"folders": ["res://assets/skies"], "match": "open_a4.", "probe": "res://assets/skies/open_a4.jpg"},   # v6.2: open square A4 (spare_14)
	"sky_open_c4": {"folders": ["res://assets/skies"], "match": "open_c4.", "probe": "res://assets/skies/open_c4.jpg"},   # v6.2: open square C4 (spare_15)
	"sky_open_e4": {"folders": ["res://assets/skies"], "match": "open_e4.", "probe": "res://assets/skies/open_e4.jpg"},   # v6.2: open square E4 (spare_16)
	"sky_open_g4": {"folders": ["res://assets/skies"], "match": "open_g4.", "probe": "res://assets/skies/open_g4.jpg"},   # v6.2: open square G4 (spare_17)
	"sky_open_i4": {"folders": ["res://assets/skies"], "match": "open_i4.", "probe": "res://assets/skies/open_i4.jpg"},   # v6.2: open square I4 (spare_18)
	"sky_open_k4": {"folders": ["res://assets/skies"], "match": "open_k4.", "probe": "res://assets/skies/open_k4.jpg"},   # v6.2: open square K4 (spare_19)
	"sky_open_b5": {"folders": ["res://assets/skies"], "match": "open_b5.", "probe": "res://assets/skies/open_b5.jpg"},   # v6.2: open square B5 (spare_20)
	"sky_open_d5": {"folders": ["res://assets/skies"], "match": "open_d5.", "probe": "res://assets/skies/open_d5.jpg"},   # v6.2: open square D5 (spare_21)
	"sky_open_f5": {"folders": ["res://assets/skies"], "match": "open_f5.", "probe": "res://assets/skies/open_f5.jpg"},   # v6.2: open square F5 (spare_22)
	"sky_open_h5": {"folders": ["res://assets/skies"], "match": "open_h5.", "probe": "res://assets/skies/open_h5.jpg"},   # v6.2: open square H5 (spare_23)
	"sky_open_j5": {"folders": ["res://assets/skies"], "match": "open_j5.", "probe": "res://assets/skies/open_j5.jpg"},   # v6.2: open square J5 (spare_24)
	"sky_open_a6": {"folders": ["res://assets/skies"], "match": "open_a6.", "probe": "res://assets/skies/open_a6.jpg"},   # v6.2: open square A6 (spare_25)
	"sky_open_c6": {"folders": ["res://assets/skies"], "match": "open_c6.", "probe": "res://assets/skies/open_c6.jpg"},   # v6.2: open square C6 (spare_26)
	"sky_open_e6": {"folders": ["res://assets/skies"], "match": "open_e6.", "probe": "res://assets/skies/open_e6.jpg"},   # v6.2: open square E6 (spare_27)
	"sky_open_g6": {"folders": ["res://assets/skies"], "match": "open_g6.", "probe": "res://assets/skies/open_g6.jpg"},   # v6.2: open square G6 (spare_28)
	"sky_open_i6": {"folders": ["res://assets/skies"], "match": "open_i6.", "probe": "res://assets/skies/open_i6.jpg"},   # v6.2: open square I6 (spare_29)
	"sky_open_k6": {"folders": ["res://assets/skies"], "match": "open_k6.", "probe": "res://assets/skies/open_k6.jpg"},   # v6.2: open square K6 (spare_30)
	"sky_open_b7": {"folders": ["res://assets/skies"], "match": "open_b7.", "probe": "res://assets/skies/open_b7.jpg"},   # v6.2: open square B7 (spare_31)
	"sky_open_d7": {"folders": ["res://assets/skies"], "match": "open_d7.", "probe": "res://assets/skies/open_d7.jpg"},   # v6.2: open square D7 (spare_32)
	"sky_open_f7": {"folders": ["res://assets/skies"], "match": "open_f7.", "probe": "res://assets/skies/open_f7.jpg"},   # v6.2: open square F7 (spare_33)
	"sky_open_h7": {"folders": ["res://assets/skies"], "match": "open_h7.", "probe": "res://assets/skies/open_h7.jpg"},   # v6.2: open square H7 (spare_34)
	"sky_open_j7": {"folders": ["res://assets/skies"], "match": "open_j7.", "probe": "res://assets/skies/open_j7.jpg"},   # v6.2: open square J7 (spare_35)
	"sky_open_c8": {"folders": ["res://assets/skies"], "match": "open_c8.", "probe": "res://assets/skies/open_c8.jpg"},   # v6.2: open square C8 (spare_36)
	"sky_open_e8": {"folders": ["res://assets/skies"], "match": "open_e8.", "probe": "res://assets/skies/open_e8.jpg"},   # v6.2: open square E8 (spare_37)
	"sky_open_g8": {"folders": ["res://assets/skies"], "match": "open_g8.", "probe": "res://assets/skies/open_g8.jpg"},   # v6.2: open square G8 (spare_38)
	"sky_open_i8": {"folders": ["res://assets/skies"], "match": "open_i8.", "probe": "res://assets/skies/open_i8.jpg"},   # v6.2: open square I8 (spare_39)
	"sky_open_a9": {"folders": ["res://assets/skies"], "match": "open_a9.", "probe": "res://assets/skies/open_a9.jpg"},   # v6.2: open square A9 (spare_40)
	"sky_open_b9": {"folders": ["res://assets/skies"], "match": "open_b9.", "probe": "res://assets/skies/open_b9.jpg"},   # v6.2: open square B9 (spare_41)
	"sky_open_d9": {"folders": ["res://assets/skies"], "match": "open_d9.", "probe": "res://assets/skies/open_d9.jpg"},   # v6.2: open square D9 (spare_42)
	"sky_open_f9": {"folders": ["res://assets/skies"], "match": "open_f9.", "probe": "res://assets/skies/open_f9.jpg"},   # v6.2: open square F9 (spare_43)
	"sky_open_h9": {"folders": ["res://assets/skies"], "match": "open_h9.", "probe": "res://assets/skies/open_h9.jpg"},   # v6.2: open square H9 (spare_44)
	"sky_open_i9": {"folders": ["res://assets/skies"], "match": "open_i9.", "probe": "res://assets/skies/open_i9.jpg"},   # v6.2: open square I9 (spare_45)
	"sky_open_j9": {"folders": ["res://assets/skies"], "match": "open_j9.", "probe": "res://assets/skies/open_j9.jpg"},   # v6.2: open square J9 (spare_46)
	"sky_open_c10": {"folders": ["res://assets/skies"], "match": "open_c10.", "probe": "res://assets/skies/open_c10.jpg"},   # v6.2: open square C10 (spare_47)
	"sky_open_e10": {"folders": ["res://assets/skies"], "match": "open_e10.", "probe": "res://assets/skies/open_e10.jpg"},   # v6.2: open square E10 (spare_48)
	"sky_open_g10": {"folders": ["res://assets/skies"], "match": "open_g10.", "probe": "res://assets/skies/open_g10.jpg"},   # v6.2: open square G10 (spare_49)
	"sky_open_h10": {"folders": ["res://assets/skies"], "match": "open_h10.", "probe": "res://assets/skies/open_h10.jpg"},   # v6.2: open square H10 (spare_50)
	"sky_open_b11": {"folders": ["res://assets/skies"], "match": "open_b11.", "probe": "res://assets/skies/open_b11.jpg"},   # v6.2: open square B11 (spare_51)
	"sky_open_f11": {"folders": ["res://assets/skies"], "match": "open_f11.", "probe": "res://assets/skies/open_f11.jpg"},   # v6.2: open square F11 (spare_52)
	"sky_open_i11": {"folders": ["res://assets/skies"], "match": "open_i11.", "probe": "res://assets/skies/open_i11.jpg"},   # v6.2: open square I11 (spare_53)
	"sky_open_j11": {"folders": ["res://assets/skies"], "match": "open_j11.", "probe": "res://assets/skies/open_j11.jpg"},   # v6.2: open square J11 (spare_54)
	"sky_beta_7": {"folders": ["res://assets/skies"], "match": "beta_7.", "probe": "res://assets/skies/beta_7.jpg"},
	"sky_void_system": {"folders": ["res://assets/skies"], "match": "void_system.", "probe": "res://assets/skies/void_system.jpg"},
	"sky_keldrix": {"folders": ["res://assets/skies"], "match": "keldrix.", "probe": "res://assets/skies/keldrix.jpg"},
	"sky_kronos": {"folders": ["res://assets/skies"], "match": "kronos.", "probe": "res://assets/skies/kronos.jpg"},
	"sky_void_1": {"folders": ["res://assets/skies"], "match": "void_1.", "probe": "res://assets/skies/void_1.jpg"},
	"sky_nebulax": {"folders": ["res://assets/skies"], "match": "nebulax.", "probe": "res://assets/skies/nebulax.jpg"},
	"sky_radiant": {"folders": ["res://assets/skies"], "match": "radiant.", "probe": "res://assets/skies/radiant.jpg"},
	"sky_void_6": {"folders": ["res://assets/skies"], "match": "void_6.", "probe": "res://assets/skies/void_6.jpg"},
	"sky_selenvar": {"folders": ["res://assets/skies"], "match": "selenvar.", "probe": "res://assets/skies/selenvar.jpg"},
	"sky_velanthos": {"folders": ["res://assets/skies"], "match": "velanthos.", "probe": "res://assets/skies/velanthos.jpg"},
	"sky_aurentum": {"folders": ["res://assets/skies"], "match": "aurentum.", "probe": "res://assets/skies/aurentum.jpg"},
	"sky_techanis": {"folders": ["res://assets/skies"], "match": "techanis.", "probe": "res://assets/skies/techanis.jpg"},
	"sky_kellova": {"folders": ["res://assets/skies"], "match": "kellova.", "probe": "res://assets/skies/kellova.jpg"},
	"sky_farreach_outpost": {"folders": ["res://assets/skies"], "match": "farreach_outpost.", "probe": "res://assets/skies/farreach_outpost.jpg"},
	"sky_crystara": {"folders": ["res://assets/skies"], "match": "crystara.", "probe": "res://assets/skies/crystara.jpg"},
	"sky_federis": {"folders": ["res://assets/skies"], "match": "federis.", "probe": "res://assets/skies/federis.jpg"},
	"sky_nexarion": {"folders": ["res://assets/skies"], "match": "nexarion.", "probe": "res://assets/skies/nexarion.jpg"},
	"sky_perimeter": {"folders": ["res://assets/skies"], "match": "perimeter.", "probe": "res://assets/skies/perimeter.jpg"},
	"sky_zillance_major": {"folders": ["res://assets/skies"], "match": "zillance_major.", "probe": "res://assets/skies/zillance_major.jpg"},
	"sky_aurelion": {"folders": ["res://assets/skies"], "match": "aurelion.", "probe": "res://assets/skies/aurelion.jpg"},
	"sky_veranthos": {"folders": ["res://assets/skies"], "match": "veranthos.", "probe": "res://assets/skies/veranthos.jpg"},
	"sky_synthari_capital": {"folders": ["res://assets/skies"], "match": "synthari_capital.", "probe": "res://assets/skies/synthari_capital.jpg"},
	"sky_crossma_major": {"folders": ["res://assets/skies"], "match": "crossma_major.", "probe": "res://assets/skies/crossma_major.jpg"},
	"sky_nexus_prime": {"folders": ["res://assets/skies"], "match": "nexus_prime.", "probe": "res://assets/skies/nexus_prime.jpg"},
	"sky_the_unseen": {"folders": ["res://assets/skies"], "match": "the_unseen.", "probe": "res://assets/skies/the_unseen.jpg"},
	"sky_exiles_rest": {"folders": ["res://assets/skies"], "match": "exiles_rest.", "probe": "res://assets/skies/exiles_rest.jpg"},
	"sky_celestia": {"folders": ["res://assets/skies"], "match": "celestia.", "probe": "res://assets/skies/celestia.jpg"},
	"sky_zardos": {"folders": ["res://assets/skies"], "match": "zardos.", "probe": "res://assets/skies/zardos.jpg"},
	"sky_voidmaw": {"folders": ["res://assets/skies"], "match": "voidmaw.", "probe": "res://assets/skies/voidmaw.jpg"},
	"sky_netherhold": {"folders": ["res://assets/skies"], "match": "netherhold.", "probe": "res://assets/skies/netherhold.jpg"},
	"sky_yezeroth": {"folders": ["res://assets/skies"], "match": "yezeroth.", "probe": "res://assets/skies/yezeroth.jpg"},
	"sky_nexus_relay": {"folders": ["res://assets/skies"], "match": "nexus_relay.", "probe": "res://assets/skies/nexus_relay.jpg"},
	"sky_whisper_hollow": {"folders": ["res://assets/skies"], "match": "whisper_hollow.", "probe": "res://assets/skies/whisper_hollow.jpg"},
	"sky_blank_reach": {"folders": ["res://assets/skies"], "match": "blank_reach.", "probe": "res://assets/skies/blank_reach.jpg"},
	"sky_exile_drift": {"folders": ["res://assets/skies"], "match": "exile_drift.", "probe": "res://assets/skies/exile_drift.jpg"},
	"sky_outcast_belt": {"folders": ["res://assets/skies"], "match": "outcast_belt.", "probe": "res://assets/skies/outcast_belt.jpg"},
	"sky_seraphs_light": {"folders": ["res://assets/skies"], "match": "seraphs_light.", "probe": "res://assets/skies/seraphs_light.jpg"},
	"sky_choirs_end": {"folders": ["res://assets/skies"], "match": "choirs_end.", "probe": "res://assets/skies/choirs_end.jpg"},
	"sky_scaleback": {"folders": ["res://assets/skies"], "match": "scaleback.", "probe": "res://assets/skies/scaleback.jpg"},
	"sky_ember_den": {"folders": ["res://assets/skies"], "match": "ember_den.", "probe": "res://assets/skies/ember_den.jpg"},
	"sky_voidspawn": {"folders": ["res://assets/skies"], "match": "voidspawn.", "probe": "res://assets/skies/voidspawn.jpg"},
	"sky_dark_nursery": {"folders": ["res://assets/skies"], "match": "dark_nursery.", "probe": "res://assets/skies/dark_nursery.jpg"},
	"sky_underhold": {"folders": ["res://assets/skies"], "match": "underhold.", "probe": "res://assets/skies/underhold.jpg"},
	"sky_grave_shelf": {"folders": ["res://assets/skies"], "match": "grave_shelf.", "probe": "res://assets/skies/grave_shelf.jpg"},
	"sky_yez_minor": {"folders": ["res://assets/skies"], "match": "yez_minor.", "probe": "res://assets/skies/yez_minor.jpg"},
	"sky_frostspire": {"folders": ["res://assets/skies"], "match": "frostspire.", "probe": "res://assets/skies/frostspire.jpg"},
	"sky_cynthara": {"folders": ["res://assets/skies"], "match": "cynthara.", "probe": "res://assets/skies/cynthara.jpg"},
	"sky_kiral": {"folders": ["res://assets/skies"], "match": "kiral.", "probe": "res://assets/skies/kiral.jpg"},
	"sky_rimgate": {"folders": ["res://assets/skies"], "match": "rimgate.", "probe": "res://assets/skies/rimgate.jpg"},
	"sky_vexara": {"folders": ["res://assets/skies"], "match": "vexara.", "probe": "res://assets/skies/vexara.jpg"},
	"sky_vorreth": {"folders": ["res://assets/skies"], "match": "vorreth.", "probe": "res://assets/skies/vorreth.jpg"},
	"sky_nullpoint": {"folders": ["res://assets/skies"], "match": "nullpoint.", "probe": "res://assets/skies/nullpoint.jpg"},
	"sky_exodus_point": {"folders": ["res://assets/skies"], "match": "exodus_point.", "probe": "res://assets/skies/exodus_point.jpg"},
	"sky_vantara": {"folders": ["res://assets/skies"], "match": "vantara.", "probe": "res://assets/skies/vantara.jpg"},
	"sky_heart": {"folders": ["res://assets/skies"], "match": "heart.", "probe": "res://assets/skies/heart.jpg"},
	"sky_malachar": {"folders": ["res://assets/skies"], "match": "malachar.", "probe": "res://assets/skies/malachar.jpg"},
	"sky_shadenvex": {"folders": ["res://assets/skies"], "match": "shadenvex.", "probe": "res://assets/skies/shadenvex.jpg"},
	"sky_void_3": {"folders": ["res://assets/skies"], "match": "void_3.", "probe": "res://assets/skies/void_3.jpg"},
	"sky_republic_major": {"folders": ["res://assets/skies"], "match": "republic_major.", "probe": "res://assets/skies/republic_major.jpg"},
	"sky_ogden": {"folders": ["res://assets/skies"], "match": "ogden.", "probe": "res://assets/skies/ogden.jpg"},
	"sky_foggiest": {"folders": ["res://assets/skies"], "match": "foggiest.", "probe": "res://assets/skies/foggiest.jpg"},
	"sky_empire_major": {"folders": ["res://assets/skies"], "match": "empire_major.", "probe": "res://assets/skies/empire_major.jpg"},
	"sky_obsidrath": {"folders": ["res://assets/skies"], "match": "obsidrath.", "probe": "res://assets/skies/obsidrath.jpg"},
	"sky_cybernet": {"folders": ["res://assets/skies"], "match": "cybernet.", "probe": "res://assets/skies/cybernet.jpg"},
	"sky_plundros": {"folders": ["res://assets/skies"], "match": "plundros.", "probe": "res://assets/skies/plundros.jpg"},
	"sky_raptian_major": {"folders": ["res://assets/skies"], "match": "raptian_major.", "probe": "res://assets/skies/raptian_major.jpg"},
	"sky_dreadholm": {"folders": ["res://assets/skies"], "match": "dreadholm.", "probe": "res://assets/skies/dreadholm.jpg"},
	"sky_sepheron": {"folders": ["res://assets/skies"], "match": "sepheron.", "probe": "res://assets/skies/sepheron.jpg"},
	"sky_valdris": {"folders": ["res://assets/skies"], "match": "valdris.", "probe": "res://assets/skies/valdris.jpg"},
	"sky_noctyra": {"folders": ["res://assets/skies"], "match": "noctyra.", "probe": "res://assets/skies/noctyra.jpg"},
	"sky_scavaris": {"folders": ["res://assets/skies"], "match": "scavaris.", "probe": "res://assets/skies/scavaris.jpg"},
	"sky_korrath": {"folders": ["res://assets/skies"], "match": "korrath.", "probe": "res://assets/skies/korrath.jpg"},
	"sky_battlespire": {"folders": ["res://assets/skies"], "match": "battlespire.", "probe": "res://assets/skies/battlespire.jpg"},
	"sky_void_4": {"folders": ["res://assets/skies"], "match": "void_4.", "probe": "res://assets/skies/void_4.jpg"},
	"sky_shroud": {"folders": ["res://assets/skies"], "match": "shroud.", "probe": "res://assets/skies/shroud.jpg"},
	"sky_derelicta": {"folders": ["res://assets/skies"], "match": "derelicta.", "probe": "res://assets/skies/derelicta.jpg"},
	"sky_ravage_major": {"folders": ["res://assets/skies"], "match": "ravage_major.", "probe": "res://assets/skies/ravage_major.jpg"},
	"sky_ironvast": {"folders": ["res://assets/skies"], "match": "ironvast.", "probe": "res://assets/skies/ironvast.jpg"},
	"sky_sanctum_major": {"folders": ["res://assets/skies"], "match": "sanctum_major.", "probe": "res://assets/skies/sanctum_major.jpg"},
	"sky_sigma_19": {"folders": ["res://assets/skies"], "match": "sigma_19.", "probe": "res://assets/skies/sigma_19.jpg"},
	"sky_omega": {"folders": ["res://assets/skies"], "match": "omega.", "probe": "res://assets/skies/omega.jpg"},
	"sky_shadow": {"folders": ["res://assets/skies"], "match": "shadow.", "probe": "res://assets/skies/shadow.jpg"},
	"sky_voidtex": {"folders": ["res://assets/skies"], "match": "voidtex.", "probe": "res://assets/skies/voidtex.jpg"},
	"sky_void_5": {"folders": ["res://assets/skies"], "match": "void_5.", "probe": "res://assets/skies/void_5.jpg"},
	"sky_vortegan": {"folders": ["res://assets/skies"], "match": "vortegan.", "probe": "res://assets/skies/vortegan.jpg"},
	"sky_omicron_major": {"folders": ["res://assets/skies"], "match": "omicron_major.", "probe": "res://assets/skies/omicron_major.jpg"},
	"sky_genesis": {"folders": ["res://assets/skies"], "match": "genesis.", "probe": "res://assets/skies/genesis.jpg"},
	"sky_void_2": {"folders": ["res://assets/skies"], "match": "void_2.", "probe": "res://assets/skies/void_2.jpg"},
	# -- end generated sky packs --
	# v1.8z: the cloned radio voices, one pack per voice (tools/voices/build_voice_lines.py)
	"voice_a1": {"folders": ["res://assets/voices/v_a1"], "probe": "res://assets/voices/v_a1/arm_s_gone.ogg"},
	"voice_a2": {"folders": ["res://assets/voices/v_a2"], "probe": "res://assets/voices/v_a2/arm_s_gone.ogg"},
	"voice_f1": {"folders": ["res://assets/voices/v_f1"], "probe": "res://assets/voices/v_f1/arm_s_gone.ogg"},
	"voice_f2": {"folders": ["res://assets/voices/v_f2"], "probe": "res://assets/voices/v_f2/ah_yeah_need_credits_dock_at_a_station_and_grab_a_job.ogg"},
	"voice_f3": {"folders": ["res://assets/voices/v_f3"], "probe": "res://assets/voices/v_f3/arm_s_gone.ogg"},
	"voice_f4": {"folders": ["res://assets/voices/v_f4"], "probe": "res://assets/voices/v_f4/arm_s_gone.ogg"},
	"voice_m1": {"folders": ["res://assets/voices/v_m1"], "probe": "res://assets/voices/v_m1/again_you_are_making_this_easy_to_trace.ogg"},
	"voice_m2": {"folders": ["res://assets/voices/v_m2"], "probe": "res://assets/voices/v_m2/arm_s_gone.ogg"},
	"voice_m3": {"folders": ["res://assets/voices/v_m3"], "probe": "res://assets/voices/v_m3/any_time_you_keep_them_off_me_i_keep_you_in_credits.ogg"},
	"voice_m4": {"folders": ["res://assets/voices/v_m4"], "probe": "res://assets/voices/v_m4/300_credits_that_buys_a_quiet_hour_not_forgiveness.ogg"},
	"voice_mask": {"folders": ["res://assets/voices/v_mask"], "probe": "res://assets/voices/v_mask/alliance_trooper_unity_patrol_you_are_clear_pilot.ogg"},
	"voice_r1": {"folders": ["res://assets/voices/v_r1"], "probe": "res://assets/voices/v_r1/arm_s_gone.ogg"},
	"cockpit": {"folders": ["res://assets/cockpit"], "probe": "res://assets/cockpit/cockpit_b.png"},
}

var state := {}   # name -> "ready" | "loading" | "failed"
var bytes := {}   # name -> downloaded size
var ms := {}      # name -> download + mount time
var _http := {}

func is_ready(name: String) -> bool:
	if state.get(name, "") == "ready": return true
	if ResourceLoader.exists(PACKS[name]["probe"]):
		state[name] = "ready"
		return true
	return false

## Start fetching a pack in the background (no-op if it is ready or already coming).
func request(name: String) -> void:
	if is_ready(name) or state.get(name, "") == "loading": return
	if not OS.has_feature("web"):
		state[name] = "failed"   # desktop builds carry everything; nothing to download
		return
	state[name] = "loading"
	var base: String = JavaScriptBridge.eval("location.href.split('?')[0].replace(/[^/]*$/, '')", true)
	var h := HTTPRequest.new()
	h.download_file = "user://pack_%s.pck" % name
	h.use_threads = false
	h.accept_gzip = false   # the browser already un-gzips; letting Godot try again fails
	h.timeout = 120.0
	add_child(h)
	_http[name] = h
	var t0 := Time.get_ticks_msec()
	h.request_completed.connect(func(result: int, code: int, _hd, _body):
		h.queue_free()
		_http.erase(name)
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			state[name] = "failed"
			printerr("[packs] %s failed (result %d, HTTP %d)" % [name, result, code])
			pack_ready.emit(name)
			return
		bytes[name] = FileAccess.get_file_as_bytes(h.download_file).size()
		var ok := ProjectSettings.load_resource_pack(h.download_file, true)
		state[name] = "ready" if ok and ResourceLoader.exists(PACKS[name]["probe"]) else "failed"
		ms[name] = Time.get_ticks_msec() - t0
		print("[packs] %s %s: %.2f MB in %d ms" % [name, state[name], bytes[name] / 1e6, ms[name]])
		pack_ready.emit(name))
	var err := h.request(base + "packs/%s.pck" % name)
	if err != OK:
		state[name] = "failed"
		pack_ready.emit(name)

## v1.8t: fetch these in order, Data.PACK_PARALLEL at a time (a pack asked for directly with request() still starts at once).
var _queue: Array = []
func queue(names: Array) -> void:
	for n in names:
		if not is_ready(n) and not (n in _queue): _queue.append(n)
	_pump()

func _pump() -> void:
	while not _queue.is_empty():
		var busy := 0
		for n in state:
			if state[n] == "loading": busy += 1
		if busy >= Data.PACK_PARALLEL: return
		var nx: String = _queue.pop_front()
		if is_ready(nx) or state.get(nx, "") == "loading": continue
		if not OS.has_feature("web"): continue
		request(nx)

func _ready() -> void:
	pack_ready.connect(func(_n): _pump())

## Wait (up to `timeout` s) for a pack, requesting it if needed. Returns true when it is mounted.
func wait(name: String, timeout := 60.0) -> bool:
	request(name)
	var t := 0.0
	while state.get(name, "") == "loading" and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
	return is_ready(name)

## How far a pack's download has got (0..1), for loading captions.
func progress(name: String) -> float:
	if is_ready(name): return 1.0
	var h: HTTPRequest = _http.get(name)
	if h == null or h.get_body_size() <= 0: return 0.0
	return clampf(float(h.get_downloaded_bytes()) / h.get_body_size(), 0.0, 1.0)
