# Meda

App per Mac che corregge data, luogo, titolo e altri dati di foto e video, uno alla volta o tutti insieme.

*A Mac app to fix the date, place, title and other metadata of photos and videos. The app is in Italian; the [website](https://meda-landing.vercel.app/) is also in English.*

![La finestra di Meda: le foto divise per giorno e, a destra, data, luogo e titolo di quelle selezionate](Risorse/presentazione/meda.webp)

## Cosa fa

- **Data e ora**: si cambiano a mano o si spostano di ore e giorni, anche su più file insieme.
- **Luogo**: si cerca per nome o si indica sulla mappa.
- **Altri dati**: titolo, descrizione, autore, diritti, parole chiave e molti campi meno comuni, con preset da riapplicare.
- **Confronto** tra i dati di due foto.
- **Icona a scelta** nelle impostazioni: sei versioni per il Dock.
- **Intro e benvenuto** alla prima apertura, con suono: si rivedono da Impostazioni > Info.
- **Copia in cartelle** per anno e giorno, come `2026/2026-05-16`. Gli originali restano dove sono.
- **Copia da Foto**: si sceglie dalle anteprime della libreria di Foto, anche per album o date, e si copia nelle stesse cartelle. La libreria viene solo letta.
- **Importa da iPhone**: con il telefono collegato via cavo si sceglie dalle anteprime cosa importare, nelle stesse cartelle. Dal telefono non si cancella niente.

Prima di scrivere, Meda mostra il valore vecchio e quello nuovo e mette da parte una copia dell'originale in `~/Library/Application Support/Meda/Originali`.

## Formati

| | Formati | Cosa si può fare |
|---|---|---|
| Foto | JPG, HEIC, PNG, TIFF, WebP | Leggere e modificare |
| Video | MOV, MP4, M4V | Leggere, modificare data, luogo e titolo |
| RAW | ARW, CR2, CR3, DNG, NEF, NRW, ORF, PEF, RAF, RW2, SRW | Solo leggere |

## Installazione

Servono macOS 26 e un Mac con chip Apple Silicon. Si scarica `Meda.dmg` dall'[ultima release](https://github.com/MEPoss/meda/releases/latest), si apre e si trascina Meda in Applicazioni.

Meda non è registrata presso Apple, quindi al primo avvio macOS la blocca: il sito spiega [come aprirla](https://meda-landing.vercel.app/#primo-avvio).

## Compilare dal codice

Serve Xcode con Swift 6.2 o successivo.

```sh
git clone https://github.com/MEPoss/meda.git
cd meda
./costruisci.sh
```

Lo script crea `Meda.app` e `Meda.dmg` nella stessa cartella. La prima volta scarica dmgbuild, che prepara la finestra di installazione. I test si lanciano con `swift test`.

## Privacy

Le foto restano sul Mac. Meda controlla se ci sono versioni nuove su GitHub (si può spegnere in Impostazioni). La rete serve per le mappe e la ricerca dei luoghi, con Mappe di Apple, e per scaricare da iCloud le foto scelte da Foto che non sono sul Mac.

## Licenza

Meda è distribuita con la [GNU General Public License, versione 3](LICENSE).

Per leggere e scrivere i dati usa [ExifTool](https://exiftool.org) di Phil Harvey, incluso in `Risorse/exiftool` e distribuito alle stesse condizioni di Perl (Artistic License o GPL).
