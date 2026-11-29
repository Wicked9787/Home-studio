import SwiftUI
import UIKit
import Network

// MARK: - App

@main
struct HomeStudioApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                IconsView().tabItem { Label("Icons", systemImage: "square.grid.2x2.fill") }
                WallpapersView().tabItem { Label("Wallpapers", systemImage: "photo.fill") }
            }
        }
    }
}

// MARK: - Icons

struct AppEntry: Identifiable {
    let name: String
    let url: String
    let symbol: String
    var id: String { name }
}

let catalog: [AppEntry] = [
    AppEntry(name: "Messages", url: "sms:", symbol: "message.fill"),
    AppEntry(name: "Mail", url: "message://", symbol: "envelope.fill"),
    AppEntry(name: "Safari", url: "x-web-search://", symbol: "safari.fill"),
    AppEntry(name: "Maps", url: "maps://", symbol: "map.fill"),
    AppEntry(name: "Music", url: "music://", symbol: "music.note"),
    AppEntry(name: "Podcasts", url: "podcasts://", symbol: "dot.radiowaves.left.and.right"),
    AppEntry(name: "Notes", url: "mobilenotes://", symbol: "note.text"),
    AppEntry(name: "Calendar", url: "calshow://", symbol: "calendar"),
    AppEntry(name: "Reminders", url: "x-apple-reminderkit://", symbol: "checklist"),
    AppEntry(name: "Settings", url: "App-Prefs:", symbol: "gearshape.fill"),
    AppEntry(name: "Photos", url: "photos-redirect://", symbol: "photo.fill"),
    AppEntry(name: "Files", url: "shareddocuments://", symbol: "folder.fill"),
    AppEntry(name: "Shortcuts", url: "shortcuts://", symbol: "square.stack.3d.up.fill"),
    AppEntry(name: "Wallet", url: "shoebox://", symbol: "wallet.pass.fill"),
    AppEntry(name: "Health", url: "x-apple-health://", symbol: "heart.fill"),
    AppEntry(name: "Home", url: "x-hm://", symbol: "house.fill"),
    AppEntry(name: "App Store", url: "itms-apps://", symbol: "bag.fill"),
    AppEntry(name: "Weather", url: "weather://", symbol: "cloud.sun.fill"),
    AppEntry(name: "YouTube", url: "youtube://", symbol: "play.rectangle.fill"),
    AppEntry(name: "Spotify", url: "spotify://", symbol: "waveform"),
    AppEntry(name: "Instagram", url: "instagram://", symbol: "camera.fill"),
    AppEntry(name: "WhatsApp", url: "whatsapp://", symbol: "bubble.left.fill"),
    AppEntry(name: "Netflix", url: "nflx://", symbol: "tv.fill")
]

struct IconArt: View {
    let symbol: String
    let top: Color
    let bottom: Color
    let glyph: Color
    var body: some View {
        ZStack {
            LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .foregroundStyle(glyph)
                .padding(120)
        }
        .frame(width: 512, height: 512)
    }
}

func buildProfile(_ items: [(name: String, url: String, png: Data)]) -> Data? {
    let clips: [[String: Any]] = items.map { item -> [String: Any] in
        let key = item.name.lowercased().filter { $0.isLetter || $0.isNumber }
        return [
            "PayloadType": "com.apple.webClip.managed",
            "PayloadVersion": 1,
            "PayloadIdentifier": "app.homestudio.clip.\(key)",
            "PayloadUUID": UUID().uuidString,
            "PayloadDisplayName": item.name,
            "Label": item.name,
            "URL": item.url,
            "Icon": item.png,
            "IsRemovable": true,
            "FullScreen": true,
            "Precomposed": true
        ]
    }
    let profile: [String: Any] = [
        "PayloadType": "Configuration",
        "PayloadVersion": 1,
        "PayloadIdentifier": "app.homestudio.profile",
        "PayloadUUID": UUID().uuidString,
        "PayloadDisplayName": "Home Studio Icons",
        "PayloadOrganization": "Home Studio",
        "PayloadContent": clips
    ]
    return try? PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
}

/// Tiny one-shot web server on this phone so Safari can download the profile.
final class ProfileServer {
    private var listener: NWListener?

    func serve(_ data: Data, onReady: @escaping (UInt16) -> Void) {
        listener?.cancel()
        guard let l = try? NWListener(using: .tcp) else { return }
        listener = l
        l.newConnectionHandler = { conn in
            conn.start(queue: .global())
            conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { _, _, _, _ in
                let head = "HTTP/1.1 200 OK\r\nContent-Type: application/x-apple-aspen-config\r\nContent-Length: \(data.count)\r\nConnection: close\r\n\r\n"
                var out = Data(head.utf8)
                out.append(data)
                conn.send(content: out, completion: .contentProcessed { _ in conn.cancel() })
            }
        }
        l.stateUpdateHandler = { state in
            if case .ready = state, let port = l.port?.rawValue {
                DispatchQueue.main.async { onReady(port) }
            }
        }
        l.start(queue: .global())
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) { [weak self] in
            self?.listener?.cancel()
        }
    }
}

struct IconsView: View {
    @State private var picked: Set<String> = []
    @State private var top = Color(red: 0.42, green: 0.30, blue: 0.95)
    @State private var bottom = Color(red: 0.08, green: 0.08, blue: 0.28)
    @State private var glyph = Color.white
    @State private var custom: [AppEntry] = []
    @State private var newName = ""
    @State private var newURL = ""
    @State private var status = ""
    @State private var server = ProfileServer()

    private var all: [AppEntry] { catalog + custom }

    var body: some View {
        NavigationStack {
            Form {
                Section("Style") {
                    HStack {
                        Spacer()
                        IconArt(symbol: "star.fill", top: top, bottom: bottom, glyph: glyph)
                            .scaleEffect(90.0 / 512.0, anchor: .center)
                            .frame(width: 90, height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        Spacer()
                    }
                    ColorPicker("Top color", selection: $top)
                    ColorPicker("Bottom color", selection: $bottom)
                    ColorPicker("Symbol color", selection: $glyph)
                }
                Section("Pick apps") {
                    ForEach(all) { e in
                        Button {
                            if picked.contains(e.id) { picked.remove(e.id) } else { picked.insert(e.id) }
                        } label: {
                            HStack {
                                Image(systemName: e.symbol).frame(width: 28)
                                Text(e.name)
                                Spacer()
                                if picked.contains(e.id) { Image(systemName: "checkmark") }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }
                Section("Add your own") {
                    TextField("Name", text: $newName)
                    TextField("URL scheme, e.g. myapp://", text: $newURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Add") {
                        let n = newName.trimmingCharacters(in: .whitespaces)
                        let u = newURL.trimmingCharacters(in: .whitespaces)
                        guard !n.isEmpty, !u.isEmpty else { return }
                        custom.append(AppEntry(name: n, url: u, symbol: "app.fill"))
                        newName = ""
                        newURL = ""
                    }
                }
                Section {
                    Button("Create \(picked.count) icon\(picked.count == 1 ? "" : "s")") { install() }
                        .disabled(picked.isEmpty)
                    if !status.isEmpty {
                        Text(status).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Icons")
        }
    }

    private func install() {
        var items: [(name: String, url: String, png: Data)] = []
        for e in all where picked.contains(e.id) {
            let r = ImageRenderer(content: IconArt(symbol: e.symbol, top: top, bottom: bottom, glyph: glyph))
            r.scale = 1
            if let png = r.uiImage?.pngData() { items.append((name: e.name, url: e.url, png: png)) }
        }
        guard let profile = buildProfile(items) else {
            status = "Couldn't build the profile."
            return
        }
        status = "Opening Safari. Tap Allow, then Settings > Profile Downloaded > Install."
        server.serve(profile) { port in
            guard let url = URL(string: "http://127.0.0.1:\(port)/HomeStudioIcons.mobileconfig") else { return }
            var task = UIBackgroundTaskIdentifier.invalid
            task = UIApplication.shared.beginBackgroundTask {
                UIApplication.shared.endBackgroundTask(task)
            }
            UIApplication.shared.open(url)
            DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
                UIApplication.shared.endBackgroundTask(task)
            }
        }
    }
}

// MARK: - Wallpapers

struct WallArt: View {
    let style: Int
    let c1: Color
    let c2: Color
    let c3: Color
    let size: CGSize

    var body: some View {
        let w = size.width
        let h = size.height
        ZStack {
            if style == 0 {
                LinearGradient(colors: [c1, c2, c3], startPoint: .top, endPoint: .bottom)
            } else if style == 1 {
                Color.black
                Circle().fill(c1).frame(width: w * 0.9, height: w * 0.9)
                    .offset(x: -w * 0.25, y: -h * 0.25).blur(radius: w * 0.18)
                Circle().fill(c2).frame(width: w, height: w)
                    .offset(x: w * 0.3, y: h * 0.05).blur(radius: w * 0.18)
                Circle().fill(c3).frame(width: w * 0.9, height: w * 0.9)
                    .offset(x: -w * 0.1, y: h * 0.32).blur(radius: w * 0.18)
            } else {
                c1
            }
        }
        .frame(width: w, height: h)
        .clipped()
    }
}

struct WallpapersView: View {
    @State private var style = 0
    @State private var c1 = Color(red: 0.42, green: 0.25, blue: 0.95)
    @State private var c2 = Color(red: 0.10, green: 0.50, blue: 0.90)
    @State private var c3 = Color(red: 0.04, green: 0.04, blue: 0.18)
    @State private var status = ""

    private var full: CGSize { UIScreen.main.nativeBounds.size }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        WallArt(style: style, c1: c1, c2: c2, c3: c3,
                                size: CGSize(width: 170, height: 170 * full.height / full.width))
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        Spacer()
                    }
                }
                Section("Style") {
                    Picker("Style", selection: $style) {
                        Text("Gradient").tag(0)
                        Text("Aurora").tag(1)
                        Text("Solid").tag(2)
                    }
                    .pickerStyle(.segmented)
                    ColorPicker("Color 1", selection: $c1)
                    ColorPicker("Color 2", selection: $c2)
                    ColorPicker("Color 3", selection: $c3)
                }
                Section {
                    Button("Save to Photos") { save() }
                    if !status.isEmpty {
                        Text(status).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Wallpapers")
        }
    }

    private func save() {
        let r = ImageRenderer(content: WallArt(style: style, c1: c1, c2: c2, c3: c3, size: full))
        r.scale = 1
        guard let img = r.uiImage else {
            status = "Couldn't render the wallpaper."
            return
        }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        status = "Saved. In Photos, open it > Share > Use as Wallpaper."
    }
}
