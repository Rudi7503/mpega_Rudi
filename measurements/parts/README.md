# A6000 – Stufenprofil vor der Optimierung

Basis ed86bf8, Core 12900 bei 99 MHz. [Alle sieben Signale](summary.txt) wurden in zwei getrennten RAM-Bibliotheken untersucht. Je Signal wurde ein kompletter Aufwärmdurchlauf vor der Messung ausgeführt. Der Messcode ist nicht Bestandteil der ausgelieferten Library.

| Musik 44,1 kHz, Stereo | MP3 | MP2 |
|---|---:|---:|
| Syntheseanteil am instrumentierten Decoder | 31,30 % | 50,66 % |
| IMDCT und Überlappung | 24,10 % | – |
| Huffman | 20,59 % | – |
| Dequantisierung und Antialias | 15,89 % | – |
| M/S | 4,07 % | – |
| Entpacken einschließlich Dequantisierung | – | 46,80 % |

| Innerhalb der Filterbank | MP3 | MP2 |
|---|---:|---:|
| DCT32 | 30,54 % | 31,40 % |
| Ringverteilung | 6,65 % | 6,71 % |
| Vier Q14-Taps | 12,79 % | 12,15 % |
| Überlaufschutz und Skalierung | 4,37 % | 3,44 % |
| Zwölf Q16-Taps | 40,71 % | 41,15 % |
| PCM-Ausgabe und Zeiger | 4,95 % | 5,15 % |

Die größten Anteile im gemeinsamen Kern sind die äußeren Taps und die DCT32. Die Skalierung trägt nur rund vier Prozent innerhalb der Filterbank bei. Beim MP3-Sweep liegt der IMDCT-Anteil deutlich unter dem Musikwert. Bei MP2 nutzt der Musikclip ausschließlich unabhängige Bänder. Die zwei ersten Kandidaten beseitigen daher einen zweiten Durchlauf in der IMDCT und die innere Kanalschleife bei unabhängigen MP2-Bändern.

## Reproduktion

Mit `bash tests/build.sh` und `python3 tests/profile.py` aus dem jeweiligen Quellstand bauen. In RAM die Befehle `RAM:audstages RAM:audsong.mp3` und `RAM:audstages RAM:audsong.mp3 parts` für alle Signale ausführen. Die Rohdaten je Signal als profile- und parts-Datei ablegen. Auswertung mit `python tests/profile_report.py measurements/parts`.

Die Zeilen enthalten Stufenindex, CCC, IEP1, IEP2, IEP3, BPC, BPW, DCH und DCM. Bei der äußeren Messung ist Zeile 7 die Gesamtmessung einschließlich Messaufwand. Bei der inneren Messung wird das leere Zählerpaar in Zeile 6 von jeder Stufe abgezogen und durch die Summe der sechs korrigierten Zeiten normiert. Ringpositionsupdate, Schleifensteuerung und Funktionsrahmen liegen außerhalb dieser sechs Abschnitte. Instrumentierung beeinflusst Codelage und Ausführung. Die Anteile sind Schätzungen. Der endgültige Vergleich verwendet uninstrumentierte Bibliotheken.
