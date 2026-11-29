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

### Clone the repo

```bash
git clone https://github.com/nodonuts/MediaLens.git
cd MediaLens
```

### Install dependencies

```bash
brew install media-info dylibbundler
```

### Install the Finder Quick Action (optional but recommended)

```bash
mkdir -p ~/Library/Services
cp -r "Analyze with MediaLens.workflow" ~/Library/Services/
```

This lets you right-click any media file in Finder and select **Quick Actions → Analyze with MediaLens**.

### Build the app and DMG

```bash
./build-v02.sh && ./make-dmg-v02.sh
```

This compiles the Swift app, bundles MediaInfo with its shared libraries, signs it with a free Apple timestamp, and creates a DMG on your Desktop.

### Install MediaLens

1. Open the DMG from your Desktop
2. Double-click **`Install MediaLens.command`**
3. Enter your password when prompted
4. Launch MediaLens from `/Applications` or Spotlight

### Manual install (skip the DMG installer)

```bash
sudo cp -R dist/MediaLens.app /Applications/
```

### Gatekeeper / First Launch

MediaLens is signed with a free Apple timestamp (no paid developer certificate). On first launch you may see:

> "MediaLens was downloaded from the Internet."

Click **Open** once. The app will stay trusted on your Mac.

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
