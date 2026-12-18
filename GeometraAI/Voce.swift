import AVFoundation
import Foundation
import Speech

/// Dettatura con il riconoscimento vocale dell'iPhone (sul telefono quando l'italiano è disponibile
/// offline) e lettura delle risposte con la sintesi vocale di iOS.
final class Voce: NSObject, AVSpeechSynthesizerDelegate {
    /// testo parziale mentre si parla
    var parziale: ((String) -> Void)?
    /// fine dell'ascolto: testo riconosciuto oppure errore ("silenzio", "microfono non consentito", …)
    var finito: ((String?, String?) -> Void)?
    /// fine della lettura ad alta voce
    var parlato: (() -> Void)?

    private let riconoscitore = SFSpeechRecognizer(locale: Locale(identifier: "it-IT"))
    private let motore = AVAudioEngine()
    private var richiesta: SFSpeechAudioBufferRecognitionRequest?
    private var compito: SFSpeechRecognitionTask?
    private var ultimo = ""
    private var timerSilenzio: Timer?
    private var timerMassimo: Timer?
    private var chiuso = true
    private let sintesi = AVSpeechSynthesizer()

    override init() {
        super.init()
        sintesi.delegate = self
    }

    // ---- ascolto ----
    func ascolta() {
        if !chiuso { ferma(); return }
        SFSpeechRecognizer.requestAuthorization { stato in
            DispatchQueue.main.async {
                guard stato == .authorized else { self.finito?(nil, "riconoscimento vocale non consentito"); return }
                AVAudioSession.sharedInstance().requestRecordPermission { ok in
                    DispatchQueue.main.async {
                        if ok { self.avvia() } else { self.finito?(nil, "microfono non consentito") }
                    }
                }
            }
        }
    }

    private func avvia() {
        guard let r = riconoscitore, r.isAvailable else { finito?(nil, "riconoscimento vocale non disponibile"); return }
        zitto()
        let sessione = AVAudioSession.sharedInstance()
        do {
            try sessione.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetooth])
            try sessione.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            finito?(nil, "microfono non disponibile"); return
        }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if r.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        req.taskHint = .dictation
        richiesta = req
        ultimo = ""
        chiuso = false
        let ingresso = motore.inputNode
        let formato = ingresso.outputFormat(forBus: 0)
        ingresso.removeTap(onBus: 0)
        ingresso.installTap(onBus: 0, bufferSize: 1024, format: formato) { [weak self] buffer, _ in
            self?.richiesta?.append(buffer)
        }
        motore.prepare()
        do { try motore.start() } catch { chiudi(errore: "microfono non disponibile"); return }
        compito = r.recognitionTask(with: req) { [weak self] esito, errore in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let esito = esito {
                    self.ultimo = esito.bestTranscription.formattedString
                    self.parziale?(self.ultimo)
                    self.armaSilenzio()
                    if esito.isFinal { self.chiudi(errore: nil) }
                } else if errore != nil {
                    self.chiudi(errore: self.ultimo.isEmpty ? "silenzio" : nil)
                }
            }
        }
        // senza parole entro 8 secondi si chiude; in ogni caso al massimo 90 secondi
        timerSilenzio = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in self?.ferma() }
        timerMassimo = Timer.scheduledTimer(withTimeInterval: 90, repeats: false) { [weak self] _ in self?.ferma() }
    }

    private func armaSilenzio() {
        timerSilenzio?.invalidate()
        timerSilenzio = Timer.scheduledTimer(withTimeInterval: 1.8, repeats: false) { [weak self] _ in self?.ferma() }
    }

    func ferma() {
        guard !chiuso else { return }
        richiesta?.endAudio()
        // il risultato finale arriva dal compito; se tarda si chiude con quello che c'è
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.chiudi(errore: (self?.ultimo.isEmpty ?? true) ? "silenzio" : nil)
        }
    }

    private func chiudi(errore: String?) {
        guard !chiuso else { return }
        chiuso = true
        timerSilenzio?.invalidate()
        timerMassimo?.invalidate()
        if motore.isRunning { motore.stop() }
        motore.inputNode.removeTap(onBus: 0)
        compito?.cancel()
        compito = nil
        richiesta = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        let testo = ultimo.trimmingCharacters(in: .whitespacesAndNewlines)
        finito?(testo.isEmpty ? nil : testo, testo.isEmpty ? (errore ?? "silenzio") : nil)
    }

    // ---- lettura ad alta voce ----
    func parla(_ testo: String) {
        let pulito = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pulito.isEmpty else { parlato?(); return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let u = AVSpeechUtterance(string: pulito)
        u.voice = AVSpeechSynthesisVoice(language: "it-IT")
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        sintesi.speak(u)
    }

    func zitto() {
        if sintesi.isSpeaking { sintesi.stopSpeaking(at: .immediate) }
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { parlato?() }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { parlato?() }
}
