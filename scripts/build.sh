#!/bin/bash
# Builds build/PrintShare.app and build/PrintShare.zip.
# Needs Xcode (or the Command Line Tools). Does not install anything.
#
# Options (environment variables):
#   BUNDLE_ID_PREFIX  bundle identifier prefix (default: io.github.printshare)
#   VERSION / BUILD   version numbers (default: 1.0 / 1)
#   SIGN_IDENTITY     code signing identity (default: first "Apple Development"
#                     or "Developer ID Application" identity found, otherwise ad hoc "-")
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID_PREFIX="${BUNDLE_ID_PREFIX:-io.github.printshare}"
VERSION="${VERSION:-1.0}"
BUILD="${BUILD:-1}"
MIN_MACOS="13.0"

OUT="build"
APP="$OUT/PrintShare.app"
APPEX="$APP/Contents/PlugIns/PrintShareExtension.appex"
SDK="$(xcrun --sdk macosx --show-sdk-path)"

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" \
         "$APPEX/Contents/MacOS" "$APPEX/Contents/Resources" "$OUT/tmp"

# Compiles for Apple silicon and Intel, then merges into one universal binary.
# If one architecture is not available in this SDK, the other one is kept.
compile() {
    local output="$1"; shift
    local parts=()
    for arch in arm64 x86_64; do
        if xcrun swiftc -O -sdk "$SDK" -target "$arch-apple-macos$MIN_MACOS" "$@" -o "$output.$arch"; then
            parts+=("$output.$arch")
        else
            echo "warning: $arch build failed, skipping it" >&2
        fi
    done
    [ ${#parts[@]} -gt 0 ] || { echo "error: compilation failed" >&2; exit 1; }
    lipo -create "${parts[@]}" -output "$output"
    rm -f "${parts[@]}"
    echo "$output: $(lipo -archs "$output")"
}

echo "== App"
compile "$APP/Contents/MacOS/PrintShare" -module-name PrintShare \
    Sources/App/main.swift Sources/Shared/HandOff.swift

echo "== Share extension"
compile "$APPEX/Contents/MacOS/PrintShareExtension" -module-name PrintShareExtension \
    -parse-as-library -application-extension \
    Sources/Extension/ShareViewController.swift Sources/Shared/HandOff.swift \
    -Xlinker -e -Xlinker _NSExtensionMain -Xlinker -application_extension

fill_plist() {
    sed -e "s/__BUNDLE_ID_PREFIX__/$BUNDLE_ID_PREFIX/g" -e "s/__VERSION__/$VERSION/g" \
        -e "s/__BUILD__/$BUILD/g" "$1" > "$2"
}
fill_plist Sources/App/Info.plist "$APP/Contents/Info.plist"
fill_plist Sources/Extension/Info.plist "$APPEX/Contents/Info.plist"
cp -R Sources/App/*.lproj "$APP/Contents/Resources/"
cp -R Sources/Extension/*.lproj "$APPEX/Contents/Resources/"
plutil -lint "$APP/Contents/Info.plist" "$APPEX/Contents/Info.plist"

echo "== Icon"
xcrun swiftc -O -sdk "$SDK" scripts/make_icon.swift -o "$OUT/tmp/make_icon"
"$OUT/tmp/make_icon" "$OUT/tmp/icon_1024.png"
ICONSET="$OUT/tmp/AppIcon.iconset"
APPICONSET="$OUT/tmp/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ICONSET" "$APPICONSET"
echo '{"info":{"version":1,"author":"xcode"}}' > "$OUT/tmp/Assets.xcassets/Contents.json"
entries=()
for s in 16 32 128 256 512; do
    sips -z $s $s "$OUT/tmp/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$OUT/tmp/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
    entries+=("{\"idiom\":\"mac\",\"size\":\"${s}x${s}\",\"scale\":\"1x\",\"filename\":\"icon_${s}x${s}.png\"}")
    entries+=("{\"idiom\":\"mac\",\"size\":\"${s}x${s}\",\"scale\":\"2x\",\"filename\":\"icon_${s}x${s}@2x.png\"}")
done
cp "$ICONSET"/*.png "$APPICONSET/"
( IFS=,; echo "{\"images\":[${entries[*]}],\"info\":{\"version\":1,\"author\":\"xcode\"}}" ) > "$APPICONSET/Contents.json"
iconutil -c icns "$ICONSET" -o "$OUT/tmp/AppIcon.icns"
for bundle in "$APP" "$APPEX"; do
    cp "$OUT/tmp/AppIcon.icns" "$bundle/Contents/Resources/AppIcon.icns"
    xcrun actool "$OUT/tmp/Assets.xcassets" --compile "$bundle/Contents/Resources" --platform macosx \
        --minimum-deployment-target "$MIN_MACOS" --app-icon AppIcon \
        --output-partial-info-plist "$OUT/tmp/partial.plist" >/dev/null
    [ -f "$bundle/Contents/Resources/Assets.car" ] || { echo "error: actool did not produce Assets.car" >&2; exit 1; }
done
cp "$OUT/tmp/icon_1024.png" "$OUT/icon.png"

echo "== Signing"
if [ -z "${SIGN_IDENTITY:-}" ]; then
    SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
        | grep -E -m1 '"(Developer ID Application|Apple Development):' | awk '{print $2}' || true)"
    SIGN_IDENTITY="${SIGN_IDENTITY:--}"
fi
echo "identity: $SIGN_IDENTITY"
codesign --force --sign "$SIGN_IDENTITY" --entitlements Sources/Extension/Extension.entitlements "$APPEX"
codesign --force --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"

ditto -c -k --keepParent "$APP" "$OUT/PrintShare.zip"
rm -rf "$OUT/tmp"
echo "== Done: $APP and $OUT/PrintShare.zip"
