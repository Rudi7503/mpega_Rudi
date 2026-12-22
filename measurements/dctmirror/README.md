# DCT32 – direkte Spiegelung der oberen Gruppen

21.12.2026 · A6000 UniCorn, Core 12900, 99 MHz · [Patch gegen 5358ec4](dct.patch) · [Lesefassung mit aufgelösten Makros](filterbank-expanded.s)

**Die isolierte Folge ist schneller. Die Änderung bleibt ein Versuch.** Der [Folgetest mit fester Speicherbelegung](../fixed/README.md) vom 22.12.2026 zeigt bei identischen Adressen 18 Siege in 20 Paaren. Der komplette Decoder mit zwei separat geladenen Libraries zeigt bei vertauschter Ladereihenfolge keinen stabilen Vorteil. Die Zeitwerte der ersten Reihe hängen stark davon ab, welcher Testplatz die Variante enthält.

## Zwei Permutationen weniger

Für vier Werte sei R die Umkehr der Wortreihenfolge. Für die Eingangsgruppen 8–11 und 12–15 berechnet die bisherige Fassung `R(x + R(y))`. Das Ergebnis ist `R(x) + y`. Die neue Fassung spiegelt daher gleich den ersten Operanden und lässt die spätere Umkehr von E6 und E7 weg. Bei der Differenz entsteht `R(x) − y`. Für die folgenden Produkte wählen die VPERM aus E2 und E3 deshalb Wort 3, 2, 1, 0 in dieser Reihenfolge. Koeffizienten, Reihenfolge der PMULH, Rundung, Stack und Ringfenster bleiben unverändert.

Der [symbolische Host-Test](../../tests/dctmirror.py) vergleicht die linearen Ausdrücke für alle 384 Produktoperanden mit je 32 Eingangskoeffizienten modulo 65536. Das Objekt der ausgeschriebenen Fassung ist bytegleich mit dem Makroobjekt. Der Code schrumpft um 16 auf 3.600 Byte. Pro Musiklauf entfallen rechnerisch 1.149 × 36 × 2 × 2 = 165.456 VPERM.

Im [Harness v5](https://github.com/Rudi7503/my_crossdev/blob/main/68080-db/46-a6000-audio.md) benötigt der isolierte Ausschnitt MEM-974 durchgehend 18 Takte und MEM-975 15 Takte. Je Folge fünf Serien mit je 100 Warmups und 100 Zeitmessungen. Die Adressrechnung der Fensterung und die spätere Wortauswahl fehlen in diesem Ausschnitt.

## Vollständiger Decoder

1. [Erste Reihe](summary.txt) mit A als audbase.library und B als mpega.library. B gewinnt alle 20 Paare, bei MP2 um 2,80–2,89 % und bei MP3 um 5,12–5,28 % im Gesamtmedian. Das ist kein belastbarer Gewinn der Spiegelung.
2. Rollentausch mit neuen Dateien unter denselben Namen. B gewinnt wieder in [MP2](swap-audrelease-mp2.txt) und [MP3](swap-audrelease-mp3.txt), ebenso in umgekehrter Ladereihenfolge bei [MP2](swap-audreverse-mp2.txt) und [MP3](swap-audreverse-mp3.txt). In diesem Kurztest wurde die Identität der tatsächlich geladenen Bibliotheken nach dem Dateitausch nicht überprüft. Der Test trennt Residenz, Lage im Speicher und Zielpuffer nicht.
3. [Kontrollreihe](matched/summary.txt) mit gleich langen Namen dct0a.library und dct0b.library. A ist der unveränderte Decoder 5358ec4, B die direkte Spiegelung. Nur der Name wird im jeweiligen Binärabbild ersetzt. Der Treiber prüft beide geladenen Namen, verwendet beim PCM-Vergleich weiterhin unabhängige Puffer mit Schutzwörtern und während der Zeitmessung denselben Zielpuffer. Vor jedem Aufruf wird mit `Avail FLUSH` versucht, unbenutzte Bibliotheken zu entladen. Speicheradressen wurden nicht erfasst.

Jeweils 1.149 Stereo-Frames aus RAM, 44,1 kHz, MP2 192 und MP3 128 kbit/s. Jeder Aufruf beginnt mit einem vollständigen PCM-Vergleich. Pro Ladereihenfolge je 2 + 2 + 1 Paare AB/BA/AB/BA/AB mit je drei Läufen pro Variante. Für die Entscheidung zählen beide Ladereihenfolgen getrennt.

| Kontrollreihe | A Median CCC | B Median CCC | Änderung B | B gewinnt |
|---|---:|---:|---:|---:|
| MP2 normal | 119.326.304 | 115.009.647 | −3,62 % | 5/5 |
| MP2 umgekehrt | 115.344.737 | 119.144.289 | +3,29 % | 1/5 |
| MP3 normal | 192.123.227 | 183.938.227 | −4,26 % | 5/5 |
| MP3 umgekehrt | 184.231.785 | 191.965.934 | +4,20 % | 1/5 |

In den ersten zwei Paaren je Reihenfolge bleiben die Unterschiede unter 0,6 %. Bei den letzten drei Paaren gewinnt jeweils die später geladene Bibliothek deutlich. B erreicht in umgekehrter Reihenfolge für keinen Codec vier Siege und einen niedrigeren Median. Die Zähler DCH, DCM, BPC, BPW und Cesar zeigen null. Eine bestimmte Cache-Ursache ist damit nicht belegt. Ein belastbarer Folgetest muss die Ladeadressen und die Lage der Streamdaten je Durchgang erfassen und beide Varianten in vergleichbaren Speicherlagen messen.

## Korrektheit

- [C-Referenz](reference.txt) für 512 Fälle mit 819.200 geprüften Wörtern und [Huffman](huffman.txt) für 162.880 Symbole bestanden. Alle 24 PCM-Vergleiche mit der bisherigen Library waren bitgleich.
- [Zehn PCM-Aufzeichnungen beim Rollentausch](ffmpeg.txt) stimmen mit der früheren window16-Ausgabe überein. Die Aufzeichnung stammt jeweils aus Testplatz B nach dem vollständigen A/B-Vergleich. Die Abweichungen zur unabhängigen FFmpeg-Referenz bleiben erhalten, bei MP3-Impulsen RMS 31,74 und Spitze 305. Stille ist exakt null.

## Wiederholung

```sh
bash tests/build-dct.sh
python3 tests/dctmirror.py
python3 tests/build-balanced.py
python3 tests/dual.py measurements/dctmirror
python3 tests/dual.py measurements/dctmirror/matched
```

Die letzten beiden Befehle werten gespeicherte Protokolle aus. Auf der Hardware beide dct0-Bibliotheken aus build/dct-test, die Programme build/dctnormal und build/dctreverse sowie die lokalen Musikdateien ins RAM laden. Je Aufruf beispielsweise `RAM:dctnormal RAM:audsong.mp2 1149 0 2` ausführen. Beim dritten Aufruf die letzte Zahl auf 1 setzen. Für die nächste getrennte Variante zunächst die Testbibliotheken schließen und entladen. Anschließend die eigenen RAM-Dateien entfernen.

Der [Testtreiber für neue Aufzeichnungen](../../tests/run-balanced.py) verwendet die Verbindungsvariablen von tests/run.py. Nach dem Build mit `python3 tests/run-balanced.py dctmirror build/repeat/matched` ausführen. Er wiederholt vor den Musikläufen auch die Einzelprüfungen. Mit `python3 tests/dual.py build/repeat/matched` die Musikläufe auswerten. Die ursprüngliche Kontrollreihe enthält nur die Musikläufe mit PCM-Warmup.
