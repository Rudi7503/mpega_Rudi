# Gemeinsame MP2/MP3-Filterbank auf dem A6000

Core 12900, 99 MHz. Variante A ist 76a53ba mit dem internen Namen audbase.library. B ändert nur die [Filterbank](../../src/mp3_dct32_ammx.s). Die [kommentierte Lesefassung](filterbank-expanded.s) enthält alle DCT- und Fenstermakros ausgeschrieben. Der [Build](../../tests/build-ring.sh) vergleicht beide Assemblerobjekte byteweise.

## Ring und Fensteradresse

Die DCT erzeugt 32 Werte. Die Filterbank benötigt eine Zeile aus 64 Wörtern. Q bezeichnet die oberen 16 DCT-Werte, P die unteren 16. In der Mitte stehen nacheinander null, −Q15 bis −Q0 und P15 bis P1. Die alte Schleife schrieb ein einzelnes Nullwort, acht versetzte Vektoren und P0 doppelt. Jetzt wählt VPERM mit der Maske `$01efcdab` das erste Wort des ersten Registers und die letzten drei Wörter des zweiten in umgekehrter Reihenfolge. Acht STORE schreiben die Mitte ohne Überlappung. Das Raster beginnt relativ zur Ringbasis. Eine Ausrichtung der Basis auf acht Bytes ist keine Voraussetzung.

Die Ringposition steht in d0 in Bytes. Während der ersten Butterfly-Operationen berechnet der Kern Vcur und die Adresse für Tap 6. Vor dem skalaren Ausgabepfad wird d0 im vorhandenen Stackframe gesichert. Beim Rücksprung zum Aufrufer wird der Byteindex wieder zum Wortindex. Die Koeffizienten und die Q14/Q16-Rechnung bleiben gleich.

## Musikvergleich

Jeder Test dekodiert 1.149 Frames mit 44,1 kHz Stereo aus RAM. Pro Ladereihenfolge laufen fünf Paare AB/BA/AB/BA/AB mit je drei Durchgängen pro Variante. Drei Aufrufe mit 2 + 2 + 1 Paaren beginnen jeweils mit einem vollständigen PCM-Vergleich als Warmup. Die [Auswertung](summary.txt) enthält die Mediane und die Differenz jedes Paares. Wegen der groben 50-Hz-Ticks ist die relative Änderung der CPU-Zyklen aussagekräftiger als der Sprung zwischen zwei gerundeten Echtzeitfaktoren.

| Format, zuerst geladen | Ticks Min/Median/Max A → B | Median CCC A → B | Änderung | Echtzeit A → B |
|---|---|---|---:|---|
| MP2 A | 59/59/59 → 58/58/59 | 116991552 → 115983470 | −0,86% | 25,436× → 25,875× |
| MP2 B | 59/59/59 → 58/58/59 | 116989517 → 115947944 | −0,89% | 25,436× → 25,875× |
| MP3 A | 93/93/93 → 92/93/93 | 184722040 → 184162075 | −0,30% | 16,137× → 16,137× |
| MP3 B | 92/93/94 → 92/93/93 | 184772272 → 184073578 | −0,38% | 16,137× → 16,137× |

B gewinnt alle 20 Vergleiche der CCC-Dreiermediane. Bei MP2 steigt der IPC von 1,031 auf 1,033, der Anteil von Bruno von 13,60 auf 13,78 %. Bei MP3 sinkt der IPC bei A zuerst von 1,066 auf 1,064 und bleibt bei B zuerst bei 1,065. Die geringere Arbeit auf Anton überwiegt. Cesar, BPC, BPW, DCH und DCM zeigen in den Musikvergleichen null. Die zwölf .log.txt-Dateien enthalten die Rohzähler.

Das Profil weist der Synthese 54,82 % bei MP2 und 36,18 % bei MP3 zu. Innerhalb der Filterbank kosten die äußeren Q16-Taps 41,47 bzw. 41,92 %. Der minimale negative Bruno-Anteil im MP3-Ringprofil entsteht durch den Abzug der Leermessung.

## Reproduktion

1. Im Decoderverzeichnis `bash tests/build-ring.sh` aufrufen. SHA-256 der ausgelieferten Variante B ist `54652dd8febf26b43aedb11621f8f6b7183a712c60afe7ce0fb904ad4e22d05e`. build/ring/prev/mpega.library als RAM:audbase.library, build/ring/alt/mpega.library als RAM:mpega.library bereitstellen.
2. [C-Referenz](../../tests/filterbank.c) mit RAM:audbank prüfen. Der [erste Vergleich](reference.txt) umfasste 128 Fälle. Der [erweiterte Vergleich](alignment.txt) wiederholt dieselben 128 Fälle mit jeder geraden Ringadresse modulo 8, jeweils mit Schutzwörtern. Geprüft werden alle 16 Ringpositionen, 18 Zeitschritte je Aufruf, beide Ausgabeabstände, 1.024 Ringwörter und 576 PCM-Wörter pro Fall.
3. Je Eingabe `RAM:audrelease RAM:audpulse.mp3 78 0 0` mit passender Framezahl und Mono-Flag ausführen. Für die Musikmessungen `RAM:audrelease RAM:audsong.mp2 1149 0 2` zweimal, dann mit einem Paar. Für audreverse und MP3 wiederholen. Die Aufnahmen liegen lokal. `python tests/dual.py measurements/ring` prüft die gespeicherten Vergleichs- und Messprotokolle.
4. Die [separaten Profile](after/summary.txt) mit `python tests/profile_report.py measurements/ring/after` auswerten. Die Positionsrechnung liegt jetzt überwiegend im DCT-Abschnitt. Ein isolierter Vergleich des Ringanteils mit alten Profilen würde den Gewinn überschätzen.
