# Kistenknacker

Candy-buntes 3D-Clicker-Spiel mit **Godot 4.8** (GDScript) und **25 in Blender prozedural gebauten Kisten-Modellen** — **eine Kiste nach der anderen, kein Level-Menü, kein Timer**. Offizielles Logo: das Maskottchen mit Waschbär, Vorschlaghammer und geknackter Kiste („KISTEN" / „KNACKER").

Ziele: **Android zuerst**, danach Windows/Linux/Steam. **UI-Standardsprache: Englisch**, Deutsch per Toggle in den Einstellungen.

## Eindruck

| Menü (Sammlung) | Kiste 1 (3 HP) | Treffer + Crack-Decal | Goldener Glint |
|---|---|---|---|
| ![Menü](docs/screenshots/menu.png) | ![Kiste](docs/screenshots/crate.png) | ![Treffer](docs/screenshots/hit.png) | ![Glint](docs/screenshots/glint.png) |

| Crit-Bruch | Explosion | MADNESS | Shop (ab Kiste 6) | Shop gesperrt |
|---|---|---|---|---|
| ![Crit](docs/screenshots/crit.png) | ![Explosion](docs/screenshots/explode.png) | ![Madness](docs/screenshots/madness.png) | ![Shop](docs/screenshots/shop.png) | ![Shop gesperrt](docs/screenshots/shop_locked.png) |

| Einstellungen (EN default, Accessibility) | Kisten-Übersicht (`CRATE TOTAL` + Taps/Break/Bonus) | Zoom (Mausrad/Pinch) |
|---|---|---|
| ![Settings](docs/screenshots/settings.png) | ![Kisten-Übersicht](docs/screenshots/crack_total.png) | ![Zoom](docs/screenshots/zoom.png) |

| Stile: Photo Real (Kiste 3) | Comic (5) | Bleistift (10) | Blueprint (8) |
|---|---|---|---|
| ![Photo Real](docs/screenshots/style_realistic.png) | ![Comic](docs/screenshots/style_comic.png) | ![Bleistift](docs/screenshots/style_pencil.png) | ![Blueprint](docs/screenshots/style_blueprint.png) |

| Pixel (16) | Neon (15) | Hologramm (24) |
|---|---|---|
| ![Pixel](docs/screenshots/style_pixel.png) | ![Neon](docs/screenshots/style_neon.png) | ![Hologramm](docs/screenshots/style_hologram.png) |

## Spielprinzip — Hammer-Clicker (Version A')

- **Endloser Flow, kein Level-Menü:** „PLAY / CONTINUE · CRATE N" wirft dich direkt in die Kiste. Oben stehen nur `CRATE #N` (plus Typ-Tag), der Splitters-Zähler und die zwei Leisten. Nach dem Bruch explodiert das Modell, die nächste Kiste ploppt nach ~1,04 s automatisch rein.
- **25 Kisten-Modelle als Sammlung:** `CrateLibrary.index_for_level()` läuft deterministisch sequenziell durch alle 25 GLBs (Kiste 1 Present, 2 Santa, 3 Holzkiste, 4 Waffenkiste, 5 Medic, … Kiste 26 wieder Present). Das Menü zeigt `COLLECTION X/25` plus 25 Punkte (●/○); jeder Bruch trägt das Modell in `GameState.collected` ein.
- **Rotation nur durch den User:** Drag (Touch/Maus) dreht die Kiste mit Trägheit; **kein Autospin** — auch nicht im Madness-Modus. Ein Press auf die Kiste ist sofort ein Hammerschlag (Pointer-Down, kein Release-Delay); Ziehen rotiert und löst dabei genau einen Press-Hit aus.
- **Jeder Tap zählt (kein Suchen, kein HEISS/KALT, kein Timer):** Physik-Raycast trifft die echte Modellgeometrie. An der Tap-Stelle wächst ein **Crack-Decal** (3 Stufen, letzte 7 bleiben), die Kiste ruckt, ein `-N`/`CRIT! x3`-Label ploppt, `+Splitters` fliegt als Zahl hoch, und ein Impact-Sound spielt mit steigender Pitch-Leiter je Momentum (±3 % Zufall).
- **Kisten-HP & Tiers:** Kiste 1–5 haben **3 HP** (3 Taps); alle 5 Kisten steigt der Tier und die HP wachsen überlinear (`round(3 × 1,36^tier)`). Die HP-Leiste oben füllt sich mit dem Schaden, rechts steht `x HP`.
- **Spezialkisten (jede Weile ein Bump):**
  - **Fragile** (jede 6. Kiste): halbe HP (aufgerundet, min. 1) — schneller Breather.
  - **Golden** (jede 7. Kiste): **3× Bruch-Bonus**, goldene Palette + Titel.
  - **TNT** (jede 11. Kiste): **2× Bruch-Bonus** + Kettenexplosion/„TNT CHAIN!".
- **Goldener Glint = Crit:** Alle ~3–4,5 s erscheint für 4,8 s ein pulsierender goldener Glint auf einer zugewandten Fläche (sichtbarer Stern, kein Versteckspiel). Ein manueller Tap darauf zählt **3× Schaden** (Crit) und **3× Splitters**; danach verschwindet er. Ohne das Modul *Auto Glint* trifft der Auto-Hammer keine Crits; mit Auto Glint wird jeder N-te Auto-Hit zum Crit (3×; ab Lv 5 wächst der Crit-Multiplikator ×1,35 pro Stufe; unabhängig vom Gold-Glint).
- **Momentum → MADNESS:** Manuelle Hits geben +1,0 Momentum, Auto-Hits +0,15, Crits +0,5 extra; Momentum klingt mit 0,55/s ab (kein harter Reset) und **bleibt beim Kistenwechsel erhalten** (Carry-over: die nächste Kiste startet mit dem aufgebauten Momentum bzw. Madness-Zustand). Multiplikator `1 + Momentum × 0,2` (max **x2,0**). Ist der Balken voll (mit Hysterese bis 4,2), läuft **MADNESS**: x2 Splitters, Regenbogen-Glühen der Kiste, Dauer-Konfetti, weiterhin kein Autospin.
- **Splitters rollen hoch:** Der Kontostand springt nicht, sondern tickt animiert zum Zielwert hoch und poppt bei jedem Einkommen; Routine-Hits, Crit-Pop (`CRIT! ×3`-Stempel in 2D) und Brüche staffeln das Feedback. Die Feier zeigt eindeutig **`CRATE TOTAL +N`** und schlüsselt die Kiste auf: **`+X taps · +Y break`** (bei erstmaligem Modell zusätzlich `· +Z bonus`). Jeder Tap/Break/Bonus wird sofort gutgeschrieben; das Overlay ist die Summe der ganzen Kiste.
- **Grafische Stile (7 Stil-Kisten im 25er-Set):**
  - **Photo Real** (Kiste 3, `wooden`): PBR-Holz-Shader mit prozeduraler Maserung/Knoten, metallische Nägel, echte Schatten — bleibt transparent über dem Candy-Gradient.
  - **Comic** (Kiste 5, `medic`): Halbton-Gelb mit Speed-Rays, 4-Stufen-Posterisierung, Halbton-Punkte, dicke Indigo-Ink-Outlines, Panel-Rahmen.
  - **Bleistift** (Kiste 10, `cardboard`): Skizzenpapier, Graphit, diagonale Schraffur, Papierkorn, dunkle Skizzenkanten, Rahmen.
  - **Blueprint** (Kiste 8, `safe`): dunkles Blueprint-Panel mit Raster, Cyan-Linien/Füllung und Rahmen.
  - **Neon** (Kiste 15, `neon`): Synthwave-Panel, RGB-Split, Bloom-Glow, Scanlines, Cyan/Pink-Rahmen.
  - **Pixel** (Kiste 16, `toy_box`): 132er-Raster, 5-Stufen-Palette, Sunset-Sky mit Sternen, Pixel-Boden, harte Outline-Zellen.
  - **Hologramm** (Kiste 24, `crystal`; zugleich fragile): Sternenfeld, Regenbogen-Irideszenz, Scanlines, Glow-Kanten.
  - Alle übrigen Kisten bleiben im Candy-Glanz-Look. Stil-Kisten heißen im HUD `CRATE N · <STIL>` (bei Spezialtyp `· <TYP> · <STIL>`); Technik: `CrateLibrary.STYLES/style_for_index()`, `assets/shaders/crate_style.gdshader` (Post-Process mit Chroma-Key-Trennung für die thematischen Karten) und `assets/shaders/realistic_material.gdshader` (Holz/Metall).
- **Zoom:** Mausrad (Schritt ×1,12), Trackpad-Pinch (`InputEventMagnifyGesture`) und Zwei-Finger-Pinch auf Touch zoomen die Kiste stufenlos zwischen **0,72× und 1,9×** (Kamera z = 5,8 / Zoom, weich nachgeführt, `Crate3DView._zoom`). Der Zoom bleibt über Kisten erhalten (`remembered_zoom`), Pinch löst keine Extra-Hits aus, Ziehen mit einem Finger rotiert weiter; Mausrad/Pinch ändern nicht die Rotation. Hinweiszeile nennt „scroll/pinch to zoom".
- **Sammlungs-Bonus & Entdeckung:** Jede erstmals geknackte Kisten-Art (25er-Set) bringt sofort `+10 + 2 × Tier` Splitters extra und eine `NEW CRATE: <NAME>!`-Zeile in der Feier; die 25. Kiste gibt `+100` und `COLLECTION COMPLETE! 25/25`. Tier-Bumps (alle 5 Kisten) zeigen `TIER N UNLOCKED!`.
- **Idle-Kasse im HUD:** Sobald der Auto-Cracker etwas in die Kasse gesammelt hat, erscheint über dem SHOP-Button ein goldener `COLLECT ◆ N`-Button — Einsammeln ohne Shop zu öffnen (zusätzlich zum COLLECT im Shop). Offline-Gewinn wird beim Start als Toast gemeldet.
- **Shop-Bereitschaft:** Sobald mindestens ein Upgrade bezahlbar ist, wechselt der SHOP-Button zu `SHOP · BUY!` (billigstes verfügbares Upgrade wird geprüft).
- **Onboarding-Callout:** Auf Kiste 1 wippt ein großer `TAP!`-Schriftzug über der Kiste, bis der erste Treffer landet; danach normale Hinweiszeile.
- **Fortschritt = Madness im Menü:** `GameState.madness_tier()` steigt alle 4 Kisten (max Tier 8); der 3D-Menühintergrund wird voller/schneller und lässt Kisten explodieren.
- **Nächster Meilenstein:** Unter der Kiste steht immer, was als Nächstes kommt (`NEXT: AUTO-HAMMER in 4 crates`, `NEXT: GOLDEN in 3 crates`, `NEXT: TIER 4 in …`).
- **In-Game-Shop (SHOP-Button, immer aktiv – auch während Explosion/Feier; pausiert Kiste, Momentum & Auto-Hammer):**
  - **Hammer** — +1 Schaden pro Tap; Preis `15 × 1,5^Lv`.
  - **Finer shavings** — +25 % Splitters pro Treffer; Preis `25 × 1,65^Lv`.
  - **Auto-Hammer (Speed)** — ab **Kiste 6**, **wirklich endlos ohne MAX/Cap**; Preis `25 × 1,4^Lv`. Trifft automatisch, voller Hammer-Schaden, **halbe Splitters**. Intervall `1,0 s × 0,82^(Lv−1)` **ohne Tempolimit**: Lv 1 = 1,0 s, Lv 10 = 0,168 s, Lv 25 = 0,00854 s, Lv 35 = 0,00117 s, Lv 58 = 0,0000122 s, Lv 60 = 0,00000822 s … (Gleitpunkt-/Loop-Bremse erst bei 1e-12 s ≈ Lv 140). Der Game-Loop akkumuliert Zeit (`_auto_t += delta`); ab >16 Schwüngen bzw. >96 Hits/Frame bündelt `_auto_swing_batch`/`GameState.auto_batch_damage` alle Schwünge mathematisch zu einem Strike-Event (gleiches Crit-/Twin-Muster, Schaden, Coins, Momentum; Binary Search für die Schwungzahl bis zum Bruch). Der Shop zeigt Intervalle ab 1 µs mit 6 Nachkommastellen, darunter wissenschaftlich (`0.000012 s` → `0.000010 s`); es gibt immer einen kaufbaren Buy-Button.
  - **Auto-Hammer-Module** (im Shop unter `AUTO-HAMMER MODULES`, ebenfalls ab Kiste 6, alle endlos; `docs/screenshots/auto_hammer.png`):
    - **Heavy Auto-Hammer** — Kosten `35 × 1,45^Lv` (35, 51, 74, …), **Auto-Schaden ×1,25 pro Stufe** (mind. +1 Schaden pro Stufe, unbegrenzt; Lv 10 bei 11 Basisschaden = 102).
    - **Auto Glint** — Kosten `60 × 1,6^Lv` (60, 96, 154, 246, …), **endlos**: Lv 1–4 → jeder **4. / 3. / 2. / 1.** Auto-Hit ist ein **3× Crit** (ab Lv 4 jeder Hit); ab Lv 5 wächst der Crit-Multiplikator **×1,35 pro Stufe** (Lv 5 = ×4, Lv 6 = ×5, Lv 15 = ×81, …), Splitters ×3.
    - **Twin Hammers** — Kosten `90 × 1,5^Lv` (90, 135, 203, 304, …), **endlos**: **+1 Extra-Auto-Treffer pro Stufe** pro Schwung mit je **50 % Schaden** (Lv 3 = +3, Lv 5 = +5, …; keine Extra-Crits).
  - **Auto-Cracker (Idle, gebufft):** Kasse füllt online + offline (Kappe 2 h + 1 h pro „Night shift"), `COLLECT ◆ N` im HUD und im Shop. **Rate +1,0 Kiste/Min pro Stufe** (`automat` `120 × 2^Lv`, vorher 0,5), **Wert +50 % pro Stufe** (`value` `150 × 2^Lv`, vorher 25 %) auf Basis **`10 + 4×Kisten-Tier`** — skaliert also mit dem Fortschritt (z. B. Tier 0 Lv 2 = 20/Kiste, Tier 19 Lv 2 = 172/Kiste). Offline-Kappe `100 × 2^Lv`. Deutlich schnelleres Sammeln als vorher: 2× Rate, 2× Wert-Skalierung + Tier-Bonus.
- **Kein Fail-State:** Kein Timer, keine Sterne, kein Timeout-Overlay. Beim Bruch gibt es `CRATE CRACKED!` + Gesamt-Splitters (+ Bonus), bei Spezialkisten/Tier-Bumps/Madness zusätzlich „ALLES EXPLODIERT!" (Bonbon-Boxen, Konfetti-Bursts).
- **Feedback-Budget (gegen Effekt-Überladung):** Routine-Hit = winzige Kiste-Pop/Jolt, 1,8 px Micro-Shake, 5 Krümel, leiser Sound, `+N`-Zahl; Crit = 7 px Shake (0,18 s), 35 ms Hitstop, 18 ms Vibration, 26 Partikel, Gold-Flash; Bruch = 15–22 px Shake (0,34 s), 50 ms Hitstop, 32 ms Vibration, 90 Partikel, Flash. **Accessibility:** *Reduce motion* schaltet Shake/Hitstop ab und reduziert Partikel; *Vibration* ist separat schaltbar (nur auf Mobile, Crit/Bruch).
- **Late-Game-Weirdness (rein grafisch, keine Unterbrechungen):** `LevelGenerator.weirdness_for(level)` steigt von 0 (Kiste 10) auf 1 (ab Kiste 140). Zahlen-Floats und CRIT-Stempel streuen mit steigender Weirdness über den ganzen Screen (`game._float_spawn_pos`: früh ±70 px um die Kiste, spät bis an die Ränder + 38 % Zufallsorte; `docs/screenshots/late_game.png`). Ab Weirdness > 0,1 flackern rein visuelle **Glitch-Artefakte** (`assets/shaders/glitch_overlay.gdshader`: horizontale Slice-Verschiebungen, RGB-Split, weiße Störstreifen, Scan-Cuts), UI-Zuckungen (`_jitter_ui_bit`) und ab >0,55 kaputte Zahlen-/Begriffs-Artefakte (`ERR`, `NaN`, `SEGFAULT`, `-9999`, … via `_spawn_weird_artifact`; `docs/screenshots/glitch_visual.png`). Häufigkeit, Stärke und Dauer skalieren mit der Weirdness. **Keine Fake-Dialoge, keine Unterbrechungen, kein Input-Block**; abschaltbar unter *Settings → Accessibility → Graphical glitch artifacts* (respektiert außerdem Reduce motion).
- **Kisten werden selbst kaputt & Flow beschleunigt:** `Crate3DView.set_weirdness(weirdness_for(level), crate_number)` verzerrt die Kiste nicht-uniform (Scale 0,62–1,55), kippt/versetzt sie und blendet ab Weirdness > 0,25 ein flackerndes Neon-Ghost-Echo ein; alles deterministisch pro Kiste, rein visuell (Raycast/Drag bleiben intakt). `LevelGenerator.crate_flow_delay_for(level)` verkürzt die Kisten-done-/Nächste-Kiste-Pause von 1,04 s (früh) auf 0,26 s (Kiste 140) und weiter bis 0,12 s (ab ~Kiste 360); Feier-Overlay, Explosion (`Crate3DView.explode_duration`), Shake/Flash/Hitstop und Win-Sound skalieren mit. Stress-Harness Kiste 360 mit Weird-Crate + Ghost: ~145 fps bei 8 Kisten in 1,2 s. Batch-Harness Kiste 545 mit Lv 58/Twin 38/Heavy 46/Crit 35: 5 Kisten in 2,2 s bei ~145 fps; Lv 100: 8 Kisten in 1,2 s bei ~139 fps.
- **Late-Game-Performance (Auto-Hammer Lv 23+):** 3D-Auto-FX (Raycast-Snap, Decal, Jolt, Pop, Label) nur alle `AUTO_FX_INTERVAL = 0,18 s`; max. **8** Label3D, max. **8** 2D-Floats/CRIT-Pops, Partikel-Emitter-Cap **8** (4 bei Reduce motion); Auto-Coin-Floats gebündelt alle **0,16 s**; Auto-Hit-Sound max. alle **0,09 s**, Crit-Sound **0,28 s**, Auto-Crit-FX **0,38 s**; UI-Updates ~20 Hz; Balance-Pop-Tween nicht mehr pro Hit. Auto-Hits sparen Shake/Flash/Confetti/Hitstop (nur manuelle Treffer & Brüche bleiben voll). Harness-Messung (Kiste 190, Lv 25, Twin 4, Auto-Glint 5, 100 Bonus-Schaden): **~143 fps**, 6/8 Labels, 6/8 Emitter.
- **Onboarding:** Kiste 1 bricht nach 3 Taps (~2 Sekunden), wippender `TAP!`-Callout bis zum ersten Treffer, das erste Upgrade (Hammer, 15) ist nach Kiste 2 bezahlbar (Test: 20 Splitters, SHOP zeigt dann `SHOP · BUY!`), Auto-Hammer ab Kiste 6 — Time-to-Fun < 60 s.

## KI

1. **Prozedurale Kisten-/Ökonomie-Logik** (`scripts/level_generator.gd`): deterministisch aus der Kistennummer; Tier/HP, Spezialkisten, Coin-/Bonus-Formeln, nächster Meilenstein.
2. **Optionaler LLM-Coach** (`scripts/llm_coach.gd`): OpenAI-kompatibler Endpunkt (Default lokales Ollama) für Sprüche beim Kistenstart (wenn aktiviert) und den `AI TIP`-Button; **komplett offline spielbar** (Fallback-Texte). Einstellungen in der App. Der frühere lokale Sonar-Solver (`hint_ai.gd`) ist mit dem Such-Loop entfernt.

## Logo, Look & Audio

- **Logo (offiziell):** Maskottchen-Illustration (Waschbär mit Hammer, geknackte Kiste, „KISTEN" in Holz, „KNACKER" in Orange/Blau). Quelle `tools/logo/source.png`; `tools/logo/prepare_logo.py` entfernt den weißen Hintergrund per Flood-Fill, entfernt Schatten-/Staub-Inseln, schneidet zu → `assets/logo_mascot.png` (Menü, transparent, ohne Shader). Daraus abgeleitet: `assets/icon_512.png`, `assets/icon.ico` (Windows-EXE), `assets/launcher_icons/{main_192x192,adaptive_foreground_432x432,adaptive_background_432x432}.png`. Verdrahtet in `project.godot` (`config/icon`) und `export_presets.cfg` (Windows `application/icon`, Android `launcher_icons/*`).
- **Candy-Look:** Pastell-Gradient (Pink → Violett → Cyan) mit Sparkles, weiße Karten mit Bonbon-Rand & Schatten, glänzende Plastik-Kisten (Roughness 0.2, Rim-Light), Sticker-Schrift mit Kontur, 3D-Kamera näher dran (Kiste ~50 % der Bühnenhöhe, Typ-Paletten für Golden/Fragile/TNT).
- **Fonts (SIL OFL 1.1, `assets/fonts/`):** *Titan One* (Titel/Buttons), *Varela Round* (Body), *DejaVu Sans* (Fallback ●○◆).
- **Buttons:** Pill mit 3D-Lippe, weißem Rand, sanftem Squeeze/Stretch-Wippen + Druck-Feder, Klick-Sound.
- **3D-Menühintergrund:** Candy-Gradient + SubViewport mit rotierenden Kisten-Modellen + Bonbon-Kugeln; bei Fortschritt explodieren Kisten in Fragmente.
- **Musik (global):** „Neon sign Circuit [Remake]" von **MintoDog** (OpenGameArt, **CC0**, 145 BPM) → `assets/music/menu_loop.ogg`; läuft über alle Screens (auch Settings), live schaltbar (*Settings → Audio → Music*).
- **Soundeffekte (`assets/sfx/`, synthetisiert via `tools/sfx/build_sfx.py` bzw. statisch):** `crack_hit` (normaler Impact, Pitch-Leiter), **`crit`** (eigener satter Crit-Sound: Sub-Thump 48–163 Hz, dunkler Crunch, warmer G-Dur-Akkord G3–G5 bis ~784 Hz mit gestaffeltem Glitzer, 0,62 s — kein hoher Ping; manuell bei -1 dB, Auto-Crits alle 0,28 s gedrosselt bei -5 dB), `crack` (Explosion), `win` (Bruch), `powerup` (Kauf/Glint/TNT/Golden), `tap` (Glint-Ping), `click` (UI). `wrong.wav` ist mit dem Timeout-Loop entfallen.

## 25 Kisten-Modelle (Blender → glTF → Godot)

- `tools/blender/build_crates.py` erzeugt mit **Blender 5.3.1** headless alle 25 Low-Poly-Modelle (10–47 Bauteile für die Explosion) als `assets/crates/<name>.glb` + `manifest.json`.
- Neu bauen: `blender --background --factory-startup --python tools/blender/build_crates.py`
- `scripts/crate_library.gd` lädt die GLBs und wählt deterministisch sequenziell pro Kistennummer; die Reihenfolge füllt die Sammlung von Kiste 1 bis 25.
- Die Modelle: `present, santa, wooden, weapon_box, medic, ammo, toolbox, safe, treasure, cardboard, milk_crate, icebox, pizza_box, gold, neon, toy_box, parcel, military, candy, tnt, briefcase, lockbox, lunchbox, crystal, mystery`.

## Crack-Decals & Glint

- `tools/textures/build_crack_decals.py` erzeugt `assets/decals/crack_stage{1,2,3}.png` (**512×512**, 3× Supersampling, transparent): spitze, spinnennetzartige Risse mit Indigo-Tiefe (`#22073a`), Neon-Cyan-Körper (`#46e7ff`), weißem Glutkern, weichem Cyan-Glow und Splitter-Chips. Stufe 1 = Impact-Stern (5 Hauptrisse), Stufe 2 = Netz (7 + Querverbindungen), Stufe 3 = Shatter (9 + Netz + Splitter).
- `Crate3DView._add_crack_decal()` setzt pro Tap ein kamerazugewandtes Billboard-Decal (Stufe nach Schadensfortschritt, Crit 1,25× größer; Weltgröße `0,95/1,40/1,85 × 1,18 × min(half)`) an den echten Physik-Trefferpunkt; `_update_billboards()` hält es leicht in Kamerarichtung vor der Oberfläche, tiefengetestet. Max. 7 Decals.
- Der goldene Glint ist ein prozedural gezeichneter 4-Zack-Stern (`Sprite3D`, Billboard, additive Goldfarbe), gespawnt auf der zugewandten Fläche per Raycast-Surface-Snap; 4,8 s sichtbar, ~3–4,5 s Cooldown, Trefferradius `max(0,30, min(half) × 0,55)`.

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

# Logik-Tests (headless, 139 Checks)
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

- **Kiste:** Press/Tap = sofortiger Hammerschlag (jeder Treffer zählt). Ziehen = im 3D-Raum drehen (nur User, kein Autospin). Goldenen Glint treffen = 3× Schaden + 3× Splitters. **Mausrad / Trackpad-Pinch / Zwei-Finger-Pinch** = zoomen (0,72×–1,9×, bleibt über Kisten erhalten).
- **SHOP:** öffnet das In-Game-Overlay (pausiert Kiste, Momentum & Auto-Hammer): Hammer, Feinere Späne, Auto-Hammer-Speed + Module (Heavy Auto-Hammer, Auto Glint, Twin Hammers; ab Kiste 6), Auto-Cracker/Idle inkl. COLLECT. Der Button ist **immer aktiv** (auch während Explosion/Feier); öffnet man den Shop vor dem nächsten Kistenwechsel, startet die nächste Kiste erst nach dem Schließen. Ist etwas bezahlbar, zeigt der Button `SHOP · BUY!`; die Idle-Kasse lässt sich zusätzlich direkt über `COLLECT ◆ N` über dem Button einsammeln.
- **AI TIP:** holt einen Tipp vom optionalen LLM-Coach (Offline-Fallback eingebaut).
- **Settings:** Englisch (Default) / Deutsch; Musik global an/aus; Soundeffekte; *Accessibility*: Reduce motion (kein Shake/Hitstop, weniger Partikel), Vibration, Graphical glitch artifacts (Late-Game-Artefakte an/aus); KI-Coach; Reset.

## Projektstruktur

```
project.godot                 Godot-Konfiguration (720x1280 Portrait, mobile Renderer, Autoload GameState, Icon)
export_presets.cfg            Linux / Windows Desktop / Android (Icons: ICO + Launcher/Adaptive PNGs)
scenes/main.tscn              einzige Szene (minimal, Root mit scripts/main.gd)
assets/logo_mascot.png        offizielles Maskottchen-Logo (transparent, 1024px) — Menü
assets/icon_512.png, icon.ico App-/Projekt-/Windows-Icon
assets/launcher_icons/*.png   Android-Launcher-Icons (main 192, adaptive foreground/background 432)
assets/crates/*.glb           25 Blender-Kisten-Modelle + manifest.json (generiert)
assets/decals/crack_stage*.png Crack-Decals Stufe 1–3 (generiert, 512×512 Neon-Spinnennetz)
assets/shaders/               crate_style.gdshader (Comic/Pencil/Pixel/Neon/Blueprint/Holo-Panels), realistic_material.gdshader (PBR-Holz/Metall), glitch_overlay.gdshader (Late-Game-Chroma-/Slice-Artefakte)
assets/music/menu_loop.ogg    Menü-Musik (CC0, MintoDog — "Neon sign Circuit [Remake]", 145 BPM)
assets/sfx/*.wav              Soundeffekte (crack_hit, crit, crack, win, powerup, tap, click)
assets/fonts/                 Titan One, Varela Round (OFL) + DejaVu Sans (Fallback)
scripts/
  game_state.gd               Autoload: Save v2 (user://save.json), Splitters, max_unlocked, collected (25er-Sammlung), Upgrades (damage/coin/autoclicker/auto_power/auto_crit/auto_twin; alle endlos, Auto-Hammer-Speed ohne Cap), Idle (automat +1.0 Kiste/Min/Stufe, value +50 % auf (10+4×Tier), offline), Momentum-Helfer, Preise/Käufe, auto_power_bonus/auto_damage_per_hit/auto_crit_every/auto_crit_mult/auto_twin_hits/idle_progress_tier, cheapest_upgrade_price/can_buy_any, Offline-Kasse, globale Musik, SFX, Settings (lang en default, music, sfx, reduce_motion, vibration, glitches, llm)
  level_generator.gd          Kisten-Generator: Tier (alle 5), HP (×1,36, Kiste 1 = 3), fragile (6)/golden (7)/tnt (11), Hit-/Break-Coins, nächster Meilenstein, weirdness_for (0@Kiste 10 → 1@140)
  crack_crate.gd              Kisten-Zustand: hp_max/hp/damage_done/broken, apply_hit(damage) -> {broken, hp, hp_max, damage_done, progress}
  llm_coach.gd                optionaler OpenAI-kompatibler LLM-Coach (Taunts + AI Tip, offline Fallback)
  crate_library.gd            GLB-Lader + deterministische sequenzielle Modellwahl pro Kistennummer + display_name für Sammlung/Feier + STYLES/style_for_index (7 grafische Stil-Kisten)
  crate3d_view.gd             3D-Kiste: Press=sofortiger Physik-Raycast-Hit (Fallback AABB-Slab), Drag-Rotation nur User (Trägheit, kein Autospin), Zoom (Mausrad/Magnify/Pinch, remembered_zoom), Crack-Decal-Billboards an Tap-Punkten, Gold-Glint (Spawn/Despawn/Trefferradius/Crit), Labels (Cap 8; Auto-Treffer klein), Jolt, Pop, Auto-Hit (FX/ Raycast auf AUTO_FX_INTERVAL 0,18 s gedrosselt, sonst nur Schaden), Explode in Modellteile, Madness-Glow, Stil-Shader + realistische PBR-Materialien/Schatten (_apply_style)
  shop_panel.gd               In-Game-Shop-Overlay: Hammer, Feinere Späne, Auto-Hammer-Speed (endlos, Intervall mit _fmt_interval inkl. µs/e-Notation), AUTO-HAMMER MODULES (Heavy Auto-Hammer, Auto Glint, Twin Hammers; endlos, Unlock Kiste 6), Auto-Cracker/Idle (gebufft), pausiert das Spiel
  loc.gd                      Lokalisierung EN (default) / DE — alle UI-Strings über Loc.t(key[, args])
  menu3d.gd                   MenuCrateField: Candy-Gradient + 3D-Kisten/Kugeln, Explosionen & Chaos nach Fortschritt
  juice_button.gd             Button mit Squeeze/Stretch-Wippen + Druck-Feder
  ui_kit.gd                   Candy-UI: Karten, Pill-Buttons, Fonts, Toggle-Icons, Styleboxen
  main.gd                     Router/Theme/Toast/Gradient-Hintergrund/Sparkles
  screens/                    menu (Maskottchen-Logo, Sammlung, PLAY, SETTINGS), game (HUD + Auto-Hammer-Akkumulator + FX-Budgets + Late-Game-Glitch-Artefakte + Shop), settings (Sprache, Audio, Accessibility inkl. Glitch-Toggle, KI, Reset)
tools/
  blender/build_crates.py     Blender-Generator für die 25 Kisten-Modelle (GLB-Export)
  logo/source.png             Original-Maskottchen-Logo (2048², weißer Hintergrund)
  logo/prepare_logo.py       Hintergrund entfernen, zuschneiden, Logo + Icons/Adaptive-Icons ableiten
  textures/build_crack_decals.py  Crack-Decal-Texturen Stufe 1–3 (512², Neon-Spinnennetz, 3× SSAA)
  sfx/build_sfx.py            Synthese von crack_hit.wav + crit.wav (100 % lizenzfrei)
tests/test_core.gd            Headless-Tests (158 Checks)
AGENTS.md / CLAUDE.md         Agent-Leitfaden (Godot-Version, GDScript, .tscn-Vorsicht, Pipelines, Fallen)
```

## Save & Reset

Save unter `user://save.json` (`~/.local/share/godot/app_userdata/Kistenknacker/save.json`), Version 2: `splitters`, `max_unlocked` (nächste Kiste), `collected` (Modell-Indizes), `upgrades` (`damage`, `coin`, `autoclicker`, `auto_power`, `auto_crit`, `auto_twin`), `idle` (`automat`, `value`, `offline`), `pool`, `last_seen`, `settings` (`lang` en default, `music`, `sfx`, `reduce_motion`, `vibration`, LLM-Felder). Alte Saves laden ohne die neuen Modul-Keys automatisch mit 0; v1-Saves werden zusätzlich migriert (`idle.autoclicker` → `upgrades.autoclicker`; `stars`/`combo` entfallen). Reset in der App: *Settings → Reset progress*.

## Credits / Lizenzen

- Logo: offizielles Kistenknacker-Maskottchen-Logo (vom Nutzer geliefert, `tools/logo/source.png`); Icons/Launcher-Varianten daraus abgeleitet (`tools/logo/prepare_logo.py`).
- Musik: **„Neon sign Circuit [Remake]"** von **MintoDog** — CC0 1.0 (Public Domain), Quelle: <https://opengameart.org/content/neon-sign-circuit-remake> (Original `neon_sign_circuit_remake_bpm145.ogg`, unverändert als `assets/music/menu_loop.ogg`).
- Fonts: **Titan One** (Rodrigo Fuenzalida) und **Varela Round** unter SIL Open Font License 1.1; **DejaVu Sans** unter DejaVu/Bitstream-Vera-Lizenz (Lizenztexte in `assets/fonts/`).
- Soundeffekte: selbst synthetisiert (Python, keine Fremdaufnahmen), keine Lizenzbindung.
- Engine: Godot Engine 4.8 (MIT).
- 3D-Modelle: alle 25 Kisten selbst mit Blender 5.3.1 prozedural erzeugt (`tools/blender/build_crates.py`), keine externen Art-Assets; Crack-Decals selbst generiert (`tools/textures/build_crack_decals.py`).

## Roadmap-Ideen

- Launcher-Icons/Release-Keystore + AAB für Play Store, Steamworks (Achievements, Cloud-Saves)
- Weitere Kisten-Typen/Modell-spezifische Mechaniken, Prestige-/Rebirth-Layer, tägliche Kisten, LiveOps-Events
- On-Device-Test von Vibration/Haptik + Performance auf Low-End-Android; Sound-Variationen/mehr SFX-Schichten
