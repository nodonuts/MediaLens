#!/bin/zsh
set -euo pipefail

cd "${0:A:h}"

APP="$PWD/dist/MediaLens.app"
QUICK="$HOME/Library/Services/Analyze with MediaLens.workflow"
OUT="$HOME/Desktop/MediaLens-v0.2-AppleSilicon-$(date +%Y%m%d-%H%M%S).dmg"

test -x "$APP/Contents/MacOS/mediainfo"
test -f "$APP/Contents/Resources/MediaLens.icns"
test -d "$QUICK"

codesign --verify --deep --strict "$APP"

env -i PATH=/usr/bin:/bin HOME="$HOME" \
  "$APP/Contents/MacOS/mediainfo" --Version

STAGE="$(mktemp -d "${TMPDIR:-/tmp/}MediaLens-dmg.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

ditto "$APP" "$STAGE/MediaLens.app"
ditto "$QUICK" "$STAGE/Analyze with MediaLens.workflow"

ln -s /Applications "$STAGE/Applications"

mkdir -p "$STAGE/Source"

for name in \
  MediaLens.swift \
  IconArt.swift \
  build.sh \
  build-v02.sh \
  make-dmg-v02.sh
do
    cp "$name" "$STAGE/Source/$name"
done

cat > "$STAGE/Install MediaLens.command" <<'INSTALL'
#!/bin/zsh
set -euo pipefail

HERE="${0:A:h}"
SRC="$HERE/MediaLens.app"
DEST="/Applications/MediaLens.app"
FROM="$HERE/Analyze with MediaLens.workflow"
TO="$HOME/Library/Services/Analyze with MediaLens.workflow"

test -x "$SRC/Contents/MacOS/mediainfo"
test -d "$FROM"
codesign --verify --deep --strict "$SRC"

echo "Installing MediaLens v0.2..."

STAGED="/Applications/.MediaLens-install-$$.app"

sudo /usr/bin/ditto "$SRC" "$STAGED"
codesign --verify --deep --strict "$STAGED"

if [[ -d "$DEST" ]]; then
    BACKUP="/Applications/MediaLens.pre-v02.$(date +%Y%m%d-%H%M%S).app"
    sudo /bin/mv "$DEST" "$BACKUP"
    echo "Previous app backed up: $BACKUP"
fi

sudo /bin/mv "$STAGED" "$DEST"
codesign --verify --deep --strict "$DEST"

mkdir -p "$HOME/Library/Services"

if [[ -d "$TO" ]]; then
    /usr/bin/ditto "$TO" \
      "$TO.backup.$(date +%Y%m%d-%H%M%S)"
fi

/usr/bin/ditto "$FROM" "$TO"

/System/Library/CoreServices/pbs -flush
killall Finder >/dev/null 2>&1 || true

open "$DEST"

echo "Installation complete."
echo "Finder: Right-click media > Quick Actions > Analyze with MediaLens"
read '?Press Return to close this window: '
INSTALL

chmod +x "$STAGE/Install MediaLens.command"

cat > "$STAGE/INSTALL.txt" <<'INSTALL'
MEDIALENS 0.2
=============

Apple Silicon macOS application.

INSTALLATION

1. Quit any running copy of MediaLens.
2. Double-click "Install MediaLens.command".
3. Supply your administrator password if requested.
4. Open MediaLens normally from Applications.
5. Right-click a media file in Finder and select:
   Quick Actions > Analyze with MediaLens

The installer installs the Finder workflow for the
current macOS user.

If the Quick Action is hidden, enable it in your
macOS Services or Finder Quick Actions settings.

MediaInfo and its dependent libraries are bundled.
Homebrew is NOT required on the destination Mac.

This release is built for Apple Silicon (ARM64) and targets macOS 13.0 (Sonoma) or later.

The app is locally signed, not Developer ID notarized.
Gatekeeper may require manual approval.

Source code and build scripts are included.

Review third-party license and redistribution requirements
before making this early release publicly available.
INSTALL

echo "========== CREATE DISK IMAGE =========="

hdiutil create \
  -volname "MediaLens 0.2" \
  -srcfolder "$STAGE" \
  -format UDZO \
  "$OUT"

echo "========== VERIFY =========="
hdiutil verify "$OUT"

echo "========== SHA256 =========="
shasum -a 256 "$OUT"

echo "========== COMPLETE =========="
ls -lh "$OUT"
open -R "$OUT"
