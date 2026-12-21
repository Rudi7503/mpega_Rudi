# A6000 · MP2 und MP3 · 20.12.2026

**[Aktueller Direktvergleich](speed/README.md)** mit vorgezogener Ringadressierung und vorzeichenbehafteten Huffman-Einträgen. MP2 und MP3 erreichen im Musiktest 23,09× bzw. 15,16× Echtzeit. Die früheren Stufen sind unter [MP2-Dequantisierung](mp2-centered/README.md) und [gemeinsame Synthese](filterbank/README.md) dokumentiert. Prüfsummen und Zeiten unten gehören zur ersten Reihe e3c9b16.

Apollo UniCorn, Core 12900 bei 99 MHz, PCR 1088/1, VCoreRev 12900, Kickstart 51.51, Workbench 40.0. CPU- und Daten-Cache aktiv. GCC 6.5.0b für 68020/68881, vasm 2.0f für 68080. Der separate [Harness-v5-Bericht](https://github.com/Rudi7503/my_crossdev/blob/354d46359/68080-db/46-a6000-audio.md) enthält acht Sequenzen und 40 getestete Dateilogs.

A ist der Stand 7f23c9f mit denselben Korrekturen für Huffman und Dequantisierung wie B. Beide verwenden PADDW und PSUBW. Die frühere 21,95×-Messung verwendete BFLYw und einen anderen Datenstrom. B verwendet aktive MP2-Subbänder, vorberechnete Gruppencodes, Q12 mit Q16 vor dem Downmix, direkte Granulendaten, AMMX für den MP3-Restpuffer und eine 9-Bit-Huffman-Tabelle. Die vier Lookup-Arrays belegen damit zusammen 139.264 statt 17.408 Byte. Die zusätzliche MP2-Bandliste braucht 3.072 Byte pro Stream auf dem 68k.

## Vollständiger Decoder

Stereo, 44,1 kHz, volle Qualität. Den PCM-Vergleich über die gesamte Datei vor der Zeitmessung als Warmup verwenden. Fünf Messpaare abwechselnd AB und BA mit je drei Durchläufen pro Variante. Öffnen und Schließen liegen außerhalb des Zeitfensters. Die Zeit umfasst die Dekodierung aus RAM inklusive der EOF-Abfrage bei aktivem Multitasking. Ein Tick entspricht 20 ms. Die PERF-Zeilen enthalten die Differenzen für CCC, IEP1, IEP2, IEP3, BPC, BPW, DCH und DCM. Die Zähler umfassen Betriebssystemaktivität. Die Tabellen nennen den Median der 15 Laufzeiten sowie den separat bestimmten Median der 15 CCC-Werte.

| Signal | A / B Ticks | A / B CCC | A / B Echtzeit | Ergebnis |
|---|---:|---:|---:|---|
| [Musik MP2](music-mp2.txt), 192 kbit/s | 106 / 94 | 209882073 / 187037168 | 14,16× / 15,97× | 12,77 % mehr Durchsatz nach Ticks |
| [Musik MP3](music-mp3.txt), 128 kbit/s | 116 / 112 | 230225873 / 222002854 | 12,94× / 13,40× | 3,57 % mehr Durchsatz nach Ticks |
| [MP2 Frequenzverlauf](perf-mp2-0.txt), 192 kbit/s | 106 / 93 | 209793231 / 185547750 | 14,16× / 16,14× | 13,98 % mehr Durchsatz nach Ticks |
| [MP3 Frequenzverlauf](perf-mp3-0.txt), 192 kbit/s | 86 / 86 | 170093697 / 170032577 | 17,47× / 17,47× | kein belastbarer Zeitgewinn |

[Messwerte, IPC, Pipelineanteile und PCM-Prüfsummen](results.txt). Die IEP-Summe sinkt bei MP3 im synthetischen Test, gleichzeitig sinkt der IPC von 1,162 auf 1,071. IEP3 sowie Cache- und Sprungzähler lieferten durchgehend null. Die Daten erlauben keine Zuordnung zu konkreten Cache-Stalls.

Bei Musik lagen alle 15 MP2-Läufe von A zwischen 105 und 108 Ticks, alle B-Läufe zwischen 94 und 95. MP3 benötigte bei A durchgehend 116 Ticks und bei B 111 bis 112. Die Zeitbereiche überschneiden sich für diese beiden Dateien nicht.

## Musik und Arne

Für den Musiktest den Anfang von Apollo.mp3 mit FFmpeg 7.0.2 und den Optionen `-t 30 -c:a copy -id3v2_version 0 -write_xing 0` extrahieren, dann diese MP3 mit `-ar 44100 -ac 2 -b:a 192k` in MP2 wandeln. Je 1149 Frames, 1152 Samples pro Kanal und Frame. A und B lieferten in beiden Fällen diff = 0. Die Musikdateien liegen lokal beim Tester.

| Datei | SHA-256 |
|---|---|
| audsong.mp3 | 6685da9f94d2cc0b4a28f7273c86715fa26fa310d70a63c48462f4db041e4c68 |
| audsong.mp2 | 9bddeb7e52bbef5e5daa3790953337734019c8c89caf74132e796bf5d0e23777 |
| mpega.library und mpega_Rudi.library | 5e46ca92d2a9d6c611e0ddf7fcd33f07e1d72876956f8e9dc948fc967fb573df |

Beim Musiktest mit MP2 steigt der IPC von 1,107 auf 1,109. Anton/Bruno/Cesar liegen bei 77,18/22,82/0 % für A und 79,90/20,10/0 % für B. MP3 erreicht 1,151 bzw. 1,027 IPC, die Verteilung beträgt 80,26/19,74/0 % und 82,36/17,64/0 %. Bei MP3 überwiegt die gesunkene Befehlsanzahl. Die Musiktests verwenden direkt das überprüfte Release unter RAM:mpega.library. Die synthetische Reihe verwendet eine separat gelinkte Variante mit eigenem Library-Namen.

Mit `make build/audrelease build/audmusic` die Tests bauen. Auf dem A6000 beide Programme, audbase.library, mpega.library und den Musikausschnitt nach RAM: übertragen. `RAM:audrelease RAM:audsong.mp3 1149 0 5` misst den Durchsatz. `RAM:audmusic RAM:audsong.mp3 1136` spielt 71 Blöcke mit je 16 Frames über Arne ab. Für MP2 die Dateiendung ändern. Der Player verwendet 128 pro Kanal und 16-Bit-Stereo im Schleifenmodus gemäß [Arne-Registerbeschreibung](https://github.com/ApolloTeam-dev/ApolloKnowledgeBase/blob/HEAD/core/saga-registers/arne-channels.md). Die Laufzeit belegt den Ablauf der DMA-Wiedergabe. Die analoge Ausgabe wurde nicht aufgezeichnet.

Bei Pegel 128 pro Kanal protokollierte der Player für [MP2](arne-128-mp2.txt) und [MP3](arne-128-mp3.txt) jeweils 1136 Frames in 1477 Ticks (29,54 s). Die Dateien ohne 128 im Namen stammen vom ersten Versuch mit Pegel 8.

Nach den beiden kurzen Läufen war der A6000 über das Netzwerk nicht mehr erreichbar. Die Ursache ist ungeklärt. Nach dem Neustart folgten längere Tests mit jeweils drei aneinandergehängten Kopien des Ausschnitts und einem Limit von 3440 Frames. [MP3](duration-mp3.txt) benötigte 4470 Ticks (89,40 s), [MP2](duration-mp2.txt) 4471 Ticks (89,42 s). Der A6000 antwortete nach beiden Läufen und nach dem Aufräumen von RAM:. Die Tests erfassen keine einzelnen Audioaussetzer.

## Korrektheit

- Zehn erzeugte Dateien und 18 vollständige Vergleiche einschließlich erzwungener Mono-Ausgabe. Identische PCM-Samples und Framezahlen, Schutzwerte intakt. Beim MP2-Vergleich vor der Synthese waren 9.453.312 Bytes identisch. 577 Restlängen und 39.952 Huffman-Symbole wurden gegen C-Erwartungswerte auf Hardware geprüft.
- FFmpeg 7.0.2 liefert die unabhängige s16be-Referenz. Die Korrelation bei MPEG-2 Layer II mit 22,05 kHz stieg nach Korrektur der ersten vier Subbänder von −0,009566 auf 0,999902. Für MP3 wurden die Skalenbandgrenzen bei 32 und 48 kHz, die Antialias-Koeffizienten, Tabelle 0 und die vierstelligen count1-Masken korrigiert. Gegenprüfung mit den Tabellen in libmpg123 aus dem lokalen SDL_mixer-Archiv.
- Die MP3-Impulsfolge dieses Hardwarestands bleibt mit Korrelation 0,963203 und maximal 4082 LSB Differenz zur unabhängigen Referenz auffällig. [Analyse und Korrektur im Hosttest](impulse.md). Beide Stille-Dateien liefern exakte Nullen. Die A/B-Bitgleichheit gilt für die Optimierungen gegenüber der korrigierten Basis.

## Profil der Decoderstufen

Die instrumentierte Variante verarbeitet den synthetischen Frequenzverlauf. Die Anteile beziehen sich auf die Gesamtzyklen des jeweiligen Decoders. Aufrufe zwischen den Stufen und Messaufwand erklären den Rest. Die Rohdaten stehen in [MP2](profile-mp2.txt) und [MP3](profile-mp3.txt).

| Stufe | CCC-Anteil | IPC | Anton % | Bruno % | Cesar % |
|---|---:|---:|---:|---:|---:|
| MP2 vor der Synthese | 58,60 % | 1,172 | 73,07 | 26,93 | 0 |
| MP2 Synthese | 39,58 % | 1,036 | 91,19 | 8,81 | 0 |
| MP2 gesamt | 100 % | 1,103 | 79,90 | 20,10 | 0 |
| MP3 Sideinfo und Reservoir | 1,10 % | 0,927 | 72,60 | 27,40 | 0 |
| MP3 Huffman | 21,85 % | 1,209 | 64,56 | 35,44 | 0 |
| MP3 Dequantisierung und Antialias | 16,79 % | 1,044 | 77,66 | 22,34 | 0 |
| MP3 MS-Stereo | 0,05 % | 1,049 | 92,92 | 7,08 | 0 |
| MP3 IMDCT und Überlappung | 13,78 % | 1,020 | 84,14 | 15,86 | 0 |
| MP3 Synthese | 43,06 % | 1,020 | 91,21 | 8,79 | 0 |
| MP3 gesamt | 100 % | 1,047 | 81,00 | 19,00 | 0 |

Die Synthesefilterbank benötigt bei beiden Formaten rund zwei Fünftel der Zyklen. Bruno führt dort weniger als 9 % der Befehle aus. Eine andere Anordnung unabhängiger Rechen- und Ladebefehle wäre deshalb ein sinnvoller nächster Vergleich.

## Wiederholung

Im Decoder-Verzeichnis unter WSL zuerst `bash tests/build.sh`, `python3 tests/vectors.py` und `bash tests/subbands.sh` ausführen. Für den A6000 `AMIGA_HOST`, `AMIGA_TOKEN` und den Pfad zu `Tools/amimcp/server` in `PYTHONPATH` setzen. `python tests/run.py` überträgt die RAM-Varianten und räumt sie anschließend auf. `python tests/verify.py` benötigt NumPy. Für den regulären Build `make -B mpega.library` ausführen.

Das separate Profil entsteht mit `python3 tests/profile.py`. Die Programme audstages und audprof.library aus build/ nach RAM: kopieren. Pro Datei `RAM:audstages RAM:audtest.mp3` bzw. die MP2-Variante ausführen. Die Zeilen 0–7 enthalten MP3-Sideinfo und Reservoir, Huffman, Dequantisierung mit Antialias, MS-Stereo, IMDCT mit Überlappung, Synthesefilter, MP2 bis zur Synthese und Gesamtzeit. Jeder Eintrag folgt der PERF-Reihenfolge. Der erste Dateidurchlauf dient als Warmup. Die Instrumentierung verursacht eigenen Aufwand.
