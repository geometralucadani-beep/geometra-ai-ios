import AVFoundation
import UIKit

/// Lettore del QR che il PC mostra in Impostazioni › Dispositivi: su iPhone la fotocamera di sistema
/// aprirebbe il link in Safari, qui invece arriva direttamente all'app.
final class LettoreQR: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var letto: ((String) -> Void)?
    private let sessione = AVCaptureSession()
    private var anteprima: AVCaptureVideoPreviewLayer?
    private var fatto = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let chiudi = UIButton(type: .system)
        chiudi.setTitle("Annulla", for: .normal)
        chiudi.setTitleColor(.white, for: .normal)
        chiudi.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        chiudi.addTarget(self, action: #selector(annulla), for: .touchUpInside)
        chiudi.translatesAutoresizingMaskIntoConstraints = false
        let nota = UILabel()
        nota.text = "Inquadra il QR mostrato dal PC dello studio"
        nota.textColor = .white
        nota.textAlignment = .center
        nota.numberOfLines = 0
        nota.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(chiudi)
        view.addSubview(nota)
        NSLayoutConstraint.activate([
            chiudi.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            chiudi.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            nota.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            nota.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            nota.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -28),
        ])
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                if ok { self.prepara() } else { nota.text = "Fotocamera non consentita: abilitala in Impostazioni › Geometra AI." }
            }
        }
    }

    private func prepara() {
        guard let disp = AVCaptureDevice.default(for: .video),
              let ingresso = try? AVCaptureDeviceInput(device: disp),
              sessione.canAddInput(ingresso) else { return }
        sessione.addInput(ingresso)
        let uscita = AVCaptureMetadataOutput()
        guard sessione.canAddOutput(uscita) else { return }
        sessione.addOutput(uscita)
        uscita.setMetadataObjectsDelegate(self, queue: .main)
        uscita.metadataObjectTypes = [.qr]
        let a = AVCaptureVideoPreviewLayer(session: sessione)
        a.videoGravity = .resizeAspectFill
        a.frame = view.bounds
        view.layer.insertSublayer(a, at: 0)
        anteprima = a
        DispatchQueue.global(qos: .userInitiated).async { self.sessione.startRunning() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        anteprima?.frame = view.bounds
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput oggetti: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !fatto, let qr = oggetti.first as? AVMetadataMachineReadableCodeObject,
              let testo = qr.stringValue else { return }
        fatto = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        sessione.stopRunning()
        dismiss(animated: true) { self.letto?(testo) }
    }

    @objc private func annulla() {
        sessione.stopRunning()
        dismiss(animated: true)
    }
}
