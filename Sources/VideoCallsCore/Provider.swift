import EventKit
import Foundation

public enum Product {
    public static let name = "Video Calls for Calendar"
    /// Also the preferences domain the extensions read saved links from.
    public static let bundleID = "io.github.seran-shan.video-calls"
    public static let version = "0.2.0"
}

/// A video service offered in Calendar's video call menu. Each one becomes its own
/// extension so Calendar shows its icon. To add a service, add an entry to `all`.
public struct Provider: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable {
        /// A reusable meeting link that Calendar attaches as is.
        case room
        /// A server address. Each selection in Calendar gets a new meeting on it.
        case server
    }

    public let id: String
    public let name: String
    public let kind: Kind
    /// Placeholder for the settings field. Tests check that it is a valid link.
    public let example: String
    /// Accepted hosts, including subdomains. Empty accepts any host.
    let domains: [String]
    /// Must match the whole path without its leading slash, plus `#fragment` if any.
    let route: String
    /// Query item that marks a link as the host's (start) link rather than the attendee's.
    var hostToken: String? = nil
    /// Monogram and color for the menu icon when the vendor's app is not installed.
    public let badge: String
    public let tint: UInt32
    /// Bundle ID of the vendor's Mac app, whose icon is used when it is installed.
    public var vendorAppID: String? = nil

    public static func == (lhs: Provider, rhs: Provider) -> Bool { lhs.id == rhs.id }
}

extension Provider {
    public static let all: [Provider] = [
        Provider(id: "zoom", name: "Zoom", kind: .room, example: "https://zoom.us/j/1234567890?pwd=secret",
                 domains: ["zoom.us", "zoom.com", "zoomgov.com", "zoom.com.cn"],
                 route: #"(?:j|my|w)/[^/]+/?|wc/(?:join/[^/]+|[^/]+/join)/?"#, hostToken: "zak",
                 badge: "Z", tint: 0x0B5CFF, vendorAppID: "us.zoom.xos"),
        Provider(id: "teams", name: "Microsoft Teams", kind: .room,
                 example: "https://teams.microsoft.com/meet/1234567890?p=secret",
                 domains: ["teams.microsoft.com", "teams.cloud.microsoft", "teams.live.com",
                           "teams.microsoft.us", "teams.microsoftonline.cn"],
                 // Links copied from the browser carry the meeting route in the fragment.
                 route: #"(?:v2/?#/)?(?:meet|l/meetup-join)/.+"#,
                 badge: "T", tint: 0x5B5FC7, vendorAppID: "com.microsoft.teams2"),
        Provider(id: "meet", name: "Google Meet", kind: .room, example: "https://meet.google.com/abc-defg-hij",
                 domains: ["meet.google.com"], route: #"[a-z]{3}-[a-z]{4}-[a-z]{3}"#,
                 badge: "M", tint: 0x00897B),
        Provider(id: "webex", name: "Webex", kind: .room, example: "https://example.webex.com/meet/you",
                 domains: ["webex.com"], route: #"(?:meet|join)/[^/]+/?|[^/]+/j\.php"#,
                 badge: "W", tint: 0x07A3DD, vendorAppID: "Cisco-Systems.Spark"),
        Provider(id: "whereby", name: "Whereby", kind: .room, example: "https://whereby.com/your-room",
                 domains: ["whereby.com"], route: #"[^/]+/?"#,
                 badge: "W", tint: 0x6B4EFF),
        Provider(id: "jitsi", name: "Jitsi Meet", kind: .server, example: "https://meet.jit.si",
                 domains: [], route: #".*"#,
                 badge: "J", tint: 0x1D76BA),
    ]

    /// Returns the normalized link, or throws a message the settings window can show.
    public func validate(_ text: String) throws -> URL {
        let invalid = LinkError.invalid(self)
        guard let parts = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              parts.scheme?.lowercased() == "https",
              parts.user == nil, parts.password == nil, parts.port == nil || parts.port == 443,
              let host = parts.host?.lowercased(), !host.isEmpty,
              domains.isEmpty || domains.contains(where: { host == $0 || host.hasSuffix("." + $0) }),
              let url = parts.url
        else { throw invalid }
        if let hostToken, parts.queryItems?.contains(where: { $0.name.lowercased() == hostToken }) == true {
            throw LinkError.hostLink
        }
        let target = parts.path.dropFirst() + (parts.fragment.map { "#" + $0 } ?? "")
        guard try Regex(route).wholeMatch(in: String(target)) != nil else { throw invalid }
        return url
    }

    /// The menu entry, offered only once a link is saved so unused services stay hidden.
    public func roomTypes(in store: LinkStore) -> [EKVirtualConferenceRoomTypeDescriptor] {
        store.link(for: self) == nil ? [] : [EKVirtualConferenceRoomTypeDescriptor(title: name, identifier: id)]
    }

    public func conference(in store: LinkStore) throws -> EKVirtualConferenceDescriptor {
        guard let link = store.link(for: self) else { throw LinkError.notConfigured(self) }
        let join = switch kind {
        case .room: link
        case .server: link.appending(path: UUID().uuidString.lowercased())
        }
        return EKVirtualConferenceDescriptor(
            title: name, urlDescriptors: [EKVirtualConferenceURLDescriptor(title: nil, url: join)], conferenceDetails: nil)
    }
}

public enum LinkError: LocalizedError, Equatable {
    case invalid(Provider)
    case hostLink
    case notConfigured(Provider)

    public var errorDescription: String? {
        switch self {
        case .invalid(let provider): "Use a \(provider.name) link like \(provider.example)"
        case .hostLink: "This is the host’s start link. Use the attendee join link."
        case .notConfigured(let provider): "Save a \(provider.name) link in \(Product.name), then choose it again."
        }
    }
}

/// Saved links, one preference per provider ID.
public struct LinkStore {
    private let defaults: UserDefaults

    public init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func link(for provider: Provider) -> URL? {
        defaults.string(forKey: provider.id).flatMap(URL.init(string:))
    }

    /// Saves a validated link, or forgets the provider when the text is empty.
    public func setLink(_ text: String, for provider: Provider) throws {
        if text.allSatisfy(\.isWhitespace) {
            defaults.removeObject(forKey: provider.id)
        } else {
            defaults.set(try provider.validate(text).absoluteString, forKey: provider.id)
        }
    }
}
