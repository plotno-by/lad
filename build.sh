#!/bin/sh
# Builds the app into build. Without arguments it is the development version "Lad New",
# with "release" it is Lad in a disk image, signed with the Developer ID certificate and notarized.
#
# @see https://developer.apple.com/documentation/security/customizing-the-notarization-workflow
# @see https://ss64.com/mac/hdiutil.html
set -e
cd "$(dirname "$0")"
NAME="Lad New"
ID="by.plotno.lad.dev"
if [ "$1" = "release" ]; then
  NAME="Lad"
  ID="by.plotno.lad"
fi
APP="build/$NAME.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/icon.iconset
swiftc -parse-as-library -swift-version 5 -O -target arm64-apple-macos14 Sources/*.swift -o "$APP/Contents/MacOS/Lad"
cp Resources/Info.plist "$APP/Contents/"
plutil -replace CFBundleName -string "$NAME" "$APP/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string "$NAME" "$APP/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$ID" "$APP/Contents/Info.plist"
cp -R Resources/*.lproj Resources/icons Resources/Commissioner.ttf Resources/agreement.json Resources/relaunch.sh Resources/OFL.txt Resources/osquery-LICENSE.txt "$APP/Contents/Resources/"
for size in 16 32 128 256 512; do
  sips -s format png -z $size $size Resources/icon.svg --out "build/icon.iconset/icon_${size}x${size}.png" >/dev/null
  sips -s format png -z $((size * 2)) $((size * 2)) Resources/icon.svg --out "build/icon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns build/icon.iconset -o "$APP/Contents/Resources/icon.icns"
rm -r build/icon.iconset
if [ "$1" = "release" ]; then
  codesign --force --options runtime --timestamp --entitlements Resources/Lad.entitlements --sign "$APPLE_SIGNING_IDENTITY" "$APP"
  IMAGE="build/lad_aarch64.dmg"
  mkdir build/image
  cp -R "$APP" build/image/
  ln -s /Applications build/image/Applications
  hdiutil create -volname "$NAME" -srcfolder build/image -fs HFS+ -format UDZO -quiet "$IMAGE"
  rm -r build/image
  codesign --force --timestamp --sign "$APPLE_SIGNING_IDENTITY" "$IMAGE"
  xcrun notarytool submit "$IMAGE" --key "$APPLE_API_KEY_PATH" --key-id "$APPLE_API_KEY" --issuer "$APPLE_API_ISSUER" --wait
  xcrun stapler staple "$IMAGE"
else
  codesign --force --sign - -r="designated => identifier \"$ID\"" "$APP"
fi
