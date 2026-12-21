# Q16-Fenster im Abstand von zwei Zeitschritten

A6000, Core 12900, 99 MHz. Vergleich mit 5358ec4 als RAM:audbase.library. Beide Versuche verwenden den gleichen Ring und die gleiche Koeffiziententabelle wie die ausgelieferte Filterbank.

## Welche Wörter können wiederverwendet werden?

Für die aktuelle Position p in Wörtern beginnt Tap i bei `(p + 64*i + 32*(i&1)) & 1023`. Zwei Zeitschritte später steht der Ring bei p−128. Tap i+2 fällt daher auf dieselbe Adresse. Die [Adressprüfung](../../tests/gap2.py) verfolgt auch die letzte Schreiboperation jeder Zeile für alle 16 Startpositionen.

| Tap heute | Tap in zwei Schritten | Behandlung |
|---|---|---|
| 0, 1, 2, 3 | 2, 3, 4, 5 | Gleiche Daten, zweiter Q16-Koeffizientensatz |
| 10, 11, 12, 13 | 12, 13, 14, 15 | Gleiche Daten, zweiter Q16-Koeffizientensatz |
| 4, 5 | 6, 7 | Die späteren Taps verwenden Q14 |
| 14, 15 | 0, 1 | Die DCT überschreibt beide Zeilen vor der zweiten Nutzung |

Pro Paar stimmen 256 Wörter überein. Das erste Fenster lädt Tap 0 ohnehin aus Registern. Für das zweite Fenster entfallen acht Blöcke mit je acht LOAD. Die beiden PMULH bleiben getrennt. Ihre Koeffizienten liegen 128 Bytes auseinander und die Beiträge haben entgegengesetzte Vorzeichen. E16 bis E23 sammeln die negative Teilsumme für das spätere Fenster, das sie mit PSUBW abzieht.

Zwei feste 64-Byte-Bereiche im Stack halten die Teilsummen. Das erste Paar umfasst Schritt 0 und 2, das zweite Schritt 1 und 3. So entstehen acht Paare in 16 Zeitschritten. Die Schritte 16 und 17 verwenden den bisherigen Einzelpfad. Je Aufruf entfallen 512 Ring-LOAD, hinzu kommen 64 STORE und 64 PSUBW mit Speicheroperand für die Teilsummen.

## Messungen

Die [Variante mit Versatz](filterbank-expanded.s) adressiert den zweiten Koeffizientensatz mit 128(a4). Die [zweite Fassung](../gapstream/filterbank-expanded.s) benutzt dafür (a1)+. Beide kommentierten Dateien enthalten die ausgeschriebenen Makros. Ihr Neuaufbau ergab bytegleiche Bibliotheken und Referenztests.

Die folgende Tabelle enthält die Änderung der CPU-Zyklen pro Paar gegen die Referenz. Positive Werte bedeuten mehr CPU-Zyklen. Pro Ladereihenfolge und Format lief ein Aufruf mit zwei Paaren AB und BA. Jeder Buchstabe steht für den Median von drei vollständigen Durchläufen. Jeder Aufruf begann mit einem bitgleichen PCM-Vergleich als Warmup. Die Clips enthalten jeweils 1.149 Frames mit 44,1 kHz Stereo.

| Variante | Format | A zuerst AB / BA | B zuerst AB / BA |
|---|---|---|---|
| Versatz | MP2 | +0,146% / +0,088% | +1,332% / +1,311% |
| Versatz | MP3 | +0,468% / +0,562% | -0,030% / +0,174% |
| Zwei Zeiger | MP2 | +0,043% / +0,126% | +1,502% / +1,551% |
| Zwei Zeiger | MP3 | +0,823% / +0,744% | +0,419% / +0,345% |

Die Referenz gewinnt 15 von 16 Paaren. Der einzige Vorteil von 0,030 % wiederholt sich im Gegenlauf nicht. Die Ladereihenfolge wirkt sich deutlich auf die Resultate aus. Die [Kurztests](summary.txt) belegen keinen stabilen Vorteil. Beide Varianten bestanden den C-Vergleich für 819.200 Wörter. Der Vergleich gilt für diese Implementierungen und Musikclips.

Der isolierte Ausschnitt MEM-969/970/971 benötigt 51/42/43 Takte (RES). Die separaten PERF-Läufe über 100 Wiederholungen ergeben 5300/4400/4500 CCC. Die isolierten Ausschnitte erfassen keine Kosten der Zwischenspeicherung und Pfadauswahl. Im vollständigen Decoder sinkt die Befehlszahl, aber auch der IPC. Die Varianten belegen 5.936 bzw. 5.816 Bytes Assemblercode gegenüber 3.616 Bytes. Die Messdaten trennen die Einflüsse der Codegröße, der Speicherzugriffe und der zusätzlichen Verzweigungen nicht. Die Nullwerte von DCH/DCM belegen keine Cache-Ursache.

## Wiederholung

1. Im Decoderverzeichnis `bash tests/build-gap2.sh` ausführen. Die Bibliothek aus build/gap-test/prev als RAM:audbase.library, die aus gap2 bzw. gapstream als RAM:mpega.library laden. Jeweils das zugehörige build/audbank ausführen.
2. Die lokalen Musikclips in RAM bereitstellen. `RAM:audrelease RAM:audsong.mp2 1149 0 2` für beide Formate und danach mit audreverse wiederholen. Zwischen Varianten die Testbibliotheken entladen.
3. `python tests/gap2.py` prüft die Adressen und die Protokolle. Jede Zeile der Zusammenfassung enthält CCC, IEP1/2/3, BPC, BPW, DCH, DCM, IPC und die Anteile Anton/Bruno/Cesar. Die Rohdaten stehen neben der jeweiligen Assemblerdatei.
