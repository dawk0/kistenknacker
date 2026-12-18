class_name Loc
extends RefCounted
## Zentrales UI-Wörterbuch: Standard ist Englisch, Deutsch in den Einstellungen umschaltbar.
## Jeder Eintrag: [english, deutsch].

const LANGS := ["en", "de"]

const T := {
	"tagline": ["One crate after another. Tap. Crack. Boom.", "Eine Kiste nach der anderen. Tippen. Cracken. Boom."],
	"play": ["PLAY", "SPIELEN"],
	"play_continue": ["CONTINUE · CRATE %d", "WEITER · KISTE %d"],
	"settings": ["SETTINGS", "EINSTELLUNGEN"],
	"madness_tier": ["MADNESS TIER %d", "MADNESS-TIER %d"],
	"splitters": ["Splitters: %d", "Splitter: %d"],
	"splitters_short": ["%d Splitters", "%d Splitter"],
	"splitters_num": ["◆ %d", "◆ %d"],
	"offline_toast": ["Auto-Cracker: +%d splitters (offline)", "Knack-Automat: +%d Splitter (offline)"],
	"menu": ["MENU", "MENÜ"],
	"menu_back": ["< Menu", "< Menü"],
	"crate": ["CRATE %d", "KISTE %d"],
	"crate_typed_fmt": ["CRATE %d · %s", "KISTE %d · %s"],
	"type_golden": ["GOLDEN", "GOLD"],
	"type_fragile": ["FRAGILE", "ZERBRECHLICH"],
	"type_tnt": ["TNT", "TNT"],
	"shop": ["SHOP", "SHOP"],
	"shop_btn": ["SHOP", "SHOP"],
	"close": ["CLOSE", "ZU"],
	"ai_tip": ["AI TIP", "KI-TIPP"],
	"tip_loading": ["Fetching AI tip…", "KI-Tipp wird geholt…"],
	"tip_fmt": ["AI tip: %s", "KI-Tipp: %s"],
	"crate_cracked": ["CRATE CRACKED!", "KISTE GEKNACKT!"],
	"crate_golden": ["GOLDEN CRATE!", "GOLDENE KISTE!"],
	"crate_tnt": ["TNT CHAIN!", "TNT-KETTE!"],
	"all_exploded": ["EVERYTHING EXPLODES!", "ALLES EXPLODIERT!"],
	"splitters_gain": ["+%d Splitters", "+%d Splitter"],
	"crack_label": ["CRACK", "RISS"],
	"hp_fmt": ["%d HP", "%d HP"],
	"momentum": ["MOMENTUM", "MOMENTUM"],
	"madness": ["MADNESS!", "MADNESS!"],
	"mult_fmt": ["x%.1f", "x%.1f"],
	"madness_triggered": ["MADNESS! x2 SPLITTERS!", "MADNESS! x2 SPLITTER!"],
	"tap_hint": ["TAP THE CRATE TO SMASH IT! Grab gold glints for a 3× crit.", "TIPPE DIE KISTE AN, UM SIE ZU ZERLEGEN! Schnapp dir goldene Glints für 3× Krit."],
	"crate_hint": ["Drag to rotate. Every tap smashes. Gold glint = 3× crit!", "Ziehen dreht. Jeder Tap schlägt. Goldener Glint = 3× Krit!"],
	"glint_hint": ["A GOLD GLINT! TAP IT FOR 3× DAMAGE!", "EIN GOLDENER GLINT! TIPP DRAUF FÜR 3× SCHADEN!"],
	"hit_gain_fmt": ["+%d Splitters", "+%d Splitters"],
	"crit_gain_fmt": ["CRIT! 3× · +%d Splitters", "KRIT! 3× · +%d Splitters"],
	"auto_gain_fmt": ["Auto-Hammer · +%d", "Auto-Hammer · +%d"],
	"next_autoclicker_fmt": ["NEXT: AUTO-HAMMER in %d crates", "NÄCHSTES: AUTO-HAMMER in %d Kisten"],
	"next_tier_fmt": ["NEXT: TIER %d in %d crates", "NÄCHSTES: TIER %d in %d Kisten"],
	"next_type_fmt": ["NEXT: %s in %d crates", "NÄCHSTES: %s in %d Kisten"],
	"collection_fmt": ["COLLECTION %d/25", "SAMMLUNG %d/25"],
	"upgrades_title": ["UPGRADES", "AUSBAU"],
	"upgrade_damage": ["Hammer", "Hammer"],
	"upgrade_damage_desc_fmt": ["%d damage per tap · next: +1 damage", "%d Schaden pro Tap · nächstes: +1 Schaden"],
	"upgrade_coin": ["Finer shavings", "Feinere Späne"],
	"upgrade_coin_desc_fmt": ["Splitters per hit ×%.2f · next: +25%%", "Splitter pro Treffer ×%.2f · nächstes: +25 %%"],
	"autoclicker_title": ["AUTO-HAMMER", "AUTO-HAMMER"],
	"autoclicker_desc": ["Smashes the crate automatically for you. No crits, half splitters. Buy once, then upgrade for speed.", "Zerschlägt die Kiste automatisch für dich. Keine Krits, halbe Splitter. Einmal kaufen, dann für Tempo ausbauen."],
	"autoclicker_desc_fmt": ["Auto-hits every %.2f s (Lv %d) for full damage — no crits, half splitters.", "Trifft automatisch alle %.2f s (Lv %d) mit vollem Schaden — keine Krits, halbe Splitter."],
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
	"lv_fmt": ["%s (Lv %d)", "%s (Lv %d)"],
	"buy_fmt": ["Buy: %d", "Kauf: %d"],
	"audio": ["AUDIO", "AUDIO"],
	"music": ["Music", "Musik"],
	"sfx": ["Sound effects", "Soundeffekte"],
	"accessibility": ["ACCESSIBILITY", "BARRIEREFREIHEIT"],
	"reduce_motion": ["Reduce motion (no shake/hitstop)", "Bewegung reduzieren (kein Shake/Hitstop)"],
	"vibration": ["Vibration", "Vibration"],
	"language": ["LANGUAGE", "SPRACHE"],
	"lang_en": ["English", "English"],
	"lang_de": ["Deutsch", "Deutsch"],
	"ai_panel": ["AI COACH (OPTIONAL)", "KI-COACH (OPTIONAL)"],
	"ai_info": ["Uses an OpenAI-compatible endpoint, e.g. local Ollama (http://127.0.0.1:11434/v1/chat/completions) for taunts and tips. Everything stays playable offline without an LLM: crate generator, crit glints and the auto-hammer are built in.", "Nutzt einen OpenAI-kompatiblen Endpunkt, z. B. lokales Ollama (http://127.0.0.1:11434/v1/chat/completions) für Sprüche und Tipps. Ohne LLM bleibt alles offline spielbar: Kistengenerator, Krit-Glints und Auto-Hammer sind eingebaut."],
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
	"coach_hint_crack": ["Tap the crate to smash it — grab gold glints for 3× damage and crits!", "Tippe die Kiste an, um sie zu zerlegen — schnapp dir goldene Glints für 3× Schaden und Krits!"],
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
