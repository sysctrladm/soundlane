import AppKit
import SwiftUI
import SoundlaneCore

@MainActor final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.20"
    @Published private(set) var checking = false
    @Published private(set) var status = "Not checked yet"
    @Published private(set) var lastSuccessfulCheck = UserDefaults.standard.object(forKey: "lastSuccessfulUpdateCheck") as? Date
    @Published private(set) var upToDate = false
    private var manualRequested = false
    private let defaults = UserDefaults.standard
    private struct Release: Decodable {
        struct Asset: Decodable { let name: String }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let body: String?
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
                      release.assets.contains(where: { $0.name.lowercased().hasSuffix(".dmg") && $0.name.lowercased().contains("universal") }) else {
                    status = "No compatible stable release found"; return
                }
                lastSuccessfulCheck = Date()
                defaults.set(lastSuccessfulCheck, forKey: "lastSuccessfulUpdateCheck")
                guard latest > current else { upToDate = true; status = "You're up to date"; return }
                status = "Version \(release.tag_name) is available"
                if !manualRequested && defaults.string(forKey: "skippedUpdate") == release.tag_name { return }
                if !manualRequested && !(defaults.object(forKey: "automaticUpdateChecks") as? Bool ?? true) { return }
                let alert = NSAlert()
                alert.messageText = "A new version is available"
                alert.informativeText = "Soundlane \(release.tag_name) is available. You are running \(Self.current).\n\n" + String((release.body ?? "See GitHub for release notes.").prefix(700))
                alert.addButton(withTitle: "Download Update")
                alert.addButton(withTitle: "Remind Me Later")
                alert.addButton(withTitle: "Skip This Version")
                switch alert.runModal() {
                case .alertFirstButtonReturn: NSWorkspace.shared.open(URL(string: "https://github.com/sysctrladm/soundlane/releases/latest")!)
                case .alertThirdButtonReturn: defaults.set(release.tag_name, forKey: "skippedUpdate")
                default: break
                }
            } catch {
                status = "Unable to check for updates. Try again later."
            }
        }
    }
}
