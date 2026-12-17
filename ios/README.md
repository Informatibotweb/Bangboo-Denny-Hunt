# NexiGames per iOS

Due app native, entrambe compilate da questo repository:

| App | Cartella | Cosa fa |
| --- | --- | --- |
| **NexiGames Launcher** | `ios/launcher/` | Controlla le release su GitHub, scarica l'IPA del gioco e lo installa |
| **Nexibot: Caccia alle Orbite** (gioco) | `ios/game/` | Il gioco web (HTML/WebGL) dentro un guscio nativo, con server locale |

## Come funziona l'aggiornamento

1. Un collega pubblica una **nuova release** su GitHub (come fa sempre).
2. Il workflow **Build iOS** (`.github/workflows/build-ios.yml`) parte da solo,
   scarica i contenuti del gioco da quella release, compila l'IPA e lo allega
   alla release come `<NomeGioco>-iOS.ipa`.
3. Il **NexiGames Launcher** sull'iPhone vede la nuova release, mostra le note,
   scarica l'IPA e lo passa ad AltStore/Sideloadly (o sul Mac via AirDrop).

Il launcher rileva anche `NexiGames-Launcher-iOS.ipa`: quando esce una versione
nuova del launcher, la release lo contiene.

## Compilare a mano (serve Xcode)

```bash
# una tantum: installa Xcode dall'App Store (gratuito) e apri una volta per
# accettare la licenza, poi:
./ios/build.sh          # ultima release
./ios/build.sh v9.1.0   # una release specifica
```

Output in `dist/`:

- `Nexibot-Caccia-alle-Orbite-iOS.ipa` (il gioco, il nome segue l'APK della release)
- `NexiGames-Launcher-iOS.ipa`

`xcodegen` viene scaricato automaticamente se non c'è. I progetti `.xcodeproj`
si rigenerano da `project.yml` (`xcodegen generate`).

## Installare sul Mac

Gli IPA escono **senza firma** (non serve un account sviluppatore Apple):

- **AltStore / Sideloadly** (gratuiti): apri l'IPA dal Mac, firmato con il tuo
  Apple ID. Il certificato dura 7 giorni e si rinnova riaprendo l'app.
- **Xcode**: `xcrun devicectl device install app --device <id> Payload/Nexibot.app`
  con firma automatica (serve un Apple ID configurato in Xcode).
- **TrollStore** (iPhone compatibili): installazione permanente, senza rinnovi.

## Struttura

```
ios/
├── build.sh                  # build completo: scarica, patcha, compila, impacchetta
├── make-icons.sh             # genera le icone iOS da un PNG
├── launcher/
│   ├── project.yml           # progetto XcodeGen del launcher
│   └── NexiGamesLauncher/    # SwiftUI: controllo release, download, condivisione IPA
└── game/
    ├── project.yml           # progetto XcodeGen del gioco
    ├── patch-updates.py      # aggiunge il ramo iOS a updates.js
    ├── BangbooIOS/           # server locale + WKWebView
    └── web/                  # contenuti del gioco (presi dalla release, non nel repo)
```

### Dettagli tecnici

- **Il guscio del gioco** avvia un micro-server HTTP su `127.0.0.1` (Network.framework,
  zero dipendenze) e carica `index.html` da lì: così funzionano `localStorage`,
  i moduli ES, il fetch e WebAudio, che con i file `file://` non girano.
- **`window.bangbooApp.platform = 'ios'`** e la patch di `updates.js` fanno sì che
  il pannello aggiornamenti in-game mostri “Apri il NexiGames Launcher” invece di
  scaricare un APK. Il launcher è raggiungibile con lo scheme `nexigames://`.
- **Firma**: `CODE_SIGNING_ALLOWED=NO` durante la build; a firmare pensa il
  dispositivo/AltStore all'installazione.
