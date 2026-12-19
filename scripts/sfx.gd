extends Node
## Sound effects and radio voices (autoload "Sfx"). The ElevenLabs MP3s in assets/audio/hl/ (v13.521-522); the older ones are synthesized by tools/sfx/make_sfx.py.
## Radio calls: an open chirp, then 'mumble' syllables pitched per character while the line is on screen
## (Star Fox style). Voice mode "read" = VOICE ON (the default since v1.4t): the line is spoken. A recorded or generated
## clip for that character and line is used when there is one (assets/voices/<voice_id>/<line key>.ogg); otherwise the
## device's text-to-speech reads it; a device with neither falls back to the mumble. Voice mode "bleep" = VOICE OFF:
## the mumble blips. The choice is kept in the settings file (section "audio"; nothing renamed).

const BANK := ["comm_open", "comm_close", "laser", "laser_enemy", "missile", "explosion", "shield_hit", "hull_hit", "tractor", "pickup", "mine_wake", "button", "atmo", "whoosh", "warp_spool", "warp_go", "transform", "fx_static", "fx_robot", "fx_alien", "fx_hum", "blaster_blue", "blaster_green", "blaster_yellow", "blaster_red", "blaster_purple", "rifle_heavy", "nuke_launch", "nuke_blast", "super_wave", "border_glitch", "border_refix", "saber_on", "saber_off", "saber_swing", "saber_hit", "saber_spin", "shield_block", "alarm", "ui_ok"]
const SYLLABLES := 8
## v13.521: the game's sound names -> the ElevenLabs MP3s made from the "Homelancer – Sound Effects List" (assets/audio/hl/).
## Names not listed here keep their synthesized WAV.
const HL_SFX := {
	"comm_open": "comm_open", "laser": "weapon_laser", "laser_enemy": "weapon_plasma", "missile": "missile_launch",
	"explosion": "explosion_small", "shield_hit": "shield_hit", "hull_hit": "hull_hit", "tractor": "tractor_beam",
	"pickup": "ui_pickup", "mine_wake": "mine_trigger", "button": "ui_click", "whoosh": "boost_whoosh",
	"warp_spool": "warp_spool", "warp_go": "warp_jump", "transform": "mech_transform",
	"blaster_blue": "blaster_blue", "blaster_green": "blaster_green", "blaster_yellow": "blaster_yellow",
	"blaster_red": "blaster_red", "blaster_purple": "blaster_purple", "rifle_heavy": "heavy_rifle",
	"nuke_launch": "nuke_launch", "nuke_blast": "nuke_blast", "saber_on": "saber_on", "saber_swing": "saber_swing",
	"saber_hit": "saber_hit", "saber_spin": "saber_spin", "shield_block": "shield_block", "alarm": "comm_alarm",
	"ui_ok": "ui_confirm",
}
## v13.522 (owner: "hook up the other 47"): the rest of assets/audio/hl/, played by their own names. The one-shots go
## through play(); the looping ones (weather, rooms, engines, alarms) through bed(), which loops and cross-fades them.
const HL_MORE := ["battleship_destroyed", "weapon_kinetic", "ability_flash", "heavy_cannon", "railgun", "super_missile",
	"missile_lock_beep", "mine_drop", "saber_idle", "explosion_big", "engine_hum", "engine_kill", "mech_footsteps",
	"mech_jets", "star_jump", "cloak_on", "cloak_off", "cutter", "ui_error", "comm_static", "wind_breeze", "wind_gusts",
	"wind_sandstorm", "rain_light", "rain_heavy_metal", "thunder_lightning", "snow_blizzard", "ice_cracking",
	"volcanic_lava", "volcanic_rumble", "city_traffic", "city_crowd", "city_sirens", "space_ambience", "star_heat_roar",
	"nebula_crackle", "alarm_red_alert", "alarm_intruder", "alarm_hull_breach", "alarm_self_destruct",
	"ship_engine_drone", "engine_room_roar", "generator_room", "door_sliding", "door_blast", "lift_moving",
	"corridor_vents"]
## v13.534 (owner, Dec 19: the second ElevenLabs batch, made in chat): assets/audio/hl2/<name>_<take>.mp3. Every take
## is kept and play() picks one at random each time (so repeated hits don't sound copied); long loops keep one take.
## Some replace older sounds (HL2_FOR: game name -> new name); the rest play by their own names.
const HL2 := ["saber_swing", "saber_swing_backhand", "saber_swing_finisher", "saber_hit_armor", "saber_clash",
	"rifle_semi", "machine_gun_loop", "dock_clamp", "takeoff", "lockdown_siren", "power_charge", "beam_blast",
	"teleport_dash", "sonic_wave", "instant_teleport", "afterimage_dash", "transform", "thruster_roar", "afterburner",
	"warp_jump", "warp_tunnel", "punch_hit", "punch_barrage", "mech_fist_hit", "kick_block", "asteroid_shatter",
	"asteroid_big_blast", "asteroid_collide", "hull_debris", "asteroid_shockwave", "ocean_waves", "sandstorm",
	"open_wind", "machine_speech", "data_transmission", "machine_swarm", "ai_language_echo", "machine_god_voice",
	"ai_angry_yell", "alien_crawl", "alien_hiss", "alien_roar", "alien_breath", "alien_tail_whip", "alien_leap",
	"alien_fight", "table_slam", "thrown_crash", "ceiling_thuds", "lights_dying", "derelict_ambience", "water_stalker",
	"water_submerge"]
const HL2_FOR := {"transform": "transform", "saber_hit": "saber_hit_armor"}
const HL2_PREFIX := "hl2_"   # the new sounds' names in the bank: hl2_<name> (so the older hl/ ones with the same name stay)
var variants := {}           # bank name -> [streams] (one picked at random per play)

## The bed channels: "world" (weather / place), "room" (a second layer: engines, traffic, vents), "alarm", "blade".
const BEDS := ["world", "room", "alarm", "blade"]
const BED_FADE := 1.5          # seconds to cross-fade one bed into the next
const BED_SILENT := -60.0

var streams := {}
var syl: Array = []
var pool: Array = []          # one-shot players
var voice_player: AudioStreamPlayer
var voice_mode: String = Data.VOICE_DEFAULT     # "read" (voice ON, the default) | "bleep" (voice OFF: radio blips)
var path: String = Data.SETTINGS_PATH   # where the choice is kept (the route test points this at its own file)
var last_voice := ""          # how the last line was voiced: "clip" | "tts" | "blip" (for the HUD and the tests)
var _talk_left := 0.0
var _talk_gap := 0.0
var _talk_pitch := 1.0
var _rng := RandomNumberGenerator.new()
var talking := 0.0            # 0..1 envelope of the current syllable, for the HUD to animate the face

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in BANK:
		# v13.521 (owner: real ElevenLabs sound effects): an MP3 from assets/audio/hl/ replaces the synthesized WAV when one is mapped
		var mp3 := "res://assets/audio/hl/%s.mp3" % String(HL_SFX.get(n, ""))
		if HL_SFX.has(n) and ResourceLoader.exists(mp3): streams[n] = load(mp3)
		else: streams[n] = load("res://assets/audio/%s.wav" % n) if ResourceLoader.exists("res://assets/audio/%s.wav" % n) else null
	for n in HL_MORE:   # v13.522
		var mp := "res://assets/audio/hl/%s.mp3" % n
		streams[n] = load(mp) if ResourceLoader.exists(mp) else null
	for n in HL2:   # v13.534
		var takes: Array = []
		for t in range(1, 6):
			var f := "res://assets/audio/hl2/%s_%d.mp3" % [n, t]
			if ResourceLoader.exists(f): takes.append(load(f))
		if takes.is_empty(): continue
		streams[HL2_PREFIX + n] = takes[0]
		variants[HL2_PREFIX + n] = takes
	for k in HL2_FOR:
		if variants.has(HL2_PREFIX + str(HL2_FOR[k])):
			streams[k] = streams[HL2_PREFIX + str(HL2_FOR[k])]
			variants[k] = variants[HL2_PREFIX + str(HL2_FOR[k])]
	for ch in BEDS: _beds[ch] = {"name": "", "db": BED_SILENT, "p": null, "old": []}
	for i in SYLLABLES: syl.append(load("res://assets/audio/syl_%d.wav" % i))
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	voice_player = AudioStreamPlayer.new()
	voice_player.volume_db = Data.CALL_VOICE_DB   # v5.9 (owner): call voices at 100%
	add_child(voice_player)
	bed_player = AudioStreamPlayer.new()   # v1.5j: the quiet bed behind a line (a machine's hum)
	bed_player.volume_db = -20.0
	add_child(bed_player)
	load_prefs()

func load_prefs() -> void:
	voice_mode = Data.VOICE_DEFAULT
	voice_picks = {}
	var cf := ConfigFile.new()
	if cf.load(path) != OK: return
	# v1.9a (owner): one voice only: the character's cloned voice where it is recorded, else the device's own voice.
	# The "bleep" radio-blip mode is gone (an old saved choice of it is ignored).
	var vp = cf.get_value("voice_pick", "picks", {})   # v1.5j: the device voice picked per character (new section)
	if vp is Dictionary: voice_picks = vp

func _save_picks() -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("voice_pick", "picks", voice_picks)
	cf.save(path)

func save_prefs() -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("audio", "voice_mode", voice_mode)
	cf.save(path)

func voice_on() -> bool: return voice_mode == "read"

## The file a character's spoken line would be: assets/voices/<voice_id>/<the line, lower case, words joined by _>.ogg
## (v1.8z: <voice_id> is first looked up in Data.VOICE_POOL, the shared cloned-voice folders v_m1, v_f2 ... )
static func clip_path(voice_id: String, text: String) -> String:
	var key := ""
	for ch in text.to_lower():
		key += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while key.find("__") >= 0: key = key.replace("__", "_")
	var folder := str(Data.VOICE_POOL.get(voice_id, voice_id))   # v1.8z: the cloned voice this speaker borrows
	return "%s%s/%s.ogg" % [Data.VOICE_DIR, folder, key.strip_edges().trim_prefix("_").trim_suffix("_").left(Data.VOICE_KEY_LEN)]

func play(n: String, vol_db := 0.0, pitch := 1.0, from := 0.0) -> void:
	if not streams.has(n) or streams[n] == null: return
	for p in pool:
		if not p.playing:
			var vs: Array = variants.get(n, [])
			p.stream = vs[_rng.randi() % vs.size()] if vs.size() > 1 else streams[n]
			p.volume_db = vol_db
			p.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
			p.play(from)
			return

## play one particular take (for sounds timed to a moment, e.g. the warp's whoom landing on the jump)
func play_take(n: String, take: int, vol_db := 0.0, pitch := 1.0, from := 0.0) -> void:
	var vs: Array = variants.get(n, [])
	if vs.is_empty(): return play(n, vol_db, pitch, from)
	for p in pool:
		if not p.playing:
			p.stream = vs[clampi(take, 0, vs.size() - 1)]
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play(from)
			return

var _tts_yes := false
var _tts_next := 0
## Can this device read a line aloud? Asked again now and then (a browser's voices arrive late), remembered once true.
func tts_available() -> bool:
	if _tts_yes: return true
	var now := Time.get_ticks_msec()
	if now < _tts_next: return false
	_tts_next = now + 4000
	_tts_yes = DisplayServer.tts_get_voices().size() > 0
	return _tts_yes

func toggle_voice() -> String:   # v1.9a: one voice option now: VOICE just says which and replays the line
	voice_mode = "read"
	return "Voices: the character's cloned voice where recorded, otherwise the device voice." if tts_available() else "Voices: cloned voices play; this device has no reading voice yet, so other lines show as text."

# ---------------------------------------------------------------- v1.5j voice providers (see scripts/voice.gd)
var bed_player: AudioStreamPlayer
var voice_picks := {}         # character_id -> device voice id (remembered in the settings file)
var last_profile := {}        # the profile the last line was spoken with (tests, HUD)
var last_provider := ""       # "PRELOADED_AUDIO" | "LIVE_API" | "PHONE_TTS" | "BLIPS"
var _tail := ""               # the effect sound to play when the line ends
var _last_key := ""
var _last_key_t := -100.0
var voices_override: Array = []   # tests: pretend the device has these voices

func device_voices() -> Array:
	if not voices_override.is_empty(): return voices_override
	return DisplayServer.tts_get_voices() if tts_available() else []

## THE way the game speaks a line for a character. dialogue_id names a recorded line when there is one (otherwise
## the line's text does); the providers are tried in order (Voice.PROVIDERS). legacy_* serve characters not yet on a
## voice profile (they keep their old pitch / sex values).
var keep_until := 0.0   # v1.7n: an important line (a mission brief) is not cut off: other lines stay silent until then
func voice_busy() -> bool:
	return _talk_left > 0.0 or (voice_player != null and voice_player.playing) or DisplayServer.tts_is_speaking()

func play_character_voice(character_id: String, dialogue_id: String, text: String, legacy_pitch := 1.0, legacy_female := false) -> void:
	var key := "%s|%s" % [character_id, text]
	var now := Time.get_ticks_msec() / 1000.0
	if key == _last_key and now - _last_key_t < Data.VOICE_SAME_LINE_GUARD: return   # the same line asked twice at once: once
	_last_key = key
	_last_key_t = now
	if not Voice.profiled(character_id):
		_speak_legacy(text, legacy_pitch, legacy_female, character_id)
		return
	stop_voice()
	var prof := Voice.profile(character_id, legacy_female)
	last_profile = prof
	var fx: Array = Data.VOICE_EFFECT_SOUNDS.get(str(prof["effect"]), ["", "", ""])
	play("comm_open", -4.0)
	play("comm_static", -22.0)   # v13.522: a little hiss under the call
	if fx[0] != "": play(fx[0], -8.0)
	_tail = fx[2]
	_talk_pitch = float(prof["pitch"])
	_clip = false
	last_voice = "blip"
	last_provider = "BLIPS"
	if voice_mode == "read":
		# 1. PRELOADED_AUDIO
		var cp := clip_path(character_id, dialogue_id if dialogue_id != "" else text)
		if ResourceLoader.exists(cp):
			voice_player.stream = load(cp)
			voice_player.pitch_scale = 1.0
			voice_player.play()
			_clip = true
			last_voice = "clip"
			last_provider = "PRELOADED_AUDIO"
			_talk_left = maxf(1.0, (voice_player.stream as AudioStream).get_length())
			_talk_gap = 0.09
			return
		# 2. LIVE_API: off until a secure server exists (Data.VOICE_LIVE_API)
		# 3. PHONE_TTS
		var voices := device_voices()
		if not voices.is_empty():
			var pick := Voice.pick_voice(prof, voices, str(voice_picks.get(character_id, "")))
			prof["preferred_voice"] = pick["voice"]
			prof["fallback_voice"] = pick["fallback"]
			var pitch: float = float(prof["pitch"])
			if not pick["matched"]: pitch *= Data.VOICE_SEX_PITCH_NUDGE if prof["voice_type"] == "female" else 1.0 / Data.VOICE_SEX_PITCH_NUDGE
			pitch = clampf(pitch, Data.VOICE_PITCH_RANGE[0], Data.VOICE_PITCH_RANGE[1])
			prof["spoken_pitch"] = pitch
			if voice_picks.get(character_id, "") != pick["voice"]:
				voice_picks[character_id] = pick["voice"]
				_save_picks()
			if voices_override.is_empty(): DisplayServer.tts_speak(text, pick["voice"], int(prof["volume"]), pitch, float(prof["speaking_rate"]))
			last_voice = "tts"
			last_provider = "PHONE_TTS"
			_talk_left = clampf(text.length() / (15.0 * float(prof["speaking_rate"])), 1.0, 7.0)
			_talk_gap = 0.25
			if fx[1] != "" and streams.get(fx[1]) != null:
				bed_player.stream = streams[fx[1]]
				bed_player.play()
			last_profile = prof
			return
	_talk_left = clampf(text.length() / 22.0, 0.8, 3.2)
	_talk_gap = 0.22

## Start a radio line. pitch ~1.3 lighter voices, ~0.7 deep voices. voice_id = whose recorded voice to look for.
## (v1.5j: everything goes through play_character_voice; this keeps the old call working.)
## v1.9o (owner: "it should read it for you in the phone voice"): the mission board always reads aloud, even with
## character voices set to blips; nothing earlier holds it back.
func read_aloud(text: String, voice_id := "", pitch := 1.0, female := false) -> void:
	var was := voice_mode
	voice_mode = "read"
	keep_until = 0.0
	_last_key = ""
	stop_voice()
	play_character_voice(voice_id, "", text, pitch, female)
	voice_mode = was
	last_read_aloud = text
var last_read_aloud := ""

func speak(text: String, pitch := 1.0, female := false, voice_id := "") -> void:
	play_character_voice(voice_id, "", text, pitch, female)

func _speak_legacy(text: String, pitch := 1.0, female := false, voice_id := "") -> void:
	last_provider = ""
	last_profile = {}
	stop_voice()
	play("comm_open", -4.0)
	play("comm_static", -22.0)   # v13.522: a little hiss under the call
	_talk_pitch = pitch
	_clip = false
	last_voice = "blip"
	if voice_mode == "read":
		var cp := clip_path(voice_id, text) if voice_id != "" else ""
		if cp != "" and ResourceLoader.exists(cp):   # this character's own recorded / generated voice
			voice_player.stream = load(cp)
			voice_player.pitch_scale = 1.0
			voice_player.play()
			_clip = true
			last_voice = "clip"
			_talk_left = maxf(1.0, (voice_player.stream as AudioStream).get_length())
			_talk_gap = 0.09
			return
		if tts_available():
			var voices := DisplayServer.tts_get_voices_for_language(TranslationServer.get_locale().substr(0, 2))
			if voices.is_empty(): voices = DisplayServer.tts_get_voices_for_language("en")
			if voices.is_empty(): voices = PackedStringArray([DisplayServer.tts_get_voices()[0]["id"]])
			var pick: String = voices[(1 if female and voices.size() > 1 else 0)]
			DisplayServer.tts_speak(text, pick, 80, clampf(pitch, 0.5, 1.8), 1.05)
			last_voice = "tts"
			_talk_left = clampf(text.length() / 15.0, 1.0, 6.0)
			_talk_gap = 0.25
			return
	_talk_left = clampf(text.length() / 22.0, 0.8, 3.2)   # mumble a bit shorter than the text
	_talk_gap = 0.22                                       # let the chirp finish first

var _clip := false

func stop_voice() -> void:
	_talk_left = 0.0
	talking = 0.0
	_tail = ""
	voice_player.stop()
	if bed_player: bed_player.stop()
	if DisplayServer.tts_is_speaking(): DisplayServer.tts_stop()

## v13.522: a looping sound on a channel ("world", "room", "alarm", "blade"). The same name again only moves its level;
## a new name cross-fades over BED_FADE; "" fades the channel out. Cheap to call every frame.
var _beds := {}
var bed_log: Array = []   # (tests: every bed that started, in order)
func bed(ch: String, n: String, db := -18.0, pitch := 1.0) -> void:
	var b: Dictionary = _beds.get(ch, {})
	if b.is_empty(): return
	if n != "" and (not streams.has(n) or streams[n] == null): n = ""
	b["pitch"] = pitch   # v13.523: a bed can rise in pitch (the thrusters' hum climbing as the warp builds)
	if n == str(b["name"]):
		b["db"] = db
		return
	if b["p"] != null: (b["old"] as Array).append(b["p"])
	b["p"] = null
	b["name"] = n
	b["db"] = db
	if n == "": return
	var s: AudioStream = (streams[n] as AudioStream).duplicate()
	if s is AudioStreamMP3: (s as AudioStreamMP3).loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = BED_SILENT
	add_child(p)
	p.play()
	b["p"] = p
	bed_log.append(n)

## All the beds off (title screen, a cut to black).
func beds_off() -> void:
	for ch in BEDS: bed(ch, "")

func bed_name(ch: String) -> String: return str((_beds.get(ch, {}) as Dictionary).get("name", ""))

func _fade_beds(dt: float) -> void:
	var step := (absf(BED_SILENT) / BED_FADE) * dt
	for ch in _beds:
		var b: Dictionary = _beds[ch]
		if b["p"] != null and is_instance_valid(b["p"]):
			var p: AudioStreamPlayer = b["p"]
			p.volume_db = move_toward(p.volume_db, float(b["db"]), step)
			p.pitch_scale = move_toward(p.pitch_scale, float(b.get("pitch", 1.0)), dt * 0.6)
		var keep: Array = []
		for o in b["old"]:
			if not is_instance_valid(o): continue
			(o as AudioStreamPlayer).volume_db -= step
			if (o as AudioStreamPlayer).volume_db <= BED_SILENT: (o as AudioStreamPlayer).queue_free()
			else: keep.append(o)
		b["old"] = keep

func hang_up() -> void:
	if _talk_left > 0.0 or DisplayServer.tts_is_speaking():
		stop_voice()
	play("comm_close", -6.0)

func _process(dt: float) -> void:
	_fade_beds(dt)
	talking = maxf(0.0, talking - dt * 7.0)
	if _talk_left <= 0.0: return
	_talk_left -= dt
	if _talk_left <= 0.0:   # v1.5j: the line is over: stop the bed, play the effect's closing sound
		if bed_player: bed_player.stop()
		if _tail != "": play(_tail, -9.0)
		_tail = ""
		return
	if not voice_player.playing: _talk_gap -= dt
	if last_voice != "blip":   # a spoken line (clip or text-to-speech): the face just moves while it lasts
		if _clip and not voice_player.playing: _talk_left = 0.0
		elif _talk_gap <= 0.0 or _clip:
			talking = 0.6 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.02))
			_talk_gap = 0.09
		return
	# v1.9a (owner): no "papa papa" radio mumble any more: with no voice to read the line, the face moves and the
	# text is on screen, silently
	if _talk_gap <= 0.0:
		talking = 0.5 + 0.3 * absf(sin(Time.get_ticks_msec() * 0.02))
		_talk_gap = 0.12
