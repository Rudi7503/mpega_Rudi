# A6000 Core 12900 – Synthesefenster mit 16er-Schritten

## Audioqualität auf dem A6000

Verglichen wurden die RAM-Bibliotheken A (9d6d252, interner Name audbase.library) und B mit dem neuen Fenster. Die Testdateien stammen aus tests/vectors.py. Die dekodierten Werte wurden ohne Zeitversatz oder Pegelkorrektur gegen dasselbe FFmpeg-PCM geprüft.

| MP3, Impulse | A | B |
|---|---:|---:|
| Schrittweite im planaren 16-Bit-PCM | 64 | 16 |
| RMS-Fehler | 62,96 | 31,74 |
| Maximalbetrag | 456 | 305 |
| Korrelation | 0,986955 | 0,996599 |

45.844 der 179.712 Ausgabewerte der Impulsfolge nutzen die feinere Abstufung. Der neue Spitzenfehler liegt links bei Sample 21.871 (ab null). Einzelne Werte können sich verschlechtern, etwa links bei 1.071 von +5 auf +37. Bei allen acht [Testsignalen mit Ton](ffmpeg.txt) sinken RMS und Spitzenbetrag. Beide Stille-Dateien bleiben exakt null. MP2-Impulse erreichen 14,87 statt 28,57 RMS.

## Festkommarechnung und Überlaufschutz

Die [kommentierte Filterbank ohne Makros](https://github.com/Rudi7503/mpega_Rudi/blob/ed86bf8/docs/mp3_filterbank_18_ammx.s) erzeugt unter vasm mit -Fbin -m68080 -opt-speed denselben Code wie die [Makrofassung](https://github.com/Rudi7503/mpega_Rudi/blob/ed86bf8/src/mp3_dct32_ammx.s). Die DCT bleibt unverändert. Im Fenster kommen zuerst die Taps 6, 7, 8 und 9 in Q14. Die übrigen zwölf passen in Q16. Der erste Tap startet die Summe direkt. Die vier inneren Produkte werden mit umgekehrtem Vorzeichen kombiniert und anschließend mit −4 multipliziert. Dadurch kann der Zeiger ab Tap 6 ohne Sonderfälle umlaufen.

Für jeden der 32 Ausgabewerte prüft [tests/window.py](../../tests/window.py) die Summe der oberen Betragsgrenzen für alle möglichen 16-Bit-Ringwerte. Bei ganzzahligem Koeffizienten k kann PMULH höchstens ceil(|k|/2) beitragen.

- Die innere Teilsumme erreicht höchstens 19.574. Sie wird vor der Multiplikation auf ±4.096 begrenzt.
- Die äußeren Taps erreichen zusammen höchstens 12.386. Deshalb reicht die Summe höchstens bis ±28.770.
- Wenn die erste Begrenzung greift, bleiben selbst nach maximaler Gegenwirkung mindestens 3.998. Damit greift immer auch die abschließende PCM-Begrenzung. Die Zwischenbegrenzung ändert kein Ergebnis gegenüber einer breiten Summierung.
- Planar reicht die Ausgabe von −32.768 bis +32.752. Bei Ausgabe mit Abstand bleibt die bisherige Sättigung auf +32.767 erhalten.

Die [C-Referenz](../../tests/filterbank.c) verwendet eine breite Summe ohne Zwischenbegrenzung in logischer Tap-Reihenfolge. [128 Fälle](reference.txt) prüfen alle 16 Ringpositionen, Extremwerte, beide Ausgabearten und Wächter. 204.800 Werte stimmen exakt überein. Hinzu kommen 22 getrennte Decodervergleiche mit gleicher Fensterrechnung. Der Qualitätsvergleich mit dem Vorgänger erlaubt bewusst unterschiedliche PCM-Werte.

## Musikmessung

Volle Dekodierung als Warmup, dann fünf Paare mit wechselnder Reihenfolge und je drei Durchläufen. Beide Clips umfassen 1.149 Frames, 44,1 kHz Stereo. Ticks sind Minimum/Median/Maximum. Die Pipelinewerte stammen aus dem Durchlauf mit mittlerem CCC.

| Musik | Ticks A → B | CCC A → B | IPC A → B | Anton/Bruno % A → B |
|---|---|---|---|---|
| [MP3](timing-mp3.txt) | 99/100/100 → 97/97/98 | 197952776 → 193418673 | 1,018 → 1,053 | 83,16/16,84 → 83,27/16,73 |
| [MP2](timing-mp2.txt) | 65/66/66 → 66/66/67 | 130274644 → 132004453 | 1,036 → 1,036 | 85,21/14,79 → 85,38/14,62 |

B erreicht 15,47× für MP3 und 22,74× für MP2. MP3 benötigt in dieser Reihe 2,29 % weniger Zyklen, MP2 1,33 % mehr. Cesar, BPC, BPW, DCH und DCM zeigten null. Die absolute Laufzeit schwankt zwischen den Reihen. Die Ergebnisse erlauben keine allgemeine Beschleunigungszusage.

Die erste Reihenfolge (8, 9, 6, 7, dann 10 bis 5) erreichte [MP3](original-mp3.txt) 97 → 97 und [MP2](original-mp2.txt) 64 → 65 Ticks. Eine zusätzliche Zeigertabelle erreichte [MP3](view-mp3.txt) 98 → 100 und [MP2](view-mp2.txt) 65 → 66 Ticks und wurde verworfen. Die zehn synthetischen Testdateien lieferten in allen drei Varianten jeweils dieselbe PCM-Ausgabe.

## Reproduktion

- Mit `python3 tests/window.py` die Tabelle prüfen. Nach Änderungen an D_table erzeugt `python3 tests/window.py --write` die Tabelle neu.
- Mit `bash tests/build-window.sh` A und B bauen. Wie [beim Rundungstest](../rounding/README.md) mit audround messen, die Paardateien in build/window ablegen und `python tests/rounding.py window` ausführen.
- Für Bitgleichheit mit gleicher Fensterrechnung `bash tests/build.sh` verwenden. Die 22 Protokolle mit `python tests/paired.py measurements/window16` prüfen.

Beide ausgelieferten Bibliotheken entsprechen Variante B mit SHA-256 `3ab5e24b04fea142265e0d7601551ac2032020a0714940ffb2706302821e8122`.
