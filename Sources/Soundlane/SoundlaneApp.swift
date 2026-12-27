import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SoundlaneCore

struct Palette {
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
    // One AppKit override for all windows and popovers. nil restores live
    // inheritance from macOS rather than leaving a previous SwiftUI preference.
    @MainActor func applyToApplication() {
        switch self {
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .system: NSApp.appearance = nil
        }
    }
    var symbol: String {
        switch self { case .light: return "sun.max"; case .dark: return "moon"; case .system: return "display" }
    }
}

private extension View {
    @ViewBuilder func activationClicks() -> some View {
        if #available(macOS 15.0, *) { self.allowsWindowActivationEvents() }
        else { self }
    }
}
extension Theme { var color: Color { Color(red: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255) } }

struct BrandMark: View {
    var color: Color = .primary
    private static let image = Bundle.main.url(forResource: "BrandMark", withExtension: "png").flatMap { NSImage(contentsOf: $0) }
    var body: some View {
        Group {
            if let image = Self.image {
                Image(nsImage: image).renderingMode(.template).resizable().scaledToFit().foregroundStyle(color)
            } else {
                Image(systemName: "music.note").resizable().scaledToFit().foregroundStyle(color)
            }
        }.accessibilityHidden(true)
    }
}

struct WaveMark: View {
    var color: Color = .primary
    var playing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if playing && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { context in
                    WaveBars(color: color, time: context.date.timeIntervalSinceReferenceDate)
                }
            } else {
                WaveBars(color: color, time: nil)
            }
        }
        .frame(width: 22.5, height: 18)
        .accessibilityHidden(true)
    }
}

private struct WaveBars: View {
    let color: Color
    let time: Double?

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<WaveAnimation.baseHeights.count, id: \.self) { index in
                bar(index)
            }
        }
        .frame(height: 18)
    }

    private func bar(_ index: Int) -> some View {
        let height: CGFloat = CGFloat(WaveAnimation.height(at: index, time: time))
        return Capsule().fill(color).frame(width: 2.5, height: height)
    }
}

struct PlayerView: View {
    @EnvironmentObject private var shortcuts: ShortcutStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var player: Player
    @Environment(\.colorScheme) private var scheme
    private var colors: Palette { Palette(scheme: scheme) }
    private var panel: Color { colors.panel }
    private var divider: Color { colors.divider }
    private var secondary: Color { colors.secondary }
    @ObservedObject var layout: WindowLayoutState
    private var expanded: Bool { layout.expanded }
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
                Rectangle().fill(divider).frame(height: PlayerLayout.playlistDividerHeight)
                playlist.frame(minHeight: 0, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(colors.foreground)
        .background(colors.background)
        .onChange(of: player.visibleTracks.count) { _, _ in
            Task { @MainActor in layout.onTracksChanged?() }
        }
        .onChange(of: player.importing) { _, importing in
            if !importing { Task { @MainActor in layout.onTracksChanged?() } }
        }
        .activationClicks()
        .ignoresSafeArea(.container, edges: .top)
        .overlay { if dropTarget { RoundedRectangle(cornerRadius: 10).strokeBorder(accent, style: StrokeStyle(lineWidth: 2, dash: [6])).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in player.add(urls); return true } isTargeted: { dropTarget = $0 }
        .alert("Soundlane", isPresented: Binding(get: { player.message != nil }, set: { if !$0 { player.message = nil } })) { Button("OK") { player.message = nil } } message: { Text(player.message ?? "") }
        .confirmationDialog("Clear playlist?", isPresented: $clearConfirm) { Button("Clear Playlist", role: .destructive) { player.clear() }; Button("Cancel", role: .cancel) {} } message: { Text("This removes entries from Soundlane, not your music files.") }
    }
    private var titlebar: some View {
        ZStack {
            HStack(spacing: 5) { BrandMark(color: colors.foreground).frame(width: 19, height: 13); Text("Soundlane").font(.system(size: 13, weight: .semibold)) }
            HStack {
                Spacer()
                Button { layout.settingsPresented.toggle() } label: {
                    Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold))
                        .frame(width: PlayerLayout.headerIconWidth, height: 30)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).help(shortcuts.hint(.settings, "Settings"))
                    .popover(isPresented: $layout.settingsPresented, arrowEdge: .bottom) {
                        ThemeSettings(player: player).environmentObject(shortcuts)
                    }
            }
        }.padding(.horizontal, PlayerLayout.chromeInset).frame(height: PlayerLayout.titleHeight).background(panel)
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
                            .frame(width: 28, height: 25).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(player.current == nil).help(shortcuts.hint(.favorite, "Toggle favorite"))
                }
                HStack(spacing: 6) {
                    Text(Queue.time(player.elapsed)).frame(minWidth: 25, alignment: .leading)
                    SeekBar(value: Binding(get: { min(player.elapsed, max(1, player.duration)) }, set: { player.seek($0) }), maximum: max(1, player.duration), accent: accent).disabled(player.current == nil)
                    Text(Queue.time(player.duration)).frame(minWidth: 25, alignment: .trailing)
                }.font(.system(size: 11).monospacedDigit()).foregroundStyle(secondary)
                HStack {
                    transport("shuffle", "Shuffle", shortcut: .shuffle, active: player.shuffle) { player.shuffle.toggle() }
                    Spacer(minLength: 3)
                    transport("backward.end.fill", "Previous track", shortcut: .previous) { player.previous() }
                    Spacer(minLength: 3)
                    Button { player.toggle() } label: {
                        Image(systemName: player.playing ? "pause.fill" : "play.fill").contentTransition(reduceMotion ? .identity : .symbolEffect(.replace)).animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: player.playing).font(.system(size: 17, weight: .semibold)).foregroundStyle([Theme.amber, .graphite, .emerald].contains(player.theme) ? Color.black : Color.white).frame(width: PlayerLayout.playSize, height: PlayerLayout.playSize).background(accent, in: Circle()).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(player.current == nil && player.visibleTracks.isEmpty).accessibilityLabel(player.playing ? "Pause" : "Play").help(shortcuts.hint(.playPause, player.playing ? "Pause" : "Play"))
                    Spacer(minLength: 3)
                    transport("forward.end.fill", "Next track", shortcut: .next) { player.next() }
                    Spacer(minLength: 3)
                    transport(player.repeatMode == .one ? "repeat.1" : "repeat", "Repeat: \(player.repeatMode.rawValue)", shortcut: .repeatMode, active: player.repeatMode != .off) { player.repeatMode = player.repeatMode.next }
                }
            }
        }.padding(.horizontal, PlayerLayout.playerInset).frame(height: PlayerLayout.nowPlayingHeight).frame(maxWidth: .infinity)
    }
    private func transport(_ symbol: String, _ label: String, shortcut: PlayerShortcut, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(active ? accent : colors.foreground).frame(width: 32, height: 34).contentShape(Rectangle()) }.buttonStyle(.plain).help(shortcuts.hint(shortcut, label)).accessibilityLabel(label)
    }
    private var playlistHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "list.bullet").font(.system(size: 12, weight: .semibold)).frame(width: PlayerLayout.headerIconWidth, height: 30)
            Text(player.favoritesOnly ? "Favorites" : "Playlist").fontWeight(.semibold)
            Text("(\(player.visibleTracks.count))").foregroundStyle(secondary)
            if player.importing { ProgressView().controlSize(.small) }
            Spacer()
            Menu { Button("Add Files…") { player.choose() }; Button("Add Folder…") { player.choose(folder: true) } } label: { Label("Add", systemImage: "plus").font(.system(size: 11, weight: .medium)).padding(.horizontal, 4).frame(minHeight: 24).contentShape(Rectangle()) }.fixedSize().menuStyle(.borderlessButton).menuIndicator(.hidden).padding(.horizontal, 5).padding(.vertical, 3).background(colors.button, in: RoundedRectangle(cornerRadius: 5)).help("Add files (\(shortcuts.display(.addFiles))) or folders (\(shortcuts.display(.addFolder)))").disabled(player.importing)
            Menu { Toggle("Favorites Only", isOn: $player.favoritesOnly); Button("Sort by Title") { player.sortByTitle() }; Divider(); Button("Clear Playlist…", role: .destructive) { clearConfirm = true }.disabled(player.importing) } label: { Image(systemName: "ellipsis").frame(width: 24, height: 24).contentShape(Rectangle()) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().padding(.horizontal, 5).padding(.vertical, 3).background(colors.button, in: RoundedRectangle(cornerRadius: 5)).help("Playlist options")
            Button { var transaction = Transaction(); transaction.disablesAnimations = true; withTransaction(transaction) { layout.toggle() } } label: { Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .semibold)).frame(width: PlayerLayout.headerIconWidth, height: 30).contentShape(Rectangle()) }.buttonStyle(.plain).help(shortcuts.hint(.playlist, expanded ? "Collapse playlist" : "Expand playlist"))
        }.font(.system(size: 12)).padding(.horizontal, PlayerLayout.chromeInset).frame(height: PlayerLayout.playlistHeaderHeight).background(panel)
    }
    private var playlist: some View {
        Group {
            if player.visibleTracks.isEmpty {
                VStack(spacing: 6) { Image(systemName: "music.note.list").font(.system(size: 21)).foregroundStyle(secondary); Text(player.favoritesOnly ? "No favorites yet" : "Your playlist is empty").font(.system(size: 12, weight: .semibold)); Text("Drop audio files or folders here").font(.system(size: 11)).foregroundStyle(secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: PlayerLayout.rowSpacing) { ForEach(Array(player.visibleTracks.enumerated()), id: \.element.id) { index, track in row(index, track) } }.padding(.horizontal, PlayerLayout.playlistInset).padding(.top, PlayerLayout.playlistTopSpacing).padding(.bottom, PlayerLayout.playlistBottomSpacing) }.contentMargins(0, for: .scrollContent)
            }
        }
    }
    private func row(_ index: Int, _ track: Track) -> some View {
        let active = player.current == track
        return HStack(spacing: 8) {
            Button { if player.current != track { player.load(track) } else if !player.playing { player.toggle() } } label: {
                HStack(spacing: 8) {
            Group { if active { WaveMark(color: accent, playing: player.playing).scaleEffect(0.76) } else { Text("\(index + 1)").font(.system(size: 11).monospacedDigit()).foregroundStyle(secondary) } }.frame(width: 20)
            VStack(alignment: .leading, spacing: 2) { Text(track.title).font(.system(size: 12, weight: active ? .semibold : .regular)).lineLimit(1); Text(track.artist).font(.system(size: 10)).foregroundStyle(secondary).lineLimit(1) }
            Spacer()
            Text(Queue.time(track.duration)).font(.system(size: 11).monospacedDigit()).foregroundStyle(active ? colors.foreground : secondary)
                }.frame(maxWidth: .infinity, minHeight: PlayerLayout.rowHeight, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Play \(track.title)").help("Play \(track.title)")
            Menu { Button("Play") { player.load(track) }; Button(player.favorites.contains(track.url) ? "Remove Favorite" : "Favorite") { player.toggleFavorite(track) }; Button("Move Up") { player.move(track, by: -1) }; Button("Move Down") { player.move(track, by: 1) }; Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([track.url]) }; Divider(); Button("Remove", role: .destructive) { player.remove(track) } } label: { Image(systemName: "ellipsis").font(.system(size: 12)).frame(width: PlayerLayout.headerIconWidth, height: 28).contentShape(Rectangle()) }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Track options")
        }.padding(.horizontal, PlayerLayout.playlistInset).frame(height: PlayerLayout.rowHeight).background(active ? accent.opacity(colors.dark ? 0.23 : 0.13) : .clear, in: RoundedRectangle(cornerRadius: 6)).contextMenu { Button("Play") { player.load(track) }; Button("Remove") { player.remove(track) } }.overlay(alignment: .bottom) { if !active { Rectangle().fill(divider.opacity(0.5)).frame(height: 1).padding(.leading, 36).allowsHitTesting(false) } }
    }
}

struct SeekBar: View {
    @EnvironmentObject private var shortcuts: ShortcutStore
    @Environment(\.colorScheme) private var scheme
    @Binding var value: Double
    let maximum: Double
    let accent: Color
    @State private var scrub: Double?
    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width - 10)
            let offset = width * CGFloat(min(1, max(0, (scrub ?? value) / maximum)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: scheme == .dark ? 0.23 : 0.82)).frame(width: width, height: 4)
                Capsule().fill(accent).frame(width: offset, height: 4)
                Circle().fill(scheme == .dark ? Color.white : accent).frame(width: 10, height: 10).offset(x: offset - 5)
            }
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                scrub = maximum * Double(min(1, max(0, (event.location.x - 5) / width)))
            }.onEnded { event in
                value = maximum * Double(min(1, max(0, (event.location.x - 5) / width)))
                scrub = nil
            })
        }
        .frame(height: 22)
        .help("Seek 5 seconds: \(shortcuts.display(.backward)) / \(shortcuts.display(.forward))")
        .accessibilityRepresentation {
            Slider(value: $value, in: 0...maximum).accessibilityLabel("Playback position")
        }
    }
}

struct ThemeSettings: View {
    @ObservedObject private var updater = UpdateChecker.shared
    @AppStorage("automaticUpdateChecks") private var automaticUpdates = true
    @EnvironmentObject private var shortcuts: ShortcutStore
    @ObservedObject var player: Player
    @Environment(\.colorScheme) private var scheme
    private var colors: Palette { Palette(scheme: scheme) }
    private var panel: Color { colors.panel }
    private var divider: Color { colors.divider }
    private var secondary: Color { colors.secondary }
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("Settings", systemImage: "gearshape").font(.system(size: 17, weight: .semibold))
            Label("Appearance", systemImage: "paintpalette").font(.system(size: 13, weight: .semibold))
            Text("Accent color").font(.system(size: 11)).foregroundStyle(secondary)
            HStack(spacing: 3) {
                ForEach(Theme.allCases) { theme in
                    Button { player.theme = theme } label: {
                        VStack(spacing: 5) {
                            Circle().fill(theme.color).frame(width: 28, height: 28)
                                .overlay { if player.theme == theme { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle([Theme.amber, .graphite, .emerald].contains(theme) ? Color.black : Color.white) } }
                            Text(theme.name).font(.system(size: 9)).lineLimit(1)
                        }.frame(maxWidth: .infinity).contentShape(Rectangle())
                    }.buttonStyle(.plain).help(theme.name).accessibilityLabel(theme.name).accessibilityAddTraits(player.theme == theme ? .isSelected : [])
                }
            }
            Text("Color scheme").font(.system(size: 11)).foregroundStyle(secondary)
            HStack(spacing: 8) {
                ForEach(Appearance.allCases) { appearance in
                    Button { player.appearance = appearance } label: {
                        VStack(spacing: 5) {
                            appearancePreview(appearance)
                            Text(appearance.name).font(.system(size: 11, weight: .medium))
                        }.frame(maxWidth: .infinity).padding(4).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(appearance.name).accessibilityAddTraits(player.appearance == appearance ? .isSelected : [])
                }
            }
            Rectangle().fill(divider).frame(height: 1)
            Label("General", systemImage: "macwindow").font(.system(size: 13, weight: .semibold))
            Picker("On window close", selection: $player.closeBehavior) {
                ForEach(CloseBehavior.allCases) { behavior in Text(behavior.title).tag(behavior) }
            }.pickerStyle(.menu)
            Text(player.closeBehavior.detail).font(.system(size: 10)).foregroundStyle(secondary)
            HStack { Image(systemName: "speaker.wave.2"); Slider(value: $player.volume, in: 0...1).tint(player.theme.color).accessibilityLabel("Volume").help("Volume: \(shortcuts.display(.volumeUp)) / \(shortcuts.display(.volumeDown))") }
            Button { shortcuts.onOpenEditor?() } label: {
                HStack { Label("Keyboard Shortcuts", systemImage: "keyboard"); Spacer(); Image(systemName: "chevron.right").font(.system(size: 10)) }.font(.system(size: 12, weight: .medium)).padding(8).contentShape(Rectangle())
            }.buttonStyle(.plain).background(panel, in: RoundedRectangle(cornerRadius: 7)).help("Customize keyboard shortcuts")
            Rectangle().fill(divider).frame(height: 1)
            Label("Software Update", systemImage: "arrow.triangle.2.circlepath").font(.system(size: 13, weight: .semibold))
            VStack(alignment: .leading, spacing: 10) {
                Text("Current Version").font(.system(size: 13, weight: .semibold))
                Text("Soundlane \(UpdateChecker.current)").font(.system(size: 12)).foregroundStyle(secondary)
                HStack(alignment: .top, spacing: 7) {
                    if updater.checking { ProgressView().controlSize(.small) }
                    Text(updater.upToDate ? "You're using the latest version." : updater.status)
                        .font(.system(size: 12)).foregroundStyle(secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(updater.checking ? "Checking…" : "Check for Updates…") { updater.check(manual: true) }
                    .disabled(updater.checking)
                Rectangle().fill(divider).frame(height: 1)
                Toggle("Automatically check for updates", isOn: $automaticUpdates).toggleStyle(.checkbox)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(divider, lineWidth: 1) }
            Rectangle().fill(divider).frame(height: 1)
            HStack(spacing: 12) {
                BrandMark(color: .white).frame(width: 23, height: 18).frame(width: 34, height: 34).background(Color.black, in: RoundedRectangle(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(divider) }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Soundlane").font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 3) {
                        Text("v\(UpdateChecker.current) ·").foregroundStyle(secondary)
                        Button {
                            NSWorkspace.shared.open(URL(string: "https://rootprompt.ir/")!)
                        } label: {
                            Text("rootprompt.ir").foregroundStyle(colors.foreground)
                        }.buttonStyle(.plain)
                            .help("Visit rootprompt.ir")
                            .accessibilityAddTraits(.isLink)
                            .onHover { inside in
                                if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                            }
                    }.font(.system(size: 12))
                }
                Spacer()
            }.padding(10).background(panel, in: RoundedRectangle(cornerRadius: 12))
        }.padding(PlayerLayout.panelInset).frame(width: 340).foregroundStyle(colors.foreground).background(colors.background).activationClicks()
    }
    private func appearancePreview(_ appearance: Appearance) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(appearance == .dark ? Color.black : Color.white)
            if appearance == .system {
                HStack(spacing: 0) { Color.white; Color.black }.clipShape(RoundedRectangle(cornerRadius: 6))
            }
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 3).fill(Color.gray.opacity(0.35)).frame(width: 20, height: 23)
                VStack(alignment: .leading, spacing: 4) {
                    Capsule().fill(Color.gray).frame(height: 3)
                    Capsule().fill(Color.gray.opacity(0.6)).frame(height: 3)
                    Image(systemName: "play.circle.fill").foregroundStyle(player.theme.color).font(.system(size: 14))
                }
            }.padding(7)
        }.frame(height: 48).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(player.appearance == appearance ? player.theme.color : Color.gray.opacity(0.35), lineWidth: player.appearance == appearance ? 2 : 1) }
    }
}
