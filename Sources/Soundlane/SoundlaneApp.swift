import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SoundlaneCore

private struct Palette {
    let scheme: ColorScheme
    var dark: Bool { scheme == .dark }
    var background: Color { dark ? .black : .white }
    var panel: Color { Color(white: dark ? 0.06 : 0.96) }
    var foreground: Color { Color(white: dark ? 0.98 : 0.09) }
    var secondary: Color { Color(white: dark ? 0.70 : 0.38) }
    var divider: Color { foreground.opacity(dark ? 0.13 : 0.12) }
    var button: Color { foreground.opacity(0.10) }
}

extension Appearance {
    var colorScheme: ColorScheme? {
        switch self { case .light: return .light; case .dark: return .dark; case .system: return nil }
    }
    var symbol: String {
        switch self { case .light: return "sun.max"; case .dark: return "moon"; case .system: return "display" }
    }
}

// Keep the native traffic lights, but let the SwiftUI header occupy their row.
// Also normalize restored windows from v1.0.1 on first attachment.
private struct PlayerWindow: NSViewRepresentable {
    var expanded: Bool
    func makeNSView(context: Context) -> Bridge { Bridge() }
    func updateNSView(_ view: Bridge, context: Context) {
        view.expanded = expanded
        view.scheduleUpdate()
    }
    final class Bridge: NSView {
        var expanded = true
        private weak var configuredWindow: NSWindow?
        private var previousExpanded: Bool?
        private var pending = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleUpdate()
        }
        func scheduleUpdate() {
            guard !pending else { return }
            pending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.pending = false
                self.configure()
            }
        }
        private func configure() {
            guard let window else { return }
            let first = configuredWindow !== window
            if first {
                configuredWindow = window
                window.styleMask.insert(.fullSizeContentView)
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.titlebarSeparatorStyle = .none
                window.isMovableByWindowBackground = true
            }
            guard first || previousExpanded != expanded else { return }
            previousExpanded = expanded
            let old = window.frame
            let width = first ? PlayerLayout.width : max(PlayerLayout.minimumWidth, old.width)
            let height = PlayerLayout.height(expanded: expanded)
            let target = NSRect(x: old.midX - width / 2, y: old.maxY - height, width: width, height: height)
            window.setFrame(target, display: true, animate: !first)
        }
    }
}
extension Theme { var color: Color { Color(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255) } }

@main struct SoundlaneApp: App {
    @StateObject private var player = Player()
    var body: some Scene {
        WindowGroup("Soundlane") {
            PlayerView(player: player)
                .preferredColorScheme(player.appearance.colorScheme)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in player.save() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: PlayerLayout.width, height: PlayerLayout.expandedHeight)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Add Files…") { player.choose() }.keyboardShortcut("o")
                Button("Add Folder…") { player.choose(folder: true) }.keyboardShortcut("o", modifiers: [.command, .shift])
            }
            CommandMenu("Playback") {
                Button(player.playing ? "Pause" : "Play") { player.toggle() }.keyboardShortcut(.space, modifiers: [])
                Button("Next Track") { player.next() }.keyboardShortcut(.rightArrow, modifiers: [.command])
                Button("Previous Track") { player.previous() }.keyboardShortcut(.leftArrow, modifiers: [.command])
                Toggle("Shuffle", isOn: $player.shuffle)
                Button("Repeat: \(player.repeatMode.rawValue.capitalized)") { player.repeatMode = player.repeatMode.next }
            }
            CommandMenu("Theme") {
                Picker("Accent", selection: $player.theme) { ForEach(Theme.allCases) { theme in Text(theme.name).tag(theme) } }
                Divider()
                Picker("Appearance", selection: $player.appearance) { ForEach(Appearance.allCases) { appearance in Text(appearance.name).tag(appearance) } }
            }
        }
        Settings { ThemeSettings(player: player).preferredColorScheme(player.appearance.colorScheme) }
    }
}

struct WaveMark: View {
    var color: Color = .primary
    var body: some View {
        HStack(spacing: 2.5) { ForEach(Array([6.0, 11, 18, 11, 6].enumerated()), id: \.offset) { _, height in Capsule().fill(color).frame(width: 2.5, height: height) } }
        .accessibilityHidden(true)
    }
}

struct PlayerView: View {
    @ObservedObject var player: Player
    @Environment(\.colorScheme) private var scheme
    private var colors: Palette { Palette(scheme: scheme) }
    private var panel: Color { colors.panel }
    private var divider: Color { colors.divider }
    private var secondary: Color { colors.secondary }
    @AppStorage("playlistExpanded") private var expanded = true
    @State private var showThemes = false
    @State private var clearConfirm = false
    @State private var dropTarget = false
    var accent: Color { player.theme.color }
    var body: some View {
        VStack(spacing: 0) {
            titlebar
            Rectangle().fill(divider).frame(height: 1)
            nowPlaying
            Rectangle().fill(divider).frame(height: 1)
            playlistHeader
            if expanded {
                Rectangle().fill(divider).frame(height: 1)
                playlist.frame(minHeight: 100, maxHeight: .infinity)
            }
        }
        .frame(minWidth: PlayerLayout.minimumWidth, idealWidth: PlayerLayout.width, maxWidth: .infinity,
               minHeight: expanded ? PlayerLayout.compactHeight + 101 : PlayerLayout.compactHeight,
               idealHeight: PlayerLayout.height(expanded: expanded), maxHeight: .infinity, alignment: .top)
        .foregroundStyle(colors.foreground)
        .background(colors.background)
        .background(PlayerWindow(expanded: expanded).allowsHitTesting(false))
        .ignoresSafeArea(.container, edges: .top)
        .overlay { if dropTarget { RoundedRectangle(cornerRadius: 10).strokeBorder(accent, style: StrokeStyle(lineWidth: 2, dash: [6])).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in player.add(urls); return true } isTargeted: { dropTarget = $0 }
        .alert("Soundlane", isPresented: Binding(get: { player.message != nil }, set: { if !$0 { player.message = nil } })) { Button("OK") { player.message = nil } } message: { Text(player.message ?? "") }
        .confirmationDialog("Clear playlist?", isPresented: $clearConfirm) { Button("Clear Playlist", role: .destructive) { player.clear() }; Button("Cancel", role: .cancel) {} } message: { Text("This removes entries from Soundlane, not your music files.") }
    }
    private var titlebar: some View {
        ZStack {
            HStack(spacing: 5) { WaveMark(color: colors.foreground); Text("Soundlane").font(.system(size: 13, weight: .semibold)) }
            HStack { Spacer(); Button { showThemes.toggle() } label: { Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)).frame(width: 28, height: 26) }.buttonStyle(.plain).help("Themes and settings").popover(isPresented: $showThemes, arrowEdge: .bottom) { ThemeSettings(player: player) } }
        }.padding(.horizontal, 9).frame(height: PlayerLayout.titleHeight).background(panel)
    }
    private var nowPlaying: some View {
        HStack(alignment: .center, spacing: 18) {
            Group {
                if let image = player.artwork { Image(nsImage: image).resizable().aspectRatio(contentMode: .fill) }
                else { ZStack { Color(white: colors.dark ? 0.12 : 0.92); Image(systemName: "music.note").font(.system(size: 32, weight: .light)).foregroundStyle(secondary) } }
            }.frame(width: PlayerLayout.artworkSize, height: PlayerLayout.artworkSize).clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(player.current?.title ?? "Nothing Playing").font(.system(size: 17, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                        Text(player.current?.artist ?? "Add your local music").font(.system(size: 12)).foregroundStyle(secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Button { if let track = player.current { player.toggleFavorite(track) } } label: {
                        Image(systemName: player.current.map { player.favorites.contains($0.url) } == true ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(player.current.map { player.favorites.contains($0.url) } == true ? accent : colors.foreground)
                    }.buttonStyle(.plain).disabled(player.current == nil).help("Favorite")
                }
                HStack(spacing: 6) {
                    Text(Queue.time(player.elapsed)).frame(minWidth: 25, alignment: .leading)
                    SeekBar(value: Binding(get: { min(player.elapsed, max(1, player.duration)) }, set: { player.seek($0) }), maximum: max(1, player.duration), accent: accent).disabled(player.current == nil)
                    Text(Queue.time(player.duration)).frame(minWidth: 25, alignment: .trailing)
                }.font(.system(size: 11).monospacedDigit()).foregroundStyle(secondary)
                HStack {
                    transport("shuffle", "Shuffle", active: player.shuffle) { player.shuffle.toggle() }
                    Spacer(minLength: 3)
                    transport("backward.end.fill", "Previous track") { player.previous() }
                    Spacer(minLength: 3)
                    Button { player.toggle() } label: {
                        Image(systemName: player.playing ? "pause.fill" : "play.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle([Theme.amber, .graphite, .emerald].contains(player.theme) ? Color.black : Color.white).frame(width: PlayerLayout.playSize, height: PlayerLayout.playSize).background(accent, in: Circle())
                    }.buttonStyle(.plain).disabled(player.current == nil && player.tracks.isEmpty).accessibilityLabel(player.playing ? "Pause" : "Play")
                    Spacer(minLength: 3)
                    transport("forward.end.fill", "Next track") { player.next() }
                    Spacer(minLength: 3)
                    transport(player.repeatMode == .one ? "repeat.1" : "repeat", "Repeat: \(player.repeatMode.rawValue)", active: player.repeatMode != .off) { player.repeatMode = player.repeatMode.next }
                }
            }
        }.padding(.horizontal, 21).frame(height: PlayerLayout.nowPlayingHeight).frame(maxWidth: .infinity)
    }
    private func transport(_ symbol: String, _ label: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(active ? accent : colors.foreground).frame(width: 25, height: 30) }.buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
    private var playlistHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "list.bullet").font(.system(size: 12, weight: .semibold))
            Text(player.favoritesOnly ? "Favorites" : "Playlist").fontWeight(.semibold)
            Text("(\(player.visibleTracks.count))").foregroundStyle(secondary)
            if player.importing { ProgressView().controlSize(.small) }
            Spacer()
            Menu { Button("Add Files…") { player.choose() }; Button("Add Folder…") { player.choose(folder: true) } } label: { Label("Add", systemImage: "plus").font(.system(size: 11, weight: .medium)) }.fixedSize().menuStyle(.borderlessButton).menuIndicator(.hidden).padding(.horizontal, 5).padding(.vertical, 3).background(colors.button, in: RoundedRectangle(cornerRadius: 5))
            Menu { Toggle("Favorites Only", isOn: $player.favoritesOnly); Button("Sort by Title") { player.sortByTitle() }; Divider(); Button("Clear Playlist…", role: .destructive) { clearConfirm = true } } label: { Image(systemName: "ellipsis").frame(width: 17) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().padding(.horizontal, 5).padding(.vertical, 3).background(colors.button, in: RoundedRectangle(cornerRadius: 5))
            Button { expanded.toggle() } label: { Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.system(size: 11, weight: .semibold)).frame(width: 19, height: 22) }.buttonStyle(.plain).help(expanded ? "Collapse playlist" : "Expand playlist")
        }.font(.system(size: 12)).padding(.horizontal, 17).frame(height: PlayerLayout.playlistHeaderHeight).background(panel)
    }
    private var playlist: some View {
        Group {
            if player.visibleTracks.isEmpty {
                VStack(spacing: 6) { Image(systemName: "music.note.list").font(.system(size: 21)).foregroundStyle(secondary); Text(player.favoritesOnly ? "No favorites yet" : "Your playlist is empty").font(.system(size: 12, weight: .semibold)); Text("Drop audio files or folders here").font(.system(size: 11)).foregroundStyle(secondary); Button("Add Music…") { player.choose() }.buttonStyle(.bordered).controlSize(.small) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 0) { ForEach(Array(player.visibleTracks.enumerated()), id: \.element.id) { index, track in row(index, track) } }.padding(.horizontal, 12).padding(.vertical, 0) }
            }
        }
    }
    private func row(_ index: Int, _ track: Track) -> some View {
        let active = player.current == track
        return HStack(spacing: 8) {
            Group { if active { WaveMark(color: accent).scaleEffect(0.76) } else { Text("\(index + 1)").font(.system(size: 11).monospacedDigit()).foregroundStyle(secondary) } }.frame(width: 20)
            VStack(alignment: .leading, spacing: 2) { Text(track.title).font(.system(size: 12, weight: active ? .semibold : .regular)).lineLimit(1); Text(track.artist).font(.system(size: 10)).foregroundStyle(secondary).lineLimit(1) }
            Spacer()
            Text(Queue.time(track.duration)).font(.system(size: 11).monospacedDigit()).foregroundStyle(active ? colors.foreground : secondary)
            Menu { Button("Play") { player.load(track) }; Button(player.favorites.contains(track.url) ? "Remove Favorite" : "Favorite") { player.toggleFavorite(track) }; Button("Move Up") { player.move(track, by: -1) }; Button("Move Down") { player.move(track, by: 1) }; Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([track.url]) }; Divider(); Button("Remove", role: .destructive) { player.remove(track) } } label: { Image(systemName: "ellipsis").font(.system(size: 12)).frame(width: 17) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }.padding(.horizontal, 8).frame(height: PlayerLayout.rowHeight).background(active ? accent.opacity(colors.dark ? 0.27 : 0.17) : .clear, in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle()).onTapGesture(count: 2) { player.load(track) }.contextMenu { Button("Play") { player.load(track) }; Button("Remove") { player.remove(track) } }.overlay(alignment: .bottom) { if !active { Rectangle().fill(divider.opacity(0.5)).frame(height: 1).padding(.leading, 36) } }
    }
}

struct SeekBar: View {
    @Environment(\.colorScheme) private var scheme
    @Binding var value: Double
    let maximum: Double
    let accent: Color
    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width - 10)
            let offset = width * CGFloat(min(1, max(0, value / maximum)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: scheme == .dark ? 0.23 : 0.82)).frame(width: width, height: 4)
                Capsule().fill(accent).frame(width: offset, height: 4)
                Circle().fill(scheme == .dark ? Color.white : accent).frame(width: 10, height: 10).offset(x: offset - 5)
            }
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                value = maximum * Double(min(1, max(0, (event.location.x - 5) / width)))
            })
        }
        .frame(height: 16)
        .accessibilityRepresentation {
            Slider(value: $value, in: 0...maximum).accessibilityLabel("Playback position")
        }
    }
}

struct ThemeSettings: View {
    @ObservedObject var player: Player
    @Environment(\.colorScheme) private var scheme
    private var colors: Palette { Palette(scheme: scheme) }
    private var panel: Color { colors.panel }
    private var divider: Color { colors.divider }
    private var secondary: Color { colors.secondary }
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("Themes", systemImage: "paintpalette").font(.system(size: 17, weight: .semibold))
            Text("Personalize Soundlane with beautiful colors.").font(.system(size: 11)).foregroundStyle(secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                ForEach(Theme.allCases) { theme in
                    Button { player.theme = theme } label: {
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 11).fill(theme.color).frame(width: 43, height: 43)
                                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(theme.color, lineWidth: player.theme == theme ? 2 : 0).padding(-4) }
                            Text(theme.name).font(.system(size: 11, weight: .medium))
                        }.frame(maxWidth: .infinity).padding(5)
                    }.buttonStyle(.plain).accessibilityLabel(theme.name + (player.theme == theme ? ", selected" : ""))
                }
            }
            Rectangle().fill(divider).frame(height: 1)
            Text("Appearance").font(.system(size: 12, weight: .semibold))
            HStack(spacing: 3) {
                ForEach(Appearance.allCases) { appearance in
                    Button { player.appearance = appearance } label: {
                        Label(appearance.name, systemImage: appearance.symbol)
                            .font(.system(size: 11, weight: .medium))
                            .frame(maxWidth: .infinity).padding(.vertical, 7)
                            .background(player.appearance == appearance ? player.theme.color.opacity(0.17) : .clear, in: RoundedRectangle(cornerRadius: 6))
                            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(player.appearance == appearance ? player.theme.color : .clear, lineWidth: 1) }
                    }.buttonStyle(.plain).accessibilityLabel(appearance.name + (player.appearance == appearance ? ", selected" : ""))
                }
            }.padding(3).background(panel, in: RoundedRectangle(cornerRadius: 8))
            Rectangle().fill(divider).frame(height: 1)
            HStack { Image(systemName: "speaker.wave.2"); Slider(value: $player.volume, in: 0...1).tint(player.theme.color).accessibilityLabel("Volume") }
            HStack(spacing: 12) {
                WaveMark(color: .white).frame(width: 34, height: 34).background(Color.black, in: RoundedRectangle(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(divider) }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Soundlane").font(.system(size: 14, weight: .semibold))
                    Text("v1.0.2 · RootPrompt").font(.system(size: 12)).foregroundStyle(secondary)
                }
                Spacer()
            }.padding(10).background(panel, in: RoundedRectangle(cornerRadius: 12))
        }.padding(17).frame(width: 265).foregroundStyle(colors.foreground).background(colors.background)
    }
}
