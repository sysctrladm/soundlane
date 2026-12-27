import AppKit
import SwiftUI
import SoundlaneCore

@MainActor final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.22"
    @Published private(set) var checking = false
    @Published private(set) var status = "Not checked yet"
    @Published private(set) var lastSuccessfulCheck = UserDefaults.standard.object(forKey: "lastSuccessfulUpdateCheck") as? Date
    @Published private(set) var upToDate = false
    private var manualRequested = false
    private let defaults = UserDefaults.standard
    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let html_url: URL
        let assets: [Asset]
    }
    func check(manual: Bool = false) {
        if checking { if manual { manualRequested = true }; return }
        manualRequested = manual
        if !manual {
            guard defaults.object(forKey: "automaticUpdateChecks") as? Bool ?? true else { return }
            if let last = defaults.object(forKey: "lastUpdateCheck") as? Date,
               Date().timeIntervalSince(last) < 86400 { return }
        }
        checking = true
        upToDate = false
        status = "Checking for updates…"
        defaults.set(Date(), forKey: "lastUpdateCheck")
        Task {
            defer { checking = false }
            do {
                var request = URLRequest(url: URL(string: "https://api.github.com/repos/sysctrladm/soundlane/releases/latest")!)
                request.timeoutInterval = 15
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("Soundlane/\(Self.current)", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let release = try JSONDecoder().decode(Release.self, from: data)
                guard let latest = ReleaseVersion(release.tag_name), let current = ReleaseVersion(Self.current),
                      !release.draft, !release.prerelease, latest.isStable,
                      let asset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") && $0.name.lowercased().contains("universal") }) else {
                    status = "No compatible stable release found"; return
                }
                lastSuccessfulCheck = Date()
                defaults.set(lastSuccessfulCheck, forKey: "lastSuccessfulUpdateCheck")
                guard latest > current else { upToDate = true; status = "You're up to date"; return }
                status = "Version \(release.tag_name) is available"
                if !manualRequested && defaults.string(forKey: "skippedUpdate") == release.tag_name { return }
                if !manualRequested && !(defaults.object(forKey: "automaticUpdateChecks") as? Bool ?? true) { return }
                let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
                let alert = NSAlert()
                alert.alertStyle = .informational
                alert.icon = NSApp.applicationIconImage
                alert.messageText = "Update Available"
                alert.informativeText = "Soundlane \(version) is now available.\n\nYou're currently using version \(Self.current)."
                let notes = NSHostingView(rootView: VStack(alignment: .leading, spacing: 8) {
                    Text("What's New").font(.system(size: 13, weight: .semibold))
                    Link(destination: release.html_url) {
                        Text("View Release Notes").underline().font(.system(size: 13))
                    }.foregroundStyle(Color.accentColor)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8))
                notes.frame = NSRect(x: 0, y: 0, width: 260, height: 62)
                alert.accessoryView = notes
                alert.window.appearance = NSApp.appearance
                alert.addButton(withTitle: "Download Update")
                alert.addButton(withTitle: "Remind Me Later")
                alert.addButton(withTitle: "Skip This Version")
                alert.buttons[1].keyEquivalent = "\u{1b}"
                switch alert.runModal() {
                case .alertFirstButtonReturn: NSWorkspace.shared.open(asset.browser_download_url)
                case .alertThirdButtonReturn: defaults.set(release.tag_name, forKey: "skippedUpdate")
                default: defaults.set(Date(), forKey: "lastUpdateCheck")
                }
            } catch {
                status = "Unable to check for updates. Try again later."
            }
        }
    }
}
