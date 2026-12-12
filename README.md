# Bangboo: Caccia ai Denny

Mini-gioco 3D fan-made in cui controlli un Bangboo e raccogli tutti i Denny sparsi in tre zone di New Eridu: **Sixth Street** (15 Denny), **Hollow Zero** (20 Denny) e **Lumina Square** (25 Denny).

Disponibile per **Linux** (Debian e derivate) e **Android**, con la stessa grafica avanzata: ombre morbide, bloom, edifici con insegne al neon, piante con foglie dettagliate (pigmenti e venature), fontana, cristalli viola e un Bangboo modellato in 3D con orecchie lunghe, occhio a X, sciarpa arancione e pulsante rosso luminoso.

## Download

Scarica i file dalla pagina **Releases** di questo repository:

- **Android**: `Bangboo-Denny-Hunt.apk` — Android 7 o superiore, schermo intero orizzontale. Al primo avvio Android potrebbe chiedere di consentire l'installazione da browser o file manager, perché l'APK non proviene dal Play Store.
- **Linux (Debian/Ubuntu)**: `bangboo-denny-hunt_1.0.0_amd64.deb` — `sudo apt install ./bangboo-denny-hunt_1.0.0_amd64.deb`
- **Linux (qualsiasi distribuzione)**: `Bangboo-Denny-Hunt-1.0.0.AppImage` — `chmod +x Bangboo-Denny-Hunt-1.0.0.AppImage` e avvia. Se la distribuzione si lamenta di FUSE, installa `libfuse2t64` oppure avvia con `--appimage-extract-and-run`.
- **Codice sorgente**: `Bangboo-Denny-Hunt-sorgente-v1.0.0.zip`

## Come si gioca

- **Movimento**: frecce o WASD (Linux), joystick virtuale (Android, a fine corsa scatta)
- **Scatto**: Shift — **Salto**: Space
- **Emote**: tasti 1–6 o pulsanti a schermo (versetto, saluta, balletto, salto gioioso, cuoricini, capriola)
- **Camera**: tre modalità (Segui, Panoramica, Vicina); su Android pizzica per lo zoom
- **Impostazioni**: preset grafici Bassa/Media/Alta/Ultra, volume, campo visivo, minimappa, schermo intero
- Su Android la grafica si ottimizza da sola se il telefono è lento

Completa una zona raccogliendo tutti i Denny: più sei veloce, più stelle guadagni.

## Sviluppo

Il gioco è scritto in JavaScript con Three.js: la versione Linux usa Electron, quella Android un wrapper WebView nativo minimale. L'APK si compila senza Gradle con `android-manual/build-apk.sh` (richiede JDK e Android SDK con build-tools).

## Avvertenza

Progetto fan-made senza scopo di lucro, non affiliato a HoYoverse. Bangboo e Zenless Zone Zero sono marchi dei rispettivi proprietari.
