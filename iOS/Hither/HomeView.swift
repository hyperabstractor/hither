import Shared
import SwiftUI
import UniformTypeIdentifiers

/// The sessions open (tap one to go back to it), each paired Mac (its Desktop, its open windows and its apps, to open
/// as sessions, and its settings), this device as another's keyboard or another as this one's (KeyLink), and Macs
/// nearby to pair with.
struct HomeView: View {
    @ObservedObject var macs: Macs
    @ObservedObject var sessions: Sessions
    @ObservedObject var scene: SceneModel
    @ObservedObject var keys: KeyLink
    @State private var typing = false   // this device is a keyboard now (KeyboardScreen)
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var multipleWindows
    @State private var askingAddress = false
    @State private var address = ""
    @State private var locking: MacRef?
    @State private var sendingFiles: MacRef?

    /// A paired Mac, for sheets and dialogs about it.
    struct MacRef: Identifiable {
        let mac: Peer
        var id: String { mac.id }
    }

    static let desktop = Item(id: 0, app: "Desktop", bundle: desktopApp, title: "")

    var body: some View {
        NavigationStack {
            List {
                if !sessions.all.isEmpty { openSessions }
                ForEach(macs.paired, id: \.id) { mac in section(mac) }
                keyboard
                let unpaired = macs.nearby.filter { n in !macs.paired.contains { $0.id == n.id } }
                if macs.paired.isEmpty || !unpaired.isEmpty || macs.noLocalNetwork {
                    Section {
                        if unpaired.isEmpty {
                            HStack(spacing: 10) { ProgressView(); Text("Looking for Macs running Hither…").foregroundStyle(.secondary) }
                        }
                        ForEach(unpaired) { n in
                            Button { macs.pair(with: n) } label: {
                                Label {
                                    Text("Pair with \(n.name)")
                                    if !n.shares { Text("Share This Mac is off").font(.caption).foregroundStyle(.secondary) }
                                } icon: {
                                    Image(systemName: "desktopcomputer")
                                }
                            }
                            .disabled(!n.shares)
                        }
                        if macs.paired.isEmpty {
                            Button("Pair with Mac at Address…", systemImage: "network") { askingAddress = true }
                        }
                    } header: {
                        Text("Nearby Macs")
                    } footer: {
                        Text(macs.noLocalNetwork
                             ? "Hither can't look for Macs: turn on Local Network for it in Settings › Apps › Hither."
                             : "Open Hither on the Mac. You'll check that both screens show the same code.")
                    }
                }
            }
            .navigationTitle("Hither")
            .refreshable { await MainActor.run { macs.refresh() } }
            .toolbar {
                Menu {
                    Button("Pair with Mac at Address…", systemImage: "network") { askingAddress = true }
                    if !macs.paired.isEmpty || !keys.paired.isEmpty {
                        Divider()
                        ForEach(macs.paired, id: \.id) { mac in
                            Button("Unpair \(mac.name)", systemImage: "xmark.circle", role: .destructive) { macs.unpair(mac) }
                        }
                        ForEach(keys.paired, id: \.id) { p in
                            Button("Unpair \(p.name) (Keyboard)", systemImage: "xmark.circle", role: .destructive) { keys.unpair(p) }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Pairing")
            }
            .safeAreaInset(edge: .bottom) { TransferBar(macs: macs) }
        }
        .sheet(item: $macs.prompt) { CodeSheet(prompt: $0) }
        // (as a keyboard, the Keyboard screen shows its own)
        .sheet(item: Binding(get: { typing ? nil : keys.prompt }, set: { keys.prompt = $0 })) { CodeSheet(prompt: $0) }
        .alert("Couldn't Pair", isPresented: Binding(get: { !typing && keys.problem != nil }, set: { if !$0 { keys.problem = nil } })) {
            Button("OK") {}
        } message: {
            Text(keys.problem ?? "")
        }
        .fullScreenCover(isPresented: $typing) { KeyboardScreen(keys: keys) }
        .alert("Couldn't Pair", isPresented: Binding(get: { macs.problem != nil }, set: { if !$0 { macs.problem = nil } })) {
            Button("OK") {}
        } message: {
            Text(macs.problem ?? "")
        }
        .alert("Pair with a Mac at an Address", isPresented: $askingAddress) {
            TextField("mini-pb or 100.x.y.z", text: $address)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Pair") { macs.pair(address: address); address = "" }
            Button("Cancel", role: .cancel) { address = "" }
        } message: {
            Text("Its Tailscale name or IP address, for a Mac that isn't nearby. Hither must be running there, and you'll click Pair on its screen too. Hither keeps that address as a way back to it.")
        }
        .confirmationDialog(locking.map { "Lock \($0.mac.name)?" } ?? "", isPresented: Binding(get: { locking != nil }, set: { if !$0 { locking = nil } }),
                            titleVisibility: .visible, presenting: locking) { ref in
            Button("Lock", role: .destructive) { macs.lock(ref.mac) }
        } message: { _ in
            Text("It locks right away. Its Desktop shows the lock screen, where you can type its password.")
        }
        .sheet(item: $sendingFiles) { ref in
            DocumentPicker { urls in macs.sendFiles(urls, to: ref.mac, cleanup: urls) }.ignoresSafeArea()
        }
        // the session this window shows, over Home; switching to another keeps it up
        .fullScreenCover(isPresented: Binding(get: { scene.shown != nil }, set: { if !$0 { sessions.home(scene) } }),
                         onDismiss: { macs.refresh() }) {
            if let w = scene.shown { StreamScreen(macs: macs, sessions: sessions, scene: scene, window: w).id(w.id) }
        }
        #if DEBUG
        .onAppear(perform: testOpen)
        #endif
    }

    #if DEBUG
    /// Test hook: HITHER_TEST_OPEN=mini/@desktop (or mini/com.apple.TextEdit) opens that session at launch, so it can
    /// be checked without tapping; several, comma-separated, open one after another (the last shown), and "home" goes
    /// Home. A name that isn't paired opens one that can't connect: the controls, laid out.
    func testOpen() {
        guard let spec = ProcessInfo.processInfo.environment["HITHER_TEST_OPEN"], sessions.all.isEmpty else { return }
        for one in spec.split(separator: ",").map(String.init) {
            if one == "home" { sessions.home(scene); continue }
            let parts = one.split(separator: "/", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let mac = macs.paired.first { $0.name == parts[0] } ?? Peer(id: "test-\(parts[0])", name: parts[0], token: Data(count: 32))
            show(parts[1] == desktopApp ? Self.desktop : Item(id: 0, app: parts[1], bundle: parts[1], title: ""), on: mac)
        }
    }
    #endif

    @ViewBuilder func section(_ mac: Peer) -> some View {
        let windows = macs.windows[mac.id] ?? []
        let dark = macs.dark[mac.id] ?? false
        Section {
            Button { show(Self.desktop, on: mac) } label: {
                AppRow(item: Self.desktop, icon: nil, symbol: "display", detail: "Its whole screen: menu bar, Dock and every window")
            }
            .contextMenu { newWindowButton(Self.desktop, on: mac) }
            if macs.stopsSharing(mac) {
                Text("\(mac.name) isn't sharing its windows. Turn on Share This Mac in Hither's menu there.")
                    .foregroundStyle(.secondary)
            } else if windows.isEmpty {
                Text(macs.state[mac.id, default: ""].isEmpty ? "No windows open" : macs.state[mac.id]!)
                    .foregroundStyle(.secondary)
            }
            ForEach(windows, id: \.id) { w in
                Button { show(w, on: mac) } label: { AppRow(item: w, icon: macs.icons[w.bundle], detail: w.title) }
                    .swipeActions { Button("Close", role: .destructive) { macs.close(w, on: mac) } }
                    .contextMenu { newWindowButton(w, on: mac) }
            }
            NavigationLink("All Apps") { AppsView(macs: macs, mac: mac, open: { show($0, on: mac) }, openInNewWindow: multipleWindows ? { openInNewWindow($0, on: mac) } : nil) }
        } header: {
            HStack {
                Text(mac.name)
                if dark { Image(systemName: "moon.fill").accessibilityLabel("Keep Screen Dark is on") }
                Spacer()
                macMenu(mac, dark: dark)
            }
            .textCase(nil)
        } footer: {
            if dark {
                Text("Keep Screen Dark is on: \(mac.name)'s own monitors show black while you use it from here, and it locks 2 minutes after its last session closes or hangs up.")
            }
        }
    }

    /// This device as the keyboard of another showing Hither, and the other way round: the devices paired for it,
    /// and keyboards showing nearby to pair with.
    @ViewBuilder var keyboard: some View {
        Section {
            Button { typing = true } label: {
                AppRow(item: Item(id: 0, app: "Use as a Keyboard", bundle: "", title: ""), icon: nil, symbol: "keyboard",
                       detail: "Type here into what Hither shows on your other device")
            }
            ForEach(keys.paired, id: \.id) { p in
                LabeledContent {
                    Text(keys.keyboard?.id == p.id ? "Typing here" : "Paired")
                } label: {
                    Label(p.name, systemImage: p.name.hasPrefix("iPad") ? "ipad" : "iphone")
                }
                .swipeActions { Button("Unpair", role: .destructive) { keys.unpair(p) } }
            }
            ForEach(keys.nearby) { n in
                Button("Pair with \(n.name)'s Keyboard", systemImage: "keyboard.badge.ellipsis") { keys.pair(with: n) }
            }
        } header: {
            Text("Keyboard")
        } footer: {
            Text("Another iPhone or iPad can be this one's keyboard: open Hither there and tap Use as a Keyboard. Paired once, it connects by itself, on the same Wi-Fi or its hotspot, and types into the session you're using here.")
        }
    }

    /// Everything else about a Mac, out of the way of its windows (as in its submenu on a Mac).
    func macMenu(_ mac: Peer, dark: Bool) -> some View {
        Menu {
            Section {
                Button("Send Clipboard to \(mac.name)", systemImage: "doc.on.clipboard") { macs.sendClipboard(to: mac) }
                Button("Get Clipboard from \(mac.name)", systemImage: "clipboard") { macs.getClipboard(from: mac) }
                Button("Send Files to \(mac.name)…", systemImage: "folder") { sendingFiles = MacRef(mac: mac) }
            }
            Section {
                Toggle(isOn: Binding(get: { dark }, set: { macs.setDark($0, on: mac) })) {
                    Label("Keep Screen Dark", systemImage: "moon")
                    Text("Its monitors show black while you use it; it locks 2 minutes after you stop")
                }
                Toggle(isOn: Binding(get: { macs.awake[mac.id] ?? true }, set: { macs.setAwake($0, on: mac) })) {
                    Label("Keep Awake While Connected", systemImage: "sun.max")
                    Text("Its display doesn't turn off, and so doesn't lock, while you use it")
                }
                Button("Lock \(mac.name)…", systemImage: "lock") { locking = MacRef(mac: mac) }
            }
            Section {
                let current = macs.codec[mac.id] ?? "h264"
                Picker(selection: Binding(get: { current }, set: { macs.setCodec($0, on: mac) })) {
                    Text("H.264").tag("h264")
                    Text("HEVC").tag("hevc")
                    if current == "hevc422" { Text("HEVC 4:2:2 (Macs only; HEVC here)").tag("hevc422") }
                } label: {
                    Label("Video Codec", systemImage: "film")
                    Text("For every window \(mac.name) sends")
                }
                .pickerStyle(.menu)
            }
            Section {
                Button("Unpair \(mac.name)", systemImage: "xmark.circle", role: .destructive) { macs.unpair(mac) }
            }
        } label: {
            Image(systemName: "ellipsis.circle").font(.body)
        }
        .accessibilityLabel("\(mac.name) settings")
    }

    /// Open: its session if one is open, else a new one. This window shows it (what it showed stays open).
    func show(_ item: Item, on mac: Peer) { sessions.open(item, on: mac, in: scene) }

    // MARK: sessions

    /// What's open, in this window and others: tap one to show it here; close one, or all.
    var openSessions: some View {
        Section {
            ForEach(sessions.all) { w in
                let elsewhere = sessions.elsewhere(w, from: scene)
                Button { sessions.show(w, in: scene) } label: {
                    SessionRow(window: w, icon: w.isDesktop ? nil : macs.icons[w.item.bundle], elsewhere: elsewhere,
                               macName: macs.paired.count > 1 ? w.mac.name : nil)
                }
                .swipeActions { Button("Close", role: .destructive) { sessions.close(w) } }
                .contextMenu {
                    if multipleWindows && !elsewhere {
                        Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(value: w.id) }
                    }
                    Button("Close", systemImage: "xmark", role: .destructive) { sessions.close(w) }
                }
            }
            if sessions.all.count > 1 {
                Button("Close All", role: .destructive) { sessions.closeAll() }
            }
        } header: {
            Text("Open")
        } footer: {
            Text("A session you're not looking at stays connected for 5 minutes, then hangs up until you open it again. With Keep Screen Dark on, a Mac locks 2 minutes after its last session hangs up or closes.")
        }
    }

    @ViewBuilder func newWindowButton(_ item: Item, on mac: Peer) -> some View {
        if multipleWindows {
            Button("Open in New Window", systemImage: "macwindow.badge.plus") { openInNewWindow(item, on: mac) }
        }
    }

    /// In a window of its own (iPad); already shown in one, that window comes forward.
    func openInNewWindow(_ item: Item, on mac: Peer) {
        let w = sessions.session(for: item, on: mac, scale: scene.scale)
        if sessions.elsewhere(w, from: scene) { sessions.show(w, in: scene) } else { openWindow(value: w.id) }
    }
}

/// An open session in Home: what it shows, and how it is.
struct SessionRow: View {
    @ObservedObject var window: RemoteWindow
    let icon: UIImage?
    let elsewhere: Bool
    let macName: String?

    var body: some View {
        let detail = [macName, elsewhere ? "In another window" : window.summary].compactMap { $0 }.joined(separator: " · ")
        AppRow(item: Item(id: 0, app: window.title, bundle: window.item.bundle, title: ""), icon: icon,
               symbol: window.isDesktop ? "display" : nil, detail: detail)
    }
}

struct AppRow: View {
    let item: Item, icon: UIImage?
    var symbol: String? = nil
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon { Image(uiImage: icon).resizable() }
                else if let symbol { Image(systemName: symbol).resizable().scaledToFit().padding(3).foregroundStyle(.tint) }
                else { Image(systemName: "app.dashed").resizable().foregroundStyle(.secondary) }
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.app).foregroundStyle(.primary)
                if !detail.isEmpty && detail != item.app {
                    Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

/// Every app installed on the Mac, the ones opened from here lately first. Opening one that isn't running launches
/// it there.
struct AppsView: View {
    @ObservedObject var macs: Macs
    let mac: Peer
    let open: (Item) -> Void
    var openInNewWindow: ((Item) -> Void)?
    @State private var search = ""

    var body: some View {
        let apps = macs.apps[mac.id] ?? []
        let shown = search.isEmpty ? apps : apps.filter { $0.app.localizedCaseInsensitiveContains(search) }
        let recent = search.isEmpty ? macs.recent(on: mac) : []
        List {
            if !recent.isEmpty {
                Section("Recent") {
                    ForEach(recent, id: \.bundle) { a in
                        Button { open(a) } label: { AppRow(item: a, icon: macs.icons[a.bundle], detail: "") }
                            .contextMenu { newWindow(a) }
                    }
                }
            }
            Section(recent.isEmpty ? "" : "All Apps") {
                ForEach(shown, id: \.bundle) { a in
                    Button { open(a) } label: { AppRow(item: a, icon: macs.icons[a.bundle], detail: "") }
                        .contextMenu { newWindow(a) }
                }
            }
        }
        .overlay { if apps.isEmpty { ProgressView() } }
        .searchable(text: $search)
        .navigationTitle("Apps on \(mac.name)")
        .onAppear { if apps.isEmpty { macs.loadApps(mac) } }
    }

    @ViewBuilder func newWindow(_ a: Item) -> some View {
        if let openInNewWindow { Button("Open in New Window", systemImage: "macwindow.badge.plus") { openInNewWindow(a) } }
    }
}

/// Files to send, picked in the Files app. iOS hands over copies, which the copy removes when it's done.
struct DocumentPicker: UIViewControllerRepresentable {
    let picked: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        p.allowsMultipleSelection = true
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ c: UIDocumentPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(picked) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let picked: ([URL]) -> Void
        init(_ picked: @escaping ([URL]) -> Void) { self.picked = picked }
        func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { picked(urls) }
    }
}

/// The 6-digit code, to compare with the Mac's (or the other iPhone's or iPad's, pairing as a keyboard).
struct CodeSheet: View {
    let prompt: CodePrompt
    @State private var sent = false

    var body: some View {
        VStack(spacing: 18) {
            Text("Pair with \(prompt.mac)?").font(.title2.bold())
            Text(prompt.code).font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
            Text(sent ? "Now \(prompt.keyboard ? "tap" : "click") Pair on \(prompt.mac)."
                 : prompt.keyboard ? "Check that \(prompt.mac) shows the same code. Once paired, either can be the other's keyboard: what's typed on one goes into the Mac session the other shows."
                 : "Check that \(prompt.mac) shows the same code. Once paired, this device can open and control the Mac's apps.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if sent {
                ProgressView()
            } else {
                Button { sent = true; prompt.answer(true) } label: { Text("Pair").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            Button("Cancel", role: .cancel) { prompt.answer(false) }
        }
        .padding(24)
        .presentationDetents([.medium])
        .interactiveDismissDisabled()
    }
}
