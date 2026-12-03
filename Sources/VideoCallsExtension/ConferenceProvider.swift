import EventKit
import os
import VideoCallsCore

/// Principal class of every provider extension. Info.plist's `VideoCallsProvider`
/// says which catalog entry this copy serves.
@objc(ConferenceProvider)
final class ConferenceProvider: EKVirtualConferenceProvider {
    private let log = Logger(subsystem: Product.bundleID, category: "extension")

    override func fetchAvailableRoomTypes(
        completionHandler: @escaping ([EKVirtualConferenceRoomTypeDescriptor]?, (any Error)?) -> Void
    ) {
        respond(completionHandler) { try provider().roomTypes(in: store()) }
    }

    override func fetchVirtualConference(
        identifier: EKVirtualConferenceRoomTypeIdentifier,
        completionHandler: @escaping (EKVirtualConferenceDescriptor?, (any Error)?) -> Void
    ) {
        respond(completionHandler) { try provider().conference(in: store()) }
    }

    private func provider() throws -> Provider {
        let id = Bundle(for: Self.self).object(forInfoDictionaryKey: "VideoCallsProvider") as? String
        guard let provider = Provider.all.first(where: { $0.id == id }) else {
            throw CocoaError(.featureUnsupported, userInfo: [NSDebugDescriptionErrorKey: "Unknown provider \(String(describing: id))"])
        }
        return provider
    }

    private func store() throws -> LinkStore {
        guard let defaults = UserDefaults(suiteName: Product.bundleID) else { throw CocoaError(.fileReadNoPermission) }
        return LinkStore(defaults)
    }

    /// Calendar shows nothing when a provider fails, so failures also go to the unified log.
    private func respond<T>(_ completion: (T?, (any Error)?) -> Void, _ body: () throws -> T) {
        do {
            completion(try body(), nil)
        } catch {
            log.error("\(error, privacy: .public)")
            completion(nil, error)
        }
    }
}
