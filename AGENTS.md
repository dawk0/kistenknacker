# Kistenknacker — Agent-Leitfaden

## Engine & Version
- **Godot 4.8.stable** (official build, `~/.local/bin/godot`). Genau diese Version: Export-Templates in
  `~/.local/share/godot/export_templates/4.8.stable/` müssen matchen.
- **GDScript**, kein C#/.NET. Kein `godot-mono`.

## Arbeitsweise für KI-Agents
- **Skripte (`.gd`):** frei schreiben/ändern. GDScript 4.x-Syntax, `class_name` + `preload()` statt
  globaler Klassennamen in Headless-Tests (`-s` lädt keine Autoloads).
- **Szenen (`.tscn`):** VORSICHT. Komplexe Szenen-Layouts (Anchors, Container, Themes) klickt man besser
  selbst im Godot-Editor zusammen. In diesem Projekt gilt: **UI wird komplett aus GDScript gebaut**
  (`scripts/screens/*.gd`), es gibt nur eine minimale `scenes/main.tscn`. `.tscn` nur dann anfassen,
  wenn die Änderung trivial (ein Node, ein Script-Pfad) und per Headless-Import verifizierbar ist.
- **`export_presets.cfg`:** nicht von Hand umbauen, außer die exports verifizieren es (`godot --headless
  --export-release ...`). Falsche Keys erzeugen Warnungen, brechen aber nicht — totgeschriebene Keys
  trotzdem vermeiden.
- **Button-Sounds:** `UIKit.button()` erzeugt `JuiceButton` und spielt automatisch `click` über
  `GameState.play_sfx`. Keine doppelten Klick-Sounds in Screens einbauen.

Hinweis 3D: Änderungen an `crate3d_view.gd`/`menu3d.gd` nur mit echtem Renderer prüfen (X11/Wayland-Display,
z. B. temporäres Harness-Scene via `DISPLAY=:0 godot --path . res://tests/_shot.tscn`, danach löschen) —
Headless rendert kein SubViewport. Temp-Harness vor jedem Commit entfernen.
**Godot 4.8-Falle:** `SubViewport.world_3d` ist `null` (auch mit `own_world_3d = true`). Für Physik-Raycasts
immer `_camera.get_world_3d().direct_space_state` bzw. `viewport.find_world_3d()` nutzen.
**Texte:** UI-Standardsprache ist **Englisch**; alle sichtbaren Strings laufen über `Loc.t(key[, args])`
(`scripts/loc.gd`, Arrays `[en, de]`, Settings `GameState.settings["lang"]`, `GameState.set_language()`).
Neue Strings immer in EN **und** DE eintragen; keine deutschen Literale in Screens/Views.
**Kisten-Modelle:** 25 prozedurale GLBs in `assets/crates/` (+ `manifest.json`), erzeugt von
`tools/blender/build_crates.py` (Blender headless: `blender --background --factory-startup --python tools/blender/build_crates.py`).
GLBs/manifest nicht von Hand editieren — Generator ändern. Laden/Auswahl über `scripts/crate_library.gd`
(`CrateLibrary.instantiate(idx)`, First-Person-Demo-Modelle für Kiste 1–5: present, santa, wooden, weapon_box, medic).
**Logo/Icons (VHS / Hotline Miami):** `assets/logo_wordmark.svg/.png`, `assets/icon.svg`, `assets/icon_512.png`,
`assets/icon.ico`, `assets/launcher_icons/*.png` werden von `tools/logo/build_logo.py` (Titan-One-Glyphen via
fontTools → SVG-Pfade) + `tools/logo/render.sh` (rsvg-convert/magick) erzeugt. Nicht von Hand editieren —
Generator/Render-Skript ändern und neu laufen lassen: `python3 tools/logo/build_logo.py && bash tools/logo/render.sh`.
Menü-Titel ist `TextureRect` mit `shaders/vhs_logo.gdshader` (RGB-Split, Scanlines, Tracking-Bar, Glitch-Bänder),
keine Text-Labels mehr. Icons sind in `project.godot` (`config/icon`) und `export_presets.cfg`
(Windows `application/icon`, Android `launcher_icons/*`) verdrahtet.

## Verifikation (vor jedem "fertig")
```bash
cd ~/Projekte/Kistenknacker
~/.local/bin/godot --headless --import .          # Import-Fehler/Script-Parse-Fehler
~/.local/bin/godot --headless --path . -s res://tests/test_core.gd   # Logik-Tests (67 Checks)
~/.local/bin/godot --headless --path . --export-debug "Android" build/android/Kistenknacker-debug.apk
```
Kein Runtime-Check per GUI nötig, aber nach visuellen Änderungen einmal `godot --path .` anwerfen und
Screenshot machen.

## Design-Leitplanken
- **Kein Level-Menü / keine Level-Liste.** Endloser Kisten-Flow: eine Kiste pro Screen, Kistennummer nur
  klein im Header. Kiste erledigt → Feier (1,3 s, Overlay-frei) → nächste Kiste wird in-place per
  `_start_crate(next)` in `scripts/screens/game.gd` aufgebaut.
- **Fortschritt = Madness.** `GameState.combo` (3-Sterne-Serien) → `madness_multiplier()` (x1…x8) und
  `GameState.madness_tier()` (alle 4 Kisten, max 8) speisen Menü-Chaos, explodierende Menü-Kisten,
  Hintergrund-Sparkles und Mega-Explosionen.
- **Look:** Candy/Pastell (Pink→Violett→Cyan), weiße Karten, glänzende Materialien, dicke Konturen
  (Label-Outline via Theme = weiß; für Text über bunten Flächen `_thick_outline()` mit `UIKit.INK`).
  Fonts: Titan One (Display/Buttons), Varela Round (Body), DejaVu Sans als Fallback für ★☆.
- **Riss-Kiste:** Riss bleibt **verborgen**; kein großes Quadrat — das ganze 3D-Modell ist antippbar,
  Hinweis erscheint als Label3D am Trefferpunkt. Zellen sind anfangs groß (2×2 pro Fläche).
- **Sprache:** Englisch ist Default; Deutsch nur über Settings-Toggle.

## Struktur
- `scripts/game_state.gd` — Autoload `GameState`: Save (user://save.json), Splitter, Items (`sonar`, `frost`, `trick`), Idle-Automat, `combo`, `madness_multiplier()`, `madness_tier()`, `play_sfx(name, pitch, vol_db)`, Settings (`music`, `sfx`, `llm`). **Musik global:** `_setup_music()`/`update_music()` halten einen persistenten `AudioStreamPlayer` — nie Musik pro Screen anlegen (Settings-Toggle ruft `update_music()`).
- `scripts/level_generator.gd` — deterministische Kisten-Generierung (Seed = f(N)) + Sternchen-/Reward-Mathe. Typen: `crack`, `rhythm`, `stop` (Level 1–3 immer `crack`).
- `scripts/crack_crate.gd` — 3D-Riss-Kiste: 6 Flächen × n×n (n=2 bei Kiste 1–15, 3 bis 47, dann 4), Zell-IDs `face*n*n + v*n + u`, Feedback-Level 0..4 aus 3D-Abstand (`FACES`: n/r/u-Achsen), `label_for()` → `Loc.t("hint_N")`.
- `scripts/crate_library.gd` — GLB-Lader + deterministische Modellwahl pro Kistennummer (`index_for_level`), `count()`, `name_of()`.
- `scripts/loc.gd` — Lokalisierung EN/DE (`Loc.t`, `GameState.set_language`), Default `en`.
- `scripts/rhythm_crate.gd` — Klopf-Kiste: `seq`, `progress`, `push(choice)` → `{correct, done, reset}`.
- `scripts/stop_crate.gd` — Zeiger-Kiste: `zones`, `pointer`, `advance(delta, time_scale)`, `stop()` → `{hit, done, hits, rounds}`.
- `scripts/hint_ai.gd` — lokaler Solver (Minimax-Partitionierung) für Sonar/KI-Tipp.
- `scripts/llm_coach.gd` — optionaler OpenAI-kompatibler LLM-Endpunkt (Ollama default), offline Fallbacks.
- `scripts/crate3d_view.gd` — 3D-Kiste: GLB-Modell aus `CrateLibrary` zerlegt in einzelne Mesh-Pivots (+ Trimesh-`StaticBody3D` auf Layer 1 für Physik-Raycast), AABB-Zentrierung, Drag rotiert (`yaw`/`pitch`, Clamp ±1.5, Trägheit), Tap = `_tap()` → Physik-Raycast über `_camera.get_world_3d().direct_space_state` (Fallback AABB-Slab) → `_cell_from_local()` → `crate.probe(id)`; Label3D + Ring am Modell (`_clear_hints()` beim Explodieren), `_explode()` (Bauteile fliegen 0.45 s, fallen/drehen/schrumpfen bis 0.95 s auf 0.01), `set_madness(true)` = Autospin + Regenbogen-Korpus, `show_sonar(id)` = Ring + Label3D.
- `scripts/rhythm_view.gd` / `scripts/stop_view.gd` — UI der neuen Kistentypen (State-Machine in `_process`, kein `await` in Views). `StopView` zeichnet selbst per `draw`-Signal → **jeden Frame** `_bar.queue_redraw()` in `_process` (nicht an `running` koppeln, sonst friert der Zeiger optisch ein).
- `scripts/menu3d.gd` — `MenuCrateField`: Candy-Gradient (2D) + transparentes SubViewport 540×960; 18–46 rotierende Kisten aus `CrateLibrary` (Modelle + Bonbon-Farbtönung), Kugelzahl, Tempo und Explosionsfrequenz skalieren mit `GameState.madness_tier()`; Fragmente + Respawn.
- `scripts/lock_view.gd` existiert NICHT mehr (Zahlenschloss wurde entfernt). Ebenso `screens/level_select.gd`.
- `scripts/juice_button.gd` — `JuiceButton`: sanftes Squeeze/Stretch-Wippen + Druck-Feder.
- `scripts/ui_kit.gd` — Candy-UI: `panel()` (`candy_box`), `button()` (Pill + 3D-Lippe + JuiceButton + Klick-SFX), `label()`/`display_label()`, `font_body()`/`font_display()` (mit DejaVu-Fallback), `toggle_icon(on)`.
- `assets/crates/*.glb` — 25 selbstgebaute Kisten-Modelle (Blender-Generator `tools/blender/build_crates.py`) + `manifest.json`.
- `assets/logo_wordmark.svg/.png`, `assets/icon*.{svg,png,ico}`, `assets/launcher_icons/*.png` — VHS-Logo + Icons (Generator `tools/logo/build_logo.py`, Rasterung `tools/logo/render.sh`).
- `shaders/vhs_logo.gdshader` — VHS-Effekt für das Menü-Logo.
- `assets/music/menu_loop.ogg` — Menü-Musik, CC0 (MintoDog „Neon sign Circuit [Remake]", 145 BPM).
- `assets/sfx/*.wav` — prozedurale SFX (tap, click, powerup, win, wrong, crack).
- `assets/fonts/` — Titan One, Varela Round (OFL), DejaVu Sans (Fallback) + Lizenztexte.
- `scripts/screens/` — `menu.gd` (VHS-Logo, SPIELEN/WEITER · KISTE N), `game.gd` (endloser Flow; `_stage` pro Kiste, `_fx` mit z_index 10 für Feier/Explosionen/Overlay, wird für Input-Picking ans Ende der Geschwisterliste geschoben — Godot ignoriert z_index beim GUI-Picking —; Feier 1,12 s, dann `_start_crate(next)`), `workshop.gd`, `settings.gd`.
- `tests/test_core.gd` — Headless-Tests, `quit(1)` bei Fail.

## Plattform-Ziele
Android zuerst (debug-keystore `~/.android/debug.keystore`), danach Windows/Linux/Steam. Renderer: `mobile`.
