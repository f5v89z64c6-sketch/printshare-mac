#!/bin/bash
# Installs build/PrintShare.app into /Applications (or ~/Applications)
# and turns on its share extension. Run scripts/build.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="build/PrintShare.app"
[ -d "$APP" ] || { echo "error: $APP not found, run scripts/build.sh first" >&2; exit 1; }

EXT_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/PlugIns/PrintShareExtension.appex/Contents/Info.plist")"
killall PrintShare PrintShareExtension 2>/dev/null || true

DEST="/Applications"
if ! { rm -rf "$DEST/PrintShare.app" && ditto "$APP" "$DEST/PrintShare.app"; } 2>/dev/null; then
    DEST="$HOME/Applications"; mkdir -p "$DEST"
    rm -rf "$DEST/PrintShare.app"; ditto "$APP" "$DEST/PrintShare.app"
fi
echo "Installed: $DEST/PrintShare.app"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREGISTER" -f "$DEST/PrintShare.app"
pluginkit -a "$DEST/PrintShare.app/Contents/PlugIns/PrintShareExtension.appex"
sleep 1
pluginkit -e use -i "$EXT_ID"
# Restart the sharing service so the Share menu picks up the extension and its icon.
killall sharingd 2>/dev/null || true
sleep 1
pluginkit -m -v -i "$EXT_ID"
echo "Done. Share a PDF and choose “Print” (“Imprimer” in French)."
