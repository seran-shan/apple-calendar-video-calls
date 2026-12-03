import SwiftUI

@main
struct CalendarProvidersApp: App {
    var body: some Scene {
        Window("Calendar Providers", id: "settings") {
            RoomSettingsView()
        }
        .windowResizability(.contentSize)
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}

@MainActor
private final class RoomSettings: ObservableObject {
    private let settings = try? ProviderSettings(bundle: .main)
    @Published var zoom = "" { didSet { feedback = nil } }
    @Published var teams = "" { didSet { feedback = nil } }
    @Published var feedback: (text: String, isError: Bool)?

    init() {
        zoom = settings?.storedLink(for: .zoom) ?? ""
        teams = settings?.storedLink(for: .teams) ?? ""
    }

    func save() {
        do {
            guard let settings else { throw LinkError.settingsUnavailable }
            try settings.save(zoom: zoom, teams: teams)
            feedback = ("Saved.", false)
        } catch {
            feedback = (error.localizedDescription, true)
        }
    }
}

private struct RoomSettingsView: View {
    @StateObject private var model = RoomSettings()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Save a reusable join link for each service you want to use in Calendar’s Add Video Call menu.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text(MeetingProvider.zoom.name)
                    TextField("Zoom meeting link", text: $model.zoom)
                }
                GridRow {
                    Text(MeetingProvider.teams.name)
                    TextField("Teams meeting link", text: $model.teams)
                }
            }
            .textFieldStyle(.roundedBorder)
            HStack {
                if let feedback = model.feedback {
                    Text(feedback.text)
                        .foregroundStyle(feedback.isError ? Color.red : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Save", action: model.save).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 470)
    }
}
