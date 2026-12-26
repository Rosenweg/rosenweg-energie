#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Bilder fuer den Google-Play-Eintrag (docs/play-store.md):
#   - images/icon.png          512x512, aus dem vollflaechigen Logo (Play rundet selbst ab)
#   - images/featureGraphic.png 1024x500, Logo + Name auf der Flaechenfarbe der App
# Die Bildschirmfotos schreibt der Test: RW_PLAY=1 flutter test test/bildschirmfoto_test.dart
# Braucht rsvg-convert; Schrift Roboto aus dem Flutter-SDK (FLUTTER_ROOT oder ~/flutter).
# Aufruf aus dem Repo-Wurzelverzeichnis: sh fastlane/bilder.sh
set -eu
ZIEL=fastlane/metadata/android/de-CH/images
FLUTTER_ROOT="${FLUTTER_ROOT:-$HOME/flutter}"
SCHRIFTEN="$FLUTTER_ROOT/bin/cache/artifacts/material_fonts"
mkdir -p "$ZIEL"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Roboto nur fuer diesen Aufruf (eigene fontconfig, nichts wird installiert)
cat > "$TMP/fonts.conf" <<CONF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig><include ignore_missing="yes">/etc/fonts/fonts.conf</include><dir>$SCHRIFTEN</dir><cachedir>$TMP/cache</cachedir></fontconfig>
CONF
export FONTCONFIG_FILE="$TMP/fonts.conf"

rsvg-convert -w 512 -h 512 assets/logo/rosenweg-energie-vollflaeche.svg -o "$ZIEL/icon.png"

# Logo als data-URI (rsvg-convert laedt keine fremden Dateien)
rsvg-convert -w 520 -h 520 assets/logo/rosenweg-energie.svg -o "$TMP/logo.png"
LOGO="data:image/png;base64,$(base64 -w0 "$TMP/logo.png")"
cat > "$TMP/feature.svg" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1024" height="500" viewBox="0 0 1024 500">
  <rect width="1024" height="500" fill="#FFF8F7"/>
  <rect x="0" y="440" width="1024" height="60" fill="#D62828"/>
  <image x="90" y="90" width="260" height="260" xlink:href="$LOGO"/>
  <g font-family="Roboto" fill="#3E0B0B">
    <text x="400" y="200" font-size="68" font-weight="bold">Rosenweg Energie</text>
    <text x="402" y="262" font-size="34">Strom live, Verbrauch, Kosten</text>
    <text x="402" y="306" font-size="34">und die Solaranlage</text>
  </g>
  <text x="512" y="479" font-family="Roboto" font-size="24" fill="#FFFFFF" text-anchor="middle">Für die Überbauung Rosenweg in Kaiseraugst</text>
</svg>
SVG
rsvg-convert -w 1024 -h 500 "$TMP/feature.svg" -o "$ZIEL/featureGraphic.png"
# Play: Feature-Grafik ohne Alphakanal
magick "$ZIEL/featureGraphic.png" -background "#FFF8F7" -alpha remove -alpha off "$ZIEL/featureGraphic.png"
echo "geschrieben: $ZIEL/icon.png $ZIEL/featureGraphic.png"
