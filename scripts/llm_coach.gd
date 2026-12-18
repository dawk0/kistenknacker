class_name LLMCoach
extends Node
## Optionaler KI-Coach über einen OpenAI-kompatiblen Endpunkt (z. B. lokales Ollama).
## Ohne konfigurierten Endpunkt bleibt das Spiel voll offline spielbar (Fallback-Texte).

var _http: HTTPRequest
var _pending: Callable = Callable()

const FALLBACK_TAUNT_KEYS := ["coach_taunt_0", "coach_taunt_1", "coach_taunt_2", "coach_taunt_3"]

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 6.0
	add_child(_http)

func ask(messages: Array, on_done: Callable) -> void:
	var cfg: Dictionary = GameState.settings
	var url := str(cfg.get("llm_url", ""))
	if not bool(cfg.get("llm", false)) or url == "":
		on_done.call("")
		return
	var headers := PackedStringArray(["Content-Type: application/json"])
	var key := str(cfg.get("llm_key", ""))
	if key != "":
		headers.append("Authorization: Bearer " + key)
	var body := JSON.stringify({
		"model": str(cfg.get("llm_model", "llama3.2:3b")),
		"messages": messages,
		"max_tokens": 80,
		"temperature": 0.8,
		"stream": false,
	})
	if _http.request_completed.is_connected(_on_request_completed):
		_http.request_completed.disconnect(_on_request_completed)
	_pending = on_done
	_http.request_completed.connect(_on_request_completed)
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_pending = Callable()
		on_done.call("")

func _on_request_completed(result: int, _code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var cb := _pending
	_pending = Callable()
	var text := ""
	if result == HTTPRequest.RESULT_SUCCESS:
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY:
			var choices = parsed.get("choices", [])
			if choices is Array and choices.size() > 0:
				var msg = choices[0].get("message", {})
				if typeof(msg) == TYPE_DICTIONARY:
					text = str(msg.get("content", "")).strip_edges()
	text = text.replace("\n", " ").strip_edges()
	if text.length() > 180:
		text = text.substr(0, 177) + "…"
	if cb.is_valid():
		cb.call(text)

func taunt(level_data: Dictionary, cb: Callable) -> void:
	var ctx := "Kiste %d (Typ %s, %d HP, Tier %d)" % [
		int(level_data.get("level", 1)), str(level_data.get("type", "normal")),
		int(level_data.get("hp", 3)), int(level_data.get("tier", 0)) + 1,
	]
	var lang_name := "English" if Loc.lang == "en" else "German"
	var msgs := [
		{"role": "system", "content": "You are a cheeky but lovable crate spirit in a clicker game called Kistenknacker. Reply in ONE short %s sentence (max 90 chars), no quotes, no emoji." % lang_name},
		{"role": "user", "content": "Give a provocative taunt for the next crate. Context: %s. Player has opened %d crates so far." % [ctx, maxi(0, GameState.max_unlocked - 1)]},
	]
	_ask_with_fallback(msgs, Loc.t(FALLBACK_TAUNT_KEYS[randi() % FALLBACK_TAUNT_KEYS.size()]), cb)

func hint(level_data: Dictionary, cb: Callable) -> void:
	var lvl := int(level_data.get("level", 1))
	var ctype := str(level_data.get("type", "normal"))
	var lang_name := "English" if Loc.lang == "en" else "German"
	var msgs := [
		{"role": "system", "content": "You are the AI coach in a juicy clicker game. Reply in ONE short %s sentence (max 110 chars) with a fun actionable tip about tapping the crate, grabbing golden glints for 3× crits, buying upgrades, or using the auto-hammer. No quotes, no emoji." % lang_name},
		{"role": "user", "content": "Crate %d, type %s, %d HP, tier %d. Give a tip." % [lvl, ctype, int(level_data.get("hp", 3)), int(level_data.get("tier", 0)) + 1]},
	]
	_ask_with_fallback(msgs, Loc.t("coach_hint_crack"), cb)

func _ask_with_fallback(msgs: Array, fallback: String, cb: Callable) -> void:
	ask(msgs, func(text: String) -> void:
		cb.call(text if text != "" else fallback))
