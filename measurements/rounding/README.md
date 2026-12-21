# A6000 Core 12900 – Rundungsfehler der AMMX-Synthese

## Ursache und Änderung

Bei der MP3-Impulsfolge lag die größte verbleibende Abweichung [nach den beiden Decoderkorrekturen](../impulse-hw/README.md) links bei Sample 1071. PMULH liefert das obere Wort eines vorzeichenbehafteten Produkts. Die Einzelprodukte werden damit stets abgerundet. In der IMDCT36 summiert sich dieser Fehler über bis zu 18 Produkte, in der DCT32 über 8 oder 16.

Für ungerade Taps wird das Vorzeichen des Koeffizienten beim Tabellenaufbau umgekehrt. PSUBW zieht das obere Produktwort ab. Damit wird aus floor(x) für diese Taps −floor(−x) = ceil(x). Gerade Taps bleiben unverändert. Die Richtung der Rundung wechselt, exakte Produkte einschließlich null bleiben exakt. Die Koeffizienten sind auf ±32767 begrenzt. Es gibt keine zusätzliche Instruktion pro Tap. Dies ist keine Rundung jedes einzelnen Produkts auf den nächsten Wert.

[IMDCT36](https://github.com/Rudi7503/mpega_Rudi/blob/9d6d252/src/mp3_imdct_ammx.s) und [DCT32 mit expandierten Makros](https://github.com/Rudi7503/mpega_Rudi/blob/9d6d252/docs/mp3_filterbank_18_ammx.s) zeigen die vollständigen Folgen. Die Lesefassung erzeugt mit vasm -Fbin -m68080 -opt-speed denselben Code wie die Makrofassung.

## Hardwareausgabe gegen FFmpeg

A ist 567f1e5 mit dem internen Namen audbase.library, B die neue mpega.library. Getestet in RAM. Beide veröffentlichten Bibliotheken haben SHA-256 `3e66cb8706072f46f1470e7c1f14a83eee8e21e187decc76929871a2d6494bd8`.

| MP3, 78 Impulsframes | A | B |
|---|---:|---:|
| Fehler links bei Sample 1071 | −1147 | +5 |
| Maximalbetrag | 1147 | 456 |
| RMS | 103,56 | 62,96 |
| Korrelation | 0,965933 | 0,986955 |

[Alle zehn Signale](ffmpeg.txt) stammen aus tests/vectors.py. Bei allen acht Signalen mit Ton sinken RMS und Spitzenbetrag. Beide Stille-Dateien bleiben null. Dieser Stand gibt Vielfache von 64 PCM-Stufen aus. Im [nachfolgenden Fenstertest](../window16/README.md) sinkt die Schrittweite auf 16. Die Messung belegt keine Bitgleichheit mit FFmpeg.

Die [IMDCT](audimdct.txt) und [Filterbank](reference.txt) stimmen mit den skalaren C-Modellen überein. Zusätzlich bestanden 22 PCM-Vergleiche mit dem historischen Decoder aus tests/build.sh bei **gleicher** neuer Rundung. Das prüft die übrigen Decoderoptimierungen getrennt von der gewollten PCM-Änderung.

## Musik und Hardwarezähler

Warmup per vollständiger Dekodierung. Fünf wechselnde AB/BA-Paare mit je drei Läufen pro Bibliothek. Angaben für den Lauf mit mittlerem CCC und Ticks als Min/Median/Max.

| Clip | Ticks A → B | CCC A → B | IPC A → B | Anton/Bruno % A → B |
|---|---|---|---|---|
| [MP3](audsong.mp3-timing.txt) | 98/99/99 → 98/98/99 | 195671529 → 195117970 | 1,031 → 1,034 | 83,16/16,84 → 83,15/16,85 |
| [MP2](audsong.mp2-timing.txt) | 65/65/65 → 65/65/66 | 129124419 → 129080381 | 1,045 → 1,046 | 85,18/14,82 → 85,17/14,83 |

B erreicht 15,31× für MP3 und 23,09× für MP2. Die CCC-Unterschiede bleiben unter 0,3 %. Die Ticks überlappen. Cesar, BPC, BPW, DCH und DCM zeigten null. Die Daten belegen keinen eindeutigen Geschwindigkeitsgewinn.

## Reproduktion

Mit `bash tests/build-rounding.sh` A und B bauen. A als RAM:audbase.library, B als RAM:mpega.library und build/audround als RAM:audround bereitstellen. Beispiel für die Impulsfolge mit 78 Frames und Originalkanälen

```
RAM:audround RAM:audpulse.mp3 78 0 0 RAM:audpair.pcm
```

Die Datei enthält pro Frame und Kanal zuerst A und dann B in S16BE. Für jeden Eintrag in build/vectors.txt die jeweilige Framezahl einsetzen und die Ausgabe als build/round/<Dateiname>.pair ablegen. Mit `python tests/rounding.py` auswerten. Für die Zeitmessung fünf Paare ohne Ausgabedatei verwenden. Die getrennten Vergleiche bei gleicher Rundung überprüft `python tests/paired.py measurements/rounding`.
