import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SoundlaneCore

private let panel = Color(white: 0.06)
private let divider = Color.white.opacity(0.11)
private let secondary = Color(white: 0.70)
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
        .defaultSize(width: 636, height: 590)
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
        .frame(minWidth: 600, idealWidth: 636, minHeight: expanded ? 482 : 326, idealHeight: expanded ? 590 : 326)
        .foregroundStyle(Color.white)
        .background(Color.black)
        .overlay { if dropTarget { RoundedRectangle(cornerRadius: 10).strokeBorder(accent, style: StrokeStyle(lineWidth: 2, dash: [6])).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in player.add(urls); return true } isTargeted: { dropTarget = $0 }
        .alert("Soundlane", isPresented: Binding(get: { player.message != nil }, set: { if !$0 { player.message = nil } })) { Button("OK") { player.message = nil } } message: { Text(player.message ?? "") }
        .confirmationDialog("Clear playlist?", isPresented: $clearConfirm) { Button("Clear Playlist", role: .destructive) { player.clear() }; Button("Cancel", role: .cancel) {} } message: { Text("This removes entries from Soundlane, not your music files.") }
    }
    private var titlebar: some View {
        ZStack {
            HStack(spacing: 7) { WaveMark().scaleEffect(0.90); Text("Soundlane").font(.system(size: 18, weight: .semibold)) }
            HStack { Spacer(); Button { showThemes.toggle() } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).frame(width: 30, height: 25) }.buttonStyle(.plain).help("Themes and settings").popover(isPresented: $showThemes, arrowEdge: .bottom) { ThemeSettings(player: player) } }
        }.padding(.horizontal, 13).frame(height: 46).background(panel)
    }
    private var nowPlaying: some View {
        HStack(alignment: .center, spacing: 28) {
            Group {
                if let image = player.artwork { Image(nsImage: image).resizable().aspectRatio(contentMode: .fill) }
                else { ZStack { Color(white: 0.12); Image(systemName: "music.note").font(.system(size: 48, weight: .light)).foregroundStyle(Color.white.opacity(0.5)) } }
            }.frame(width: 172, height: 172).clipShape(RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(player.current?.title ?? "Nothing Playing").font(.system(size: 25, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                        Text(player.current?.artist ?? "Add your local music").font(.system(size: 18)).foregroundStyle(secondary).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Button { if let track = player.current { player.toggleFavorite(track) } } label: {
                        Image(systemName: player.current.map { player.favorites.contains($0.url) } == true ? "heart.fill" : "heart")
                            .font(.system(size: 23, weight: .medium))
                            .foregroundStyle(player.current.map { player.favorites.contains($0.url) } == true ? accent : Color.white)
                    }.buttonStyle(.plain).disabled(player.current == nil).help("Favorite")
                }
                HStack(spacing: 9) {
                    Text(Queue.time(player.elapsed)).frame(minWidth: 34, alignment: .leading)
                    SeekBar(value: Binding(get: { min(player.elapsed, max(1, player.duration)) }, set: { player.seek($0) }), maximum: max(1, player.duration), accent: accent).disabled(player.current == nil)
                    Text(Queue.time(player.duration)).frame(minWidth: 34, alignment: .trailing)
                }.font(.system(size: 15).monospacedDigit()).foregroundStyle(secondary)
                HStack {
                    transport("shuffle", "Shuffle", active: player.shuffle) { player.shuffle.toggle() }
                    Spacer(minLength: 7)
                    transport("backward.end.fill", "Previous track") { player.previous() }
                    Spacer(minLength: 7)
                    Button { player.toggle() } label: {
                        Image(systemName: player.playing ? "pause.fill" : "play.fill").font(.system(size: 25, weight: .semibold)).foregroundStyle(player.theme == .amber ? Color.black : Color.white).frame(width: 58, height: 58).background(accent, in: Circle())
                    }.buttonStyle(.plain).disabled(player.current == nil && player.tracks.isEmpty).accessibilityLabel(player.playing ? "Pause" : "Play")
                    Spacer(minLength: 7)
                    transport("forward.end.fill", "Next track") { player.next() }
                    Spacer(minLength: 7)
                    transport(player.repeatMode == .one ? "repeat.1" : "repeat", "Repeat: \(player.repeatMode.rawValue)", active: player.repeatMode != .off) { player.repeatMode = player.repeatMode.next }
                }
            }
        }.padding(.horizontal, 32).frame(height: 228).frame(maxWidth: .infinity)
    }
    private func transport(_ symbol: String, _ label: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 22, weight: .medium)).foregroundStyle(active ? accent : .white).frame(width: 36, height: 40) }.buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
    private var playlistHeader: some View {
        HStack(spacing: 9) {
            Image(systemName: "list.bullet").font(.system(size: 15, weight: .semibold))
            Text(player.favoritesOnly ? "Favorites" : "Playlist").fontWeight(.semibold)
            Text("(\(player.visibleTracks.count))").foregroundStyle(secondary)
            if player.importing { ProgressView().controlSize(.small) }
            Spacer()
            Menu { Button("Add Files…") { player.choose() }; Button("Add Folder…") { player.choose(folder: true) } } label: { Label("Add", systemImage: "plus").font(.system(size: 13, weight: .medium)) }.fixedSize().menuStyle(.borderlessButton).menuIndicator(.hidden).padding(6).background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
            Menu { Toggle("Favorites Only", isOn: $player.favoritesOnly); Button("Sort by Title") { player.sortByTitle() }; Divider(); Button("Clear Playlist…", role: .destructive) { clearConfirm = true } } label: { Image(systemName: "ellipsis").frame(width: 23) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().padding(6).background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
            Button { expanded.toggle(); let height: CGFloat = expanded ? 590 : 326; if let window = NSApp.keyWindow { DispatchQueue.main.async { let old = window.frame; window.setFrame(NSRect(x: old.minX, y: old.maxY-height, width: old.width, height: height), display: true, animate: true) } } } label: { Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.system(size: 13, weight: .semibold)).frame(width: 25, height: 25) }.buttonStyle(.plain).help(expanded ? "Collapse playlist" : "Expand playlist")
        }.font(.system(size: 16)).padding(.horizontal, 26).frame(height: 50).background(panel)
    }
    private var playlist: some View {
        Group {
            if player.visibleTracks.isEmpty {
                VStack(spacing: 10) { Image(systemName: "music.note.list").font(.system(size: 30)).foregroundStyle(secondary); Text(player.favoritesOnly ? "No favorites yet" : "Your playlist is empty").font(.headline); Text("Drop audio files or folders here").font(.subheadline).foregroundStyle(secondary); Button("Add Music…") { player.choose() }.buttonStyle(.bordered) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 0) { ForEach(Array(player.visibleTracks.enumerated()), id: \.element.id) { index, track in row(index, track) } }.padding(.horizontal, 19).padding(.vertical, 0) }
            }
        }
    }
    private func row(_ index: Int, _ track: Track) -> some View {
        let active = player.current == track
        return HStack(spacing: 13) {
            Group { if active { WaveMark().scaleEffect(0.76).colorMultiply(accent) } else { Text("\(index + 1)").foregroundStyle(secondary) } }.frame(width: 24)
            VStack(alignment: .leading, spacing: 3) { Text(track.title).font(.system(size: 16, weight: active ? .semibold : .regular)).lineLimit(1); Text(track.artist).font(.system(size: 14)).foregroundStyle(secondary).lineLimit(1) }
            Spacer()
            Text(Queue.time(track.duration)).font(.system(size: 15).monospacedDigit()).foregroundStyle(active ? .white : secondary)
            Menu { Button("Play") { player.load(track) }; Button(player.favorites.contains(track.url) ? "Remove Favorite" : "Favorite") { player.toggleFavorite(track) }; Button("Move Up") { player.move(track, by: -1) }; Button("Move Down") { player.move(track, by: 1) }; Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([track.url]) }; Divider(); Button("Remove", role: .destructive) { player.remove(track) } } label: { Image(systemName: "ellipsis").frame(width: 22) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }.padding(.horizontal, 13).frame(height: 50).background(active ? (player.theme == .graphite ? Color.white.opacity(0.17) : accent.opacity(0.27)) : .clear, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle()).onTapGesture(count: 2) { player.load(track) }.contextMenu { Button("Play") { player.load(track) }; Button("Remove") { player.remove(track) } }.overlay(alignment: .bottom) { if !active { Rectangle().fill(divider.opacity(0.5)).frame(height: 1).padding(.leading, 45) } }
    }
}

struct SeekBar: View {
    @Binding var value: Double
    let maximum: Double
    let accent: Color
    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width - 14)
            let offset = width * CGFloat(min(1, max(0, value / maximum)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: 0.23)).frame(width: width, height: 6)
                Capsule().fill(accent).frame(width: offset, height: 6)
                Circle().fill(Color.white).frame(width: 14, height: 14).offset(x: offset - 7)
            }
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                value = maximum * Double(min(1, max(0, (event.location.x - 7) / width)))
            })
        }
        .frame(height: 22)
        .accessibilityRepresentation {
            Slider(value: $value, in: 0...maximum).accessibilityLabel("Playback position")
        }
    }
}

struct ThemeSettings: View {
    @ObservedObject var player: Player
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Themes", systemImage: "paintpalette").font(.system(size: 23, weight: .semibold))
            Text("Personalize Soundlane with beautiful colors.").font(.system(size: 13)).foregroundStyle(secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 18) {
                ForEach(Theme.allCases) { theme in
                    Button { player.theme = theme } label: {
                        VStack(spacing: 9) {
                            RoundedRectangle(cornerRadius: 15).fill(theme.color).frame(width: 60, height: 60)
                                .overlay { RoundedRectangle(cornerRadius: 19).strokeBorder(theme.color, lineWidth: player.theme == theme ? 2 : 0).padding(-5) }
                            Text(theme.name).font(.system(size: 13, weight: .medium))
                        }.frame(maxWidth: .infinity).padding(5)
                    }.buttonStyle(.plain).accessibilityLabel(theme.name + (player.theme == theme ? ", selected" : ""))
                }
            }
            Rectangle().fill(divider).frame(height: 1)
            Text("Appearance").font(.system(size: 16, weight: .semibold))
            Label("Always black", systemImage: "moon").font(.system(size: 14)).foregroundStyle(secondary)
            Rectangle().fill(divider).frame(height: 1)
            HStack { Image(systemName: "speaker.wave.2"); Slider(value: $player.volume, in: 0...1).tint(player.theme.color).accessibilityLabel("Volume") }
            HStack(spacing: 12) {
                WaveMark().frame(width: 46, height: 46).background(Color.black, in: RoundedRectangle(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(divider) }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Soundlane").font(.system(size: 14, weight: .semibold))
                    Text("v1.0.1 · RootPrompt").font(.system(size: 12)).foregroundStyle(secondary)
                }
                Spacer()
            }.padding(10).background(panel, in: RoundedRectangle(cornerRadius: 12))
        }.padding(24).frame(width: 344).foregroundStyle(Color.white).background(Color.black)
    }
}
