import Foundation

public enum AudioFiles {
    public static let extensions: Set<String> = ["mp3", "flac", "m4a", "aac", "wav", "aiff", "aif", "aifc", "caf", "mp4", "alac"]
    public static func expand(_ urls: [URL]) -> [URL] {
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
                    output.append(contentsOf: contents.map { $0.standardizedFileURL.resolvingSymlinksInPath() })
                }
            } else if extensions.contains(url.pathExtension.lowercased()) { output.append(url) }
        }
        var seen = Set<URL>()
        return output.filter { seen.insert($0).inserted }
    }
}
