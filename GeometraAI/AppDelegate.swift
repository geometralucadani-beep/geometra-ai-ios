import UIKit

/// Geometra AI per iPhone e iPad: l'interfaccia dello studio servita dal PC dell'ufficio (attraverso
/// Tailscale), con dettatura e voce del telefono, fotocamera, lettore di QR e salvataggio dei documenti.
/// Il modello e i dati restano sul PC: qui c'è solo l'interfaccia.
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var controllore: WebController?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        let c = WebController()
        w.rootViewController = c
        w.makeKeyAndVisible()
        window = w
        controllore = c
        if let url = launchOptions?[.url] as? URL {
            c.apriCollegamentoEsterno(url)
        }
        return true
    }

    /// geometraai://collega?link=<link del QR>  oppure  geometraai://apri
    func application(_ app: UIApplication, open url: URL,
                     options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        controllore?.apriCollegamentoEsterno(url)
        return true
    }
}
