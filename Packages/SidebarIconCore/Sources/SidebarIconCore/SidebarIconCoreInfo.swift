/// Package identity and the macOS builds the sidebar mechanism has been verified on.
public enum SidebarIconCoreInfo {
    public static let version = "0.4.0"

    /// A macOS build the mechanism was verified on, with the version it belongs to.
    public struct VerifiedBuild: Sendable {
        public let version: String
        public let build: String

        /// For example `27.2.1 (26B131)`.
        public var description: String { "\(version) (\(build))" }
    }

    /// macOS builds on which Path B was verified end to end (research D8), oldest first. Finder's
    /// rendering can't be detected automatically, so other builds get a non-blocking warning.
    /// Record each in PRIVATE_API.md.
    public static let verifiedBuilds: [VerifiedBuild] = [
        .init(version: "27.2.1", build: "26B131"),
        .init(version: "27.3", build: "26C62"),
    ]

    public static func isVerified(build: String) -> Bool {
        verifiedBuilds.contains { $0.build == build }
    }
}
