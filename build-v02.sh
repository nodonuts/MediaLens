#!/bin/zsh
set -euo pipefail

cd "${0:A:h}"

APP="$PWD/dist/MediaLens.app"
CLI="$APP/Contents/MacOS/mediainfo"
LIBS="$APP/Contents/Frameworks"

echo "========== COMPILE APPLICATION =========="
./build.sh

mkdir -p "$APP/Contents/Resources" "$LIBS"

echo "========== GENERATE ICON =========="
xcrun swift IconArt.swift "$PWD/AppIcon.png"

ICONSET="$PWD/MediaLens.iconset"
mkdir -p "$ICONSET"

function icon_size() {
    /usr/bin/sips -s format png \
      -z "$1" "$1" AppIcon.png \
      --out "$ICONSET/$2" >/dev/null
}

icon_size 16 icon_16x16.png
icon_size 32 icon_16x16@2x.png
icon_size 32 icon_32x32.png
icon_size 64 icon_32x32@2x.png
icon_size 128 icon_128x128.png
icon_size 256 icon_128x128@2x.png
icon_size 256 icon_256x256.png
icon_size 512 icon_256x256@2x.png
icon_size 512 icon_512x512.png
icon_size 1024 icon_512x512@2x.png

iconutil -c icns "$ICONSET" \
  -o "$APP/Contents/Resources/MediaLens.icns"

PLIST="$APP/Contents/Info.plist"

/usr/libexec/PlistBuddy \
  -c 'Set :CFBundleShortVersionString 0.2.0' "$PLIST"

/usr/libexec/PlistBuddy \
  -c 'Set :CFBundleVersion 2' "$PLIST"

/usr/libexec/PlistBuddy \
  -c 'Add :CFBundleIconFile string MediaLens.icns' "$PLIST"

plutil -lint "$PLIST"

echo "========== BUNDLE MEDIAINFO =========="
cp "$(command -v mediainfo)" "$CLI"
chmod +x "$CLI"

dylibbundler \
  -b -cd -ns -of \
  -x "$CLI" \
  -d "$LIBS" \
  -p '@executable_path/../Frameworks/'

echo "========== CHECK DEPENDENCIES =========="
if otool -L "$CLI" "$LIBS"/*.dylib |
    grep -E '^[[:space:]]+(/opt/homebrew/|/usr/local/|@rpath/)'
then
    echo "ERROR: An unresolved dependency remains."
    exit 1
fi

echo "========== SIGN APPLICATION =========="
for lib in "$LIBS"/*.dylib; do
    codesign --force --sign - --timestamp "$lib"
done

codesign --force --sign - --timestamp "$CLI"
codesign --force --sign - --timestamp "$APP"

echo "========== TEST BUNDLED ENGINE =========="
env -i HOME="$HOME" PATH=/usr/bin:/bin \
  "$CLI" --Version

echo "========== VERIFY SIGNATURE =========="
codesign --verify --deep --strict --verbose=2 "$APP"

echo "========== COMPLETE =========="
ls -ld "$APP"
du -sh "$APP"
