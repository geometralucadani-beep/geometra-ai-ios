import Foundation

/// Scadenza della firma dell'app: SideStore (Apple ID gratuito) firma per 7 giorni e scrive la data
/// nel profilo «embedded.mobileprovision» dentro l'app.
enum Firma {
    static func scadenza() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let dati = try? Data(contentsOf: url) else { return nil }
        // il profilo è un plist XML avvolto in una firma CMS: si prende solo la parte XML
        guard let inizio = dati.range(of: Data("<?xml".utf8)),
              let fine = dati.range(of: Data("</plist>".utf8), options: [], in: inizio.lowerBound..<dati.endIndex) else { return nil }
        let xml = dati.subdata(in: inizio.lowerBound..<fine.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        return plist["ExpirationDate"] as? Date
    }

    static func scadenzaISO() -> String? {
        guard let d = scadenza() else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: d)
    }

    /// Giorni interi che restano (nil se l'app non ha un profilo, ad esempio in prova sul simulatore).
    static func giorniRimasti() -> Int? {
        guard let d = scadenza() else { return nil }
        return Calendar.current.dateComponents([.day], from: Date(), to: d).day
    }
}
