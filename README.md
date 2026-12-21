# mpega.library für Apollo 68080

MP2- und MP3-Decodierung mit gemeinsamer AMMX-Filterbank. Der geprüfte Stand vom 21.12.2026 läuft auf dem A6000 (UniCorn, Core 12900, 99 MHz). Die folgenden Werte gelten für den Musiktest aus RAM mit 1.149 Stereo-Frames bei 44,1 kHz.

| Codec | Bitrate | Median bei 50 Hz | Echtzeitfaktor |
|---|---:|---:|---:|
| MP2 | 192 kbit/s | 58 Ticks | 25,875× |
| MP3 | 128 kbit/s | 92 Ticks | 16,312× |

[Messprotokolle und verworfene Varianten](measurements/README.md) · [Technik](OPTIMIZATION_DOC.md) · [Filterbank mit aufgelösten Makros](docs/mp3_filterbank_18_ammx.s) · [Offene Arbeiten](docs/optimierungsplan-a6000.md)

## Library verwenden

[mpega.library](mpega.library) und [mpega_Rudi.library](mpega_Rudi.library) sind bytegleich. Der [interne Name](src/mpega_lib.c) ist `mpega.library`, Version 2.4. Zum Testen eine Kopie unter diesem Namen in einem separaten Testverzeichnis verwenden. Eine vorhandene Systembibliothek vorher sichern.

Die letzte übernommene Optimierung ist [Tap 0 aus Registern](https://github.com/Rudi7503/mpega_Rudi/commit/5358ec4). Die späteren Versuche mit zwei Zeitschritten, [gespiegelter DCT32](measurements/dctmirror/README.md) und [MP2-Tripeln](measurements/bands/README.md) sind Testcode. Die Werte oben beschreiben die Decodierung ohne Audioausgabe. Der 30-Minuten-Test über Arne steht noch aus.

## Bauen und prüfen

In einer Shell mit der Amiga-Cross-Toolchain aus dem [Makefile](Makefile) erzeugt der erste Befehl die Datei `mpega.library`. Die zweite Zeile vergleicht beide Dateien mit dem dokumentierten Stand.

```sh
make -B mpega.library
sha256sum mpega.library mpega_Rudi.library
```

SHA-256 beider ausgelieferten Dateien lautet `0c9aa2e4ec108b2db1dfb080cc44358777d42af88bd00ae7dbdddbfad09d1e83`.

Die [Q16-Prüfungen](measurements/q16/README.md) belegen PCM-Gleichheit zum Vorgänger auf den Testsignalen. Einen separaten Qualitätsvergleich liefert der [FFmpeg-Test](measurements/window16/ffmpeg.txt). Frühere Übergaben und Messungen dokumentieren den jeweiligen Entwicklungsstand.
