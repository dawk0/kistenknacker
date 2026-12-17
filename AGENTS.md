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

Hinweis 3D: Änderungen an `crate3d_view.gd`/`menu3d.gd` nur mit echtem Renderer prüfen (X11/Wayland-Display,
temporäres Harness via `DISPLAY=:0 ~/.local/bin/godot --path . res://tests/_shot.tscn`, danach löschen) —
Headless rendert kein SubViewport. Temp-Harness vor jedem Commit entfernen.

**Godot 4.8-Falle:** `SubViewport.world_3d` ist `null` (auch mit `own_world_3d = true`). Für Physik-Raycasts
immer `_camera.get_world_3d().direct_space_state` bzw. `viewport.find_world_3d()` nutzen.

**GUI-Picking-Falle:** Godot ignoriert `z_index` beim Control-Input-Picking — es nimmt das spätere Geschwisterkind im
Tree. Deshalb `_fx` in `game.gd` nach `_stage` ans Ende schieben (`move_child(_fx, get_child_count() - 1)`), sonst
bekommen Shop-/Fail-Overlays keine Klicks.

**Texte:** UI-Standardsprache ist **Englisch**; alle sichtbaren Strings laufen über `Loc.t(key[, args])`
(`scripts/loc.gd`, Arrays `[en, de]`, `GameState.settings["lang"]`, `GameState.set_language()`). Neue Strings
immer in EN **und** DE eintragen; keine deutschen Literale in Screens/Views.

## Pipelines (generierte Assets — nicht von Hand editieren)
- **Kisten-Modelle (25 GLBs):** `assets/crates/*.glb` + `manifest.json` aus `tools/blender/build_crates.py`:
  `blender --background --factory-startup --python tools/blender/build_crates.py`
  Laden/Auswahl über `scripts/crate_library.gd` (`CrateLibrary.instantiate(idx)`, Kiste 1–5: present, santa, wooden, weapon_box, medic).
- **Offizielles Logo + Icons (Maskottchen, vom Nutzer geliefert):** Quelle `tools/logo/source.png`.
  `python3 tools/logo/prepare_logo.py` entfernt weißen Hintergrund per Flood-Fill, löscht Schatten-/Staub-Inseln,
  croppt und schreibt `assets/logo_mascot.png` (Menü) + `assets/icon_512.png` + `assets/launcher_icons/*` (192, adaptive 432 fg/bg).
  Windows-ICO danach: `magick assets/icon_512.png -define icon:auto-resize=256,128,64,48,32,16 assets/icon.ico`.
  Logo nicht umfärben/„stylen", kein Shader darauf (Nutzer hat frühere Eigen-Logos abgelehnt). Icon-Pfade sind in
  `project.godot` (`config/icon`) und `export_presets.cfg` (Windows `application/icon`, Android `launcher_icons/*`) verdrahtet.
- **Crack-Decals (Stufe 1–3):** `assets/decals/crack_stage{1,2,3}.png` aus `tools/textures/build_crack_decals.py`
  (192², transparent: Outline #3d0d5c, Gelb #ffd24a, Kern #fff7bf). `Crate3DView._reveal_crack()` lädt sie als
  kamerazugewandtes Billboard an der Riss-Oberfläche (Anker via 3×3-Raycast, tiefster Treffer; Position wird pro Frame
  leicht in Kamerarichtung vor der Oberfläche gehalten, tiefengetestet).
- **Neuer Impact-Sound:** `assets/sfx/crack_hit.wav` aus `tools/sfx/build_sfx.py` (Rest der SFX ist statisch).

## Verifikation (vor jedem "fertig")
```bash
cd ~/Projekte/Kistenknacker
~/.local/bin/godot --headless --import .          # Import-Fehler/Script-Parse-Fehler
~/.local/bin/godot --headless --path . -s res://tests/test_core.gd   # Logik-Tests (85 Checks)
~/.local/bin/godot --headless --path . --export-release "Linux" "$PWD/build/linux/Kistenknacker.x86_64"
~/.local/bin/godot --headless --path . --export-release "Windows Desktop" "$PWD/build/windows/Kistenknacker.exe"
~/.local/bin/godot --headless --path . --export-debug "Android" "$PWD/build/android/Kistenknacker-debug.apk"
```
Nach visuellen Änderungen Renderer-Harness/Screenshot mit `DISPLAY=:0` prüfen und Temp-Dateien entfernen.

## Design-Leitplanken
- **Clicker, nur Riss-Kisten.** Kein Level-Menü, keine Level-Liste, keine Simon-/Zeiger-/Zahlenschloss-Modi
  (entfernt). Endloser Flow: eine Kiste → Feier (~1,12 s) → nächste Kiste in-place via `_start_crate(next)`.
- **Rotation nur durch den User:** Drag rotiert die Kiste (Trägheit, Tap-Schwelle 14 px, Tap = prüfen). **Kein Autospin**
  — auch nicht im Madness-Modus (`set_madness` nur Regenbogen-Glühen). Jolt-Shake dreht nur temporär und fällt auf `yaw`/`pitch` zurück.
- **Progression = mehr Klicks:** `LevelGenerator.hits_for_level = clamp(1 + (level-1)/12, 1, 10)` (Kiste 1–12: 1 Hit).
  `CrackCrate.strike(id)` zählt Hits auf die Riss-Zelle, `is_revealed()`/`is_solved()`; Fehltreffer geben nur Distanz-Feedback
  (1–4) und speichern `probes`. Kandidaten = `candidate_ids()` (alle 6 Flächen × grid²); `HintAI` löst über diese Menge.
- **Treffer-Feedback:** `crack_hit`-Signal (mit `hits_done`, `hits_needed`, `broken`, `auto`) → GameScreen spielt
  `crack_hit.wav` (Pitch steigt pro Hit, Auto leiser), Screen-Shake `11 + 4*hits_done`, Flash, Konfetti, Hint-Label;
  View: Crack-Decal wächst (3 Stufen), Kisten-Jolt, Pop-Scale, Ring 1,7×. Bruch → `_explode()` + `crack_found`.
- **Shop nur im Spiel:** SHOP-Button in der unteren Reihe (neben Sonar/Frost/AI Tip) öffnet `ShopPanel` in `_fx`;
  `_shop_open` pausiert Timer & Auto-Clicker in `game.gd._process`. Kein Workshop-Screen im Menü.
- **Auto-Clicker:** `GameState.AUTOCLICKER_UNLOCK_LEVEL = 20` (`autoclicker_unlocked(crate)` prüft `max(max_unlocked, crate)`),
  Preis 60 × 1,65^Lv, Intervall `max(0,28 s, 1,5 s × 0,84^(Lv−1))`; im Spiel alle Intervall Sekunden `crate3d.auto_hit()`
  (trifft `crack_id` direkt, gleiche Effekte, Kennzeichnung `auto` / `AUTO HIT! x/y`).
- **Items:** `sonar` (Solver markiert beste Probe), `frost` (+20 s); `tip` ist frei (LLM/Coach); `trick` wurde entfernt.
- **Look:** Candy/Pastell (Pink→Violett→Cyan), weiße Karten, glänzende Materialien, dicke Konturen, englische Default-Sprache.
  Fonts: Titan One (Display/Buttons), Varela Round (Body), DejaVu Sans als Fallback für ★☆.

## Struktur
- `scripts/game_state.gd` — Autoload: Save (`user://save.json`), Splitter, Items (`sonar`, `frost`), Idle (`automat`, `value`,
  `offline`, `autoclicker`), `combo`, `madness_multiplier()`, `madness_tier()`, `autoclicker_interval()`, `autoclicker_unlocked()`,
  `upgrade_price()` (Wachstum 1,65 für Auto-Clicker, sonst 2,0), `play_sfx(name, pitch, vol_db)`, Settings (`lang`, `music`, `sfx`, `llm`).
  **Musik global:** persistenter `AudioStreamPlayer` in `_setup_music()`/`update_music()` — nie pro Screen anlegen.
- `scripts/level_generator.gd` — nur `type="crack"`: grid (2/3/4), Zufallsfläche 0..5, `hits`, `limit = max(14, 38 - level*0.5) + (hits-1)*4.5`,
  `hits_for_level()`, `stars_for()`, `reward_for()`.
- `scripts/crack_crate.gd` — `FACES` (6), Zell-IDs `face*grid² + v*grid + u`, `probe()` (Info), `strike()` (Hit/Bruch),
  `is_revealed()`, `is_solved()`, `candidate_ids()` (= alle Zellen), `label_for()` → `Loc.t("hint_N")`, `color_for()`.
- `scripts/hint_ai.gd` — Minimax-Partitionierung über `crate.candidate_ids()`; `best_probe()`, `consistent_cells()`.
- `scripts/crate_library.gd` — GLB-Lader + deterministische Modellwahl (`index_for_level`), `count()`, `name_of()`.
- `scripts/crate3d_view.gd` — 3D-Kiste: GLB-Modell in Mesh-Pivots + Trimesh-`StaticBody3D` (Layer 1), AABB-Zentrierung;
  Drag rotiert (`yaw`/`pitch`, Clamp ±1.5, Trägheit), Tap (`_pointer_up` ohne Drag) → `_tap()` → Physik-Raycast
  (`_camera.get_world_3d().direct_space_state`, Fallback AABB-Slab) → `_cell_from_local()` → `_apply_strike()`;
  `auto_hit()`; `_reveal_crack()`/`_update_crack_quad()`/`_surface_point_for_cell()`; `jolt()`; `_explode()` (Bauteile 0,45 s
  fliegen, dann fallen/schrumpfen bis 0,95 s); `show_sonar()`; `set_madness()` nur Glow. KEIN Autospin.
- `scripts/shop_panel.gd` — `ShopPanel(crate_number)`: Overlay in `_fx`, Header (Titel, Balance, CLOSE), Scroll mit
  Auto-Clicker-Panel (gesperrt bis Kiste 20 → „Unlocks at crate 20“), Tools (Sonar/Frost), Auto-Cracker (Kasse/COLLECT,
  Ausbau automat/value/offline); `_buy_upgrade`/`_buy_item`/`_on_collect`, `closed`-Signal.
- `scripts/screens/game.gd` — Clicker-Flow: `_stage` pro Kiste, `_fx` (z_index 10, wird für Input-Picking ans Ende
  der Geschwisterliste geschoben) für Shop/Fail/Celebrate/Konfetti; Items-Reihe `["sonar","frost","tip","shop"]`;
  `_process` pausiert bei `_shop_open`, Auto-Clicker-Timer (`_auto_t`), Madness-Chaos, Zeit → Timeout;
  `_on_crack_hit()`/`_on_solved()`/`_celebrate()`/`_on_timeout()`/`_fail_overlay()`.
- `scripts/screens/menu.gd` — Maskottchen-Logo (`assets/logo_mascot.png`, TextureRect ohne Shader), Tagline, Balance,
  PLAY/CONTINUE, Madness-Tier, SETTINGS. Kein Workshop-Button.
- `scripts/screens/settings.gd` — Sprache EN/DE, Audio-Toggles (Musik global, SFX), optionaler KI-Coach, Reset.
- `scripts/loc.gd` — EN/DE-Wörterbuch (`Loc.t`), Default `en`.
- `scripts/menu3d.gd` — `MenuCrateField`: Candy-Gradient + SubViewport mit 18–46 rotierenden Kisten aus `CrateLibrary`,
  Kugeln, Explosionen/Respawn nach `madness_tier()`.
- `scripts/ui_kit.gd`, `scripts/juice_button.gd`, `scripts/main.gd` — Candy-UI, Button-Feder, Router/Theme/Sparkles.
- `scripts/screens/workshop.gd`, `scripts/level_select.gd`, `scripts/rhythm_*`, `scripts/stop_*`, `scripts/lock_view.gd` existieren NICHT mehr.
- `tests/test_core.gd` — Headless-Tests (85 Checks: Generator, Multi-Hit/Strike-Flow, Solver ≤ 10 Proben, Sterne/Reach,
  Madness, Idle/Save, Auto-Clicker-Preis/Intervall/Unlock), `quit(1)` bei Fail.

## Plattform-Ziele
Android zuerst (debug-keystore `~/.android/debug.keystore`), danach Windows/Linux/Steam. Renderer: `mobile`.
