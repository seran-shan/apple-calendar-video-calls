import SwiftUI
import VideoCallsCore

@main
struct VideoCallsApp: App {
    var body: some Scene {
        Window(Product.name, id: "settings") {
            SettingsView()
        }
        .windowResizability(.contentSize)
    }
}

/// One field per provider. Valid links save as you type; empty fields hide the service.
private struct SettingsView: View {
    private static let store = LinkStore(.standard)
    /// Field text, which may be an invalid draft. Saved links seed it.
    @State private var links = Dictionary(uniqueKeysWithValues: Provider.all.compactMap { provider in
        store.link(for: provider).map { (provider.id, $0.absoluteString) }
    })
    @State private var errors: [Provider.ID: String] = [:]

    var body: some View {
        Form {
            Section {
                ForEach(Provider.all) { provider in
                    TextField(provider.name, text: binding(for: provider), prompt: Text(provider.example))
                    if let error = errors[provider.id] {
                        Text(error).font(.callout).foregroundStyle(.red)
                    }
                }
            } footer: {
                Text("In Calendar, open an event you organize and choose Add Video Call. Services with a saved link appear there. Jitsi Meet starts a new meeting on your server each time.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func binding(for provider: Provider) -> Binding<String> {
        Binding(get: { links[provider.id, default: ""] }, set: { text in
            links[provider.id] = text
            do {
                try Self.store.setLink(text, for: provider)
                errors[provider.id] = nil
            } catch {
                errors[provider.id] = error.localizedDescription
            }
        })
    }
}
