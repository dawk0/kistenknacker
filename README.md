# Kistenknacker

Candy-buntes 2D/3D-Puzzle-/Idle-Spiel mit **Godot 4.8** (GDScript), **25 in Blender prozedural gebaute 3D-Kisten-Modelle** (Present mit Schleife, Santa-Hut, Holzlatte, Waffenkiste, Medic-Kit, Tresor, Truhe, Neon, TNT, Kristall, Mystery …) — TikTok-Dopamin inGame-Form: **eine Kiste nach der anderen, kein Level-Menü**. Kiste erledigt → sie explodiert in ihre einzelnen Modell-Bauteile → die nächste Kiste ploppt automatisch rein. Schnell = 3 Sterne = **COMBO → MADNESS**: alles explodiert, Splitter-Multiplikator bis **x8**, und der Fortschritt macht auch das Menü immer chaotischer. **UI-Standardsprache: Englisch**, Deutsch per Toggle in den Einstellungen.

Ziele: **Android zuerst**, danach Windows/Linux/Steam.

## Eindruck

| Menü | Riss-Kiste (Present, Probe) | Explosion | Nächste Kiste (Santa) | Einstellungen |
|---|---|---|---|---|
| ![Menü](docs/screenshots/menu.png) | ![Riss-Kiste](docs/screenshots/probe.png) | ![Explosion](docs/screenshots/explode.png) | ![Santa](docs/screenshots/santa.png) | ![Einstellungen](docs/screenshots/settings.png) |

| Klopf-Kiste | Zeiger-Kiste | Chaos-Menü (MADNESS) | Werkstatt |
|---|---|---|---|
| ![Klopf-Kiste](docs/screenshots/rhythm.png) | ![Zeiger-Kiste](docs/screenshots/stop.png) | ![Chaos-Menü](docs/screenshots/chaos.png) | ![Werkstatt](docs/screenshots/workshop.png) |

Alle 25 Modelle: `docs/screenshots/models.png` (Kontaktbogen aus dem Renderer).

## Spielprinzip — endloser Kisten-Flow

- **Kein Level-Menü:** „SPIELEN / WEITER · KISTE N" wirft dich direkt in die nächste Kiste. Die Kistennummer steht nur klein oben („KISTE 12 · COMBO 3").
- **Nächste Kiste kommt automatisch:** Kiste geknackt → Explosion (Planken fliegen, drehen, fallen und schrumpfen bis zum Schluss), Sterne & Splitter ploppen auf (ca. 1,1 s) → nächste Kiste erscheint mit Pop-in. Kein Screen-Wechsel, kein Klick nötig.
- **3 Kistentypen, komplett unterschiedlich:**
  | Typ | Mechanik |
  |---|---|
  | **Riss-Kiste (3D)** | Eines von 25 Blender-Modellen, frei per Drag (Touch/Maus) drehbar mit Trägheit. Antippen trifft per Physik-Raycast die Modellgeometrie und ordnet den Treffer einer verborgenen Rasterzelle zu (6 Flächen; 2×2 bei Kiste 1–15 = Viertel der Fläche, später feiner 3×3/4×4): `HEISS` / `WARM` / `KUEHL` / `EISKALT` als schwebendes 3D-Label am Modell. Die Riss-Zelle sprengt das Modell in seine einzelnen Bauteile (fliegen, taumeln, fallen, schrumpfen). Der Riss ist absichtlich nicht bemalt. |
  | **Klopf-Kiste (Simon)** | 4 Candy-Pads spielen eine Sequenz (3–8 Töne, jeder Ton eigene Tonhöhe). Nachklopfen! Falscher Ton = −5 s und Sequenz von vorn. |
  | **Zeiger-Kiste (Timing)** | Pendelnder Zeiger über einer Candy-Leiste, 2–4 Runden mit schneller werdendem Zeiger. Immer in der bunten Zone `STOPP!` drücken. Daneben = −4 s. |
- **Sterne:** ≤ 50 % der Zeit = ★★★, ≤ 80 % = ★★, sonst ★.
- **COMBO → MADNESS:**
  - 3-Sterne-Kiste erhöht den **Combo**; 1 Stern oder Timeout setzt ihn auf 0.
  - Ab Combo 2: **MADNESS** — Splitter-Multiplikator `x(1+Combo)` (max **x8**). Während einer Madness-Kiste: Regenbogen-Flashs, Dauer-Konfetti, 3D-Kiste dreht sich von selbst und pulsiert in Regenbogenfarben, Herzschlag-Screen-Shake.
  - Jede Madness-Kiste UND jede 5. Kiste zündet **„ALLES EXPLODIERT!"**: 18+ Bonbon-Kisten fliegen gleichzeitig über den Screen, 4 Konfetti-Bursts, fetter Shake.
- **Fortschritt = Madness:** `GameState.madness_tier()` steigt alle 4 Kisten (max Tier 8). Im Menü heißt das: mehr Kisten (18 → 46), mehr Bonbon-Kugeln, schnellere Rotation und ab Tier 1 **explodieren laufend Kisten** in fliegende Bonbon-Fragmente und ploppen woanders neu auf. Auch der Hintergrund-Sparkle-Regen skaliert.
- **Items:** Sonar (markiert die KI-berechnete beste Prüfstelle der Riss-Kiste), Frost (+20 s), **Trick** (Klopf-Kiste klopft den Rest selbst / Zeiger-Kiste: 5 s Zeitlupe).
- **Werkstatt / Idle:** Knack-Automat produziert Splitter pro Minute (auch offline), Ausbaustufen für Rate, Wert und Offline-Kappe.

## KI

1. **Prozedurale Kisten-KI** (`scripts/level_generator.gd`): deterministisch aus der Kistennummer (Seed), endlos; wählt Typ und Schwierigkeit (Raster, Sequenzlänge, Runden, Zonenbreite, Zeitlimit).
2. **Lokaler Solver** (`scripts/hint_ai.gd`): Minimax-Partitionierung der Kandidaten für die 3D-Riss-Kiste (Sonar-Item / KI-Tipp).
3. **Optionaler LLM-Coach** (`scripts/llm_coach.gd`): OpenAI-kompatibler Endpunkt (Default lokales Ollama `http://127.0.0.1:11434/v1/chat/completions`) für Sprüche und Tipps. **Ohne Endpunkt komplett offline spielbar** (Fallback-Texte). Einstellungen in der App.

## Flashy, Candy & Audio

- **VHS-Logo (Hotline-Miami-Style):** Menü-Titel ist eine 1200×700-Titelkarte — Neon-Pink/Cyan-Rahmen, Scanlines, RGB-Ghosts, geknackte Present-Kiste im gelben Starburst zwischen „KISTEN" (creme/weiß) und „KNACKER" (gelb/orange), „PLAY ▶"/„● SP"-OSD, Pegelbalken. Im Menü läuft ein VHS-Shader (`shaders/vhs_logo.gdshader`: RGB-Split, Tracking-Bar, Scanlines, Flackern, kurze Glitch-Bänder). App-Icon + Windows-EXE-Icon + Android-Launcher/Adaptive-Icons aus derselben Familie.
- **Candy-Look:** Pastell-Gradient (Pink → Violett → Cyan) mit schwebenden Sparkles, weiße Karten mit Bonbon-Rand & Schatten, glänzende Plastik-Kisten (niedrige Roughness, Rim-Light, Emission), Sticker-Schrift mit Kontur.
- **Fonts (SIL OFL 1.1, in `assets/fonts/`):** *Titan One* für Titel/Buttons, *Varela Round* für Fließtext, *DejaVu Sans* (Fallback, nur für ★☆).
- **Buttons:** Pill-Optik mit 3D-Lippe (farbiger Schatten unten, weißer Rand), wiggleln sanft per Squeeze/Stretch auf und ab (≈ 2 %) und drücken sich beim Klick zusammen; Klick-Sound.
- **3D-Menühintergrund:** Candy-Gradient + transparentes SubViewport mit 18–46 rotierenden Kisten-Modellen (bunte Presente, Holzkisten, Werkzeugkoffer …) + Bonbon-Kugeln; bei Fortschritt explodieren Kisten in Fragmente.
- **Musik (global):** „Neon sign Circuit [Remake]" von **MintoDog** (OpenGameArt, **CC0**, 145 BPM, loopbar) → `assets/music/menu_loop.ogg`. Läuft über alle Screens hinweg weiter (Menü, Einstellungen, Werkstatt, Spiel) und reißt beim Screen-Wechsel nicht ab. Schaltbar live unter *Einstellungen → Audio → Menü-Musik*.
- **Soundeffekte (prozedural synthetisiert, 100 % lizenzfrei, `assets/sfx/`):** `tap.wav` (Probe-Pop, Pitch je Temperatur/Ton), `crack.wav` (Kiste explodiert), `win.wav` (Jingle), `wrong.wav` (Fehlversuch/Timeout), `click.wav` (UI-Buttons), `powerup.wav` (Items). Schaltbar unter *Einstellungen → Audio*.
- **Juice:** Farb-Flash pro Prüfung, Screen-Shake, Konfetti-Bursts, Pop-Animation der 3D-Kiste, Pop-in der nächsten Kiste, Zeitbalken wechselt auf Rot, Candy-Dim statt Schwarz.

## 25 Kisten-Modelle (Blender → glTF → Godot)

- `tools/blender/build_crates.py` erzeugt mit **Blender 5.3.1** headless alle 25 Low-Poly-Modelle (je 10–47 Bauteile, damit die Explosion sichtbar in Einzelteile zerfällt; glatte Normalen, Principled-Materialien, Candy-Farben, EMISSIVE für Neon/Mystery/TNT) und exportiert sie als `assets/crates/<name>.glb` + `manifest.json`.
- Neu bauen: `blender --background --factory-startup --python tools/blender/build_crates.py`
- `scripts/crate_library.gd` lädt die GLBs, wählt deterministisch pro Kistennummer ein Modell (Kiste 1–5 zeigen Present, Santa, Holzkiste, Waffenkiste, Medic-Kit) und liefert die Instanz an `Crate3DView`.
- Die Modelle: `present, santa, wooden, weapon_box, medic, ammo, toolbox, safe, treasure, cardboard, milk_crate, icebox, pizza_box, gold, neon, toy_box, parcel, military, candy, tnt, briefcase, lockbox, lunchbox, crystal, mystery`.

## Logo & Icons (VHS / Hotline Miami)

- Generator: `tools/logo/build_logo.py` wandelt **Titan One** per fontTools in SVG-Pfade um (kein `<text>`) und baut die Wortmarke + Icons komplett prozedural (gradients, Starburst, Present-Kiste, Scanlines, OSD).
- Rasterung: `tools/logo/render.sh` (rsvg-convert + ImageMagick) → PNG/ICO.
- Outputs: `assets/logo_wordmark.svg/.png` (Menü, 1200×700), `assets/icon.svg` + `assets/icon_512.png` (Projekt-/App-Icon, 512), `assets/icon.ico` (Windows-EXE), `assets/launcher_icons/{main_192x192,adaptive_foreground_432x432,adaptive_background_432x432}.png` (Android).
- Menü: `scripts/screens/menu.gd` zeigt das Logo als `TextureRect` mit `shaders/vhs_logo.gdshader`; die Einstellungen in `export_presets.cfg` (`application/icon`, `launcher_icons/*`) zeigen auf dieselben Dateien.
- Neu bauen: `python3 tools/logo/build_logo.py && bash tools/logo/render.sh`

## Toolchain (CachyOS, user-space installiert)

| Komponente | Pfad |
|---|---|
| Godot 4.8.stable | `~/.local/bin/godot` (Symlink `godot4`) |
| Export-Templates | `~/.local/share/godot/export_templates/4.8.stable/` |
| JDK 17 (Temurin) | `~/.local/opt/jdk-17.0.21.1+2` |
| Android SDK | `~/Android/Sdk` (Platform 35/36, Build-Tools 35/36/36.1, platform-tools) |
| Debug-Keystore | `~/.android/debug.keystore` (Alias `androiddebugkey`, Pass `android`) |
| Godot-Editor-Settings | `~/.config/godot/editor_settings-4.8.tres` |
| Godot-MCP | via `o2ctl mcp mount godot --env GODOT_PATH=~/.local/bin/godot -- npx -y @coding-solo/godot-mcp` |
| Blender | `blender` (5.3.1, System-Install — nur zum Neubauen der Kisten-Modelle nötig) |

## Bauen & Testen

```bash
cd ~/Projekte/Kistenknacker

# Logik-Tests (headless, 67 Checks)
~/.local/bin/godot --headless --path . -s res://tests/test_core.gd

# Import / Parse-Check
~/.local/bin/godot --headless --import .

# Exporte
~/.local/bin/godot --headless --path . --export-release "Linux" "$PWD/build/linux/Kistenknacker.x86_64"
~/.local/bin/godot --headless --path . --export-release "Windows Desktop" "$PWD/build/windows/Kistenknacker.exe"
~/.local/bin/godot --headless --path . --export-debug "Android" "$PWD/build/android/Kistenknacker-debug.apk"

# Editor öffnen
~/.local/bin/godot --path . -e
```

Android-Gerät/Emulator:

```bash
~/Android/Sdk/platform-tools/adb install -r build/android/Kistenknacker-debug.apk
~/Android/Sdk/platform-tools/adb shell am start -n com.dawko.kistenknacker/com.godot.game.GodotApp
```

## Steuerung

- **Riss-Kiste:** Kiste ziehen = im 3D-Raum drehen (Trägheit); Planke antippen = prüfen.
- **Klopf-Kiste:** Pads antippen in der Reihenfolge, in der sie aufleuchten.
- **Zeiger-Kiste:** `STOPP!` drücken, wenn der Zeiger in der gelben Zone ist.
- Buttons unten: Sonar / Frost / Trick / KI-Tipp; oben links `MENÜ`.

## Projektstruktur

```
project.godot                 Godot-Konfiguration (720x1280 Portrait, mobile Renderer, Autoload GameState)
export_presets.cfg            Linux / Windows Desktop / Android
scenes/main.tscn              einzige Szene (minimal, Root mit scripts/main.gd)
assets/crates/*.glb           25 Blender-Kisten-Modelle + manifest.json (generiert, nicht von Hand editieren)
assets/logo_wordmark.svg/.png VHS-Menü-Logo (1200x700, generiert von tools/logo/build_logo.py)
assets/icon.svg, icon_512.png, icon.ico  App-/Projekt-/Windows-Icon
assets/launcher_icons/*.png   Android-Launcher-Icons (main 192, adaptive foreground/background 432)
shaders/vhs_logo.gdshader    VHS-Effekt fürs Menü-Logo (RGB-Split, Scanlines, Tracking-Bar, Glitch-Bänder)
assets/music/menu_loop.ogg    Menü-Musik (CC0, MintoDog — "Neon sign Circuit [Remake]", 145 BPM)
assets/sfx/*.wav              prozedural generierte Soundeffekte (tap, click, powerup, win, wrong, crack)
assets/fonts/                 Titan One, Varela Round (OFL) + DejaVu Sans (Fallback für ★☆)
scripts/
  game_state.gd               Autoload: Save (user://save.json), Splitter, Items, Idle-Automat, Combo, Madness-Tier, globale Musik, SFX-Player
  level_generator.gd          Kisten-Generierung (crack/rhythm/stop), Sternchen-/Reward-Mathe
  crack_crate.gd              3D-Riss-Kisten-Logik (6 Flächen × n×n, Zell-IDs, Distanz-Feedback)
  crate_library.gd            lädt die 25 GLBs, Modellwahl pro Kistennummer
  loc.gd                      Lokalisierung EN (default) / DE — alle UI-Strings über Loc.t(key[, args])
  rhythm_crate.gd             Klopf-Kisten-Logik (Sequenz-Push, Reset)
  stop_crate.gd               Zeiger-Kisten-Logik (Pendel, Zonen, Runden)
  hint_ai.gd                  lokaler Solver (Minimax-Partitionierung; Sonar, KI-Tipp)
  llm_coach.gd                optionaler OpenAI-kompatibler LLM-Coach
  crate3d_view.gd             3D-Kiste (GLB-Modell) im SubViewport: Drag-Rotation, Physik-Raycast-Tap, Label3D-Hinweise, Explode in Modellbauteile, Madness-Spin
  rhythm_view.gd              Klopf-Kisten-UI (4 Candy-Pads, Playback-State-Machine, Trick-Auto)
  stop_view.gd                Zeiger-Kisten-UI (Candy-Leiste, Zeiger, STOPP-Button, Zeitlupe)
  menu3d.gd                   MenuCrateField: Candy-Gradient + 3D-Kisten/Kugeln, Explosionen & Chaos nach Fortschritt
  juice_button.gd             Button mit Squeeze/Stretch-Wippen + Druck-Feder
  ui_kit.gd                   Candy-UI: Karten, Pill-Buttons, Fonts, Toggle-Icons, Styleboxen
  main.gd                     Router/Theme/Toast/Gradient-Hintergrund/Sparkles
  screens/                    menu, game (endloser Flow), workshop, settings (UI komplett in GDScript gebaut)
tests/test_core.gd            Headless-Tests
tools/blender/build_crates.py Blender-Generator für die 25 Kisten-Modelle (GLB-Export)
tools/logo/build_logo.py      VHS-Logo/Icon-Generator (Titan-One-Glyphen → SVG-Pfade, Present, Starburst, Scanlines)
tools/logo/render.sh          SVG → PNG/ICO-Rasterung (rsvg-convert, ImageMagick)
AGENTS.md / CLAUDE.md         Agent-Leitfaden (Godot-Version, GDScript, .tscn-Vorsicht, Blender-Pipeline)
```

## Save & Reset

Save unter `user://save.json` (`~/.local/share/godot/app_userdata/Kistenknacker/save.json`): Splitter, Sterne, nächste Kiste (`max_unlocked`), Combo, Items, Idle, Settings inkl. `lang` (`en` default, `de` optional). Reset in der App: *Einstellungen → Fortschritt zurücksetzen*.

## Credits / Lizenzen

- Musik: **„Neon sign Circuit [Remake]"** von **MintoDog** — CC0 1.0 (Public Domain), Quelle: <https://opengameart.org/content/neon-sign-circuit-remake> (Original `neon_sign_circuit_remake_bpm145.ogg`, unverändert als `assets/music/menu_loop.ogg`).
- Fonts: **Titan One** (Rodrigo Fuenzalida) und **Varela Round** unter SIL Open Font License 1.1; **DejaVu Sans** unter DejaVu/Bitstream-Vera-Lizenz (Lizenztexte in `assets/fonts/`).
- Soundeffekte: selbst synthetisiert (Python-Skript, keine Fremdaufnahmen), daher keine Lizenzbindung.
- Engine: Godot Engine 4.8 (MIT).
- Grafik: alle 25 Kisten-Modelle selbst mit Blender 5.3.1 prozedural erzeugt (`tools/blender/build_crates.py`), Logo/Icons selbst generiert (`tools/logo/build_logo.py`; Schriftglyphen aus Titan One, OFL), keine externen Art-Assets; UI-Icons/Partikel zur Laufzeit.

## Roadmap-Ideen

- Launcher-Icons (adaptive Icons), Release-Keystore + AAB für Play Store
- Weitere Kistentypen (z. B. Wackel-/Schüttel-Kiste), prozedurale SFX-Varianten, tägliche Kisten, Prestige-Layer im Idle-Teil
- Steamworks-Anbindung (Achievements, Cloud-Saves) für Windows/Linux
