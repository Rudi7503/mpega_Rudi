# A6000 Core 12900 – Impulsfolge und Kurzblöcke

## PCM gegen FFmpeg

78 Frames bei 44,1 kHz Stereo. Kanalweise gespeicherte 16-Bit-Werte pro Frame mit FFmpeg verglichen, ohne Zeitversatz oder Pegelanpassung. Indizes beginnen bei null. Die Werte stammen aus der Hardwareausgabe, getrennt vom [Hosttest](../impulse.md).

| Version | Korrelation | RMS | Maximalbetrag | Fehler L[81230] | Fehler L[61102] |
|---|---:|---:|---:|---:|---:|
| 8967afd | 0,963203 | 106,64 | 4082 | +4082 | −1660 |
| e0a3d39, Regionskorrektur | 0,961352 | 109,71 | 1660 | −14 | −1660 |
| zusätzlich korrigierte Kurzblockgrenze | 0,965933 | 103,56 | 1147 | −14 | +4 |

In Granule 105 lagen nach 348 Huffman-Linien Werte bis einschließlich Index 405. Die frühere Grenze von 378 schloss sie von der M/S-Verarbeitung und Synthese aus. Die Dequantisierung liefert nun das Ende des letzten berührten Bandes (hier 408) zurück. Die größte Restabweichung liegt links bei Sample 1071 in einem Langblock. Der [folgende Rundungstest](../rounding/README.md) reduziert diesen Einzelfehler auf +5. Die Ausgabe bleibt gegenüber FFmpeg abweichend.

## Messung

[Bau beider Varianten](../../tests/build-impulse.sh) mit identischen Assemblerquellen. A verwendet die volle Schleife und setzt für Kurzblöcke die nachfolgende Grenze auf 576. B beendet das Einlesen am Huffman-Ende und nutzt danach die umsortierte Grenze. Die Bibliotheken wurden ausschließlich im RAM getestet. SHA-256 beider ausgelieferter Dateien entspricht B mit `44400b519d836feca1279e2a524b4ee5cbe99216de66e2c44e839adaa2873c46`.

Alle elf MP3- und elf MP2-Vergleiche zwischen A und B sind PCM-bitgleich. [Huffman](huffman.txt) und [Filterbank](reference.txt) bestanden die Referenztests. Vollständiger PCM-Vergleich als Warmup, dann fünf Paare mit wechselnder Reihenfolge und drei Läufen je Variante. Auswertung mit `python tests/paired.py measurements/impulse-hw`.

| MP3 | Ticks min/Median/max A → B | CCC Median A → B | IPC A → B | Anton/Bruno % A → B |
|---|---|---|---|---|
| [Musik](audsong.mp3-0.txt) | 97/97/98 → 96/96/97 | 193474625 → 191078246 | 1,050 → 1,055 | 83,15/16,85 → 83,10/16,90 |
| [Sweep](audtest.mp3-0.txt) | 78/78/79 → 77/78/78 | 155395590 → 154390086 | 1,065 → 1,071 | 82,22/17,78 → 82,20/17,80 |
| [Impulse](audpulse.mp3-0.txt) | 5/5/6 → 5/5/6 | 10719049 → 10348302 | 1,034 → 1,043 | 83,22/16,78 → 82,87/17,13 |

Musik erreicht 15,47× → 15,63× Echtzeit. Die CCC-Mediane fallen um 1,24 %, 0,65 % und 3,46 %. Bei Sweep und Impulsen löst der Tick-Median den Unterschied nicht auf. Bruno übernimmt knapp 17 bis 18 Prozent der Befehle. Cesar, BPC, BPW, DCH und DCM zeigten null. Daraus lassen sich keine Aussagen über die Ursache von Wartezyklen ableiten.
