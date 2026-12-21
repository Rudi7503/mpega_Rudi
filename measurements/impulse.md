# MPEG-1 Layer III – Impulsfehler bei Fensterwechseln

Der Stoppblock in Frame 70, Granule 0 (jeweils ab null), enthält 216 Paare links. Bei 44,1 kHz verwendete der Decoder ab Linie 44 eine nicht übertragene dritte Huffman-Tabelle mit dem Wert null. Dadurch las er später übrig gebliebene Paarbits als Vierergruppen. Bei gesetztem `window_switching_flag` gehören die ersten 36 Linien zur ersten Tabelle und alle weiteren Paare zur zweiten. Das gilt auch für Start- und Stoppblöcke. Der Test mit 288 Paaren schlägt vor der Korrektur erstmals an Linie 44 fehl.

## Vergleich gegen FFmpeg

Die 78 Frames von `audpulse.mp3` wurden mit dem C-Decoder bis zum Q18-Spektrum dekodiert. Beide Durchläufe verwenden dieselbe NumPy-Synthese in doppelter Genauigkeit und dieselbe FFmpeg-Referenz, ohne Zeitversatz oder Pegelanpassung. Einheit ist ein Schritt im 16-Bit-PCM.

| Hosttest | RMS | größter Betrag | links, Sample 81230 |
|---|---:|---:|---:|
| 8967afd | 18,3265 | 4117,552 | +4117,552 |
| Korrektur und verkürzte Schleife | 0,4260 | 17,848 | +8,724 |

Die frühere [Hardwaremessung](README.md) mit 4082 LSB Spitzenfehler nutzt die Festkommasynthese. Die neue AMMX-Ausgabe, ihre Restabweichung und die Laufzeit auf dem A6000 sind noch offen. Die ausgelieferten Bibliotheken bleiben auf dem vorherigen Stand.

## Kurzblock-Dequantisierung

Die Schleife endet am Huffman-Ausgabeende vor der Umsortierung. Der Zielpuffer wird weiterhin vollständig genullt. Bei 96 Kanal-Kurzblöcken im Impulstest sinkt die Zahl der gelesenen Linien von 55.296 auf 41.302 (−25,3 %). Das ist eine Zählung der Schleifendurchläufe. Ein Laufzeitgewinn lässt sich daraus noch nicht ableiten.

Alle 1.731 Grenzen (0 bis 576, drei Raten) bestanden den Test mit absichtlich gefülltem Restbereich. Der separate Vergleich gegen die alte Vollschleife bei identischer Huffman-Korrektur lieferte bitgleiche Q18-Spektren für Impuls, Mono, Stille, Sweep, VBR und den lokalen Musikausschnitt.

## Reproduktion im Projektverzeichnis

Bei fehlenden Eingaben zuerst `python3 tests/vectors.py` mit FFmpeg ausführen. Das Skript ersetzt die erzeugten Vektoren und Referenzen. Der Musikausschnitt ist optional und bleibt lokal.

```sh
bash tests/build.sh
bash tests/impulse.sh
python3 tests/impulse.py
```

Der letzte Schritt benötigt NumPy. Die hochpräzise Synthese ist auf den erzeugten Stereo-Impulstest ohne gemischte Blöcke zugeschnitten. Für die spätere Messung auf dem A6000 müssen beide Vergleichsbibliotheken die korrigierten Regionsgrenzen verwenden.
