import AppKit
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers
import SoundlaneCore

struct Track: Codable, Identifiable, Equatable {
    var url: URL
    var title: String
    var artist: String
    var duration: Double
    var id: URL { url }
    static func == (lhs: Track, rhs: Track) -> Bool { lhs.url == rhs.url }
}

@MainActor final class Player: NSObject, ObservableObject, AVAudioPlayerDelegate {
    nonisolated static let extensions: Set<String> = ["mp3", "flac", "m4a", "aac", "wav", "aiff", "aif", "aifc", "caf", "mp4", "alac"]
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var current: Track?
    @Published private(set) var playing = false
    @Published private(set) var elapsed = 0.0
    @Published private(set) var artwork: NSImage?
    @Published var message: String?
    @Published private(set) var importing = false
    @Published var favoritesOnly = false
    @Published var theme: Theme = .graphite { didSet { defaults.set(theme.rawValue, forKey: "theme") } }
    @Published var shuffle = false { didSet { defaults.set(shuffle, forKey: "shuffle") } }
    @Published var repeatMode: RepeatMode = .off { didSet { defaults.set(repeatMode.rawValue, forKey: "repeat") } }
    @Published var volume: Double = 0.8 { didSet { audio?.volume = Float(volume); defaults.set(volume, forKey: "volume") } }
    @Published private(set) var favorites: Set<URL> = []
    private var audio: AVAudioPlayer?
    private var timer: Timer?
    private var artworkTask: Task<Void, Never>?
    private var history: [URL] = []
    private var lastSavedSecond = -1
    private let defaults = UserDefaults.standard
    private var storage: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Soundlane", isDirectory: true) }
    private struct Saved: Codable { var tracks: [Track]; var favorites: Set<URL>; var current: URL?; var elapsed: Double }
    var visibleTracks: [Track] { favoritesOnly ? tracks.filter { favorites.contains($0.url) } : tracks }
    var duration: Double { audio?.duration ?? current?.duration ?? 0 }
    override init() {
        super.init()
        theme = Theme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .graphite
        shuffle = defaults.bool(forKey: "shuffle")
        repeatMode = RepeatMode(rawValue: defaults.string(forKey: "repeat") ?? "") ?? .off
        if let v = defaults.object(forKey: "volume") as? Double { volume = min(1, max(0, v)) }
        if let data = try? Data(contentsOf: storage.appendingPathComponent("Library.json")), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            tracks = saved.tracks; favorites = saved.favorites
            if let t = tracks.first(where: { $0.url == saved.current }) {
                load(t, autoplay: false, position: saved.elapsed, recordHistory: false)
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }
    private func tick() {
        guard let audio, playing else { return }
        elapsed = audio.currentTime
        let second = Int(elapsed)
        if second % 10 == 0 && second != lastSavedSecond { lastSavedSecond = second; save() }
    }
    func save() {
        do {
            try FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true)
            let state = Saved(tracks: tracks, favorites: favorites, current: current?.url, elapsed: elapsed)
            try JSONEncoder().encode(state).write(to: storage.appendingPathComponent("Library.json"), options: .atomic)
        } catch { NSLog("Soundlane: could not save library: %@", error.localizedDescription) }
    }
    func choose(folder: Bool = false) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !folder; panel.canChooseDirectories = folder
        panel.allowsMultipleSelection = true
        if !folder { panel.allowedContentTypes = Self.extensions.compactMap { UTType(filenameExtension: $0) } }
        panel.prompt = "Add"; panel.message = folder ? "Choose music folders" : "Choose local audio files"
        panel.begin { [weak self] result in
            guard result == .OK else { return }; let urls = panel.urls
            Task { @MainActor in self?.add(urls) }
        }
    }
    func add(_ urls: [URL]) {
        guard !importing else { message = "An import is already in progress."; return }
        importing = true
        Task {
            let files = await Task.detached(priority: .userInitiated) { Self.expand(urls) }.value
            var existing = Set(tracks.map(\.url)); var added = 0; var failed = 0
            for url in files where !existing.contains(url) {
                guard let probe = try? AVAudioPlayer(contentsOf: url), probe.duration.isFinite, probe.duration > 0 else { failed += 1; continue }
                let asset = AVURLAsset(url: url)
                let metadata = (try? await asset.load(.commonMetadata)) ?? []
                let title = await Self.string(metadata, .commonIdentifierTitle) ?? url.deletingPathExtension().lastPathComponent
                let artist = await Self.string(metadata, .commonIdentifierArtist) ?? "Unknown artist"
                // Recheck after suspension in case the library changed.
                if tracks.contains(where: { $0.url == url }) { continue }
                tracks.append(Track(url: url, title: title, artist: artist, duration: probe.duration))
                existing.insert(url); added += 1
            }
            if current == nil, let first = tracks.first { load(first, autoplay: false) }
            importing = false; save()
            if failed > 0 { message = "Added \(added) track(s). Could not read \(failed) audio file(s)." }
            else if files.isEmpty { message = "No supported audio files found." }
        }
    }
    nonisolated private static func expand(_ urls: [URL]) -> [URL] {
        var output: [URL] = []
        for raw in urls where raw.isFileURL {
            let url = raw.standardizedFileURL.resolvingSymlinksInPath()
            var directory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) else { continue }
            if directory.boolValue {
                if let iterator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
                    let contents = iterator.compactMap { $0 as? URL }.filter { candidate in
                        extensions.contains(candidate.pathExtension.lowercased()) && (try? candidate.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
                    }.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
                    output.append(contents.map { $0.standardizedFileURL.resolvingSymlinksInPath() })
                }
            } else if extensions.contains(url.pathExtension.lowercased()) { output.append(url) }
        }
        return output
    }
    private static func string(_ metadata: [AVMetadataItem], _ identifier: AVMetadataIdentifier) async -> String? {
        guard let item = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: identifier).first,
              let value = try? await item.load(.stringValue), !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
    func load(_ track: Track, autoplay: Bool = true, position: Double = 0, recordHistory: Bool = true) {
        do {
            let next = try AVAudioPlayer(contentsOf: track.url)
            if recordHistory, let previous = current, previous != track { history.append(previous.url) }
            audio?.stop(); audio = next; next.delegate = self; next.volume = Float(volume)
            next.prepareToPlay(); next.currentTime = min(max(0, position), next.duration)
            current = track; elapsed = next.currentTime; artwork = nil
            playing = autoplay && next.play()
            if autoplay && !playing { message = "Could not start playback." }
            artworkTask?.cancel()
            artworkTask = Task { [weak self] in
                let items = (try? await AVURLAsset(url: track.url).load(.commonMetadata)) ?? []
                let item = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first
                let data = try? await item?.load(.dataValue)
                guard !Task.isCancelled, let self, self.current == track else { return }
                if let data { self.artwork = NSImage(data: data) }
            }
            save()
        } catch { message = "Could not open \(track.title). The file may have moved or its format is unsupported.\n\(error.localizedDescription)" }
    }
    func toggle() {
        if let audio {
            if playing { audio.pause(); playing = false; elapsed = audio.currentTime }
            else { if elapsed >= duration { audio.currentTime = 0; elapsed = 0 }; playing = audio.play(); if !playing { message = "Could not start playback." } }
        } else if let first = visibleTracks.first { load(first) }
        save()
    }
    func seek(_ value: Double) { guard let audio, value.isFinite else { return }; audio.currentTime = min(max(0, value), audio.duration); elapsed = audio.currentTime; save() }
    func next(automatic: Bool = false) {
        if let id = Queue.next(in: visibleTracks.map(\.url), current: current?.url, repeatMode: repeatMode, shuffle: shuffle, automatic: automatic), let track = tracks.first(where: { $0.url == id }) { load(track) }
        else if automatic { audio?.stop(); playing = false; elapsed = duration; save() }
    }
    func previous() {
        if elapsed > 3 { seek(0); return }
        if shuffle { while let id = history.popLast() { if let t = visibleTracks.first(where: { $0.url == id }) { load(t, recordHistory: false); return } } }
        if let id = Queue.previous(in: visibleTracks.map(\.url), current: current?.url, repeatMode: repeatMode), let t = tracks.first(where: { $0.url == id }) { load(t, recordHistory: false) }
    }
    func toggleFavorite(_ track: Track) { if favorites.contains(track.url) { favorites.remove(track.url) } else { favorites.insert(track.url) }; save() }
    func remove(_ track: Track) {
        tracks.removeAll { $0 == track }; favorites.remove(track.url)
        if current == track { stop(); if let first = visibleTracks.first { load(first, autoplay: false) } }
        save()
    }
    private func stop() { audio?.stop(); audio = nil; current = nil; playing = false; elapsed = 0; artworkTask?.cancel(); artwork = nil }
    func clear() { stop(); tracks = []; favorites = []; history = []; save() }
    func move(_ track: Track, by offset: Int) { guard let i = tracks.firstIndex(of: track), tracks.indices.contains(i + offset) else { return }; tracks.swapAt(i, i + offset); save() }
    func sortByTitle() { tracks.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }; save() }
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.audio === player else { return }
            if flag { self.next(automatic: true) } else { self.playing = false; self.message = "Playback ended unexpectedly."; self.save() }
        }
    }
    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.audio === player else { return }; self.playing = false; self.message = error?.localizedDescription ?? "Audio decoding failed."; self.save()
        }
    }
}
