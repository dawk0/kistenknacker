class_name LevelGenerator
extends RefCounted
## Deterministische Kisten-Generierung + Ökonomie-Helfer (Clicker, Version A').
## Kiste 1 bricht in 3 Taps; alle 5 Kisten ein Tier-Bump (HP wächst überlinear).
## Spezialkisten: alle 6 fragile (halbe HP), alle 7 golden (3× Bruch-Bonus),
## alle 11 TNT (2× Bruch-Bonus + Kettenexplosion). Kein Timer, keine Sterne.

const TIER_LEN := 5
const HP_BASE := 3.0
const HP_GROWTH := 1.36
const BREAK_BONUS_BASE := 5
const BREAK_BONUS_PER_TIER := 3
const FRAGILE_HP_FACTOR := 0.5
const GOLDEN_BREAK_MULT := 3.0
const TNT_BREAK_MULT := 2.0
const CRIT_MULT := 3.0
const AUTO_COIN_MULT := 0.5

static func tier_for(level: int) -> int:
	## 0-basierter Tier: Kiste 1–5 = Tier 0, 6–10 = Tier 1, ...
	return int(float(maxi(1, level) - 1) / float(TIER_LEN))

static func crate_type_for(level: int) -> String:
	if level % 11 == 0:
		return "tnt"
	if level % 7 == 0:
		return "golden"
	if level % 6 == 0:
		return "fragile"
	return "normal"

static func base_hp_for(level: int) -> int:
	return maxi(3, int(round(HP_BASE * pow(HP_GROWTH, float(tier_for(level))))))

static func generate(level: int) -> Dictionary:
	level = maxi(1, level)
	var tier := tier_for(level)
	var ctype := crate_type_for(level)
	var hp := base_hp_for(level)
	if ctype == "fragile":
		hp = maxi(1, int(ceil(float(hp) * FRAGILE_HP_FACTOR)))
	return {
		"level": level,
		"tier": tier,
		"type": ctype,
		"hp": hp,
		"coins_per_hit": 1 + tier,
		"break_bonus": BREAK_BONUS_BASE + BREAK_BONUS_PER_TIER * tier,
	}

static func hit_coins(data: Dictionary, coin_mult: float, momentum_mult: float, crit: bool, auto: bool) -> int:
	## Splitters fuer einen Treffer: Basis * Coin-Upgrade * Momentum * (3 bei Crit) * (0.5 bei Auto).
	var base := float(int(data.get("coins_per_hit", 1))) * coin_mult * momentum_mult
	if crit:
		base *= CRIT_MULT
	if auto:
		base *= AUTO_COIN_MULT
	return maxi(1, int(round(base)))

static func break_coins(data: Dictionary, coin_mult: float) -> int:
	## Bonus beim Zerlegen: Basis * Coin-Upgrade * Spezialkisten-Multiplikator.
	var base := float(int(data.get("break_bonus", BREAK_BONUS_BASE))) * coin_mult
	var ctype := str(data.get("type", "normal"))
	if ctype == "golden":
		base *= GOLDEN_BREAK_MULT
	elif ctype == "tnt":
		base *= TNT_BREAK_MULT
	return maxi(1, int(round(base)))

static func weirdness_for(level: int) -> float:
	## 0 = fruehes Spiel, 1 = Late-Game (ab Kiste ~140). Steuert rein grafische Glitch-Artefakte,
	## Zahlen-Streuung und UI-Instabilitaet (keine Unterbrechungen).
	return clampf(float(level - 10) / 130.0, 0.0, 1.0)

static func crate_flow_delay_for(level: int) -> float:
	## Pause zwischen Kisten-Bruch und naechster Kiste: frueh 1,04 s (Feier lesbar),
	## skaliert im Late-Game bis 0,12 s (ab ~Kiste 360), damit schnelle Auto-Hammer-Runs nicht in der Done-Phase haengen.
	var w := weirdness_for(level)
	var d := lerpf(1.04, 0.26, w)
	if level > 140:
		d *= pow(0.9, float(level - 140) / 30.0)
	return clampf(d, 0.12, 1.04)

static func next_milestone(level: int, autoclicker_unlock: int) -> Dictionary:
	## Naechster Meilenstein nach `level`: Auto-Hammer, Spezialkiste oder Tier-Bump.
	for l in range(level + 1, level + 40):
		if l == autoclicker_unlock:
			return {"crate": l, "kind": "autoclicker"}
		var t := crate_type_for(l)
		if t != "normal":
			return {"crate": l, "kind": "type", "value": t}
		if tier_for(l) != tier_for(l - 1):
			return {"crate": l, "kind": "tier", "value": tier_for(l) + 1}
	return {}
