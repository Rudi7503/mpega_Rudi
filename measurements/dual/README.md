# A6000 – unabhängige MP2-Bänder und MP3-IMDCT

Core 12900, 99 MHz. A ist ed86bf8 mit dem internen Namen audbase.library. B enthält die beiden Änderungen, getrennt nach Decoder. Die gemeinsame Filterbank mit 16er-Schritten bleibt unverändert. SHA-256 beider ausgelieferter Dateien ist `eb2f892974a54cd87bf04548744d93d9f13010a1c6cb5a43803ef4c3c4863c05`. Alle Hardwaretests liefen aus RAM.

## Musikmessung

1.149 Frames je Clip mit 44,1 kHz Stereo. Die [Auswertung](summary.txt) prüft 24 PCM-Protokolle sowie je Format zweimal fünf Paare mit je drei Durchläufen pro Variante. audrelease öffnet A zuerst, audreverse öffnet B zuerst. Die Reihenfolge wechselt jeweils AB/BA/AB/BA/AB. Nach einem [abgebrochenen Vorversuch](../pack/README.md) wurden die fünf Paare auf drei Aufrufe mit 2, 2 und 1 Paar verteilt. Jeder Aufruf beginnt mit einem vollständigen PCM-Vergleich als Warmup. Die Zeitwerte stammen aus den Bibliotheken ohne Profilcode.

| Format, zuerst geladen | Ticks Min/Median/Max A → B | Median CCC A → B | Änderung | Echtzeit A → B |
|---|---|---|---:|---|
| MP2 A | 65/65/66 → 59/59/60 | 130224117 → 117582743 | −9,71 % | 23,088× → 25,436× |
| MP2 B | 65/65/66 → 59/59/60 | 130103601 → 117497364 | −9,69 % | 23,088× → 25,436× |
| MP3 A | 96/97/97 → 93/94/94 | 192185782 → 186479579 | −2,97 % | 15,471× → 15,965× |
| MP3 B | 96/97/97 → 93/94/94 | 192161493 → 186432803 | −2,98 % | 15,471× → 15,965× |

B gewinnt alle 20 Vergleiche der CCC-Dreiermediane. MP3 benötigt für 16× auf diesem Clip höchstens 93 Ticks im Median. Bei MP2 fällt der IPC trotz kürzerer Laufzeit von 1,052 auf 1,024 bei A zuerst. Es werden deutlich weniger Befehle ausgeführt. Anton/Bruno verteilen sich von 85,37/14,63 auf 86,55/13,45 %. Bei MP3 steigt der IPC von 1,060 auf 1,064 bei 83,23/16,77 → 83,27/16,73 %. Cesar, BPC, BPW, DCH und DCM lieferten null. Die Rohwerte sind in den zwölf Dateien mit Endung .log.txt enthalten.

## MP2

Beim lokalen Musikclip waren alle aktiven Bänder unabhängig. Der erste Ausgabekanal jedes Bandes nutzt jetzt denselben Skalierungsplatz. Ohne Mono-Mix und ohne geteiltes Band kann der Decoder die drei Werte unmittelbar in Q12 schreiben. Für geteilte Bänder bleiben zwei Skalen erhalten. Der Mono-Mix mittelt weiterhin in Q16.

[Bandsignaltest](../../tests/check-bands.sh) mit Sanitizern und einem [zusätzlichen Joint-Stereo-Vektor](../../tests/joint.py) für alle vier Grenzen. Die Eingaben der Filterbank waren über 17.616.384 Byte identisch. 8.615.424 Produkte und 101.376 Bitlesevorgänge bestanden die Gegenprobe. Die beiden Joint-Stereo-Hardwareläufe prüfen [Stereo](audjoint.mp2-0.txt) und [Mono](audjoint.mp2-1.txt).

## MP3

Die [kommentierte IMDCT36](../../src/mp3_imdct_ammx.s) packt zwei Werte gleichzeitig mit der Bereichsprüfung. Die 32-Bit-Zwischenwerte bleiben nach dem Speichern der unteren 16 Bit für die Prüfung erhalten. Der Test untersucht alle verschobenen Werte plus 16384 über ein gemeinsames bitweises ODER. Ist das Ergebnis vorzeichenlos kleiner als 32768, liegen alle Eingaben zwischen −262144 und 262143. Das genügt für den bisherigen Q14-Pfad. Sonst bestimmt die unveränderte Prüfung die Schiebweite und überschreibt den Puffer. Große Pegel können dadurch zusätzliche Arbeit verursachen.

Die [C-Referenz](../../tests/imdct.c) prüft 6, 12 und 18 Eingabewerte, Bereichsgrenzen, Überlappung und Leerblöcke. [55.296 Werte](imdct.txt) stimmten überein. MEM-946 und MEM-947 messen nur die Arbeit für sechs Werte ohne Schleifensteuerung und Rückfall. Dafür sinkt der Median von 46 auf 19 Takte.

## Reproduktion

1. Aus dem Decoderverzeichnis mit `bash tests/build-dual.sh` und `bash tests/check-bands.sh` bauen und prüfen. Der Bandsignaltest verwendet die lokal vorhandenen MP2-Vektoren.
2. build/dual/prev/mpega.library als RAM:audbase.library, build/dual/alt/mpega.library als RAM:mpega.library bereitstellen. Testprogramme und Eingaben in RAM kopieren.
3. Für die zeitfreien Vergleiche `RAM:audrelease RAM:audjoint.mp2 32 0 0` verwenden. Dateiname, Framezahl und Mono-Flag je Eingabe anpassen. Für Musik `RAM:audrelease RAM:audsong.mp3 1149 0 2` zweimal, dann mit einem Paar, für beide Formate und beide Programme. Mit `python tests/dual.py` auswerten.
4. [Profil vor der Änderung](../parts/README.md) und [Profil danach](after/summary.txt) getrennt auswerten. Nur die obigen uninstrumentierten Vergleichsläufe entscheiden über den Durchsatz.

## Unabhängige Kontrolle der gespeicherten PCM-Daten

Die zehn Dateien pcm-*.txt protokollieren einen zusätzlichen Vergleich mit den gespeicherten A6000-Aufnahmen aus dem [16er-Fenstertest](../window16/README.md). Je Kanalblock wurden die 2.304 Bytes von B aus der damaligen Paardatei ausgewählt. Alle zehn neuen Ausgaben sind bytegleich. Damit bleiben auch die damaligen Abweichungen gegenüber FFmpeg erhalten. Der MP3-Sweep bestand nach dem Neustart zusätzlich einen zeitlich gemessenen Aufruf mit einem Paar. Der zuvor hängende 30-Pass-Aufruf wurde nicht wiederholt.

Die neue Stufenmessung ordnet 55,32 % der MP2-Zeit und 36,42 % der MP3-Zeit der Synthese zu. Innerhalb der Filterbank liegen die zwölf äußeren Q16-Taps bei rund 41 % und DCT32 bei rund 31 %. Das sind die nächsten gemeinsamen Kandidaten. Der 30-minütige Arne-Dauerlauf je Format steht noch aus.
