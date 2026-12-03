import EventKit

@objc(CalendarConferenceProvider)
final class CalendarConferenceProvider: EKVirtualConferenceProvider {
    private var bundle: Bundle { Bundle(for: CalendarConferenceProvider.self) }

    private var provider: MeetingProvider? {
        guard let identifier = bundle.object(forInfoDictionaryKey: "CalendarProvider") as? String else { return nil }
        return MeetingProvider(rawValue: identifier)
    }

    static func rooms(for provider: MeetingProvider) -> [EKVirtualConferenceRoomTypeDescriptor] {
        [EKVirtualConferenceRoomTypeDescriptor(title: provider.name, identifier: provider.rawValue)]
    }

    static func conference(for provider: MeetingProvider, identifier: EKVirtualConferenceRoomTypeIdentifier,
                           settings: ProviderSettings) throws -> EKVirtualConferenceDescriptor {
        guard identifier == provider.rawValue else { throw LinkError.unknownRoom }
        guard let link = try provider.joinURL(from: settings.storedLink(for: provider)) else {
            throw LinkError.roomUnavailable(provider)
        }
        let join = EKVirtualConferenceURLDescriptor(title: nil, url: link)
        return EKVirtualConferenceDescriptor(title: provider.name, urlDescriptors: [join], conferenceDetails: nil)
    }

    override func fetchAvailableRoomTypes(
        completionHandler: @escaping ([EKVirtualConferenceRoomTypeDescriptor]?, Error?) -> Void
    ) {
        guard let provider else {
            completionHandler(nil, LinkError.settingsUnavailable)
            return
        }
        completionHandler(Self.rooms(for: provider), nil)
    }

    override func fetchVirtualConference(
        identifier: EKVirtualConferenceRoomTypeIdentifier,
        completionHandler: @escaping (EKVirtualConferenceDescriptor?, Error?) -> Void
    ) {
        do {
            guard let provider else { throw LinkError.settingsUnavailable }
            let settings = try ProviderSettings(bundle: bundle)
            completionHandler(try Self.conference(for: provider, identifier: identifier, settings: settings), nil)
        } catch {
            completionHandler(nil, error)
        }
    }
}
