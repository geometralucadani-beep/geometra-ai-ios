import UIKit
import WebKit

/// La pagina dello studio dentro l'app, con le stesse funzioni dell'app Android (oggetto
/// «GeometraAndroid» nella pagina): così l'interfaccia del PC resta una sola per tutti i telefoni.
final class WebController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private var web: WKWebView!
    private let voce = Voce()
    private let azioni = Azioni()
    private let prefs = UserDefaults.standard
    private var erroreInizio = false
    private let versione = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""

    private var indirizzo: String {
        get { prefs.string(forKey: "indirizzo") ?? "" }
        set { prefs.set(newValue, forKey: "indirizzo") }
    }
    private var paginaInizio: URL { Bundle.main.url(forResource: "inizio", withExtension: "html")! }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0x1d / 255.0, green: 0x3a / 255.0, blue: 0x4f / 255.0, alpha: 1)
        let conf = WKWebViewConfiguration()
        conf.allowsInlineMediaPlayback = true
        conf.mediaTypesRequiringUserActionForPlayback = []
        conf.websiteDataStore = .default()
        conf.userContentController.add(self, name: "geometra")
        conf.applicationNameForUserAgent = "GeometraAI-iOS/" + versione
        web = WKWebView(frame: view.bounds, configuration: conf)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 0xf3 / 255.0, green: 0xf1 / 255.0, blue: 0xec / 255.0, alpha: 1)
        if #available(iOS 16.4, *) { web.isInspectable = true }
        view.addSubview(web)

        voce.parziale = { [weak self] t in
            self?.js("(function(t){if(window.__voceParziale){window.__voceParziale(t);return;}var a=document.getElementById('testo');if(a)a.value=t;})(\(Self.q(t)))")
        }
        azioni.presenta = { [weak self] vc in _ = self?.presentaSopra(vc) }
        azioni.avviso = { [weak self] t in self?.avviso(t) }
        NotificationCenter.default.addObserver(forName: .geometraParla, object: nil, queue: .main) { [weak self] _ in
            self?.apriAssistente()
        }
        voce.finito = { [weak self] t, e in
            self?.js("window.__voce && window.__voce(\(t.map(Self.q) ?? "null"),\(e.map(Self.q) ?? "null"))")
        }
        voce.parlato = { [weak self] in self?.js("window.__parlato && window.__parlato()") }
        apri()
    }

    // ---- ponte con la pagina ----
    private func preparaPonte() {
        let uc = web.configuration.userContentController
        uc.removeAllUserScripts()
        let scad = Firma.scadenzaISO().map(Self.q) ?? "null"
        let codice = """
        (function(){
          if (window.GeometraAndroid) return;
          var h = window.webkit.messageHandlers.geometra;
          function m(c, a) { h.postMessage({ c: c, a: a || [] }); }
          window.GeometraAndroid = {
            indirizzo: function () { return \(Self.q(indirizzo)); },
            impostaIndirizzo: function (u) { m("impostaIndirizzo", [String(u || "")]); },
            collega: function (l) { m("collega", [String(l || "")]); },
            cambiaIndirizzo: function () { m("cambiaIndirizzo"); },
            ascolta: function () { m("ascolta"); },
            fermaAscolto: function () { m("fermaAscolto"); },
            parla: function (t) { m("parla", [String(t || "")]); },
            zitto: function () { m("zitto"); },
            salva: function (n, b, t) { m("salva", [String(n || ""), String(b || ""), String(t || "")]); },
            scansionaQR: function () { m("scansionaQR"); },
            mail: function (a, o, t) { m("mail", [JSON.stringify(a || []), String(o || ""), String(t || "")]); },
            evento: function (e) { m("evento", [JSON.stringify(e || {})]); }
          };
          window.GeometraIOS = { versione: \(Self.q(versione)), scadenzaFirma: \(scad), dispositivo: \(Self.q(UIDevice.current.name)) };
        })();
        """
        uc.addUserScript(WKUserScript(source: codice, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    private func apri(_ url: URL? = nil) {
        preparaPonte()
        if let url = url {
            web.load(URLRequest(url: url))
        } else if indirizzo.isEmpty {
            apriInizio(errore: false)
        } else if let u = URL(string: indirizzo + "/app/") {
            web.load(URLRequest(url: u))
        }
    }

    private func apriInizio(errore: Bool) {
        erroreInizio = errore
        preparaPonte()
        web.loadFileURL(paginaInizio, allowingReadAccessTo: paginaInizio.deletingLastPathComponent())
    }

    private var suInizio: Bool { web.url?.isFileURL ?? false }

    func userContentController(_ uc: WKUserContentController, didReceive messaggio: WKScriptMessage) {
        guard let corpo = messaggio.body as? [String: Any], let c = corpo["c"] as? String else { return }
        let a = (corpo["a"] as? [Any])?.map { "\($0)" } ?? []
        // la pagina deve essere quella iniziale dell'app o quella del PC collegato
        let origine = messaggio.frameInfo.request.url
        let daInizio = origine?.isFileURL ?? false
        let daPC = !indirizzo.isEmpty && (origine?.absoluteString.lowercased().hasPrefix(indirizzo.lowercased() + "/") ?? false)
        guard daInizio || daPC else { return }
        switch c {
        case "impostaIndirizzo":
            guard daInizio, let u = a.first else { return }
            let pulito = u.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
            guard pulito.range(of: "^https?://[^\\s/]+(:\\d+)?$", options: [.regularExpression, .caseInsensitive]) != nil else { return }
            indirizzo = pulito
            apri()
        case "collega":
            guard daInizio, let l = a.first else { return }
            collega(l)
        case "scansionaQR":
            guard daInizio else { return }
            let lettore = LettoreQR()
            lettore.modalPresentationStyle = .fullScreen
            lettore.letto = { [weak self] testo in self?.collega(testo) }
            present(lettore, animated: true)
        case "cambiaIndirizzo":
            apriInizio(errore: false)
        case "ascolta":
            voce.ascolta()
        case "fermaAscolto":
            voce.ferma()
        case "parla":
            voce.parla(a.first ?? "")
        case "zitto":
            voce.zitto()
        case "salva":
            if a.count >= 2 { salva(nome: a[0], base64: a[1]) }
        case "mail":
            guard daPC, a.count >= 3, let d = a[0].data(using: .utf8),
                  let dest = (try? JSONSerialization.jsonObject(with: d)) as? [String] else { return }
            azioni.mail(a: dest, oggetto: a[1], testo: a[2])
        case "evento":
            guard daPC, let d = a.first?.data(using: .utf8),
                  let e = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return }
            let s = { (k: String) in (e[k] as? String) ?? "" }
            azioni.evento(titolo: s("titolo"), inizio: s("inizio"), fine: s("fine"), luogo: s("luogo"),
                          note: s("note"), allarme: (e["allarme"] as? Bool) ?? false)
        default:
            break
        }
    }

    /// Link del QR: https://<pc>.ts.net/app/#collega=123456
    private func collega(_ link: String) {
        guard let u = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines)),
              let schema = u.scheme?.lowercased(), schema == "https" || schema == "http",
              let host = u.host, u.path.hasPrefix("/app") else {
            avviso("Questo QR non è quello di GEOMETRA AI: usa quello in Impostazioni › Dispositivi sul PC.")
            return
        }
        let base = schema + "://" + host + (u.port.map { ":\($0)" } ?? "")
        if !indirizzo.isEmpty && indirizzo.lowercased() != base.lowercased() && !suInizio {
            avviso("Il QR è di un altro PC: per cambiarlo vai in Impostazioni › Questo dispositivo.")
            return
        }
        indirizzo = base
        apri(u)
    }

    /// Assistente con il microfono acceso (Siri, tasto Azione, geometraai://assistente)
    func apriAssistente() {
        loadViewIfNeeded()
        UserDefaults.standard.set(true, forKey: "parla_subito")
        guard !indirizzo.isEmpty, let u = URL(string: indirizzo + "/app/#assistente") else { apri(); return }
        if let ora = web.url, !suInizio, ora.path.hasPrefix("/app") {
            js("location.hash='assistente';window.AssistenteUI&&window.AssistenteUI.vai&&window.AssistenteUI.vai(true)")
            UserDefaults.standard.set(false, forKey: "parla_subito")
        } else {
            apri(u)
        }
    }

    /// geometraai://collega?link=…  oppure  geometraai://apri  oppure  geometraai://assistente
    func apriCollegamentoEsterno(_ url: URL) {
        loadViewIfNeeded()
        guard url.scheme?.lowercased() == "geometraai" else { return }
        if url.host == "assistente" { apriAssistente(); return }
        if url.host == "collega",
           let link = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "link" })?.value {
            collega(link)
        } else {
            apri()
        }
    }

    // ---- documenti: in «File › Sull'iPhone › Geometra AI», poi il foglio di condivisione ----
    private func salva(nome: String, base64: String) {
        guard let dati = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) else { avviso("Impossibile salvare il file."); return }
        let pulito = (nome.isEmpty ? "documento" : nome).replacingOccurrences(of: "[\\\\/:*?\"<>|]", with: "_", options: .regularExpression)
        do {
            let cartella = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            var dest = cartella.appendingPathComponent(pulito)
            var k = 2
            let radice = (pulito as NSString).deletingPathExtension, est = (pulito as NSString).pathExtension
            while FileManager.default.fileExists(atPath: dest.path) {
                dest = cartella.appendingPathComponent(est.isEmpty ? "\(radice) (\(k))" : "\(radice) (\(k)).\(est)")
                k += 1
            }
            try dati.write(to: dest, options: .atomic)
            let foglio = UIActivityViewController(activityItems: [dest], applicationActivities: nil)
            if let pop = foglio.popoverPresentationController {
                pop.sourceView = view
                pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
                pop.permittedArrowDirections = []
            }
            presentaSopra(foglio)
        } catch {
            avviso("Impossibile salvare il file.")
        }
    }

    // ---- navigazione ----
    func webView(_ w: WKWebView, decidePolicyFor azione: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let u = azione.request.url else { decisionHandler(.cancel); return }
        let s = u.absoluteString.lowercased()
        if u.isFileURL || s.hasPrefix("about:") || s.hasPrefix("blob:") || s.hasPrefix("data:")
            || (!indirizzo.isEmpty && s.hasPrefix(indirizzo.lowercased())) {
            decisionHandler(.allow)
            return
        }
        if azione.navigationType == .other && azione.targetFrame?.isMainFrame == false {
            decisionHandler(.allow)        // contenuti incorporati
            return
        }
        // altri siti (Normattiva, Google, mappe…): fuori dall'app
        UIApplication.shared.open(u)
        decisionHandler(.cancel)
    }

    func webView(_ w: WKWebView, didFinish nav: WKNavigation!) {
        if suInizio && erroreInizio {
            js("window.__errore && window.__errore()")
            erroreInizio = false
        }
        if !suInizio && prefs.bool(forKey: "parla_subito") {
            prefs.set(false, forKey: "parla_subito")
            js("window.__parlaSubito=true;window.AssistenteUI&&window.AssistenteUI.vai&&window.AssistenteUI.vai(true)")
        }
        if let giorni = Firma.giorniRimasti(), giorni <= 1, !suInizio {
            let chiave = "avviso_firma_" + (Firma.scadenzaISO() ?? "")
            if !prefs.bool(forKey: chiave) {
                prefs.set(true, forKey: chiave)
                avviso(giorni <= 0 ? "La firma dell'app scade oggi: apri SideStore e premi «Refresh All»."
                                   : "La firma dell'app scade domani: apri SideStore e premi «Refresh All».")
            }
        }
    }

    func webView(_ w: WKWebView, didFail nav: WKNavigation!, withError e: Error) { erroreRete(e) }
    func webView(_ w: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError e: Error) { erroreRete(e) }

    private func erroreRete(_ e: Error) {
        let ns = e as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if ns.domain == "WebKitErrorDomain" && ns.code == 102 { return }      // navigazione interrotta dall'app
        if !suInizio { apriInizio(errore: true) }
    }

    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

    // target="_blank" e window.open: nella stessa vista se è il PC, altrimenti fuori
    func webView(_ w: WKWebView, createWebViewWith conf: WKWebViewConfiguration, for azione: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = azione.request.url {
            if !indirizzo.isEmpty && u.absoluteString.lowercased().hasPrefix(indirizzo.lowercased()) { w.load(azione.request) }
            else { UIApplication.shared.open(u) }
        }
        return nil
    }

    // microfono e fotocamera per la pagina del PC (registrazione delle riunioni, voce sul PC)
    @available(iOS 15.0, *)
    func webView(_ w: WKWebView, requestMediaCapturePermissionFor origine: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let base = origine.protocol + "://" + origine.host + (origine.port > 0 ? ":\(origine.port)" : "")
        decisionHandler(!indirizzo.isEmpty && base.lowercased() == indirizzo.lowercased() ? .grant : .prompt)
    }

    // alert, confirm e prompt della pagina
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let a = UIAlertController(title: nil, message: m, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        if !presentaSopra(a) { completionHandler() }
    }

    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: m, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Annulla", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        if !presentaSopra(a) { completionHandler(false) }
    }

    func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt p: String, defaultText: String?,
                 initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let a = UIAlertController(title: nil, message: p, preferredStyle: .alert)
        a.addTextField { $0.text = defaultText }
        a.addAction(UIAlertAction(title: "Annulla", style: .cancel) { _ in completionHandler(nil) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(a.textFields?.first?.text) })
        if !presentaSopra(a) { completionHandler(nil) }
    }

    // ---- utilità ----
    @discardableResult
    private func presentaSopra(_ vc: UIViewController) -> Bool {
        var top: UIViewController = self
        while let p = top.presentedViewController { top = p }
        if top.isBeingDismissed || top is UIAlertController { return false }
        top.present(vc, animated: true)
        return true
    }

    private func avviso(_ testo: String) {
        let a = UIAlertController(title: "Geometra AI", message: testo, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        presentaSopra(a)
    }

    private func js(_ codice: String) {
        DispatchQueue.main.async { self.web.evaluateJavaScript(codice, completionHandler: nil) }
    }

    /// stringa JavaScript sicura
    static func q(_ s: String) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: [s], options: []),
              let t = String(data: d, encoding: .utf8) else { return "\"\"" }
        return String(t.dropFirst().dropLast())
    }
}
