# Kistenknacker

Candy-buntes 3D-Clicker-/Idle-Spiel mit **Godot 4.8** (GDScript) und **25 in Blender prozedural gebauten Kisten-Modellen** — **eine Kiste nach der anderen, kein Level-Menü**. Offizielles Logo: das Maskottchen mit Waschbär, Vorschlaghammer und geknackter Kiste („KISTEN" / „KNACKER").

Ziele: **Android zuerst**, danach Windows/Linux/Steam. **UI-Standardsprache: Englisch**, Deutsch per Toggle in den Einstellungen.

## Eindruck

| Menü | Riss-Kiste (Crack Stufe 2) | Treffer-Feedback | Fehltreffer-Hinweis |
|---|---|---|---|
| ![Menü](docs/screenshots/menu.png) | ![Riss-Kiste](docs/screenshots/crack.png) | ![Treffer](docs/screenshots/hit.png) | ![Hinweis](docs/screenshots/probe.png) |

| Explosion | Shop (ab Kiste 20) | Shop gesperrt | 
|---|---|---|
| ![Explosion](docs/screenshots/explode.png) | ![Shop](docs/screenshots/shop.png) | ![Shop gesperrt](docs/screenshots/shop_locked.png) |

## Spielprinzip — Clicker-Kisten-Flow

- **Kein Level-Menü:** „PLAY / CONTINUE · CRATE N" wirft dich direkt in die Kiste. Kistennummer und Combo stehen nur klein oben.
- **Eine Kiste pro Screen, immer Riss-Kisten:** 3D-Modell aus 25 Blender-GLB-Varianten (Present, Santa, Holzkiste, Waffenkiste, Medic-Kit, Tresor, Truhe, Neon, TNT, Kristall, Mystery …).
- **User dreht, nichts dreht von allein:** Drag (Touch/Maus) rotiert die Kiste mit Trägheit; **kein Autospin** (auch nicht im Madness-Modus). Kurzer Tap prüft, Drag rotiert.
- **Riss finden:** Der Riss sitzt verborgen auf einer von 6 Flächen (Raster 2×2 bei Kiste 1–15, 3×3 bis 47, danach 4×4). Ein Fehltreffer zeigt per Physik-Raycast auf die Modellgeometrie einen schwebenden Hinweis: `HOT` / `WARM` / `COOL` / `ICE COLD`.
- **Mehr Klicks als Progression:** Kiste 1–12 brauchen **1 Treffer** (crackt sofort), danach alle 12 Kisten +1 Treffer (Kiste 13: 2, Kiste 25: 3 … gedeckelt auf 10). Jeder Treffer auf die Riss-Zelle lässt ein **Crack-Decal** (3 Wachstumsstufen) an der getroffenen Stelle erscheinen, die Kiste ruckeln, den Screen shaken, Konfetti + Flash ploppen und spielt einen satten **`crack_hit`**-Impact (Pitch steigt pro Hit). Beim letzten Treffer zerfällt das Modell in seine Einzelteile → nächste Kiste ploppt automatisch (~1,1 s, kein Klick).
- **Sterne/Zeit:** Zeitlimit skaliert mit Kiste und Trefferzahl (`base + 4.5 s pro Zusatz-Hit`); ≤ 50 % = ★★★, ≤ 80 % = ★★, sonst ★. Timeout → AGAIN/MENU-Overlay (Zeit pausiert, während der Shop offen ist).
- **COMBO → MADNESS:** 3-Sterne-Serien erhöhen den Combo; ab Combo 2 gibt es **MADNESS** (Splitter-Multiplikator x(1+Combo), max **x8**, Regenbogen-Flashs, Dauer-Konfetti, Kisten-Glühen — ohne Autospin). Jede Madness-Kiste und jede 5. Kiste zündet **„ALLES EXPLODIERT!"** (Bonbon-Kisten, Konfetti-Bursts, Mega-Shake).
- **Fortschritt = Madness:** `GameState.madness_tier()` steigt alle 4 Kisten (max Tier 8); das Menü wird chaotischer (mehr Kisten/Kugeln, schneller, explodierende Kisten).
- **In-Game-Shop (SHOP-Button unten rechts, pausiert die Kiste):**
  - **Auto Clicker** — ab **Kiste 20** freigeschaltet (Basispreis 60, Preis ×1,65 pro Stufe). Trifft die Riss-Zelle automatisch im Intervall `1,5 s × 0,84^(Lv−1)` (min. 0,28 s), mit denselben Effekten (Crack, Jolt, `crack_hit`, Konfetti, Label `AUTO HIT! x/y`).
  - **Tools:** Sonar (markiert die per Minimax-Solver beste nächste Prüfstelle), Frost (+20 s). KI-Tipp ist frei.
  - **Auto-Cracker (Idle):** Kasse (offline gefüllt, COLLECT-Button), Ausbau für Rate (+0,5 Kisten/Min), Wert (+25 % pro Kiste) und Offline-Kappe (+1 h).
- **Items unten:** Sonar / Frost / AI Tip / SHOP.

## KI

1. **Prozedurale Kisten-KI** (`scripts/level_generator.gd`): deterministisch aus der Kistennummer (Seed), endlos; Raster, Riss-Fläche, Trefferzahl, Zeitlimit.
2. **Lokaler Solver** (`scripts/hint_ai.gd`): Minimax-Partitionierung über alle 6 Flächen × Raster (Sonar / KI-Tipp; max. 7 Proben in den Tests).
3. **Optionaler LLM-Coach** (`scripts/llm_coach.gd`): OpenAI-kompatibler Endpunkt (Default lokales Ollama) für Sprüche/Tipps; **komplett offline spielbar** (Fallback-Texte). Einstellungen in der App.

## Logo, Look & Audio

- **Logo (offiziell):** Maskottchen-Illustration (Waschbär mit Hammer, geknackte Kiste, „KISTEN" in Holz, „KNACKER" in Orange/Blau). Quelle `tools/logo/source.png`; `tools/logo/prepare_logo.py` entfernt den weißen Hintergrund per Flood-Fill, entfernt Schatten-/Staub-Inseln, schneidet zu → `assets/logo_mascot.png` (Menü, transparent). Daraus abgeleitet: `assets/icon_512.png`, `assets/icon.ico` (Windows-EXE), `assets/launcher_icons/{main_192x192,adaptive_foreground_432x432,adaptive_background_432x432}.png`. Verdrahtet in `project.godot` (`config/icon`) und `export_presets.cfg` (Windows `application/icon`, Android `launcher_icons/*`).
- **Candy-Look:** Pastell-Gradient (Pink → Violett → Cyan) mit Sparkles, weiße Karten mit Bonbon-Rand & Schatten, glänzende Plastik-Kisten (Roughness 0.2, Rim-Light), Sticker-Schrift mit Kontur.
- **Fonts (SIL OFL 1.1, `assets/fonts/`):** *Titan One* (Titel/Buttons), *Varela Round* (Body), *DejaVu Sans* (Fallback ★☆).
- **Buttons:** Pill mit 3D-Lippe, weißem Rand, sanftem Squeeze/Stretch-Wippen + Druck-Feder, Klick-Sound.
- **3D-Menühintergrund:** Candy-Gradient + SubViewport mit 18–46 rotierenden Kisten-Modellen + Bonbon-Kugeln; bei Fortschritt explodieren Kisten in Fragmente.
- **Musik (global):** „Neon sign Circuit [Remake]" von **MintoDog** (OpenGameArt, **CC0**, 145 BPM) → `assets/music/menu_loop.ogg`; läuft über alle Screens, live schaltbar (*Settings → Audio → Music*).
- **Soundeffekte (`assets/sfx/`):** `crack_hit.wav` (neuer Impact, synthetisiert via `tools/sfx/build_sfx.py`), `tap.wav` (Fehltreffer-Pop, Pitch je Temperatur), `crack.wav` (Explosion), `win.wav`, `wrong.wav`, `click.wav`, `powerup.wav`. Schaltbar unter *Settings → Audio → Sound effects*.
- **Juice:** Crack-Decal wächst, Kisten-Jolt, Screen-Shake, Farb-Flash, Konfetti, Pop-Scale, Feier-Overlay, Timeout-Overlay, Shop-Overlay.

## 25 Kisten-Modelle (Blender → glTF → Godot)

- `tools/blender/build_crates.py` erzeugt mit **Blender 5.3.1** headless alle 25 Low-Poly-Modelle (10–47 Bauteile für die Explosion) als `assets/crates/<name>.glb` + `manifest.json`.
- Neu bauen: `blender --background --factory-startup --python tools/blender/build_crates.py`
- `scripts/crate_library.gd` lädt die GLBs und wählt deterministisch pro Kistennummer (Kiste 1–5: Present, Santa, Holzkiste, Waffenkiste, Medic-Kit).
- Die Modelle: `present, santa, wooden, weapon_box, medic, ammo, toolbox, safe, treasure, cardboard, milk_crate, icebox, pizza_box, gold, neon, toy_box, parcel, military, candy, tnt, briefcase, lockbox, lunchbox, crystal, mystery`.

## Crack-Decals

- `tools/textures/build_crack_decals.py` erzeugt `assets/decals/crack_stage{1,2,3}.png` (192×192, transparent: dunkle Outline, gelber Riss, heller Kern, Abzweige/Splitter wachsen mit der Stufe).
- `Crate3DView._reveal_crack()` setzt ein kamerazugewandtes Billboard-Decal an die per 3×3-Raycast gefundene, tiefste Modell-Oberfläche der Riss-Zelle und hält es leicht in Kamerarichtung vor der Oberfläche (tiefengetestet → korrekt verdeckt bei Drehung). Neu bauen: `python3 tools/textures/build_crack_decals.py`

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
| Blender | `blender` (5.3.1, nur zum Neubauen der Kisten-Modelle) |
| Logo/Decal-Tools | Python 3 + Pillow + fontTools, `rsvg-convert`/ImageMagick (nur zum Neubauen der Assets) |

## Bauen & Testen

```bash
cd ~/Projekte/Kistenknacker

# Logik-Tests (headless, 85 Checks)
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

- **Riss-Kiste:** Kiste ziehen = im 3D-Raum drehen (nur der User, kein Autospin); antippen = prüfen. Treffer auf die Riss-Stelle zählen Hits (Crack wächst), Fehltreffer zeigen heiß/kalt.
- **SHOP-Button:** öffnet den In-Game-Shop (pausiert Timer & Auto-Clicker); **Auto Clicker** ab Kiste 20, Sonar/Frost, Auto-Cracker-Ausbau + Collect.
- **Sonar / Frost / AI Tip:** Items verbrauchen; KI-Tipp nutzt optional den LLM-Coach.

## Projektstruktur

```
project.godot                 Godot-Konfiguration (720x1280 Portrait, mobile Renderer, Autoload GameState, Icon)
export_presets.cfg            Linux / Windows Desktop / Android (Icons: ICO + Launcher/Adaptive PNGs)
scenes/main.tscn              einzige Szene (minimal, Root mit scripts/main.gd)
assets/logo_mascot.png        offizielles Maskottchen-Logo (transparent, 1024px) — Menü
assets/icon_512.png, icon.ico App-/Projekt-/Windows-Icon
assets/launcher_icons/*.png   Android-Launcher-Icons (main 192, adaptive foreground/background 432)
assets/crates/*.glb           25 Blender-Kisten-Modelle + manifest.json (generiert)
assets/decals/crack_stage*.png Crack-Decals Stufe 1–3 (generiert)
assets/music/menu_loop.ogg    Menü-Musik (CC0, MintoDog — "Neon sign Circuit [Remake]", 145 BPM)
assets/sfx/*.wav              Soundeffekte (crack_hit, tap, click, powerup, win, wrong, crack)
assets/fonts/                 Titan One, Varela Round (OFL) + DejaVu Sans (Fallback)
scripts/
  game_state.gd               Autoload: Save (user://save.json), Splitter, Items (sonar/frost), Idle-Automat, Combo/Madness, Auto-Clicker (Preis/Intervall/Unlock Kiste 20), globale Musik, SFX
  level_generator.gd          Kisten-Generierung (nur crack), Trefferzahl (hits_for_level), Zeitlimit, Sterne/Belohnung
  crack_crate.gd              Riss-Kisten-Logik: 6 Flächen × grid, Zell-IDs, Feedback-Level, strike() mit Hits/Broken, Kandidaten
  hint_ai.gd                  lokaler Minimax-Solver (Sonar/KI-Tipp)
  llm_coach.gd                optionaler OpenAI-kompatibler LLM-Coach (crack-only, offline Fallback)
  crate_library.gd            GLB-Lader + deterministische Modellwahl pro Kistennummer
  crate3d_view.gd             3D-Kiste: Drag-Rotation (User, kein Autospin), Physik-Raycast-Tap, Surface-Snap, Crack-Decal-Billboard, Jolt, Explode in Modellteile, Sonar-Marker
  shop_panel.gd               In-Game-Shop-Overlay (Auto Clicker, Tools, Auto-Cracker/Idle, pausiert das Spiel)
  loc.gd                      Lokalisierung EN (default) / DE — alle UI-Strings über Loc.t(key[, args])
  menu3d.gd                   MenuCrateField: Candy-Gradient + 3D-Kisten/Kugeln, Explosionen & Chaos nach Fortschritt
  juice_button.gd             Button mit Squeeze/Stretch-Wippen + Druck-Feder
  ui_kit.gd                   Candy-UI: Karten, Pill-Buttons, Fonts, Toggle-Icons, Styleboxen
  main.gd                     Router/Theme/Toast/Gradient-Hintergrund/Sparkles
  screens/                    menu (Maskottchen-Logo, PLAY, SETTINGS), game (Clicker-Flow + Shop), settings (UI in GDScript)
tools/
  blender/build_crates.py     Blender-Generator für die 25 Kisten-Modelle (GLB-Export)
  logo/source.png             Original-Maskottchen-Logo (2048², weißer Hintergrund)
  logo/prepare_logo.py       Hintergrund entfernen, zuschneiden, Logo + Icons/Adaptive-Icons ableiten
  textures/build_crack_decals.py  Crack-Decal-Texturen Stufe 1–3
  sfx/build_sfx.py            Synthese von crack_hit.wav (100 % lizenzfrei)
tests/test_core.gd            Headless-Tests (85 Checks)
AGENTS.md / CLAUDE.md         Agent-Leitfaden (Godot-Version, GDScript, .tscn-Vorsicht, Pipelines, Fallen)
```

## Save & Reset

Save unter `user://save.json` (`~/.local/share/godot/app_userdata/Kistenknacker/save.json`): Splitter, Sterne, nächste Kiste (`max_unlocked`), Combo, Items, Idle inkl. `autoclicker`, Kasse, Settings inkl. `lang` (`en` default, `de` optional). Reset in der App: *Settings → Reset progress*.

## Credits / Lizenzen

- Logo: offizielles Kistenknacker-Maskottchen-Logo (vom Nutzer geliefert, `tools/logo/source.png`); Icons/Launcher-Varianten daraus abgeleitet (`tools/logo/prepare_logo.py`).
- Musik: **„Neon sign Circuit [Remake]"** von **MintoDog** — CC0 1.0 (Public Domain), Quelle: <https://opengameart.org/content/neon-sign-circuit-remake> (Original `neon_sign_circuit_remake_bpm145.ogg`, unverändert als `assets/music/menu_loop.ogg`).
- Fonts: **Titan One** (Rodrigo Fuenzalida) und **Varela Round** unter SIL Open Font License 1.1; **DejaVu Sans** unter DejaVu/Bitstream-Vera-Lizenz (Lizenztexte in `assets/fonts/`).
- Soundeffekte: selbst synthetisiert (Python, keine Fremdaufnahmen), keine Lizenzbindung.
- Engine: Godot Engine 4.8 (MIT).
- 3D-Modelle: alle 25 Kisten selbst mit Blender 5.3.1 prozedural erzeugt (`tools/blender/build_crates.py`), keine externen Art-Assets; Crack-Decals selbst generiert (`tools/textures/build_crack_decals.py`).

## Roadmap-Ideen

- Launcher-Icons/Release-Keystore + AAB für Play Store, Steamworks (Achievements, Cloud-Saves)
- Weitere Kisten-Modelle, Prestige-/Rebirth-Layer, tägliche Kisten, prozedurale SFX-Varianten, Vibration auf Android
