import Foundation
import Testing
@testable import VideoCallsCore

private func provider(_ id: String) -> Provider { Provider.all.first { $0.id == id }! }

private func freshStore() -> LinkStore {
    let suite = "VideoCallsTests." + UUID().uuidString
    return LinkStore(UserDefaults(suiteName: suite)!)
}

@Test func catalogIDsAreUniqueAndExamplesAreValid() throws {
    #expect(Set(Provider.all.map(\.id)).count == Provider.all.count)
    for provider in Provider.all {
        #expect(try provider.validate(provider.example).absoluteString == provider.example)
    }
}

@Test(arguments: [
    ("zoom", "https://us02web.zoom.us/j/12345678901?pwd=example%2Fpass%3D"),
    ("zoom", "https://zoom.us/my/personal-room"),
    ("zoom", "https://app.zoom.us/wc/123/join"),
    ("zoom", "https://zoom.us/wc/join/123"),
    ("teams", "https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0?context=%7B%7D"),
    ("teams", "https://teams.live.com/meet/123?p=abc"),
    ("teams", "https://teams.microsoft.com/v2/?meetingjoin=true#/meet/123?p=abc"),
    ("meet", "https://meet.google.com/abc-defg-hij"),
    ("webex", "https://acme.webex.com/meet/jane.doe"),
    ("webex", "https://acme.webex.com/acme/j.php?MTID=m123"),
    ("whereby", "https://whereby.com/team-standup"),
    ("jitsi", "https://jitsi.example.org/rooms"),
])
func acceptsJoinLinks(id: String, link: String) throws {
    #expect(try provider(id).validate(" \(link)\n").absoluteString == link)
}

@Test(arguments: [
    ("zoom", "http://zoom.us/j/42"),
    ("zoom", "https://zoom.us.example.com/j/42"),
    ("zoom", "https://someone@zoom.us/my/name"),
    ("zoom", "https://zoom.us:8443/j/42"),
    ("zoom", "https://zoom.us/"),
    ("zoom", "https://zoom.us/signin"),
    ("zoom", "https://zoom.us/s/42"),
    ("teams", "https://zoom.us/j/42"),
    ("teams", "https://teams.microsoft.com/l/chat/0/0"),
    ("meet", "https://meet.google.com/new"),
    ("webex", "https://webex.com.evil.io/meet/jane"),
    ("whereby", "https://whereby.com/"),
    ("jitsi", "meet.jit.si"),
    ("jitsi", "https://meet jit si"),
])
func rejectsOtherLinks(id: String, link: String) {
    #expect(throws: LinkError.invalid(provider(id))) { try provider(id).validate(link) }
}

@Test func rejectsZoomHostLinks() {
    #expect(throws: LinkError.hostLink) { try provider("zoom").validate("https://zoom.us/j/42?zak=token") }
}

@Test func storeSavesValidLinksAndForgetsEmptyOnes() throws {
    let store = freshStore(), zoom = provider("zoom")
    try store.setLink(" https://zoom.us/j/42 ", for: zoom)
    #expect(store.link(for: zoom)?.absoluteString == "https://zoom.us/j/42")

    #expect(throws: LinkError.invalid(zoom)) { try store.setLink("https://zoom.us/", for: zoom) }
    #expect(store.link(for: zoom)?.absoluteString == "https://zoom.us/j/42")

    try store.setLink("  ", for: zoom)
    #expect(store.link(for: zoom) == nil)
}

@Test func unconfiguredProvidersStayOutOfCalendar() {
    let store = freshStore(), teams = provider("teams")
    #expect(teams.roomTypes(in: store).isEmpty)
    #expect(throws: LinkError.notConfigured(teams)) { try teams.conference(in: store) }
}

@Test func roomProvidersReturnTheSavedLink() throws {
    let store = freshStore(), meet = provider("meet")
    try store.setLink(meet.example, for: meet)
    #expect(meet.roomTypes(in: store).map(\.identifier) == ["meet"])
    let conference = try meet.conference(in: store)
    #expect(conference.title == "Google Meet")
    #expect(conference.urlDescriptors.map(\.url.absoluteString) == [meet.example])
}

@Test func serverProvidersCreateANewMeetingEachTime() throws {
    let store = freshStore(), jitsi = provider("jitsi")
    try store.setLink("https://jitsi.example.org/rooms", for: jitsi)
    let links = try (1...2).map { _ in try jitsi.conference(in: store).urlDescriptors[0].url }
    #expect(links[0] != links[1])
    #expect(links.allSatisfy { $0.deletingLastPathComponent().absoluteString == "https://jitsi.example.org/rooms/" })
}
