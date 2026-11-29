import AppKit
import Combine
import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MediaLens 0.2: read-only MediaInfo JSON viewer for macOS.

struct Field: Identifiable {
    let key: String
    let value: String
    var id: String { key }
}


func videoCodecName(_ value: String) -> String {
    switch value.trimmingCharacters(
        in: .whitespacesAndNewlines
    ).uppercased() {
    case "HEVC", "H.265", "H265":
        return "H.265 (HEVC)"
    case "AVC", "H.264", "H264":
        return "H.264 (AVC)"
    default:
        return value
    }
}

struct Stream: Identifiable {
    let id: Int
    let kind: String
    let fields: [Field]

    func get(_ names: String...) -> String {
        for name in names {
            if let value = fields.first(where: { $0.key == name })?.value,
               !value.isEmpty { return value }
        }
        return "—"
    }

    var heading: String {
        let title = get("Title")
        switch kind {
        case "Video": return "Video · \(videoCodecName(get("Format")))"
        case "Audio":
            return "Audio · \(title == "—" ? get("Format") : title)"
        case "Text":
            return "Subtitle · \(get("Language", "Format"))"
        case "General": return "General"
        default: return kind
        }
    }
}

struct Report {
    let url: URL
    let streams: [Stream]
    let json: String

    var general: Stream? {
        streams.first(where: { $0.kind == "General" })
    }

    func count(_ kind: String) -> Int {
        streams.filter { $0.kind == kind }.count
    }

    var summary: String {
        var lines = [url.lastPathComponent, url.path]
        if let g = general {
            lines += [
                "Format: \(g.get("Format"))",
                "Size: \(size(g.get("FileSize")))",
                "Duration: \(duration(g.get("Duration")))",
                "Overall bitrate: \(rate(g.get("OverallBitRate")))"
            ]
        }
        for s in streams where s.kind != "General" {
            lines.append("\(s.heading) · \(s.get("Language"))")
        }
        return lines.joined(separator: "\n")
    }
}

func size(_ raw: String) -> String {
    guard let n = Int64(raw) else { return raw }
    return ByteCountFormatter.string(
        fromByteCount: n, countStyle: .binary
    )
}

func rate(_ raw: String) -> String {
    guard let n = Double(raw) else { return raw }
    return String(format: "%.1f Mb/s", n / 1_000_000)
}

func duration(_ raw: String) -> String {
    guard let n = Double(raw) else { return raw }
    let sec = Int(n)
    return String(
        format: "%d:%02d:%02d",
        sec / 3600, sec % 3600 / 60, sec % 60
    )
}

func copy(_ value: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(value, forType: .string)
}

enum Reader {
    static func analyze(_ url: URL) throws -> Report {
        let candidates = [
            Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/mediainfo").path,
            "/opt/homebrew/bin/mediainfo",
            "/usr/local/bin/mediainfo"
        ]

        guard let cli = candidates.first(where: {
            FileManager.default.isExecutableFile(atPath: $0)
        }) else {
            throw NSError(
                domain: "MediaLens",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "MediaInfo CLI is missing. Run: brew install media-info"
                ]
            )
        }

        let task = Process()
        task.executableURL = URL(fileURLWithPath: cli)
        task.arguments = ["--Output=JSON", "--Full", url.path]

        let stdout = Pipe()
        let stderr = Pipe()
        task.standardOutput = stdout
        task.standardError = stderr

        try task.run()

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        let errorData = stderr.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()

        guard task.terminationStatus == 0 else {
            let reason = String(
                data: errorData, encoding: .utf8
            ) ?? "Unknown error"

            throw NSError(
                domain: "MediaLens",
                code: Int(task.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: reason]
            )
        }

        guard let root = try JSONSerialization.jsonObject(
            with: data
        ) as? [String: Any],
        let media = root["media"] as? [String: Any],
        let tracks = media["track"] as? [[String: Any]] else {
            throw NSError(
                domain: "MediaLens",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unexpected MediaInfo JSON response"
                ]
            )
        }

        let important = [
            "Format", "Title", "FileSize", "Duration",
            "OverallBitRate", "Width", "Height",
            "FrameRate", "BitRate", "BitDepth",
            "HDR_Format", "Language", "Channels",
            "SamplingRate", "Default", "Forced"
        ]

        let streams = tracks.enumerated().map { idx, track in
            let keys = track.keys
                .filter { !$0.hasPrefix("@") }
                .sorted { a, b in
                    let x = important.firstIndex(of: a) ?? 999
                    let y = important.firstIndex(of: b) ?? 999
                    return x == y ? a < b : x < y
                }

            let fields: [Field] = keys.compactMap { key in
                guard let value = track[key],
                      !(value is NSNull) else { return nil }

                let rendered: String
                if let s = value as? String {
                    rendered = s
                } else if let n = value as? NSNumber {
                    rendered = n.stringValue
                } else {
                    rendered = String(describing: value)
                }
                return Field(key: key, value: rendered)
            }

            return Stream(
                id: idx,
                kind: track["@type"] as? String ?? "Other",
                fields: fields
            )
        }

        return Report(
            url: url,
            streams: streams,
            json: String(data: data, encoding: .utf8) ?? ""
        )
    }
}

@MainActor
final class Library: ObservableObject {
    static let shared = Library()

    @Published var urls: [URL] = []
    @Published var selected = ""
    @Published var results: [String: Report] = [:]
    @Published var loading: Set<String> = []
    @Published var failures: [String: String] = [:]

    var current: Report? { results[selected] }

    func open(_ files: [URL]) {
        for url in files where url.isFileURL {
            var isDir: ObjCBool = false
            let file = url.standardizedFileURL

            guard FileManager.default.fileExists(
                atPath: file.path,
                isDirectory: &isDir
            ), !isDir.boolValue else { continue }

            let path = file.path

            if !urls.contains(where: { $0.path == path }) {
                urls.append(file)
            }

            selected = path

            if results[path] != nil || loading.contains(path) {
                continue
            }

            loading.insert(path)

            Task {
                do {
                    let result = try await Task.detached(
                        priority: .userInitiated
                    ) {
                        try Reader.analyze(file)
                    }.value

                    results[path] = result
                } catch {
                    failures[path] = error.localizedDescription
                }
                loading.remove(path)
            }
        }

        NSApp.activate(ignoringOtherApps: true)
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Analyze"

        if panel.runModal() == .OK {
            open(panel.urls)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(
        _ application: NSApplication,
        openFiles filenames: [String]
    ) {
        Task { @MainActor in
            Library.shared.open(
                filenames.map { URL(fileURLWithPath: $0) }
            )
            application.reply(toOpenOrPrint: .success)
        }
    }

    func application(
        _ application: NSApplication,
        open urls: [URL]
    ) {
        Task { @MainActor in
            Library.shared.open(urls)
        }
    }
}

@main
struct MediaLensApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    var appDelegate

    @AppStorage("textSize")
    private var textSize = 13.0

    var body: some Scene {
        WindowGroup {
            MediaView()
                .frame(minWidth: 850, minHeight: 600)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Media…") {
                    Library.shared.choose()
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandMenu("Text Size") {
                Button("Increase") {
                    textSize = min(24, textSize + 1)
                }
                .keyboardShortcut("+", modifiers: .command)

                Button("Decrease") {
                    textSize = max(10, textSize - 1)
                }
                .keyboardShortcut("-", modifiers: .command)

                Button("Reset") {
                    textSize = 13
                }
                .keyboardShortcut("0", modifiers: .command)
            }
        }
    }
}

struct MediaView: View {
    @ObservedObject
    private var library = Library.shared

    @AppStorage("appearance")
    private var appearance = "System"

    @AppStorage("textSize")
    private var textSize = 13.0

    @AppStorage("mode")
    private var mode = "Overview"

    @State private var filter = ""
    @State private var dropping = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Label("MediaLens", systemImage: "film.stack")
                    .font(.headline)

                if library.urls.count > 1 {
                    Picker("File", selection: $library.selected) {
                        ForEach(library.urls, id: \.path) { file in
                            Text(file.lastPathComponent)
                                .tag(file.path)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 280)
                }

                Spacer()

                Picker("View", selection: $mode) {
                    Text("Overview").tag("Overview")
                    Text("Details").tag("Details")
                    Text("Raw").tag("Raw")
                }
                .pickerStyle(.segmented)
                .frame(width: 260)

                Button("Open…") { library.choose() }

                Menu {
                    ForEach(
                        ["System", "Light", "Dark"],
                        id: \.self
                    ) { choice in
                        Button(choice) { appearance = choice }
                    }
                } label: {
                    Image(systemName: "circle.lefthalf.filled")
                }
                .help("Appearance")

                Menu {
                    Button("Larger") {
                        textSize = min(24, textSize + 1)
                    }
                    Button("Smaller") {
                        textSize = max(10, textSize - 1)
                    }
                    Button("Reset") { textSize = 13 }
                } label: {
                    Image(systemName: "textformat.size")
                }
                .help("Text size")
            }
            .padding(12)

            Divider()

            if let r = library.current {
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(r.url.lastPathComponent)
                                    .font(.system(
                                        size: textSize + 7,
                                        weight: .bold
                                    ))

                                Text(r.url.path)
                                    .font(.system(size: textSize - 1))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }

                            Spacer()

                            Button("Copy Summary") {
                                copy(r.summary)
                            }
                        }

                        if mode == "Overview" {
                            overview(r)
                        } else if mode == "Details" {
                            details(r)
                        } else {
                            HStack {
                                Text("Original MediaInfo JSON")
                                    .font(.headline)
                                Spacer()
                                Button("Copy JSON") {
                                    copy(r.json)
                                }
                            }

                            Text(r.json)
                                .font(.system(
                                    size: textSize,
                                    design: .monospaced
                                ))
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: 1250, alignment: .leading)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }

            } else if library.loading.contains(library.selected) {
                Spacer()
                ProgressView("Analyzing…")
                Spacer()

            } else if let err = library.failures[library.selected] {
                Spacer()
                Text("Analysis failed: \(err)")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .padding()
                Spacer()

            } else {
                Spacer()
                Image(systemName: "film.stack")
                    .font(.system(size: 45))
                    .foregroundStyle(.secondary)
                Text("Drop a media file here, or open one from Finder")
                    .padding()
                Button("Open Media…") { library.choose() }
                Spacer()
            }
        }
        .preferredColorScheme(
            appearance == "Dark" ? .dark :
            appearance == "Light" ? .light : nil
        )
        .onDrop(
            of: [UTType.fileURL.identifier],
            isTargeted: $dropping
        ) { providers in
            for provider in providers where
                provider.hasItemConformingToTypeIdentifier(
                    UTType.fileURL.identifier
                ) {
                _ = provider.loadItem(
                    forTypeIdentifier: UTType.fileURL.identifier,
                    options: nil
                ) { item, _ in
                    let url = (item as? URL) ??
                        (item as? Data).flatMap {
                            URL(
                                dataRepresentation: $0,
                                relativeTo: nil
                            )
                        }

                    if let url {
                        Task { @MainActor in
                            library.open([url])
                        }
                    }
                }
            }
            return !providers.isEmpty
        }
    }

    private func overview(_ r: Report) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                metric(
                    "CONTAINER",
                    r.general?.get("Format") ?? "—"
                )
                metric(
                    "SIZE",
                    size(r.general?.get("FileSize") ?? "—")
                )
                metric(
                    "DURATION",
                    duration(r.general?.get("Duration") ?? "—")
                )
                metric(
                    "BITRATE",
                    rate(r.general?.get("OverallBitRate") ?? "—")
                )
            }

            Text(
                "\(r.count("Video")) video · " +
                "\(r.count("Audio")) audio · " +
                "\(r.count("Text")) subtitles"
            )
            .foregroundStyle(.secondary)

            ForEach(r.streams.filter { $0.kind != "General" }) { s in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(s.heading)
                            .font(.system(
                                size: textSize + 3,
                                weight: .bold
                            ))

                        Spacer()

                        Button {
                            copy(s.fields.map {
                                "\($0.key): \($0.value)"
                            }.joined(separator: "\n"))
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .help("Copy stream")
                    }

                    if s.kind == "Video" {
                        line(
                            "Resolution",
                            "\(s.get("Width")) × \(s.get("Height"))"
                        )
                        line("Codec", videoCodecName(s.get("Format")))
                        line(
                            "Frame rate",
                            s.get("FrameRate_String", "FrameRate")
                        )
                        line("Bitrate", rate(s.get("BitRate")))
                        line("HDR", s.get("HDR_Format"))

                    } else if s.kind == "Audio" {
                        line(
                            "Format",
                            s.get("Format_Commercial_IfAny", "Format")
                        )
                        line(
                            "Channels",
                            s.get("Channels", "Channel_s_")
                        )
                        line("Language", s.get("Language"))
                        line("Bitrate", rate(s.get("BitRate")))
                        line(
                            "Sample rate",
                            s.get("SamplingRate_String", "SamplingRate")
                        )

                    } else if s.kind == "Text" {
                        line("Format", s.get("Format"))
                        line("Language", s.get("Language"))
                        line(
                            "Default / Forced",
                            "\(s.get("Default")) / \(s.get("Forced"))"
                        )

                    } else {
                        line("Format", s.get("Format"))
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Color.primary.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 10)
                )
            }
        }
    }

    private func details(_ r: Report) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Search all fields…", text: $filter)
                .textFieldStyle(.roundedBorder)

            ForEach(r.streams) { stream in
                let fields = stream.fields.filter {
                    filter.isEmpty ||
                    $0.key.localizedCaseInsensitiveContains(filter) ||
                    $0.value.localizedCaseInsensitiveContains(filter)
                }

                if !fields.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(stream.heading).font(.headline)
                            Text("\(fields.count) fields")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Copy Section") {
                                copy(fields.map {
                                    "\($0.key): \($0.value)"
                                }.joined(separator: "\n"))
                            }
                        }

                        ForEach(fields) { field in
                            line(
                                field.key.replacingOccurrences(
                                    of: "_", with: " "
                                ),
                                field.value
                            )
                            Divider()
                        }
                    }
                    .padding(14)
                    .background(
                        Color.primary.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                }
            }
        }
    }

    private func metric(
        _ label: String,
        _ value: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: textSize - 2))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(
                    size: textSize + 1,
                    weight: .semibold
                ))
                .textSelection(.enabled)
        }
        .frame(
            maxWidth: .infinity,
            minHeight: 55,
            alignment: .topLeading
        )
        .padding(10)
        .background(
            Color.primary.opacity(0.05),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }

    private func line(
        _ name: String,
        _ value: String
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(name)
                .foregroundStyle(.secondary)
                .frame(width: 170, alignment: .leading)

            Text(value)
                .textSelection(.enabled)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )

            Button {
                copy(value)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.plain)
            .help("Copy \(name)")
        }
        .font(.system(size: textSize))
    }
}
