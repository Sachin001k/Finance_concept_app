#!/bin/bash
# Makes the Google Play artwork and the Android launcher icons from
# store_assets/src/art.html, using headless Google Chrome (no extra packages).
#
#   bash store_assets/make_assets.sh
#
# Output:
#   store_assets/play_icon_512.png          Play Console → Store listing → App icon
#   store_assets/feature_graphic_1024x500.png  Play Console → Store listing → Feature graphic
#   android/app/src/main/res/mipmap-*/       the icon on the phone's home screen
set -euo pipefail
cd "$(dirname "$0")/.."

CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
ART="file://$PWD/store_assets/src/art.html"
RES=android/app/src/main/res

# shot <kind> <size> <width> <height> <output.png>
shot() {
  "$CHROME" --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --default-background-color=00000000 --virtual-time-budget=3000 \
    --window-size="$3,$4" --screenshot="$5" "$ART?kind=$1&size=$2" 2>/dev/null
}

shot icon 512 512 512 store_assets/play_icon_512.png
shot feature 0 1024 500 store_assets/feature_graphic_1024x500.png

# Launcher icons. Android density buckets: mdpi = 1x, hdpi = 1.5x, xhdpi = 2x, xxhdpi = 3x, xxxhdpi = 4x.
for pair in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  name=${pair%%:*}; scale=${pair##*:}
  legacy=$(python3 -c "print(round(48 * $scale))")       # classic icon: 48dp
  fg=$(python3 -c "print(round(108 * $scale))")          # adaptive foreground: 108dp
  mkdir -p "$RES/mipmap-$name"
  shot legacy "$legacy" "$legacy" "$legacy" "$RES/mipmap-$name/ic_launcher.png"
  shot foreground "$fg" "$fg" "$fg" "$RES/mipmap-$name/ic_launcher_foreground.png"
done

echo "Done."
