import AppIntents
import Foundation

extension Notification.Name {
    static let geometraParla = Notification.Name("geometraParla")
}

/// «Parla con Geometra»: da Siri, dal tasto Azione o da un Comando Rapido apre l'app sull'Assistente
/// con il microfono già acceso.
@available(iOS 16.0, *)
struct ParlaConGeometra: AppIntent {
    static var title: LocalizedStringResource = "Parla con Geometra"
    static var description = IntentDescription("Apre l'Assistente di Geometra AI e ascolta subito.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: "parla_subito")
        NotificationCenter.default.post(name: .geometraParla, object: nil)
        return .result()
    }
}

@available(iOS 16.0, *)
struct ScorciatoieGeometra: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ParlaConGeometra(),
                    phrases: ["Parla con \(.applicationName)", "Chiedi a \(.applicationName)"])
    }
}
