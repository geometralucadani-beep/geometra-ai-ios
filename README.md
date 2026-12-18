# Geometra AI per iPhone e iPad

App dello Studio Tecnico Geom. Luca Dani: apre l'interfaccia di GEOMETRA AI servita dal PC dell'ufficio
(attraverso Tailscale) e le dà le funzioni del telefono:

- dettatura con il riconoscimento vocale dell'iPhone (sul dispositivo quando l'italiano è disponibile) e voce
  per leggere le risposte;
- fotocamera e libreria per foto di cantiere, sopralluoghi e verbali;
- lettore del QR che il PC mostra per collegare il telefono;
- documenti salvati in «File › Sull'iPhone › Geometra AI» e condivisibili (mail, WhatsApp, AirDrop);
- Assistente: «Parla con Geometra» da Siri o dal tasto Azione apre l'Assistente col microfono acceso;
  le mail si aprono nella scheda di composizione di iOS e gli appuntamenti nella scheda del Calendario,
  sempre da confermare a mano;
- data di scadenza della firma comunicata al PC, che avvisa su Telegram o ntfy tre giorni prima.

Il modello e i dati restano sul PC: l'app non contiene chiavi né dati dello studio.

## Compilazione

Nessun Mac necessario: a ogni modifica su `main` GitHub Actions (`.github/workflows/ios.yml`) genera il
progetto con XcodeGen (`project.yml`), compila senza firma e pubblica `GeometraAI-<versione>.ipa` nella pagina
Releases. La firma la fa SideStore sull'iPhone con l'Apple ID gratuito (7 giorni, rinnovo automatico).

## File

- `GeometraAI/WebController.swift` – vista web, ponte `GeometraAndroid` (stessa interfaccia dell'app Android),
  salvataggio dei documenti, permessi, finestre di conferma.
- `GeometraAI/Voce.swift` – dettatura (Speech) e sintesi vocale (AVSpeechSynthesizer).
- `GeometraAI/LettoreQR.swift` – lettura del QR di collegamento.
- `GeometraAI/Azioni.swift` – mail (MessageUI) ed eventi/promemoria (EventKitUI) preparati dall'assistente.
- `GeometraAI/Intenti.swift` – App Intent «Parla con Geometra» per Siri, tasto Azione e Comandi Rapidi.
- `GeometraAI/Firma.swift` – scadenza della firma da `embedded.mobileprovision`.
- `GeometraAI/inizio.html` – pagina iniziale per collegare il PC.
