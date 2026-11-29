#!/bin/zsh
set -euo pipefail

cd "${0:A:h}"

APP="$PWD/dist/MediaLens.app"

mkdir -p "$APP/Contents/MacOS"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
"http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>local.medialens.app</string>
    <key>CFBundleExecutable</key>
    <string>MediaLens</string>
    <key>CFBundleName</key>
    <string>MediaLens</string>
    <key>CFBundleDisplayName</key>
    <string>MediaLens</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.2.0</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>CFBundleIconFile</key>
    <string>MediaLens.icns</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Audio and Video</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.movie</string>
                <string>public.audio</string>
                <string>public.audiovisual-content</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
PLIST

SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"

echo "Building MediaLens for $ARCH..."

xcrun swiftc \
    -swift-version 5 \
    -parse-as-library \
    -O \
    -sdk "$SDK" \
    -target "${ARCH}-apple-macosx13.0" \
    MediaLens.swift \
    -o "$APP/Contents/MacOS/MediaLens"

codesign --force --sign - --timestamp "$APP"
codesign --verify --verbose "$APP"

echo "Built: $APP"
