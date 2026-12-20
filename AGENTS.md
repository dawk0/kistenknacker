# Kistenknacker — Agent-Leitfaden

## Engine & Version
- **Godot 4.8.stable** (official build, `~/.local/bin/godot`). Genau diese Version: Export-Templates in
  `~/.local/share/godot/export_templates/4.8.stable/` müssen matchen.
- **GDScript**, kein C#/.NET. Kein `godot-mono`.

## Arbeitsweise für KI-Agents
- **Skripte (`.gd`):** frei schreiben/ändern. GDScript 4.x-Syntax. In Headless-Tests (`-s res://tests/test_core.gd`)
  keine Autoloads/`class_name`-Globals erwarten — `preload()`-Konstanten nutzen (siehe `tests/test_core.gd`).
- **Szenen (`.tscn`):** VORSICHT. Komplexe Layouts klickt man im Editor. In diesem Projekt: **UI komplett aus
  GDScript** (`scripts/screens/*.gd`, `scripts/shop_panel.gd`), nur eine minimale `scenes/main.tscn`.
- **`export_presets.cfg` / `project.godot`:** nur mit verifizierten Exports ändern.
- **Button-Sounds:** `UIKit.button()` erzeugt `JuiceButton` und spielt automatisch `click` über `GameState.play_sfx`.
  Keine doppelten Klick-Sounds in Screens einbauen.

**Godot 4.8-Falle:** `SubViewport.world_3d` ist `null` (auch mit `own_world_3d = true`). Für Physik-Raycasts
immer `_camera.get_world_3d().direct_space_state` bzw. `viewport.find_world_3d()` nutzen.

**GUI-Picking-Falle:** Godot ignoriert `z_index` beim Control-Input-Picking — es nimmt das spätere Geschwisterkind im
Tree. Deshalb `_fx` in `game.gd` nach `_stage` ans Ende schieben (`move_child(_fx, get_child_count() - 1)`), sonst
bekommt das Shop-Overlay keine Klicks. `_flash` wird in `_stage` an Index 0 geschoben (hinter der UI).

**Globale Musik:** persistenter `AudioStreamPlayer` in `GameState._setup_music()`/`update_music()` — nie pro Screen
anlegen; läuft auch in Settings weiter, Toggle schaltet live.

**Texte:** UI-Standardsprache ist **Englisch**; alle sichtbaren Strings laufen über `Loc.t(key[, args])`
(`scripts/loc.gd`, Arrays `[en, de]`, `GameState.settings["lang"]`, `GameState.set_language()`). Neue Strings
immer in EN **und** DE eintragen; keine deutschen Literale in Screens/Views.

**3D-Änderungen** an `crate3d_view.gd`/`menu3d.gd` nur mit echtem Renderer prüfen (X11/Wayland-Display,
temporäres Harness unter `tests/` mit `DISPLAY=:0 ~/.local/bin/godot --path . res://tests/_harness.tscn`,
danach Harness-Dateien + `.uid` + `harness_save.json` löschen). Headless rendert kein SubViewport.
Harness soll `GameState.save_path = "user://harness_save.json"` setzen, damit der echte Spielstand unberührt bleibt.

## Pipelines (generierte Assets — nicht von Hand editieren)
- **Kisten-Modelle (25 GLBs):** `assets/crates/*.glb` + `manifest.json` aus `tools/blender/build_crates.py`:
  `blender --background --factory-startup --python tools/blender/build_crates.py`
  Laden/Auswahl über `scripts/crate_library.gd` (`CrateLibrary.instantiate(idx)`); `index_for_level(level)` ist
  **sequenziell** `(level-1) mod 25` (Kiste 1 present, 2 santa, 3 wooden, 4 weapon_box, 5 medic, … 26 present).
- **Offizielles Logo + Icons (Maskottchen, vom Nutzer geliefert):** Quelle `tools/logo/source.png`.
  `python3 tools/logo/prepare_logo.py` entfernt weißen Hintergrund per Flood-Fill, löscht Schatten-/Staub-Inseln,
  croppt und schreibt `assets/logo_mascot.png` (Menü) + `assets/icon_512.png` + `assets/launcher_icons/*` (192, adaptive 432 fg/bg).
  Windows-ICO danach: `magick assets/icon_512.png -define icon:auto-resize=256,128,64,48,32,16 assets/icon.ico`.
  Logo nicht umfärben/„stylen", kein Shader darauf (Nutzer hat frühere Eigen-Logos abgelehnt). Icon-Pfade sind in
  `project.godot` (`config/icon`) und `export_presets.cfg` (Windows `application/icon`, Android `launcher_icons/*`) verdrahtet.
- **Crack-Decals (Stufe 1–3):** `assets/decals/crack_stage{1,2,3}.png` aus `tools/textures/build_crack_decals.py`
  (512², 3× SSAA, transparent: spitz zulaufende Spinnennetz-Risse — Ink #22073a, Neon-Cyan #46e7ff, weißer Kern, weicher Glow,
  Splitter-Chips; Stufe 1 5 Hauptrisse, Stufe 2 + Abzweige/Netz, Stufe 3 Shatter). `Crate3DView._add_crack_decal()` setzt sie als
  kamerazugewandte Billboards an den echten Tap-/Raycast-Punkt (Stufe nach Schadensfortschritt, Crit 1,25×, Größen 0,95/1,40/1,85),
  max. 7; `_update_billboards()` hält sie pro Frame leicht in Kamerarichtung vor der Oberfläche (tiefengetestet). Crit tintet leicht warm.
- **Grafische Stile:** `CrateLibrary.STYLES` + `style_for_index(idx)` ordnet 7 Modellen feste Stile zu: wooden→realistic (Kiste 3),
  medic→comic (5), safe→blueprint (8), cardboard→pencil (10), neon→neon (15), toy_box→pixel (16), crystal→hologram (24, zugleich fragile).
  `game.gd` liest `crate_style`, zeigt `CRATE N · <STIL>` (`crate_style_fmt`/`crate_type_style_fmt`, Farben in `_title_color`) und ruft
  `crate3d.set_style()` **vor** `add_child`. `Crate3DView._apply_style()`:
  - `realistic`: PBR-Materialien via `assets/shaders/realistic_material.gdshader` (Holz-Triplanar-Fasern, Nägel metallisch), Key-Light-Schatten,
    Ambient 0.35 — **kein** Post-Overlay, Hintergrund bleibt transparent (Candy-Gradient).
  - Übrige Stile: `_viewport.transparent_bg = false` + `Environment.BG_COLOR` rein grün als Chroma-Key + `CanvasLayer(10)/ColorRect(660²)`
    mit `assets/shaders/crate_style.gdshader`; Shader erkennt Kiste per `obj_mask` (Distanz zu Grün) und rendert ein **deckendes thematisches
    Panel** (Comic-Gelb-Halftone, Papier, Pixel-Sky, Synthwave-Neon, Blueprint, Holo-Sternenfeld). Wichtig: Shader-Helfer bekommen `uv`
    als Parameter (SCREEN_UV ist nur in `fragment()` gültig); Post-Effekte nie auf transparentem Hintergrund erwarten.
  - Keinen grünen Stil auf Modelle mit grünen Materialien legen (Key-Konflikt).
- **Zoom:** `Crate3DView`: `BASE_CAMERA_DIST / _zoom` (0.72–1.9, weich via `_zoom_target`), Mausrad (`ZOOM_STEP 0.12`),
  `InputEventMagnifyGesture`, Zwei-Finger-Pinch über `_touches`/`_pinch_*` (zweiter Finger löst keinen Hit aus), `remembered_zoom` statisch.
  `accept_event()` bei Rad/Geste; Pinch-Ende setzt `_pressing=false` und übernimmt den Restfinger ohne Extra-Hit.
- **Impact-Sound:** `assets/sfx/crack_hit.wav` und `assets/sfx/crit.wav` aus `tools/sfx/build_sfx.py` (Rest der SFX ist statisch:
  `crack`, `win`, `powerup`, `tap`, `click`). `crit.wav` = eigener warmer, tiefer Crit-Sound (Sub-Punch + G-Dur-Akkord bis ~784 Hz,
  0,62 s) statt hoch gepitchtem `crack_hit`/`powerup`; in `game.gd._on_struck` manuell `crit` bei ca. 0,98–1,04 Pitch/-1 dB,
  Auto-Crits gedrosselt über `_auto_crit_sfx_cd = 0.28` (nur einmal pro 0,28 s, -5 dB), damit hohe Auto-Crit-Raten nicht spammen.
  Crits spielen kein `powerup`/`crack_hit` mehr.

## Verifikation (vor jedem "fertig")
```bash
cd ~/Projekte/Kistenknacker
~/.local/bin/godot --headless --import .          # Import-Fehler/Script-Parse-Fehler
~/.local/bin/godot --headless --path . -s res://tests/test_core.gd   # Logik-Tests (158 Checks)
~/.local/bin/godot --headless --path . --export-release "Linux" "$PWD/build/linux/Kistenknacker.x86_64"
~/.local/bin/godot --headless --path . --export-release "Windows Desktop" "$PWD/build/windows/Kistenknacker.exe"
~/.local/bin/godot --headless --path . --export-debug "Android" "$PWD/build/android/Kistenknacker-debug.apk"
```
Nach visuellen Änderungen Renderer-Harness/Screenshot mit `DISPLAY=:0` prüfen und Temp-Dateien entfernen.

## Design-Leitplanken (Version A' — Clicker/Idle, getestet gegen Best Practices)
- **Nur Kisten, kein Level-Menü, kein Timer, keine Sterne, kein Fail-State.** Keine Simon-/Zeiger-/Zahlenschloss-Modi,
  keine Sonar/Frost-Items, kein `hint_ai.gd` (entfernt). Endloser Flow: Kiste → Feier (~1,04 s) → nächste Kiste via `_start_crate(next)`.
- **Tap = sofortiger Schlag bei Pointer-Down** (`_pointer_down` → `_strike_at`), kein Release-Delay. **Drag = Rotation nur durch User**
  (Trägheit; kein Autospin, auch nicht in Madness). Drag löst genau einen Press-Hit aus; Press außerhalb des Modells rotiert nur.
- **Kein Suchen/Verstecken:** Jeder Tap zählt (Physik-Raycast auf Modell, Fallback AABB-Slab). Keine HEISS/KALT-Zellen.
- **Goldener Glint = Crit:** `Sprite3D`-Stern auf zugewandter Fläche (`_spawn_glint`), 4,8 s sichtbar, Cooldown ~3–4,5 s,
  Trefferradius `max(0,30, min(_half)×0,55)`; nur manuell (`not is_auto`) → Schaden ×3, Coins ×3 via `LevelGenerator.hit_coins`.
  `auto_hit(crit=false, bonus_damage=0, damage_mult=1.0, crit_mult=3)` trifft sichtbare Fläche, halbe Coins; `crit` kommt nur vom Auto-Glint-Modul,
  `bonus_damage` aus Heavy Auto-Hammer (`auto_power_bonus()`), `damage_mult=0.5` von Twin Hammers (nie Crit),
  `crit_mult` skaliert den Auto-Crit-Schaden (`auto_crit_mult()`, endlos).
- **HP/Tiers:** `LevelGenerator.generate(level)`: Tier `(level-1)/5`, HP `max(3, round(3 × 1.36^tier))`, Kiste 1 = 3 HP.
  Typen: fragile `level%6==0` (HP ×0,5 aufgerundet), golden `level%7==0` (Break-Bonus ×3), tnt `level%11==0` (Break-Bonus ×2 + Mega).
  `CrackCrate.apply_hit(damage)` liefert `{broken, hp, hp_max, damage_done, progress}`; Mindestschaden 1, Überkill ok.
- **Economy:** `coins_per_hit = 1 + tier`, `break_bonus = 5 + 3×tier`; Upgrades: `damage` 15×1,5^Lv (+1 Schaden), `coin` 25×1,65^Lv (+25 %),
  `autoclicker` 25×1,4^Lv (Unlock **Kiste 6**, **wirklich endlos, kein MAX/Cap**: Intervall `1,0×0,82^(Lv−1)`; Lv 10 = 0,168 s,
  Lv 35 = 0,00117 s, Lv 58 = 0,0000122 s, Lv 60 = 0,00000822 s; `AUTOCLICKER_INTERVAL_FLOOR = 1e-12 s` ist nur eine Gleitpunkt-/Loop-Bremse ≈ Lv 140).
  GameScreen akkumuliert `_auto_t += delta`; bei >16 Schwüngen bzw. >96 Hits/Frame (`AUTO_BATCH_SWING_THRESHOLD`/`AUTO_BATCH_HIT_THRESHOLD`) bündelt
  `_auto_swing_batch(swings)` via `GameState.auto_batch_damage(start_swing, swings)` Crit-Muster/Twin-Schaden und `Crate3DView.auto_batch(...)` zu einem Strike-Event
  (GameScreen aggregiert Coins/Momentum aus `main_hits/crit_hits/twin_hits`, Binary Search für die minimale Schwungzahl bis zum Bruch; sonst Einzel-Schwünge/Frame);
  Auto-Module (alle ab Kiste 6, endlos, `AUTO_UPGRADE_KEYS`): `auto_power` 35×1,45^Lv (`auto_damage_per_hit() = max(base + Lv, round(base × 1,25^Lv))`, endlos, mind. +1/Stufe),
  `auto_crit` 60×1,6^Lv (Lv1–4 jeder 4./3./2./1. Auto-Hit Crit via `auto_crit_every() = max(1, 5 − Lv)`;
  ab Lv 4 jeder Hit, Crit-Mult `auto_crit_mult() = 3` bis Lv4, danach `round(3 × 1,35^(Lv−4))` → ×3 ab Lv4, ×4 ab Lv5, Lv15 ×81 … endlos),
  `auto_twin` 90×1,5^Lv (+1 Extra-Auto-Treffer/Stufe, `auto_twin_hits() = Lv`, endlos, je 50 % Schaden `AUTO_TWIN_DAMAGE_MULT`);
  Idle (gebufft): `automat` 120×2^Lv (**+1,0 Kiste/Min pro Stufe**), `value` 150×2^Lv (**+50 % pro Stufe** auf Basis
  **`10 + 4×Kisten-Tier`** via `idle_progress_tier()`; Tier 0 Lv2 = 20/Kiste, Tier 19 Lv2 = 172/Kiste), `offline` 100×2^Lv (+1 h).
  Erster Kauf nach Kiste 2 bezahlbar (Test); Time-to-Fun < 60 s.
- **Momentum/Madness:** Momentum (0..5) pro Hit +1,0 manuell / +0,15 Auto / +0,5 Crit; Abfall 0,55/s; **Carry-over über Kisten**:
  `_start_crate` setzt Momentum/Madness NICHT zurück, nur Feier/Shop pausieren den Abfall; Mult `1 + 0,2×momentum` (max x2,0);
  voll → MADNESS mit Hysterese (bleibt bis < 4,2), Regenbogen-Glow, x2 Splitters, Dauer-Konfetti. Kein Autospin.
- **Feel/Onboarding:** Kiste 1 zeigt einen wippenden `TAP!`-Callout (Kind von `crate3d`, weg beim ersten Treffer). Splitters rollen per
  `_update_balance_display()` animiert hoch (Ziel aus `splitters_changed`), `_bal_label` poppt; Crit zeigt 2D-`CRIT! ×3`-Pop.
  `_on_crate_broken` gibt für jede erstmals geknackte Kisten-Art Sammlungsbonus (`10+2×tier`, 25. +100) und feiert
  `NEW CRATE: <NAME>!` / `COLLECTION COMPLETE!` / `TIER N UNLOCKED!`. Erste Kiste bringt inkl. Bonus ~19 Splitters.
- **Kisten-Übersicht:** `game.gd` akkumuliert `_crate_gain`, `_tap_gain`, `_break_gain`, `_bonus_gain` (alle in `_start_crate` auf 0).
  Celebrate zeigt `CRATE TOTAL +N` (`crate_total_fmt`) + Aufschlüsselung `+X taps · +Y break [· +Z bonus]` (`crate_breakdown_fmt` /
  `crate_breakdown_bonus_fmt`); Beträge werden pro Treffer/Bruch/Bonus **sofort** per `add_splitters` gutgeschrieben, das Overlay ist nur die Summe.
- **Idle-Kasse & Shop-Hinweis:** HUD-Button `_cash_btn` (`COLLECT ◆ N`) erscheint bei `GameState.pool >= 1`, ruft `collect_pool()`;
  `_btn_shop` wechselt auf `SHOP · BUY!`, sobald `GameState.can_buy_any(crate_number)` (billigstes verfügbares Upgrade inkl. Idle).
  `collect_pool()` löscht `pending_offline`.
- **Feedback-Budget:** Routine-Hit klein (Kisten-Pop/Jolt, 1,8 px Micro-Shake 0,06 s, 5 Krümel, Flash 0,05, `+N`-Float, Sound mit Pitch-Leiter + ±3 %),
  Crit mittel (7 px / 0,18 s, Hitstop 35 ms, Vibration 18 ms, 26 Partikel), Bruch groß (15–22 px / 0,34 s, Hitstop 50 ms, Vibration 32 ms, 90 Partikel).
  `_reduce_motion()` (Settings `reduce_motion`) schaltet Shake/Hitstop ab und reduziert Partikel; Vibration nur Mobile + `settings["vibration"]`.
  Hitstop via `Engine.time_scale = 0.06` + `create_timer(dur, true, false, true)` (ignore_time_scale), Reset in `_end_hitstop()` **und** `_exit_tree()`.
- **Late-Game-Weirdness (nur grafisch, KEINE Dialoge/Unterbrechungen):** `LevelGenerator.weirdness_for(level)` = `clampf((level−10)/130, 0, 1)`
  (0 bis Kiste 10, 1 ab Kiste 140), `game._weirdness()`. `_float_spawn_pos()` verteilt Coin-Floats/CRIT-Pops: früh ±70 px um die Kiste,
  spät bis an die Ränder (+38 % Zufallsorte überall), `_spawn_coin_float`/`_spawn_crit_pop` zentrieren in 240/320-px-Boxen (kein Clipping).
  `_process` triggert ab w>0.10 rein visuelle Mikro-Glitches: `_glitch_burst()` (CanvasItem-Overlay `assets/shaders/glitch_overlay.gdshader`:
  Slice-Shift, RGB-Split, Störstreifen, Scan-Cuts), `_jitter_ui_bit()` (Label-Rotation), ab w>0.55 `_spawn_weird_artifact()`
  (`ERR`, `NaN`, `SEGFAULT`, `-9999` …); Häufigkeit/Stärke/Dauer skalieren mit w. Schalter `settings["glitches"]` (Default true)
  und `reduce_motion` skippt. Keine Fake-Crash-/Error-Karten, keine UI-Korruption, kein Input-Block.
- **Kisten-Weirdness & schneller Late-Game-Flow:** `LevelGenerator.crate_flow_delay_for(level)` = 1,04 s früh, 0,26 s ab Kiste 140, danach ×`0,9^((level−140)/30)` bis Floor 0,12 s (ab ~Kiste 360). `_on_crate_broken` nutzt `flow_delay` für Nächste-Kiste-Timer, Win-Sound, Hitstop/Shake/Flash-Dauer und `_celebrate(delay)`; `Crate3DView.explode_duration = min(0,92, flow_delay×0,9)` kürzt die Explosion. `Crate3DView.set_weirdness(w, crate_number)` (vor `add_child` vom GameScreen) verzerrt die Kiste deterministisch nicht-uniform (`_weird_scale` 0,62–1,55), kippt/versetzt sie (`_weird_tilt/_weird_offset`), lässt sie leicht wobbeln und baut ab w>0,25 ein flackerndes Neon-Ghost-Echo (`_ghost_root`/`_ghost_mat`, keine Collider, shared Mesh) ein, das beim `_explode()` mitsprengt; `_pop()` nutzt `_weird_scale` als Basis. Rein visuell, Raycast/Drag bleiben intakt.
- **Auto-Hammer-Performance (Lv 23+):** In `Crate3DView.auto_hit` sind Raycast-Surface-Snap, Decal, Jolt, Pop und Label auf `AUTO_FX_INTERVAL = 0.18 s`
  gedrosselt (`show_fx`; sonst nur Schaden+`struck`), Auto-Labels klein (`tiny=true`, 52 px statt 96), `_hit_labels` max 8.
  `GameScreen`: `_fx_labels` max 8 (Coin-Floats + CRIT-Pops), Partikel-Emitter-Cap 8/4 (`_spawn_confetti`), Auto-Coin-Floats gebündelt alle 0,16 s
  (`_auto_coin_pending`), Auto-Hit-Sound 0,09 s, Crit-Sound 0,28 s, Auto-Crit-FX 0,38 s, UI-Bars/Hint ~20 Hz (`_auto_ui_cd`),
  `_on_struck` spart bei Auto-Hits Shake/Flash/Confetti/Hitstop; Balance-Pop nur wenn kein `_bal_tw` läuft.
  Referenz-Harness: Kiste 190, Lv 25, Twin 4, Auto-Glint 5, +100 Power → ~143 fps, 6/8 Labels, 6/8 Emitter; Speed Lv 35 = 0,00117 s, Lv 58 = 0,0000122 s (kein 0,0005-s-Floor);
  Batch-Harness: Kiste 545/Lv 58/Twin 38/Heavy 46/Crit 35 → 5 Kisten in 2,2 s, ~145 fps; Lv 100 → 8 Kisten in 1,2 s, ~139 fps;
  +200 Swings in 0,28 s via Akkumulator.
- **Horizont & Sammlung:** HUD zeigt `NEXT: …` (`LevelGenerator.next_milestone(level, AUTOCLICKER_UNLOCK_LEVEL())`); Menü zeigt `COLLECTION X/25`
  + 25 ●/○ (`GameState.collected`, gefüllt durch `record_break(level, model_index)`); `max_unlocked` = nächste Kiste;
  Menü-Madness-Tier alle 4 Kisten (`madness_tier()`).
- **Shop nur im Spiel, aber immer erreichbar:** SHOP-Button ist nie disabled (auch in Explosion/Feier) und öffnet `ShopPanel` in `_fx`; `_shop_open` pausiert in `game.gd._process` Auto-Hammer & Momentum (sowie Treffer via Overlay). Läuft während offenem Shop der Nächste-Kiste-Timer (`flow_delay`) ab, merkt sich `_pending_next_level` das Ziel und `_close_shop` startet die nächste Kiste erst nach dem Schließen.
  Kein Workshop-Screen im Menü. Buttons: SHOP + AI TIP. **Kein MAX/Level-Cap:** `can_buy_any`/SHOP · BUY! berücksichtigt auch die Auto-Module
  (nur wenn Kiste 6 frei); alle Auto-Upgrades sind endlos kaufbar und zeigen immer einen Buy-Button.
- **Look:** Candy/Pastell (Pink→Violett→Cyan), weiße Karten, glänzende Materialien, dicke Konturen, englische Default-Sprache.
  Fonts: Titan One (Display/Buttons), Varela Round (Body), DejaVu Sans Fallback (●○◆★☆). Typ-Farben: golden #ffb300, fragile #0aa5d8, tnt #ff5a3c.

## Struktur
- `scripts/game_state.gd` — Autoload: Save v2 (`user://save.json`), `splitters`, `max_unlocked`, `collected`,
  `upgrades {damage,coin,autoclicker,auto_power,auto_crit,auto_twin}`, `idle {automat,value,offline}`, `pool`, Settings
  (`lang` en default, `music`, `sfx`, `reduce_motion`, `vibration`, LLM-Felder).
  Helfer: `upgrade_price/buy_upgrade(key, current_crate)` (Auto-Keys nur ab Kiste 6, **kein Max/keine Dead-Level**),
  `is_auto_upgrade`, `damage_per_hit()`, `auto_power_bonus()`, `auto_damage_per_hit()`,
  `auto_crit_every()`, `auto_crit_mult()`, `auto_twin_hits()`, `idle_progress_tier()`, `automat_crate_rate()` (×1.0/Stufe), `crate_value()` (Basis 10+4×Tier, +50 %/Stufe),
  `coin_multiplier()`, `momentum_multiplier()`, `autoclicker_interval()/unlocked(crate)` (kein Cap, Floor 1e-12), `auto_batch_damage(start_swing, swings)`,
  `record_break()`,
  `collection_count()`, `madness_tier()`, `play_sfx(name,pitch,vol)`, globale Musik, Offline-Kasse (`collect_pool()`);
  v1-Migration (`idle.autoclicker` → `upgrades.autoclicker`); alte Saves: neue Modul-Keys default 0.
- `scripts/level_generator.gd` — `tier_for`, `crate_type_for`, `base_hp_for`, `generate(level) -> {level,tier,type,hp,coins_per_hit,break_bonus}`,
  `hit_coins(data, coin_mult, momentum_mult, crit, auto)`, `break_coins(data, coin_mult)`, `next_milestone(level, autoclicker_unlock)`,
  `weirdness_for(level)` (0 → 1 für Late-Game-Artefakte), `crate_flow_delay_for(level)` (1,04 s → 0,12 s Late-Game-Flow).
- `scripts/crack_crate.gd` — `hp_max/hp/damage_done/broken`, `setup(data)`, `apply_hit(damage)`, `is_solved()`.
- `scripts/llm_coach.gd` — optionaler OpenAI-kompatibler LLM-Coach (Taunts + AI Tip; offline Fallback; kein `stars`-Zugriff mehr).
- `scripts/crate_library.gd` — GLB-Lader + sequenzielle Modellwahl (`index_for_level`), `count()`, `name_of()`, `display_name()`, `style_for_index()`.
- `scripts/crate3d_view.gd` — 3D-Kiste: GLB-Modelle in Mesh-Pivots + Trimesh-`StaticBody3D` (Layer 1), AABB-Zentrierung, Besitzer-clearing;
  Kamera z=5,8 FOV 34, VIEW_SIZE 660; Signale `struck(info)` / `glint_appeared`; `manual_damage`/`auto_damage` (GameScreen synct jeden Frame);
  Press→`_strike_at`, Drag→`_pointer_move`, `auto_hit()` (FX/Raycast auf `AUTO_FX_INTERVAL = 0.18 s`, `show_fx`; Auto-Labels `tiny` 52 px,
  `_hit_labels` max 8); `_apply_strike(hit_local, is_auto, crit, damage, fx_allowed=true)` → `crate.apply_hit` + Decal/Label/Jolt/Pop/Explode;
  Glint (`_spawn_glint/_clear_glint/_update_glint`), Decal-Billboards (`_update_billboards`), `_surface_point`, `_face_sample_local`,
  `_visible_faces`, `_camera_offset_point`, `_get_glint_texture()`, `_explode()` (skaliert `explode_duration`), `set_madness()` nur Glow,
  `set_weirdness(w, level_seed)` → `_weird_scale/_weird_tilt/_weird_offset` + `_build_ghost_echo()` (Late-Game-Kisten-Weirdness), `set_palette_index(i, type)`;
  `set_style()` + `_apply_style/_build_style_post/_apply_realistic_materials`; Zoom `_set_zoom/_zoom_by/_touch_distance`, `_zoom_target`, `remembered_zoom`.
- `scripts/shop_panel.gd` — `ShopPanel(crate_number)`: Header (Titel, ◆-Balance, CLOSE), Scroll mit Upgrades (Hammer, Feinere Späne),
  Auto-Hammer-Panel (gesperrt bis Kiste 6 → „Unlocks at crate 6"), Speed-Zeile (`_fmt_interval`: 2/3/4/6 Nachkommastellen bzw. `%.2e` unter 1 µs, `next: <zeit> s`) und
  `AUTO-HAMMER MODULES`-Rows (`auto_power`, `auto_crit`, `auto_twin`; alle endlos mit Buy-Button, kein MAX),
  Auto-Cracker (Kasse/COLLECT, gebuffte automat/value/offline-Rows); `_buy_upgrade`, `_on_collect`, `closed`-Signal, `toast`.
- `scripts/screens/game.gd` — HUD (MENU | Titel | ◆-Balance; CRACK-Bar + HP; MOMENTUM-Bar + Mult/MADNESS; 3D-Kiste; Hint; NEXT; SHOP + AI TIP);
  `_stage` pro Kiste, `_fx` (z_index 10, für Input-Picking ans Ende geschoben) für Shop/Coin-Floats/Konfetti/Celebrate;
  `_process`: pausiert bei `_shop_open/finished/resolving`; Auto-Hammer-**Akkumulator** (`_auto_t += delta`, `swings = floor(_auto_t/interval)`,
  mehrere Schwünge/Frame; `_auto_swing` zählt Schwünge, `auto_crit_every()` bestimmt Crit-Schwung, `auto_power_bonus()` geht in `auto_hit`,
  `auto_crit_mult()` als Crit-Multiplikator, danach bis zu `auto_twin_hits()` Extra-Treffer mit `AUTO_TWIN_DAMAGE_MULT`);
  Timer (`_auto_hit_sfx_cd`, `_auto_crit_sfx_cd`, `_auto_crit_fx_cd`, `_auto_ui_cd`, `_auto_coin_float_cd`), Pending-Coin-Float-Flush,
  Late-Game-Mikroglitches (`_glitch_burst`, `_jitter_ui_bit`, `_spawn_weird_artifact`), Momentum-Decay, Madness-Wolke;
  `_on_struck`: Momentum, Coins, SFX-Pitch, Coin-Float, Bars, Hint, gestaffelter Shake/Flash/Hitstop/Vibration/Partikel, Bruch→`_on_crate_broken`;
  `_on_crate_broken`: Break-Bonus, `record_break`, Mega bei TNT/Golden/5er/Madness, `_celebrate`, Auto-Next nach 1,04 s; kein Timeout/Fail-Overlay.
- `scripts/screens/menu.gd` — Maskottchen-Logo (ohne Shader), Tagline, Sammlung (`COLLECTION X/25` + ●○), Balance, PLAY/CONTINUE, Madness-Tier, SETTINGS.
- `scripts/screens/settings.gd` — Sprache EN/DE, Audio (Musik global, SFX), **Accessibility** (Reduce motion, Vibration, Graphical glitch artifacts), optionaler KI-Coach, Reset.
- `scripts/loc.gd` — EN/DE-Wörterbuch (`Loc.t`), Default `en`.
- `scripts/menu3d.gd` — `MenuCrateField`: Candy-Gradient + SubViewport mit 18–46 rotierenden Kisten aus `CrateLibrary`, Kugeln, Explosionen/Respawn nach `madness_tier()`.
- `scripts/ui_kit.gd`, `scripts/juice_button.gd`, `scripts/main.gd` — Candy-UI, Button-Feder, Router/Theme/Sparkles.
- `tests/test_core.gd` — Headless-Tests (158 Checks: Generator/Typen/HP, Meilensteine, CrackCrate-HP, Coin-Mathe, Upgrades/Preise,
  cheapest_upgrade_price/can_buy_any, Momentum, Starter-Ökonomie nach Kiste 2, Fortschritt/Sammlung, Idle/Save/v1-Migration,
  Auto-Hammer-Unlock, endlose Speed-Skalierung ohne Cap (Lv 1/2/23/24/25/58/59/60) + Batch-Schaden/Crit/Twin, Heavy/Auto-Glint/Twin-Module + Preise + Endlos-Skalierung
  + Alt-Save-Defaults, Auto-Cracker-Buffs + Tier-Skalierung, Weirdness-Verlauf + Kisten-Flow-Delay (1,04→0,12 s) + Visual-Glitch-Default, Stil-Mapping), `quit(1)` bei Fail.
- Entfernt (nicht wieder anlegen ohne Grund): `scripts/hint_ai.gd`, `scripts/screens/workshop.gd`, `scripts/level_select.gd`,
  `scripts/rhythm_*`, `scripts/stop_*`, `scripts/lock_view.gd`, Sonar/Frost-Items, Timer/Sterne/Fail-Overlay, `wrong.wav`;
  **keine** Fake-Crash-/Error-Dialoge oder UI-Korruption (Nutzer will nur rein grafische Artefakte, keine Unterbrechungen).

## Plattform-Ziele
Android zuerst (debug-keystore `~/.android/debug.keystore`), danach Windows/Linux/Steam. Renderer: `mobile`.
