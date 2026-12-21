# MP3 – Vorzeichen direkt aus dem Huffman-Präfix

Vergleich auf Core 12900 mit [4670d0c](../window/README.md) als A und der [fertigen Library](../speed/README.md) als B. Beide verwenden dieselbe Ringadressierung. A wird zuerst geladen. Messung mit audrelease, je fünf Paare mit drei Läufen je Variante, getrennte Mediane für Ticks und CCC.

| Signal | A → B Ticks min/med/max | A → B CCC | A → B IPC | A → B Anton/Bruno % | B Echtzeit |
|---|---|---|---|---|---:|
| [Musik MP3](audsong.mp3-0.txt) | 100/100/101 → 97/97/98 | 199360199 → 193408190 | 1,084 → 1,089 | 82,62/17,38 → 83,08/16,92 | 15,47× |
| [Frequenzverlauf MP3](audtest.mp3-0.txt) | 77/77/78 → 74/75/75 | 153910500 → 148472336 | 1,104 → 1,116 | 81,26/18,74 → 82,09/17,91 | 20,03× |
| [Musik MP2](audsong.mp2-0.txt) | 64/64/65 → 64/64/65 | 127753986 → 127490392 | 1,056 → 1,059 | 85,14/14,86 → 85,15/14,85 | 23,45× |
| [Frequenzverlauf MP2](audtest.mp2-0.txt) | 64/64/65 → 64/64/65 | 127732158 → 127505724 | 1,057 → 1,060 | 85,13/14,87 → 85,15/14,85 | 23,45× |

MP3 gewinnt bei Musik 3,09 % Durchsatz. Die Befehlssumme sinkt, der IPC steigt leicht. Bei MP2 bleibt der Median unverändert. Cesar, BPC, BPW, DCH und DCM lieferten null. Die Werte hängen vom jeweiligen Lauf ab, daher für beide Änderungen zusammen den [Direktvergleich](../speed/README.md) verwenden.

Die 9-Bit-Tabelle enthält für kurze Paare beide vorzeichenbehafteten Werte und die vollständige Bitlänge. Längere Paare und Escapes behalten die bisherige Verarbeitung. Bei count1 bestimmen zehn Bits die vollständige Länge und eines von 81 möglichen Quadrupeln. Zwei AMMX-Ladevorgänge und zwei Stores übertragen die vier 32-Bit-Werte. Die neuen Tabellen benötigen 5.392 zusätzliche Byte. Die Initialisierung erfolgt beim ersten Gebrauch vor dem gemessenen Durchlauf.

Der [Hosttest](../../tests/prefix.c) prüft in `bash tests/build.sh` unter UBSan alle 18.432 Präfixe. Er fand 11.658 vorzeichenbehaftete Direktwerte, 2.368 bisherige Direktwerte, 2.358 Untertabellen oder leere Einträge und 2.048 count1-Einträge. [162.880 Hardwarefälle](huffman.txt) über alle Vorzeichenmasken und acht Startpositionen prüften Symbole, Bitposition, Zielzeiger und Schutzwerte gegen C. Alle 22 vollständigen PCM-Vergleiche und die [Filterbankreferenz](reference.txt) bestanden.
