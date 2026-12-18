import EventKit
import EventKitUI
import MessageUI
import UIKit

/// Azioni preparate dall'assistente: mail nella scheda di composizione di iOS, evento o promemoria nella
/// scheda del Calendario. Si conferma sempre a mano: nulla parte da solo.
final class Azioni: NSObject, MFMailComposeViewControllerDelegate, EKEventEditViewDelegate {
    private let archivio = EKEventStore()
    var presenta: ((UIViewController) -> Void)?
    var avviso: ((String) -> Void)?

    // ---- mail ----
    func mail(a: [String], oggetto: String, testo: String) {
        if MFMailComposeViewController.canSendMail() {
            let m = MFMailComposeViewController()
            m.mailComposeDelegate = self
            m.setToRecipients(a)
            m.setSubject(oggetto)
            m.setMessageBody(testo, isHTML: false)
            presenta?(m)
            return
        }
        // nessun account in Mail: si passa all'app di posta predefinita
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = a.joined(separator: ",")
        c.queryItems = [URLQueryItem(name: "subject", value: oggetto), URLQueryItem(name: "body", value: testo)]
        if let u = c.url { UIApplication.shared.open(u) }
    }

    func mailComposeController(_ c: MFMailComposeViewController, didFinishWith esito: MFMailComposeResult, error: Error?) {
        c.dismiss(animated: true)
        if esito == .failed { avviso?("Mail non inviata: " + (error?.localizedDescription ?? "errore")) }
    }

    // ---- evento o promemoria (evento con avviso all'ora) ----
    func evento(titolo: String, inizio: String, fine: String, luogo: String, note: String, allarme: Bool) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        guard let d1 = f.date(from: String(inizio.prefix(16))) else { avviso?("Data non valida."); return }
        let d2 = f.date(from: String(fine.prefix(16))) ?? d1.addingTimeInterval(3600)
        let mostra = {
            let e = EKEvent(eventStore: self.archivio)
            e.title = titolo
            e.startDate = d1
            e.endDate = d2 > d1 ? d2 : d1.addingTimeInterval(900)
            if !luogo.isEmpty { e.location = luogo }
            if !note.isEmpty { e.notes = note }
            if allarme { e.addAlarm(EKAlarm(relativeOffset: 0)) }
            let v = EKEventEditViewController()
            v.eventStore = self.archivio
            v.event = e
            v.editViewDelegate = self
            self.presenta?(v)
        }
        if #available(iOS 17.0, *) {
            mostra()                                   // la scheda di modifica non chiede permessi
        } else {
            archivio.requestAccess(to: .event) { ok, _ in
                DispatchQueue.main.async {
                    if ok { mostra() } else { self.avviso?("Consenti l'accesso al Calendario in Impostazioni › Geometra AI.") }
                }
            }
        }
    }

    func eventEditViewController(_ c: EKEventEditViewController, didCompleteWith azione: EKEventEditViewAction) {
        c.dismiss(animated: true)
    }
}
