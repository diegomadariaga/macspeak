import Foundation

public struct SemVer: Comparable, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public init?(string: String) {
        let cleaned = string.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^v", with: "", options: .regularExpression)
        let base = cleaned.split(separator: "-", maxSplits: 1).first.map(String.init) ?? cleaned
        let parts = base.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.major = parts[0]
        self.minor = parts[1]
        self.patch = parts[2]
    }

    public var description: String { "\(major).\(minor).\(patch)" }

    public static func < (lhs: SemVer, rhs: SemVer) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }
}

public struct GitHubReleaseInfo: Sendable, Equatable {
    public let tagName: String
    public let version: SemVer
    public let htmlURL: URL
    public let notes: String

    public init(tagName: String, version: SemVer, htmlURL: URL, notes: String) {
        self.tagName = tagName
        self.version = version
        self.htmlURL = htmlURL
        self.notes = notes
    }
}

public struct UpdateService: Sendable {
    public let repositorySlug: String
    private let session: URLSession

    public init(repositorySlug: String = "diegomadariaga/macspeak", session: URLSession = .shared) {
        self.repositorySlug = repositorySlug
        self.session = session
    }

    public func fetchLatestRelease() async throws -> GitHubReleaseInfo? {
        guard let url = URL(string: "https://api.github.com/repos/\(repositorySlug)/releases/latest") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MacSpeak", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return nil
        }

        struct Payload: Decodable {
            let tag_name: String
            let html_url: String
            let body: String?
        }

        let decoded = try JSONDecoder().decode(Payload.self, from: data)
        guard let version = SemVer(string: decoded.tag_name),
              let htmlURL = URL(string: decoded.html_url) else {
            return nil
        }
        return GitHubReleaseInfo(
            tagName: decoded.tag_name,
            version: version,
            htmlURL: htmlURL,
            notes: decoded.body ?? ""
        )
    }

    public static func currentAppVersion() -> SemVer {
        let raw = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        return SemVer(string: raw) ?? SemVer(major: 1, minor: 0, patch: 0)
    }
}
