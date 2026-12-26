class_name AiBrain
extends Node
## v13.379 (owner, Dec 1 2026: "I want to have the AI brain activated ... something that we could pull from Echo
## Vision ... characters where we can speak to them, somewhere quiet, the hangar or the bedroom"): the characters
## answer through Echo Vision's brain, the same Cloudflare relay Chronicle Clash's village chat uses
## (myechovision repo, worker/brain-proxy.js). The relay keeps the model key; nothing secret is in the game.
## Plugs into Brain.responder; if the relay can't be reached, refuses this site, or is slow, the rule engine
## answers instead, so a character never goes silent.

var http: HTTPRequest
var busy := false
var last_error := ""     # (tests and the log)
var answered := 0        # replies that came from the model

func _ready() -> void:
	http = HTTPRequest.new()
	http.timeout = Data.AI_BRAIN_TIMEOUT
	add_child(http)
	var testing := "--autotest" in OS.get_cmdline_user_args() and OS.get_environment("HL_AIBRAIN") == ""   # (the old checks expect the rule engine)
	if Data.AI_BRAIN_ON and not testing: Brain.responder = respond

func _exit_tree() -> void:
	if Brain.responder.is_valid() and Brain.responder.get_object() == self: Brain.responder = Callable()

## Brain.responder: (id, text, ctx, done). Always calls done once.
func respond(id: String, text: String, ctx: Dictionary, done: Callable) -> void:
	if busy:   # one question at a time; a second one is answered by the rule engine
		done.call(Brain.reply(id, text, ctx))
		return
	busy = true
	var body := JSON.stringify({"model": Data.AI_BRAIN_MODEL, "messages": messages(id, text, ctx), "temperature": 0.8,
		"max_tokens": Data.AI_BRAIN_MAX_TOKENS, "reasoning_effort": "low"})
	var fallback := func(why: String) -> void:
		last_error = why
		busy = false
		done.call(Brain.reply(id, text, ctx))
	if http.request_completed.is_connected(_on_done): http.request_completed.disconnect(_on_done)
	http.request_completed.connect(_on_done.bind(id, text, ctx, done, fallback), CONNECT_ONE_SHOT)
	var err := http.request(Data.AI_BRAIN_URL.trim_suffix("/") + "/chat/completions", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		if http.request_completed.is_connected(_on_done): http.request_completed.disconnect(_on_done)
		fallback.call("request %d" % err)

func _on_done(result: int, code: int, _h: PackedStringArray, data: PackedByteArray, id: String, text: String, _ctx: Dictionary, done: Callable, fallback: Callable) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		fallback.call("result %d, http %d" % [result, code])
		return
	var j = JSON.parse_string(data.get_string_from_utf8())
	var line := ""
	if j is Dictionary and j.has("choices") and not (j["choices"] as Array).is_empty():
		line = str(j["choices"][0].get("message", {}).get("content", ""))
	line = clean(line)
	if line == "":
		fallback.call("empty reply")
		return
	busy = false
	answered += 1
	Brain.remember_said(id, text, line)
	done.call(line)

## The model's reply as one or two short lines with a mood tag in front ([normal] when it gave none).
static func clean(s: String) -> String:
	var re := RegEx.new()
	re.compile("(?s)<think>.*?(</think>|$)")
	s = re.sub(s, "", true).strip_edges()
	s = s.replace("\n", " ").replace("  ", " ")
	if s.length() > 320: s = s.substr(0, 320).rsplit(" ", true, 1)[0] + "..."
	if s == "": return ""
	if not s.begins_with("["): s = "[normal]" + s
	return s

## What the model is told: who it is (the persona), what it remembers of the pilot, where they are, the rules.
static func messages(id: String, text: String, ctx: Dictionary) -> Array:
	var p := Brain.payload(id, text, ctx)
	var sys := "You are %s, %s, in the space game Homelancer. %s\nYou are talking with the pilot (the player). How you feel about them: %s. What you remember: %s. Where things stand: %s.\n%s Never mention being an AI or a game. Keep it under 40 words." % [
		p["name"], p["role"], p["persona"], p["feeling"], JSON.stringify(p["memory"]), JSON.stringify(p["context"]), p["rules"]]
	if id == "assistant": sys += "\n" + Data.GAME_GUIDE   # v13.580 (owner: "she knows about the game ... I can ask, she can answer")
	var msgs: Array = [{"role": "system", "content": sys}]
	for h in Brain.history(id): msgs.append(h)
	msgs.append({"role": "user", "content": text})
	return msgs
