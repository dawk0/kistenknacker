#!/usr/bin/env bash
# Rastert die Logo-SVGs zu PNG/ICO für Godot, Launcher-Icons und Windows-EXE.
set -euo pipefail
cd "$(dirname "$0")/../.."

rsvg-convert -w 1200 -h 700 assets/logo_wordmark.svg -o assets/logo_wordmark.png
rsvg-convert -w 512 -h 512 assets/icon.svg -o assets/icon_512.png
rsvg-convert -w 192 -h 192 assets/icon.svg -o assets/launcher_icons/main_192x192.png
rsvg-convert -w 432 -h 432 assets/adaptive_foreground.svg -o assets/launcher_icons/adaptive_foreground_432x432.png
rsvg-convert -w 432 -h 432 assets/adaptive_background.svg -o assets/launcher_icons/adaptive_background_432x432.png
magick assets/icon_512.png -define icon:auto-resize=256,128,64,48,32,16 assets/icon.ico
echo "rendered:"
ls -lh assets/logo_wordmark.png assets/icon_512.png assets/icon.ico assets/launcher_icons/*.png | awk '{print $5, $9}'
