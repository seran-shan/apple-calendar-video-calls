import Foundation

enum MeetingProvider: String, CaseIterable {
    case zoom
    case teams

    var name: String {
        switch self {
        case .zoom: return "Zoom"
        case .teams: return "Microsoft Teams"
        }
    }

    func joinURL(from text: String) throws -> URL? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let invalid = LinkError.invalidLink(self)
        guard value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let parts = URLComponents(string: value),
              parts.scheme?.lowercased() == "https",
              parts.user == nil, parts.password == nil,
              parts.port == nil || parts.port == 443,
              let host = parts.host?.lowercased(),
              let url = parts.url else { throw invalid }

        let path = parts.path.lowercased().split(separator: "/")
        switch self {
        case .zoom:
            let domains = ["zoom.us", "zoom.com", "zoomgov.com", "zoom.com.cn"]
            guard domains.contains(where: { host == $0 || host.hasSuffix("." + $0) }) else { throw invalid }
            if path.first == "s" || parts.queryItems?.contains(where: { $0.name.lowercased() == "zak" }) == true {
                throw LinkError.hostLink
            }
            let direct = path.count == 2 && ["j", "my", "w"].contains(path[0])
            let webClient = path.count == 3 && path[0] == "wc" && (path[1] == "join" || path[2] == "join")
            guard direct || webClient else { throw invalid }
        case .teams:
            let domains = ["teams.microsoft.com", "teams.cloud.microsoft", "teams.live.com",
                           "teams.microsoft.us", "gov.teams.microsoft.us", "dod.teams.microsoft.us",
                           "teams.microsoftonline.cn"]
            guard domains.contains(host) else { throw invalid }
            // Teams also opens copied browser links with the meeting route in a fragment.
            let route = path == ["v2"] ? (parts.fragment ?? "").split(separator: "/") : path
            let short = route.count >= 2 && route[0] == "meet"
            let classic = route.count >= 3 && route[0] == "l" && route[1] == "meetup-join"
            guard short || classic else { throw invalid }
        }
        return url
    }
}

enum LinkError: LocalizedError {
    case invalidLink(MeetingProvider)
    case hostLink
    case settingsUnavailable
    case roomUnavailable(MeetingProvider)
    case unknownRoom

    var errorDescription: String? {
        switch self {
        case .invalidLink(let provider): return "Enter an HTTPS meeting link from \(provider.name)."
        case .hostLink: return "Use the attendee join link. The Zoom link you entered contains host access."
        case .settingsUnavailable: return "Calendar Providers could not open its settings."
        case .roomUnavailable(let provider): return "Open Calendar Providers and save a \(provider.name) meeting link, then select it again in Calendar."
        case .unknownRoom: return "Calendar requested an unknown meeting provider."
        }
    }
}

struct ProviderSettings {
    private static let key = "MeetingLinks"
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    init(bundle: Bundle) throws {
        let configuredDomain = bundle.object(forInfoDictionaryKey: "CalendarProvidersSettingsDomain") as? String
        let hostDomain = bundle.bundleURL.pathExtension == "app" ? bundle.bundleIdentifier : nil
        guard let domain = configuredDomain ?? hostDomain,
              let defaults = UserDefaults(suiteName: domain) else { throw LinkError.settingsUnavailable }
        self.init(defaults: defaults)
    }

    func storedLink(for provider: MeetingProvider) -> String {
        let links = defaults.dictionary(forKey: Self.key)
        return links?[provider.rawValue] as? String ?? ""
    }

    func save(zoom: String, teams: String) throws {
        var links = [String: String]()
        links[MeetingProvider.zoom.rawValue] = try MeetingProvider.zoom.joinURL(from: zoom)?.absoluteString
        links[MeetingProvider.teams.rawValue] = try MeetingProvider.teams.joinURL(from: teams)?.absoluteString
        defaults.set(links, forKey: Self.key)
    }
}
