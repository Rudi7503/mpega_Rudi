# Ringadresse während der Fensterung vorberechnen

Auf dem A6000 UniCorn, Core 12900 bei 99 MHz, vergleicht A den Code aus 1f2f8d5 als audbase.library mit B als mpega.library. SHA-256 von B ist `b8df662d5c3affd243ae8b03f2e40a7cc908a18e4f0b6fd08653733412d4c11f`. Die [kommentierte Fassung](https://github.com/Rudi7503/mpega_Rudi/blob/4670d0c/docs/mp3_filterbank_18_ammx.s) erzeugt unter gleichem Dateinamen mit vasm 2.0f dasselbe Objekt wie der Makroquelltext.

Das Register d3 enthält den Offset für den nächsten Block, während a0 noch die aktuellen Werte liest. Nach dem letzten LOAD ist a0 frei für die nächste Adresse. Die Sprungweiten 192 und 64 Byte bleiben in d1 und d2. Der letzte Block berechnet keine Folgeadresse. Koeffizienten, Reihenfolge der Produkte und Rundung bleiben gleich.

[Eingaben und Protokoll](../README.md) mit 15 Läufen je Variante, Ticks als Minimum/Median/Maximum. IPC und Anteile Anton/Bruno in Prozent stammen aus dem Lauf mit dem mittleren CCC. Cesar, BPC, BPW, DCH und DCM zeigten null.

| Signal | A → B Ticks | A → B CCC | A → B IPC | A → B Anton/Bruno | B Echtzeit |
|---|---|---|---|---|---:|
| [Musik MP2](audsong.mp2-0.txt) | 67/68/68 → 64/65/65 | 133818826 → 128552994 | 1,034 → 1,050 | 86,55/13,45 → 85,17/14,83 | 23,09× |
| [Musik MP3](audsong.mp3-0.txt) | 104/104/105 → 104/104/105 | 207334072 → 207245314 | 1,059 → 1,042 | 83,53/16,47 → 82,71/17,29 | 14,43× |
| [Frequenzverlauf MP2](audtest.mp2-0.txt) | 67/67/68 → 64/65/65 | 133756640 → 128492274 | 1,035 → 1,051 | 86,55/13,45 → 85,16/14,84 | 23,09× |
| [Frequenzverlauf MP3](audtest.mp3-0.txt) | 82/82/83 → 81/81/82 | 163244022 → 161649875 | 1,063 → 1,050 | 82,47/17,53 → 81,42/18,58 | 18,54× |

MP2-Musik gewinnt 4,62 % Durchsatz im direkten Vergleich. Bruno übernimmt mehr Befehle. Bei MP3-Musik bleibt die Zeit gleich, beim MP3-Frequenzverlauf überlappen sich die Bereiche. Alle 22 PCM-Vergleiche und [102.400 Werte gegen C](reference.txt) stimmen überein. Prüfung mit `python tests/paired.py measurements/window`. Für die Wiederholung [audrelease](../filterbank/README.md) mit dem oben genannten Stand als A verwenden.
