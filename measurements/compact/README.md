# Kompakte Q16-Schleifen mit zwei Zeitschritten Abstand

Auf dem A6000 mit Core 12900 bei 99 MHz gewinnt die ausgelieferte Referenz 5358ec4 alle 16 Vergleichspaare. Beide Kandidaten berechnen wie im [ersten Versuch](../gap2/README.md) acht Blöcke für zwei Fenster und verwenden zwei feste Zwischenspeicher von je 64 Byte. Die Referenz benötigt dafür keinen zusätzlichen Speicher und umfasst 3.616 Byte Filterbankcode.

| Variante | Assemblercode vorher → jetzt | Änderung MP2-Zyklen | Änderung MP3-Zyklen |
|---|---|---|---|
| [Versatz](filterbank-expanded.s) | 5.936 → 4.800 Byte | +1,62 bis +1,69 % | +1,37 bis +1,51 % |
| [Zwei Zeiger](../small/filterbank-expanded.s) | 5.816 → 3.960 Byte | +1,71 bis +1,77 % | +1,94 bis +2,05 % |

Die Größen vergleichen die jeweilige Variante mit ihrem Vorgänger. Die Zyklusangaben vergleichen jede neue Fassung mit der Referenz im selben Aufruf. Einzelne Prozentwerte sind gerundet.

## Wo der Code kleiner wird

Die Variante mit Versatz nutzt denselben Block für die Taps 10/11 und 2/3. Die verbleibenden Schritte 16 und 17 durchlaufen dreimal dieselbe Vierergruppe. Beim Übergang von Tap 15 zu 0 läuft der Ringzeiger mit der üblichen 2.048-Byte-Maske weiter.

Die Variante mit zwei Zeigern führt zusätzlich die Taps 13 und 1 durch denselben Block. Auch die einfachen Additionen und Subtraktionen teilen sich Code. D4 unterscheidet die drei Fälle Vorberechnen, gespeicherte Teilsumme verwenden und Restschritte. D7 bleibt der äußere Zeitzähler. Beide verlinkten Assemblerdateien enthalten alle Makros ausgeschrieben.

## Nachweis

Beide Varianten bestanden die C-Gegenprobe mit jeweils 512 Fällen und 819.200 Wörtern. Die [Auswertung](summary.txt) prüft 16 Ringpositionen und alle 16 möglichen Paare im 18er-Block auf gültige Wiederverwendung. Die Musiktests liefen aus RAM mit 1.149 Frames pro Clip, 44,1 kHz Stereo. Jeder Aufruf begann mit einem vollständigen bitgleichen PCM-Vergleich als Warmup. audrelease öffnet A zuerst, audreverse B zuerst. Pro Aufruf folgen AB und BA mit je drei Durchgängen pro Buchstabe. Verglichen werden deren CCC-Mediane.

Die Protokolle enthalten CCC, IEP1/2/3, BPC, BPW, DCH und DCM. Beim ersten AB-Paar für MP2 sinkt der IPC mit Versatz von 1,041 auf 1,014, obwohl weniger Befehle ausgeführt werden. Mit zwei Zeigern steigt der Anteil von Bruno auf rund 14,3 %, der IPC liegt bei rund 1,03. Cesar und die Cache- und Sprungzähler zeigten null. Die Daten erlauben keine eindeutige Trennung von Sprung-, Pipeline- und Cachekosten.

## Wiederholen

1. Im Decoderverzeichnis `bash tests/build-compact.sh` ausführen. Die Bibliotheken und C-Tests aus den ausgeschriebenen Quellen waren bytegleich mit den getesteten Builds.
2. Unter build/compact-test die Bibliothek aus prev als RAM:audbase.library, die aus compact bzw. small als RAM:mpega.library laden. Den zugehörigen build/audbank ausführen.
3. Je Variante `RAM:audrelease RAM:audsong.mp2 1149 0 2` für beide Musikformate und mit audreverse wiederholen. Die Aufnahmen liegen lokal. Zwischen Varianten die Testbibliotheken entladen.
4. `python tests/gap2.py --compact` prüft die gespeicherten Protokolle. Ohne Option wird der frühere Versuch ausgewertet.
