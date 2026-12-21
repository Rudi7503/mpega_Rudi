# MP2- und MP3-Optimierungen auf dem A6000

Stand 21.12.2026 · [Library und Build](README.md) · [Messreihen](measurements/README.md) · [Plan](docs/optimierungsplan-a6000.md)

## Wo die Rechenzeit bleibt

Im [Musikprofil nach der Q16-Änderung](measurements/q16/after/summary.txt) benötigt die Synthese 55,16 % der MP2-Zeit und 36,09 % der MP3-Zeit. Bei MP2 folgen 42,22 % für das Entpacken. Bei MP3 entfallen 23,17 % auf die IMDCT, 16,48 % auf Dequantisierung und Antialiasing sowie 15,98 % auf Huffman.

Innerhalb der Filterbank kosten die zwölf Q16-Taps 40,90 % bei MP2 und 41,77 % bei MP3. Die DCT32 beansprucht 32,56 % bzw. 31,27 %. Die Anteile beziehen sich auf die Filterbank. Für die gesamte MP3-Decodierung ergeben sich für Q16 näherungsweise 0,3609 × 0,4177 ≈ 15,1 %. Die instrumentierten Teilmessungen dienen der Priorisierung. Die Freigabe erfolgt am vollständigen Decoder ohne Profilzähler im Rechenkern.

## Vom Bitstrom zur Synthese

- [MP2](src/mp2_decode.c) verarbeitet aktive Bänder und vorberechnete Gruppencodes. Unabhängige Kanäle liefern direkt Q12. Gemeinsame Stereobänder behalten getrennte Skalenfaktoren. Der Mono-Mix mittelt mit Q16-Präzision vor der Reduktion.
- [MP3-Huffman](src/mp3_huffman.c) nutzt eine 9-Bit-Tabelle mit vorzeichenbehafteten Treffern. Der [kombinierte Pfad](src/mp3_huffman_dequant.c) und die [Synthese](src/mp3_synth.c) vermeiden unnötige Arbeit in inaktiven Bereichen.
- Die [IMDCT36](src/mp3_imdct_ammx.s) prüft beim Packen den Wertebereich für Q14 und weicht bei Bedarf auf Q12 oder Q10 aus. Der letzte aktive Sechserblock begrenzt die Arbeit auf 6, 12 oder 18 Eingänge. Fünf Summen beginnen direkt mit dem ersten Produkt. Beim Überlappen und Fenstern kommt MACL zum Einsatz.

## Gemeinsame Filterbank

[Assemblerquelle](src/mp3_dct32_ammx.s) · [Kommentierter Code ohne Makros](docs/mp3_filterbank_18_ammx.s) · [C-Referenz](tests/filterbank.c)

Pro Aufruf verarbeitet die Routine 18 Zeitschritte eines Kanals. Die DCT32 zerlegt 32 Q12-Werte in gerade und ungerade Anteile und kombiniert sie mit PADDW und PSUBW. Der Ring fasst 1.024 Wörter pro Kanal.

| Register | Aufgabe während der Fensterung |
|---|---|
| a5, a6, d7 | Eingang, Ausgang und Zeitschleife |
| d0, d3, d5 | Ringposition in Bytes, nächster Offset relativ zu a2 und Maske 2047 |
| d1, d2 | Wechselnde Schritte von 192 und 64 Bytes |
| E8–E15 | Acht Vektoren mit je vier Teilsummen |
| E16–E23 | Die gerade erzeugten 32 Ringwörter für Tap 0 |

1. Für Tap `i` und Ausgang `j` gilt der Wortindex `(pos + 64*i + 32*(i&1) + j) & 1023`. Die Stores bleiben für spätere Zeitschritte erforderlich.
2. Die inneren Taps 6 bis 9 arbeiten mit negierten Q14-Koeffizienten. Vor der Multiplikation mit −4 wird auf ±4096 begrenzt.
3. Die Q16-Taps folgen in der Reihenfolge 10 bis 15 und 0 bis 5. Das Vorzeichen folgt `(i & 2) ? -1 : 1`. PMULH liefert das hohe Wort jedes vorzeichenbehafteten Produkts. PADDW addiert mit 16 Bit. Ein MACL mit späterer gemeinsamer Verschiebung würde die verworfenen Bits anders behandeln.
4. Tap 0 liest E16–E23 direkt. Währenddessen entsteht die Adresse für Tap 1 aus `(d0 + 192) & 2047`. Pro Stereo-Musiktest entfallen 1.149 × 36 × 2 × 8 = 661.824 LOAD-Befehle. Die Zahl der Buszugriffe bleibt unbekannt.
5. Der planare Library-Pfad begrenzt auf −2048 bis 2047, skaliert mit MULLW um Faktor 16 und speichert acht Vektoren. Damit liegt PCM zwischen −32768 und 32752. Der Pfad mit größerem Ausgabeabstand begrenzt nach dem Verschieben.

## Reproduzieren

C mit GCC 6.5 für 68020/68881 bauen (`-O2 -m68020 -m68881 -ffast-math -fomit-frame-pointer -noixemul` plus Library-Optionen), Assembler mit vasm `-Fhunk -m68080 -opt-speed`. Für diesen GCC kein `-m68080 -O2` bei C verwenden.

```sh
bash tests/build-q16.sh --profiles
python3 tests/dual.py measurements/q16
python3 tests/q16.py
python3 tests/profile_report.py measurements/q16/after
python3 tests/gap2.py --compact
```

Der Build braucht die Git-Historie für den Vergleich mit `64a20dd`. Die Python-Befehle werten gespeicherte Protokolle aus. Für neue Zeitmessungen werden die lokalen Musikclips und die Zielhardware benötigt.

Der [frühere Bericht](https://github.com/Rudi7503/mpega_Rudi/blob/7f3c67c/OPTIMIZATION_DOC.md) verwendete BFLYw und einen anderen Datenstrom. Seine 21,95× aus dem besten von drei Läufen sind mit dem heutigen Median nicht direkt vergleichbar.
