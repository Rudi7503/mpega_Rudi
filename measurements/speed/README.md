# A6000 Core 12900 – direkter Vergleich der beiden Optimierungen

Auf dem UniCorn mit 99 MHz vergleichen wir den Ausgangsstand 1f2f8d5 (A, intern audbase.library) mit der fertigen mpega.library (B). B wird zuerst geladen. Die Messreihenfolge wechselt weiter zwischen AB und BA. Jede der fünf Paarungen umfasst drei Durchläufe pro Variante. Der vollständige PCM-Vergleich dient als Warmup. [Musikausschnitte und Zeitmessung](../README.md) sind identisch zur ersten Reihe. Die Library-Dateien mpega.library und mpega_Rudi.library haben SHA-256 `16e41dfb9e97abe025c1c4e4ba96cc84a98aa55928e413c4bf9c09a3c4597f22`.

| Musik, 44,1 kHz Stereo | Ticks A → B, min/med/max | CCC A → B | Echtzeit A → B | Mehr Durchsatz |
|---|---|---|---|---:|
| [MP2, 192 kbit/s](audsong.mp2-0.txt) | 66/67/67 → 65/65/66 | 132346482 → 129403954 | 22,40× → 23,09× | 3,08 % |
| [MP3, 128 kbit/s](audsong.mp3-0.txt) | 103/103/104 → 99/99/99 | 205268720 → 196415921 | 14,57× → 15,16× | 4,04 % |

Alle fünf Dreiermediane je Format fallen zugunsten von B aus. Die Einzelzeiten von MP2 berühren sich bei 66 Ticks. Bei MP3 liegen alle B-Läufe unter dem schnellsten A-Lauf. IPC nach mittlerem CCC bei MP2 1,044 → 1,043 und bei MP3 1,070 → 1,072. Anton/Bruno in Prozent bei MP2 86,59/13,41 → 85,19/14,81 und bei MP3 83,52/16,48 → 83,13/16,87. Cesar, BPC, BPW, DCH und DCM blieben null.

## Einzelversuche und Grenzen

Die [Ringadressierung](../window/README.md) allein verbessert MP2. [Vorberechnete Huffman-Vorzeichen](../signed/README.md) verbessern MP3. Die absoluten Zeiten schwanken zwischen den Versuchen. Deshalb beziehen sich die Prozentwerte oben ausschließlich auf denselben Direktvergleich. Die Ergebnisse belegen keine allgemeine Obergrenze.

Bei allen 22 Vergleichen waren PCM, Framezahlen und Schutzwerte korrekt gegenüber A. [102.400 Filterbankwerte](reference.txt) stimmen mit der C-Referenz überein. Das frühere MP3-Impulsergebnis gegenüber FFmpeg bleibt offen. Der Arne-Player meldete bei 128 pro Kanal für 1136 Frames [1477 Ticks bei MP2](arne-128-mp2.txt) und [1478 Ticks bei MP3](arne-128-mp3.txt). Die analoge Ausgabe wurde nicht aufgezeichnet.

## Zeitanteile beim synthetischen Frequenzverlauf

Die separate instrumentierte Variante misst nach einem Warmup. Die Restzeit entfällt auf weitere Arbeit und Messaufwand. Die gemeinsame Synthese bleibt der größte Einzelposten. Der geringe Anteil von Bruno liefert allein keinen Nachweis für die Ursache von Wartezeiten.

| Stufe | CCC-Anteil | IPC | Anton/Bruno/Cesar % |
|---|---:|---:|---|
| [MP2 vor Synthese](profile-mp2.txt) | 47,80 % | 1,157 | 76,50/23,50/0 |
| MP2 Synthese | 49,93 % | 1,025 | 94,43/5,57/0 |
| [MP3 Sideinfo und Reservoir](profile-mp3.txt) | 1,28 % | 0,919 | 73,26/26,74/0 |
| MP3 Huffman | 20,74 % | 1,328 | 65,98/34,02/0 |
| MP3 Dequantisierung und Antialias | 18,17 % | 1,103 | 77,67/22,33/0 |
| MP3 MS-Stereo | 0,05 % | 1,052 | 92,89/7,11/0 |
| MP3 IMDCT | 15,02 % | 1,069 | 84,06/15,94/0 |
| MP3 Synthese | 41,35 % | 1,014 | 94,43/5,57/0 |

## Wiederholung

Wie im [Filterbanktest](../filterbank/README.md) den Basisstand exportieren und den internen Namen ändern. Für diesen Lauf mit `make build/audreverse` den Player für umgekehrte Ladereihenfolge bauen. Auf dem A6000 `RAM:audreverse RAM:audsong.mp3 1149 0 5` und entsprechend MP2 ausführen. Nur die beiden Musikstücke werden hier zeitlich gemessen. Alle anderen Dateien sowie die Mono-Vergleiche laufen mit null Messpaaren. Zum Prüfen aller drei Reihen `python tests/paired.py measurements/window measurements/signed measurements/speed` ausführen.
