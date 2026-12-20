# Gemeinsame AMMX-Synthese auf dem A6000

Vergleich mit e3c9b16 auf dem UniCorn, Core 12900, 99 MHz. Gleiche [Eingaben und Messmethode](../README.md) wie in der ersten Reihe. A wird mit dem Library-Namen audbase.library neu gelinkt. B ist die unveränderte Release-Datei mit SHA-256 `04b4d481dadca8f6859bb31b990f98e191d2efac1832fdefea009d6e6240bb30`. Die geänderte DCT hält die ungeraden Eingabewerte in E-Registern. Die erste Multiplikation initialisiert jeweils die Summe. Die Fensterung ist entrollt und verwendet fortlaufende Adressen. Der Stackframe schrumpft um 256 Byte, die Library wächst um 1.448 Byte.

Ticks sind Minimum/Median/Maximum von 15 Läufen. CCC, IPC und Anton/Bruno in Prozent stammen aus dem mittleren Lauf nach CCC. Cesar, BPC, BPW, DCH und DCM lieferten jeweils null. Die IEP-Summe sinkt stärker als die Zykluszahl. Der Gewinn lässt sich daher mit der geringeren Befehlszahl erklären. Die Messergebnisse erlauben keine Aussage über Cache-Stalls.

| Signal | A → B Ticks | A → B CCC | A → B IPC | A → B Anton/Bruno | B Echtzeit |
|---|---|---|---|---|---:|
| [Musik MP2](audsong.mp2-0.txt) | 94/95/95 → 90/91/91 | 187722419 → 180407204 | 1,106 → 1,102 | 79,87/20,13 → 81,24/18,76 | 16,49× |
| [Musik MP3](audsong.mp3-0.txt) | 110/111/111 → 107/107/108 | 219604368 → 213493435 | 1,040 → 1,028 | 82,34/17,66 → 83,63/16,37 | 14,03× |
| [Frequenzverlauf MP2](audtest.mp2-0.txt) | 94/95/95 → 91/91/91 | 187782087 → 180523696 | 1,108 → 1,103 | 79,83/20,17 → 81,19/18,81 | 16,49× |
| [Frequenzverlauf MP3](audtest.mp3-0.txt) | 87/88/88 → 84/84/85 | 174281522 → 166934810 | 1,046 → 1,038 | 81,03/18,97 → 82,55/17,45 | 17,88× |

Alle 22 PCM-Vergleiche inklusive Mono bestanden. Die [C-Referenz](../../tests/filterbank.c) prüft 16 Ringpositionen und vier Fensteramplituden mit deterministischen Eingaben. Sie vergleicht jeweils 1024 Zustandswörter und 576 PCM-Werte, Ringposition und Schutzwerte. [Hardwareprotokoll](reference.txt) mit 102.400 identischen Werten. Der Test gilt für die planare Library-Ausgabe mit Schrittweite eins. Die Abweichung zur unabhängigen FFmpeg-Referenz bleibt bestehen.

Zum Nachprüfen im Projektverzeichnis `python tests/paired.py measurements/filterbank` ausführen. Für einen Hardwarelauf `make build/audbank` aufrufen und das Programm über RAM: starten. Für den direkten Vergleich in einem separaten Export von e3c9b16 den Namen in src/mpega_lib.c auf audbase.library setzen, beide Libraries mit `make -B mpega.library` bauen und mit audrelease gemäß [Anleitung](../README.md) vergleichen. Parameter für Mono und Paare sind 1 und 0 für die Downmix-Prüfung, 0 und 5 für die Zeitreihen.
