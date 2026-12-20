# MP2 mit 32-Bit-Produkten und 16-Bit-Nachladen

Auf dem A6000 UniCorn mit Core 12900 bei 99 MHz erzielt die Library für den 30-Sekunden-Musikclip 22,40× Echtzeit bei MP2 und 14,03× bei MP3. SHA-256 beider Release-Dateien ist `810768cb0b151384798541fdf3493ae7fe968dd77b9bb28b4ef42a3fe31e35a1`.

A ist [4d107db](../filterbank/README.md) als audbase.library. B enthält zusätzlich zwei MP2-Änderungen. Für jede ungerade Stufenzahl L ist der bisherige Zähler 2·x + 1 − L genau das Doppelte von x − floor(L/2). Mit diesem halbierten Wert passt jedes Produkt in ein vorzeichenbehaftetes 32-Bit-Wort. Die Rechtsverschiebung um 13 statt 14 Bit ergibt wieder Q16. Der Bitleser lädt bei Bedarf 16 Bit auf einmal und füllt am Frameende fehlende Bits mit Nullen. Die Messung erfasst beide Änderungen zusammen.

## Messwerte

[Eingaben, Warmup und Protokoll](../README.md) wie zuvor. Ticks als Minimum/Median/Maximum für jeweils 15 Durchläufe. IPC und Pipelineanteile des Laufs mit dem mittleren CCC. Cesar, BPC, BPW, DCH und DCM blieben null.

| Signal | A → B Ticks | A → B CCC | A → B IPC | A → B Anton/Bruno % |
|---|---|---|---|---|
| [Musik MP2](audsong.mp2-0.txt) | 91/91/92 → 66/67/67 | 181334008 → 132519399 | 1,096 → 1,047 | 81,25/18,75 → 86,51/13,49 |
| [Frequenzverlauf MP2](audtest.mp2-0.txt) | 91/92/92 → 66/67/67 | 181507936 → 132437793 | 1,097 → 1,048 | 81,20/18,80 → 86,50/13,50 |
| [Musik MP3](audsong.mp3-0.txt) | 108/108/109 → 107/107/108 | 214727140 → 213306525 | 1,022 → 1,028 | 83,63/16,37 → 83,65/16,35 |

Der MP2-Musikdurchsatz steigt um 35,82 %. Die IEP-Summe sinkt von 198.744.723 auf 138.746.226. Der geringere IPC wird durch die eingesparten Befehle überwogen. Beim MP3-Kontrolllauf überlappen sich die Zeiten. Der MP3-Gewinn stammt aus der vorherigen Syntheseänderung.

Im instrumentierten [MP2-Profil](profile-mp2.txt) benötigt die Synthese 50,84 % der Zyklen, der Teil davor 46,54 %. Im [MP3-Profil](profile-mp3.txt) entfallen 42,24 % auf Synthese, 21,87 % auf Huffman, 16,75 % auf Dequantisierung und Antialias sowie 14,26 % auf IMDCT. Die Synthese erreicht 0,986 bzw. 0,968 IPC. Anton/Bruno/Cesar liegen bei 96,66/3,34/0 % bzw. 96,67/3,33/0 %. Die Zähler erklären die Wartezeiten nicht eindeutig.

## Nachweis und Wiederholung

- Mit `bash tests/build.sh`, den [Testvektoren](../README.md) und `bash tests/subbands.sh` prüft [quant.c](../../tests/quant.c) 8.615.424 Produkte einschließlich ungenutzter Gruppenwerte und 101.376 Bitlesevorgänge. Größter Betrag 1.908.874.352, diff = 0. Der UBSan-Vergleich mit dem zusätzlichen Musikausschnitt ergab 17.395.200 identische Byte vor der Synthese. Bei Tabellenänderungen erneut prüfen.
- Auf dem A6000 bestanden [die C-Referenz](reference.txt) und alle 22 PCM-Vergleiche mit 4d107db. Wiederholung wie bei der [Synthese](../filterbank/README.md) mit 4d107db als Basis. Auswertung mit `python tests/paired.py measurements/mp2-centered`. Die frühere Abweichung zur unabhängigen FFmpeg-Referenz bei MP3-Impulsen bleibt offen.
- Arne spielte mit Pegel 128 pro Kanal für [MP2](arne-128-mp2.txt) und [MP3](arne-128-mp3.txt) jeweils 1136 Frames in 1477 Ticks ab. Eine Aufzeichnung des Analogsignals liegt nicht vor.
