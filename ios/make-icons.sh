#!/bin/bash
# Genera le icone iOS (.appiconset) partendo da un'immagine sorgente.
# Uso: make-icons.sh sorgente.png cartella/AppIcon.appiconset
set -euo pipefail

SRC="${1:?sorgente PNG (1024x1024 consigliato)}"
OUT="${2:?cartella .appiconset}"

mkdir -p "$OUT"

# Porta tutto a 1024x1024 (l'immagine sorgente puo' essere piu' piccola)
MASTER="$OUT/_master.png"
sips -z 1024 1024 "$SRC" --out "$MASTER" >/dev/null

gen() { # gen <nome file> <lato px>
  sips -z "$2" "$2" "$MASTER" --out "$OUT/$1" >/dev/null
}

cat > "$OUT/Contents.json" <<'JSON'
{
  "images" : [
    { "filename" : "Icon-App-20x20@2x.png",   "idiom" : "iphone", "scale" : "2x", "size" : "20x20" },
    { "filename" : "Icon-App-20x20@3x.png",   "idiom" : "iphone", "scale" : "3x", "size" : "20x20" },
    { "filename" : "Icon-App-29x29@2x.png",   "idiom" : "iphone", "scale" : "2x", "size" : "29x29" },
    { "filename" : "Icon-App-29x29@3x.png",   "idiom" : "iphone", "scale" : "3x", "size" : "29x29" },
    { "filename" : "Icon-App-40x40@2x.png",   "idiom" : "iphone", "scale" : "2x", "size" : "40x40" },
    { "filename" : "Icon-App-40x40@3x.png",   "idiom" : "iphone", "scale" : "3x", "size" : "40x40" },
    { "filename" : "Icon-App-60x60@2x.png",   "idiom" : "iphone", "scale" : "2x", "size" : "60x60" },
    { "filename" : "Icon-App-60x60@3x.png",   "idiom" : "iphone", "scale" : "3x", "size" : "60x60" },
    { "filename" : "Icon-App-20x20@1x.png",   "idiom" : "ipad",   "scale" : "1x", "size" : "20x20" },
    { "filename" : "Icon-App-20x20@2x.png",   "idiom" : "ipad",   "scale" : "2x", "size" : "20x20" },
    { "filename" : "Icon-App-29x29@1x.png",   "idiom" : "ipad",   "scale" : "1x", "size" : "29x29" },
    { "filename" : "Icon-App-29x29@2x.png",   "idiom" : "ipad",   "scale" : "2x", "size" : "29x29" },
    { "filename" : "Icon-App-40x40@1x.png",   "idiom" : "ipad",   "scale" : "1x", "size" : "40x40" },
    { "filename" : "Icon-App-40x40@2x.png",   "idiom" : "ipad",   "scale" : "2x", "size" : "40x40" },
    { "filename" : "Icon-App-76x76@1x.png",   "idiom" : "ipad",   "scale" : "1x", "size" : "76x76" },
    { "filename" : "Icon-App-76x76@2x.png",   "idiom" : "ipad",   "scale" : "2x", "size" : "76x76" },
    { "filename" : "Icon-App-83.5x83.5@2x.png","idiom" : "ipad",  "scale" : "2x", "size" : "83.5x83.5" },
    { "filename" : "Icon-App-1024x1024.png",  "idiom" : "ios-marketing", "scale" : "1x", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON

gen "Icon-App-20x20@1x.png" 20
gen "Icon-App-20x20@2x.png" 40
gen "Icon-App-20x20@3x.png" 60
gen "Icon-App-29x29@1x.png" 29
gen "Icon-App-29x29@2x.png" 58
gen "Icon-App-29x29@3x.png" 87
gen "Icon-App-40x40@1x.png" 40
gen "Icon-App-40x40@2x.png" 80
gen "Icon-App-40x40@3x.png" 120
gen "Icon-App-60x60@2x.png" 120
gen "Icon-App-60x60@3x.png" 180
gen "Icon-App-76x76@1x.png" 76
gen "Icon-App-76x76@2x.png" 152
gen "Icon-App-83.5x83.5@2x.png" 167
gen "Icon-App-1024x1024.png" 1024

rm -f "$MASTER"
echo "Icone generate in $OUT"
