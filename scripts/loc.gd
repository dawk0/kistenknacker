class_name Loc
extends RefCounted
## Zentrales UI-Wörterbuch: Standard ist Englisch, Deutsch in den Einstellungen umschaltbar.
## Jeder Eintrag: [english, deutsch].

const LANGS := ["en", "de"]

const T := {
	"tagline": ["One crate after another. Tap. Crack. Repeat.", "Eine Kiste nach der anderen. Tippen. Cracken. Weiter."],
	"play": ["PLAY", "SPIELEN"],
	"play_continue": ["CONTINUE · CRATE %d", "WEITER · KISTE %d"],
	"settings": ["SETTINGS", "EINSTELLUNGEN"],
	"madness_tier": ["MADNESS TIER %d", "MADNESS-TIER %d"],
	"splitters": ["Splitters: %d", "Splitter: %d"],
	"splitters_short": ["%d Splitters", "%d Splitter"],
	"offline_toast": ["Auto-Cracker: +%d splitters (offline)", "Knack-Automat: +%d Splitter (offline)"],
	"menu": ["MENU", "MENÜ"],
	"menu_back": ["< Menu", "< Menü"],
	"crate": ["CRATE %d", "KISTE %d"],
	"crate_combo": ["CRATE %d · COMBO %d", "KISTE %d · COMBO %d"],
	"shop": ["SHOP", "SHOP"],
	"shop_btn": ["SHOP · %d", "SHOP · %d"],
	"close": ["CLOSE", "ZU"],
	"sonar": ["Sonar (%d)", "Sonar (%d)"],
	"frost": ["Frost (%d)", "Frost (%d)"],
	"ai_tip": ["AI Tip", "KI-Tipp"],
	"sonar_hint": ["Sonar: best spot marked — tap it!", "Sonar: beste Stelle markiert — tippe drauf!"],
	"frost_hint": ["Frost spray: +20 seconds!", "Frost-Spray: +20 Sekunden!"],
	"tip_loading": ["Fetching AI tip…", "KI-Tipp wird geholt…"],
	"tip_fmt": ["AI tip: %s", "KI-Tipp: %s"],
	"taunt_crack": ["Tap the crate — hotter/colder tells you where the crack hides. Find it, then keep hitting!", "Tippe die Kiste an — heiß/kalt verrät, wo der Riss steckt. Finde ihn und schlag weiter drauf!"],
	"crate_cracked": ["CRATE CRACKED!", "KISTE GEKNACKT!"],
	"all_exploded": ["EVERYTHING EXPLODES!", "ALLES EXPLODIERT!"],
	"splitters_gain": ["+%d Splitters", "+%d Splitter"],
	"time_up": ["TIME'S UP!", "ZEIT ABGELAUFEN!"],
	"time_up_text": ["The crate stays shut. Boom, again!", "Die Kiste bleibt zu. Zack, nochmal!"],
	"again": ["AGAIN", "NOCHMAL"],
	"hint_0": ["CRACK!", "RISS!"],
	"hint_1": ["HOT", "HEISS"],
	"hint_2": ["WARM", "WARM"],
	"hint_3": ["COOL", "KÜHL"],
	"hint_4": ["ICE COLD", "EISKALT"],
	"sonar_marker": ["SONAR", "SONAR"],
	"crack_hit_fmt": ["CRACK! %d/%d", "RISS! %d/%d"],
	"auto_click_fmt": ["AUTO HIT! %d/%d", "AUTO-TREFFER! %d/%d"],
	"auto_click": ["AUTO CRACK!", "AUTO-RISS!"],
	"autoclicker_title": ["AUTO CLICKER", "AUTO-CLICKER"],
	"autoclicker_desc": ["Hits the crack spot automatically for you. Buy once, then upgrade for speed.", "Trifft die Riss-Stelle automatisch für dich. Einmal kaufen, dann für Tempo ausbauen."],
	"autoclicker_desc_fmt": ["Hits the crack spot automatically every %.2f s (Lv %d).", "Trifft die Riss-Stelle automatisch alle %.2f s (Lv %d)."],
	"autoclicker_lv_fmt": ["Level %d · next: %.2f s", "Level %d · nächstes: %.2f s"],
	"autoclicker_locked_fmt": ["Unlocks at crate %d", "Ab Kiste %d verfügbar"],
	"bought_fmt": ["Bought: %s!", "Gekauft: %s!"],
	"cash_fmt": ["Till: %d splitters", "Kasse: %d Splitter"],
	"collect": ["COLLECT", "EINSAMMELN"],
	"auto_title": ["AUTO-CRACKER", "KNACK-AUTOMAT"],
	"auto_stats_fmt": ["%.1f crates/min · Value %.0f splitters · Offline cap %.0f h", "%.1f Kisten/Min · Wert %.0f Splitter · Offline-Kappe %.0f h"],
	"upgrade_automat": ["More crates", "Mehr Kisten"],
	"upgrade_automat_desc": ["+0.5 crates per minute", "+0,5 Kisten pro Minute"],
	"upgrade_value": ["Finer shavings", "Feinere Späne"],
	"upgrade_value_desc": ["+25% value per crate", "+25 % Wert pro Kiste"],
	"upgrade_offline": ["Night shift", "Nachtschicht"],
	"upgrade_offline_desc": ["+1 h offline cap", "+1 h Offline-Kappe"],
	"tools_title": ["TOOLS", "WERKZEUG"],
	"lv_fmt": ["%s (Lv %d)", "%s (Lv %d)"],
	"own_fmt": ["%s (Owned: %d)", "%s (Besitz: %d)"],
	"buy_fmt": ["Buy: %d", "Kauf: %d"],
	"item_sonar": ["Sonar", "Sonar"],
	"item_frost": ["Frost Spray", "Frost-Spray"],
	"item_info_sonar": ["Sonar — marks the best spot to tap (AI-computed).", "Sonar — markiert die beste Tipp-Stelle (KI-berechnet)."],
	"item_info_frost": ["Frost Spray — gives you 20 extra seconds.", "Frost-Spray — schenkt dir 20 Sekunden extra."],
	"audio": ["AUDIO", "AUDIO"],
	"music": ["Music", "Musik"],
	"sfx": ["Sound effects", "Soundeffekte"],
	"language": ["LANGUAGE", "SPRACHE"],
	"lang_en": ["English", "English"],
	"lang_de": ["Deutsch", "Deutsch"],
	"ai_panel": ["AI COACH (OPTIONAL)", "KI-COACH (OPTIONAL)"],
	"ai_info": ["Uses an OpenAI-compatible endpoint, e.g. local Ollama (http://127.0.0.1:11434/v1/chat/completions). Everything stays playable offline without an LLM: level generator, sonar solver and tips are built in.", "Nutzt einen OpenAI-kompatiblen Endpunkt, z. B. lokales Ollama (http://127.0.0.1:11434/v1/chat/completions). Ohne LLM bleibt alles offline spielbar: Levelgenerator, Sonar-Solver und Tipps sind eingebaut."],
	"ai_toggle": ["AI coach enabled", "KI-Coach aktiv"],
	"endpoint_url": ["Endpoint URL", "Endpunkt-URL"],
	"model": ["Model", "Modell"],
	"api_key": ["API key (optional)", "API-Key (optional)"],
	"api_key_ph": ["leave empty for local Ollama", "leer lassen für lokales Ollama"],
	"test_conn": ["TEST CONNECTION", "VERBINDUNG TESTEN"],
	"testing": ["Testing…", "Teste…"],
	"test_ok_fmt": ["Reply: %s", "Antwort: %s"],
	"test_fail": ["No reply. Is the endpoint running? (Ollama: ollama serve)", "Keine Antwort. Läuft der Endpunkt? (Ollama: ollama serve)"],
	"progress": ["PROGRESS", "FORTSCHRITT"],
	"reset": ["Reset progress", "Fortschritt zurücksetzen"],
	"reset_confirm": ["Really? Press again!", "Wirklich? Nochmal drücken!"],
	"reset_done": ["Progress reset", "Fortschritt zurückgesetzt"],
	# LLM-Coach-Fallbacks
	"coach_taunt_0": ["I've got time. You don't.", "Ich habe Zeit. Du nicht."],
	"coach_taunt_1": ["This crate has seen better players.", "Diese Kiste hat schon bessere Spieler gesehen."],
	"coach_taunt_2": ["Crack me if you can!", "Knack mich, wenn du kannst!"],
	"coach_taunt_3": ["Wood, nails, secrets. Good luck.", "Holz, Nägel, Geheimnis. Viel Glück."],
	"coach_hint_crack": ["Tap around — the hint gets hotter the closer you are to the crack. Once you find it, keep hitting the same spot!", "Tippe herum — der Hinweis wird heißer, je näher du dem Riss bist. Hast du ihn gefunden, schlag immer wieder auf dieselbe Stelle!"],
}

static var lang: String = "en"

static func set_lang(l: String) -> void:
	lang = l if LANGS.has(l) else "en"

static func t(key: String, args: Array = []) -> String:
	var entry = T.get(key, null)
	if entry == null:
		return key
	var s: String = entry[0] if lang == "en" else entry[1]
	if args.size() > 0:
		return s % args
	return s
