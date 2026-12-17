#!/usr/bin/env python3
"""Aggiunge il supporto iOS a updates.js (il pannello aggiornamenti del gioco).

Su iOS non si puo' installare un IPA da dentro il gioco: il pannello deve
quindi rimandare al NexiGames Launcher (che scarica l'IPA e lo installa).

Uso:  python3 patch-updates.py percorso/updates.js
Esce con codice 1 se i marcatori non vengono trovati (build fallito, cosi'
ci si accorge subito che il gioco e' cambiato).
"""
import io
import sys

IOS_KIND = """  if (typeof window !== 'undefined' && window.bangbooApp && window.bangbooApp.platform === 'ios') return 'ios';
  if (typeof window !== 'undefined' && window.nexiApp && window.nexiApp.platform === 'ios') return 'ios';
"""

IOS_PLAN = """  if (kind === 'ios') {
    // Su iOS l'IPA si installa dal NexiGames Launcher, mai dal browser.
    const ipa = usable.find(a => /iOS\\.ipa$/i.test(a.name) && !/launcher/i.test(a.name));
    if (ipa) return { type: 'launcher', parts: [ipa], message: 'Aggiorna con il NexiGames Launcher: scarica l\\'IPA e installalo.' };
    return { type: 'none' };
  }
"""

REPLACEMENTS = [
    # Il pulsante del pannello cita il launcher giusto.
    ("'🚀 Apri il Nexiquar Launcher'", "'🚀 Apri il NexiGames Launcher'"),
    ("'🚀 Apri il Nexiquar Launcher'", "'🚀 Apri il NexiGames Launcher'"),
]


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    with io.open(path, "r", encoding="utf-8") as fh:
        src = fh.read()

    if "return 'ios';" in src:
        print("updates.js: gia' patchato, niente da fare.")
        return 0

    # 1) platformKind() riconosce iOS
    marker = "export function platformKind() {"
    if src.count(marker) != 1:
        print(f"updates.js: marcatore platformKind() trovato {src.count(marker)} volte.")
        return 1
    src = src.replace(marker, marker + "\n" + IOS_KIND.rstrip("\n"), 1)

    # 2) planUpdate() ha un ramo per iOS
    marker2 = "  if (kind === 'android' || kind === 'android-web') {"
    if src.count(marker2) != 1:
        print(f"updates.js: marcatore planUpdate() trovato {src.count(marker2)} volte.")
        return 1
    src = src.replace(marker2, IOS_PLAN + marker2, 1)

    # 3) testo del pulsante
    for old, new in REPLACEMENTS:
        src = src.replace(old, new)

    with io.open(path, "w", encoding="utf-8") as fh:
        fh.write(src)
    print(f"updates.js: supporto iOS aggiunto ({path}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
