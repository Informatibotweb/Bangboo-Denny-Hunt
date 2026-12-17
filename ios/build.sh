#!/bin/bash
# ============================================================
# NexiGames iOS — compila launcher + gioco e produce due .ipa
#
#   ./ios/build.sh [TAG]
#
#   TAG   tag della release di GitHub da cui prendere i contenuti
#         del gioco (es. v9.1.0). Vuoto = ultima release.
#
# Richiede: Xcode (da App Store) + xcodegen (lo scarica da solo).
# Gli IPA escono in dist/ SENZA firma: si installano con
# AltStore/Sideloadly oppure firmati da Xcode (vedi ios/README.md).
# ============================================================
set -euo pipefail

cd "$(dirname "$0")"                 # .../repo/ios
IOS_DIR="$(pwd)"
REPO_ROOT="$(dirname "$IOS_DIR")"    # .../repo
DIST="$REPO_ROOT/dist"
WORK="$REPO_ROOT/build-ios"
REPO_SLUG="${REPO_SLUG:-Informatibotweb/Nexibot-Caccia-alle-Orbite}"
TAG="${1:-}"
XCGEN_VERSION="2.49.1"

mkdir -p "$DIST" "$WORK"

say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf '\n\033[1;31mERRORE: %s\033[0m\n' "$*" >&2; exit 1; }

# ---------- prerequisiti ----------
if ! command -v xcodebuild >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
  die "Xcode non è installato. Apri l'App Store, installa Xcode (gratuito), poi riesegui.
      (Se Xcode c'è già ma non è selezionato: sudo xcode-select -s /Applications/Xcode.app)"
fi

XCGEN="$(command -v xcodegen || true)"
if [ -z "$XCGEN" ]; then
  say "xcodegen non trovato: lo scarico ($XCGEN_VERSION)"
  curl -sL -o "$WORK/xcodegen.zip" \
    "https://github.com/yonaskolb/XcodeGen/releases/download/$XCGEN_VERSION/xcodegen.zip"
  rm -rf "$WORK/xcodegen" && mkdir -p "$WORK/xcodegen"
  unzip -qo "$WORK/xcodegen.zip" -d "$WORK/xcodegen"
  XCGEN="$WORK/xcodegen/xcodegen/bin/xcodegen"
  chmod +x "$XCGEN"
fi
"$XCGEN" --version >/dev/null || die "xcodegen non funziona."

command -v gh >/dev/null 2>&1 || die "Serve gh (GitHub CLI) per scaricare i contenuti del gioco."

# ---------- 1) contenuti del gioco (web) dall'ultima release ----------
WEB="$IOS_DIR/game/web"
say "Contenuti del gioco per iOS"
if [ -f "$WEB/index.html" ] && [ -z "${FORCE_GAME_SRC:-}" ]; then
  echo "già presenti: $WEB (usa FORCE_GAME_SRC=1 per rifarli da zero)"
else
  rm -rf "$WORK/release" && mkdir -p "$WORK/release"
  if [ -n "$TAG" ]; then
    gh release download "$TAG" -R "$REPO_SLUG" -p '*sorgente*.zip' -D "$WORK/release" --clobber
  else
    gh release download -R "$REPO_SLUG" -p '*sorgente*.zip' -D "$WORK/release" --clobber
  fi
  ZIP="$(ls -t "$WORK/release"/*.zip | head -1)"
  echo "sorgente: $(basename "$ZIP")"
  rm -rf "$WORK/extract" && mkdir -p "$WORK/extract"
  ditto -x -k "$ZIP" "$WORK/extract"
  IDX="$(find "$WORK/extract" -name index.html -path '*/src/*' | head -1)"
  [ -n "$IDX" ] || IDX="$(find "$WORK/extract" -name index.html | head -1)"
  [ -n "$IDX" ] || die "index.html non trovato nello sorgente della release."
  GAME_SRC="$(dirname "$IDX")"
  rm -rf "$WEB" && mkdir -p "$WEB"
  ditto "$GAME_SRC" "$WEB"
  echo "contenuti copiati da: $GAME_SRC"
fi

# versione del gioco = tag della release (altrimenti legge il sorgente)
if [ -n "$TAG" ]; then
  GAME_VERSION="${TAG#v}"
else
  GAME_VERSION="$(grep -m1 "GAME_VERSION = '" "$WEB/updates.js" 2>/dev/null \
    | sed "s/.*GAME_VERSION = '\\([^']*\\)'.*/\\1/")"
  GAME_VERSION="${GAME_VERSION:-9.1.0}"
fi
echo "versione gioco: $GAME_VERSION"

# ---------- 2) patch di updates.js per iOS ----------
say "Patch aggiornamenti per iOS"
python3 "$IOS_DIR/game/patch-updates.py" "$WEB/updates.js"

# nome dell'IPA del gioco = nome dell'APK della release con suffisso -iOS
APK_NAME="$(gh release view ${TAG:+"$TAG"} -R "$REPO_SLUG" \
  --json assets --jq '[.assets[] | select(.name | test("\\.apk$"; "i")) | select(.name | test("Ottimizzata"; "i") | not)] | first | .name' 2>/dev/null || true)"
if [ -n "$APK_NAME" ] && [ "$APK_NAME" != "null" ]; then
  GAME_IPA_NAME="${APK_NAME%.apk}-iOS.ipa"
else
  GAME_IPA_NAME="Nexibot-Caccia-alle-Orbite-iOS.ipa"
fi
LAUNCHER_IPA_NAME="NexiGames-Launcher-iOS.ipa"
echo "IPA del gioco: $GAME_IPA_NAME"

# ---------- 3) progetti Xcode ----------
say "Generazione dei progetti (xcodegen)"
(cd "$IOS_DIR/launcher" && "$XCGEN" generate)
(cd "$IOS_DIR/game" && "$XCGEN" generate)

# ---------- 4) compilazione ----------
build_ipa() { # build_ipa <cartella progetto> <scheme> <nome ipa> [versione]
  local proj="$1" scheme="$2" out="$3" ver="${4:-}"
  say "Compilazione $scheme${ver:+ ($ver)}"
  local extra=()
  [ -n "$ver" ] && extra+=("MARKETING_VERSION=$ver")
  local log="$WORK/$scheme.log"
  if ! xcodebuild \
    -project "$proj/$scheme.xcodeproj" \
    -scheme "$scheme" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$WORK/$scheme-derived" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    ONLY_ACTIVE_ARCH=NO \
    ${extra[@]+"${extra[@]}"} \
    build >"$log" 2>&1; then
    tail -n 60 "$log"
    die "compilazione fallita: $scheme"
  fi
  tail -n 4 "$log"

  local app
  app="$(find "$WORK/$scheme-derived/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' | head -1)"
  [ -n "$app" ] || die "bundle .app non trovato per $scheme"

  local stage="$WORK/ipa-$scheme"
  rm -rf "$stage" && mkdir -p "$stage/Payload"
  ditto "$app" "$stage/Payload/$(basename "$app")"
  rm -f "$DIST/$out"
  (cd "$stage" && zip -qry "$DIST/$out" Payload)
  echo "OK → dist/$out ($(du -h "$DIST/$out" | cut -f1))"
}

build_ipa "$IOS_DIR/launcher" NexiGamesLauncher "$LAUNCHER_IPA_NAME" "1.0.0"
build_ipa "$IOS_DIR/game" BangbooIOS "$GAME_IPA_NAME" "$GAME_VERSION"

say "Fatto"
ls -lh "$DIST"
cat <<EOF

  IPA pronti in: $DIST
    • $GAME_IPA_NAME      (il gioco)
    • $LAUNCHER_IPA_NAME  (il launcher)

  Per pubblicarli nella release di GitHub:
    gh release upload ${TAG:-<TAG>} dist/*.ipa -R $REPO_SLUG --clobber
EOF
