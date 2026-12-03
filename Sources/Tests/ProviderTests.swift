import Foundation

@main
enum ProviderTests {
    static func main() throws {
        let domain = "CalendarProvidersTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        let store = ProviderSettings(defaults: defaults)
        let zoom = "https://us02web.zoom.us/j/12345678901?pwd=example%2Fpass%3D"
        let teams = "https://teams.microsoft.com/l/meetup-join/19%3ameeting_example%40thread.v2/0?context=%7B%22Tid%22%3A%22example%22%7D"
        for provider in MeetingProvider.allCases {
            let rooms = CalendarConferenceProvider.rooms(for: provider)
            precondition(rooms.count == 1 && rooms.first?.identifier == provider.rawValue && rooms.first?.title == provider.name)
            do {
                _ = try CalendarConferenceProvider.conference(for: provider, identifier: provider.rawValue, settings: store)
                fatalError("Unconfigured provider supplied a meeting")
            } catch LinkError.roomUnavailable(let missing) {
                precondition(missing == provider)
            }
        }
        try store.save(zoom: " " + zoom + " ", teams: teams)
        for (provider, value) in [(MeetingProvider.zoom, zoom), (MeetingProvider.teams, teams)] {
            let room = try CalendarConferenceProvider.conference(for: provider, identifier: provider.rawValue, settings: store)
            precondition(room.title == provider.name && room.urlDescriptors.map { $0.url.absoluteString } == [value])
        }
        do {
            _ = try CalendarConferenceProvider.conference(for: .zoom, identifier: "teams", settings: store)
            fatalError("Zoom resolved a Teams identifier")
        } catch LinkError.unknownRoom {}
        let reader = ProviderSettings(defaults: UserDefaults(suiteName: domain)!)
        precondition(reader.storedLink(for: .zoom) == zoom)
        precondition(reader.storedLink(for: .teams) == teams)
        for invalid in ["http://zoom.us/j/42", "https://zoom.us.example.com/j/42", "https://someone@zoom.us/my/name",
                        "https://zoom.us/s/42?zak=host-token", "https://zoom.us/j/42?zak=host-token",
                        "https://zoom.us/", "https://zoom.us/signin"] {
            precondition((try? MeetingProvider.zoom.joinURL(from: invalid)) == nil)
        }
        do {
            try store.save(zoom: "", teams: zoom)
            fatalError("Accepted a Zoom link in the Teams field")
        } catch LinkError.invalidLink(.teams) {}
        precondition(reader.storedLink(for: .zoom) == zoom)
        for value in ["https://zoom.us/my/personal-room", "https://app.zoom.us/wc/123/join", "https://zoom.us/wc/join/123"] {
            let validated = try MeetingProvider.zoom.joinURL(from: value)
            precondition(validated?.absoluteString == value)
        }
        precondition((try? MeetingProvider.teams.joinURL(from: "https://teams.microsoft.com/l/chat/0/0")) == nil)
        for value in ["https://teams.live.com/meet/123?p=abc", "https://teams.microsoft.com/meet/123?p=abc",
                      "https://teams.microsoft.com/v2/?meetingjoin=true#/meet/123?p=abc"] {
            let normalized = try MeetingProvider.teams.joinURL(from: value)
            precondition(normalized?.absoluteString == value)
        }
        try store.save(zoom: "", teams: "")
        precondition(reader.storedLink(for: .zoom).isEmpty && reader.storedLink(for: .teams).isEmpty)
        print("Meeting URL validation and settings tests passed.")
    }
}
