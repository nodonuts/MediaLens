# MediaLens

A macOS app for inspecting media file details — formats, codecs, streams, bitrates, and more.

Think of it as a cleaner, more reliable alternative to MediaInfo and Invisor. Drop a file in and see everything about it.

## What It Does

- **Analyze** any video, audio, or subtitle file for format, codec, resolution, bitrate, frame rate, and more
- **Overview mode** — high-level summary at a glance
- **Details mode** — searchable field-by-field breakdown
- **Raw mode** — original MediaInfo JSON output
- **Copy** any value or summary to the clipboard with one click
- **Drag and drop** — drop files directly onto the window
- **Finder Quick Actions** — right-click any media file in Finder and select "Analyze with MediaLens"

## Requirements

- macOS 13.0 (Sonoma) or later
- Apple Silicon (M1/M2/M3/M4) — Intel (x86_64) builds not yet available

## Installation

### Build the DMG (required — pre-built releases coming soon)

Clone the repo first, then build:

```bash
git clone https://github.com/nodonuts/MediaLens.git
cd MediaLens

brew install media-info dylibbundler
mkdir -p ~/Library/Services && cp -r "Analyze with MediaLens.workflow" ~/Library/Services/
./build-v02.sh && ./make-dmg-v02.sh
```

This produces `MediaLens-v0.2-AppleSilicon-YYYYMMDD-HHMMSS.dmg` on your Desktop.

### Install from the DMG

1. Open the DMG (double-click)
2. Double-click **`Install MediaLens.command`**
3. Enter your password when prompted
4. Launch MediaLens from `/Applications` or Spotlight

The installer also sets up the Finder Quick Action — right-click any media file in Finder → **Quick Actions** → **Analyze with MediaLens**.

### Manual Install

If you prefer to skip the installer:

```bash
# Copy the app
sudo cp -R MediaLens.app /Applications/

# Copy the Finder workflow (optional, enables right-click analysis)
mkdir -p ~/Library/Services
cp -R "Analyze with MediaLens.workflow" ~/Library/Services/
/System/Library/CoreServices/pbs -flush
```

## Gatekeeper / First Launch

MediaLens is signed with a free Apple timestamp (no paid developer certificate). On first launch you may see:

> "MediaLens was downloaded from the Internet."

Click **Open** once. The app will stay trusted on your Mac.

## Building From Source

### Prerequisites

```bash
# Mediainfo CLI (bundled with the app)
brew install media-info

# dylibbundler (bundles mediainfo's shared libraries)
brew install dylibbundler
```

### Build Steps

```bash
# 1. Install the Automator workflow (needed by the DMG script)
mkdir -p ~/Library/Services
cp -r "Analyze with MediaLens.workflow" ~/Library/Services/

# 2. Build the app (compiles Swift + bundles mediainfo + libs + signs)
./build-v02.sh

# 3. Create the DMG
./make-dmg-v02.sh
```

The DMG is written to your Desktop.

## Architecture

MediaLens is a Swift/SwiftUI app that wraps the MediaInfo CLI:

```
MediaLens.app/
├── Contents/
│   ├── Info.plist
│   ├── MacOS/
│   │   ├── MediaLens       ← Swift app
│   │   └── mediainfo       ← bundled CLI
│   ├── Frameworks/
│   │   ├── libmediainfo.dylib
│   │   └── libzen.dylib
│   └── Resources/
│       └── MediaLens.icns
```

MediaInfo and its dependent libraries (`libzen`, `libmediainfo`) are fully bundled — **Homebrew is not required on the destination Mac**.

## License

Review the license requirements of MediaInfo and its dependencies (libzen, libmediainfo) before redistributing.

## Contact

Issues and pull requests welcome.
