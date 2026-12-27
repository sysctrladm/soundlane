public struct ReleaseVersion: Comparable, Equatable {
    public let components: [Int]
    public init?(_ tag: String) {
        let raw = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        let parts = raw.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let numbers = parts.compactMap { part -> Int? in
            guard !part.isEmpty, part.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            return Int(part)
        }
        guard numbers.count == 3 else { return nil }
        components = numbers
    }
    public var isStable: Bool { components[2] % 2 == 0 }
    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}
