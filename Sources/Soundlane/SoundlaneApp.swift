import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SoundlaneCore

private let panel = Color(white: 0.075)
private let divider = Color.white.opacity(0.11)
private let secondary = Color(white: 0.65)
extension Theme { var color: Color { Color(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255) } }

@main struct SoundlaneApp: App {
    @StateObject private var player = Player()
    var body: some Scene {
        WindowGroup("Soundlane") {
            PlayerView(player: player)
                .preferredColorScheme(.dark)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in player.save() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 620, height: 495)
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
            CommandMenu("Theme") { ForEach(Theme.allCases) { theme in Button(theme.name) { player.theme = theme } } }
        }
        Settings { ThemeSettings(player: player).preferredColorScheme(.dark) }
    }
}

struct WaveMark: View {
    var body: some View {
        HStack(spacing: 3) { ForEach(Array([8.0, 15, 24, 15, 8].enumerated()), id: \.offset) { _, height in Capsule().fill(.white).frame(width: 3, height: height) } }
        .accessibilityHidden(true)
    }
}

struct PlayerView: View {
    @ObservedObject var player: Player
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
                playlist.frame(minHeight: 160, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 530, idealWidth: 620, minHeight: expanded ? 420 : 250, idealHeight: expanded ? 495 : 250)
        .background(Color.black)
        .overlay { if dropTarget { RoundedRectangle(cornerRadius: 10).strokeBorder(accent, style: StrokeStyle(lineWidth: 2, dash: [6])).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in player.add(urls); return true } isTargeted: { dropTarget = $0 }
        .alert("Soundlane", isPresented: Binding(get: { player.message != nil }, set: { if !$0 { player.message = nil } })) { Button("OK") { player.message = nil } } message: { Text(player.message ?? "") }
        .confirmationDialog("Clear playlist?", isPresented: $clearConfirm) { Button("Clear Playlist", role: .destructive) { player.clear() }; Button("Cancel", role: .cancel) {} } message: { Text("This removes entries from Soundlane, not your music files.") }
    }
    private var titlebar: some View {
        ZStack {
            HStack(spacing: 7) { WaveMark().scaleEffect(0.72); Text("Soundlane").font(.system(size: 15, weight: .semibold)) }
            HStack { Spacer(); Button { showThemes.toggle() } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).frame(width: 30, height: 25) }.buttonStyle(.plain).help("Themes and settings").popover(isPresented: $showThemes, arrowEdge: .bottom) { ThemeSettings(player: player) } }
        }.padding(.horizontal, 13).frame(height: 42).background(panel)
    }
    private var nowPlaying: some View {
        HStack(alignment: .center, spacing: 24) {
            Group {
                if let image = player.artwork { Image(nsImage: image).resizable().aspectRatio(contentMode: .fill) }
                else { ZStack { Color(white: 0.12); Image(systemName: "music.note").font(.system(size: 48, weight: .light)).foregroundStyle(Color.white.opacity(0.5)) } }
            }.frame(width: 156, height: 156).clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(player.current?.title ?? "Nothing Playing").font(.system(size: 22, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                        Text(player.current?.artist ?? "Add your local music").font(.system(size: 15)).foregroundStyle(secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if let track = player.current { Button { player.toggleFavorite(track) } label: { Image(systemName: player.favorites.contains(track.url) ? "heart.fill" : "heart").font(.system(size: 20)).foregroundStyle(player.favorites.contains(track.url) ? accent : .white) }.buttonStyle(.plain).help("Favorite") }
                }
                HStack(spacing: 9) {
                    Text(Queue.time(player.elapsed)).frame(minWidth: 34, alignment: .leading)
                    Slider(value: Binding(get: { min(player.elapsed, max(1, player.duration)) }, set: { player.seek($0) }), in: 0...max(1, player.duration)).tint(accent).disabled(player.current == nil).accessibilityLabel("Playback position")
                    Text(Queue.time(player.duration)).frame(minWidth: 34, alignment: .trailing)
                }.font(.system(size: 12).monospacedDigit()).foregroundStyle(secondary)
                HStack {
                    transport("shuffle", "Shuffle", active: player.shuffle) { player.shuffle.toggle() }
                    Spacer(minLength: 7)
                    transport("backward.end.fill", "Previous track") { player.previous() }
                    Spacer(minLength: 7)
                    Button { player.toggle() } label: {
                        Image(systemName: player.playing ? "pause.fill" : "play.fill").font(.system(size: 22, weight: .semibold)).foregroundStyle(Color.black).frame(width: 48, height: 48).background(accent, in: Circle())
                    }.buttonStyle(.plain).disabled(player.current == nil && player.tracks.isEmpty).accessibilityLabel(player.playing ? "Pause" : "Play")
                    Spacer(minLength: 7)
                    transport("forward.end.fill", "Next track") { player.next() }
                    Spacer(minLength: 7)
                    transport(player.repeatMode == .one ? "repeat.1" : "repeat", "Repeat: \(player.repeatMode.rawValue)", active: player.repeatMode != .off) { player.repeatMode = player.repeatMode.next }
                }
            }
        }.padding(24).frame(maxWidth: .infinity)
    }
    private func transport(_ symbol: String, _ label: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(active ? accent : .white).frame(width: 30, height: 34) }.buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
    private var playlistHeader: some View {
        HStack(spacing: 9) {
            Image(systemName: "list.bullet").font(.system(size: 15, weight: .semibold))
            Text(player.favoritesOnly ? "Favorites" : "Playlist").fontWeight(.semibold)
            Text("(\(player.visibleTracks.count))").foregroundStyle(secondary)
            if player.importing { ProgressView().controlSize(.small) }
            Spacer()
            Menu { Button("Add Files…") { player.choose() }; Button("Add Folder…") { player.choose(folder: true) } } label: { Label("Add", systemImage: "plus").font(.system(size: 13, weight: .medium)) }.fixedSize().menuStyle(.borderlessButton).padding(6).background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
            Menu { Toggle("Favorites Only", isOn: $player.favoritesOnly); Button("Sort by Title") { player.sortByTitle() }; Divider(); Button("Clear Playlist…", role: .destructive) { clearConfirm = true } } label: { Image(systemName: "ellipsis").frame(width: 23) }.menuStyle(.borderlessButton).fixedSize().padding(6).background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
            Button { expanded.toggle(); if let window = NSApp.keyWindow { let old = window.frame; let height: CGFloat = expanded ? 495 : 292; window.setFrame(NSRect(x: old.minX, y: old.maxY-height, width: old.width, height: height), display: true, animate: true) } } label: { Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.system(size: 13, weight: .semibold)).frame(width: 25, height: 25) }.buttonStyle(.plain).help(expanded ? "Collapse playlist" : "Expand playlist")
        }.font(.system(size: 13)).padding(.horizontal, 20).frame(height: 46).background(panel)
    }
    private var playlist: some View {
        Group {
            if player.visibleTracks.isEmpty {
                VStack(spacing: 10) { Image(systemName: "music.note.list").font(.system(size: 30)).foregroundStyle(secondary); Text(player.favoritesOnly ? "No favorites yet" : "Your playlist is empty").font(.headline); Text("Drop audio files or folders here").font(.subheadline).foregroundStyle(secondary); Button("Add Music…") { player.choose() }.buttonStyle(.bordered) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 0) { ForEach(Array(player.visibleTracks.enumerated()), id: \.element.id) { index, track in row(index, track) } }.padding(.horizontal, 15).padding(.vertical, 5) }
            }
        }
    }
    private func row(_ index: Int, _ track: Track) -> some View {
        let active = player.current == track
        return HStack(spacing: 13) {
            Group { if active { Image(systemName: "waveform").foregroundStyle(accent) } else { Text("\(index + 1)").foregroundStyle(secondary) } }.frame(width: 24)
            VStack(alignment: .leading, spacing: 3) { Text(track.title).font(.system(size: 14, weight: active ? .semibold : .regular)).lineLimit(1); Text(track.artist).font(.system(size: 12)).foregroundStyle(secondary).lineLimit(1) }
            Spacer()
            Text(Queue.time(track.duration)).font(.system(size: 13).monospacedDigit()).foregroundStyle(active ? .white : secondary)
            Menu { Button("Play") { player.load(track) }; Button(player.favorites.contains(track.url) ? "Remove Favorite" : "Favorite") { player.toggleFavorite(track) }; Button("Move Up") { player.move(track, by: -1) }; Button("Move Down") { player.move(track, by: 1) }; Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([track.url]) }; Divider(); Button("Remove", role: .destructive) { player.remove(track) } } label: { Image(systemName: "ellipsis").frame(width: 22) }.menuStyle(.borderlessButton).fixedSize()
        }.padding(.horizontal, 10).frame(height: 44).background(active ? (player.theme == .graphite ? Color.white.opacity(0.14) : accent.opacity(0.20)) : .clear, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle()).onTapGesture(count: 2) { player.load(track) }.contextMenu { Button("Play") { player.load(track) }; Button("Remove") { player.remove(track) } }.overlay(alignment: .bottom) { if !active { Rectangle().fill(divider.opacity(0.5)).frame(height: 1).padding(.leading, 45) } }
    }
}

struct ThemeSettings: View {
    @ObservedObject var player: Player
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Themes", systemImage: "paintpalette").font(.headline)
            Text("Black background. Your choice of accent.").font(.subheadline).foregroundStyle(secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 13) {
                ForEach(Theme.allCases) { theme in Button { player.theme = theme } label: { VStack(spacing: 7) { Circle().fill(theme.color).frame(width: 32, height: 32).overlay { Circle().strokeBorder(.white, lineWidth: player.theme == theme ? 2 : 0).padding(-4) }; Text(theme.name).font(.caption) }.frame(maxWidth: .infinity).padding(5) }.buttonStyle(.plain).accessibilityLabel(theme.name + (player.theme == theme ? ", selected" : "")) }
            }
            Divider()
            HStack { Image(systemName: "speaker.wave.2"); Slider(value: $player.volume, in: 0...1).tint(player.theme.color).accessibilityLabel("Volume") }
            Text("Soundlane 1.0.0").font(.caption).foregroundStyle(secondary)
        }.padding(20).frame(width: 290).background(Color.black)
    }
}
