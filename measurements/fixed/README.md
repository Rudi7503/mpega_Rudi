# DCT32 und MP2 bei fester Speicherbelegung

22.12.2026 · A6000 UniCorn, Core 12900 bei 99 MHz · [Treiber](../../tests/fixed.c) · [Prüfung](../../tests/fixed.py) · [Zähler und Paarwerte](summary.txt)

## Direkte Spiegelung der DCT32

Die [erste Messung mit zwei Libraries](../dctmirror/README.md) wechselte das Vorzeichen beim Tausch der Ladereihenfolge. In diesem Versuch bleibt die ganze Testbibliothek geladen. A verwendet die Filterbank aus 5358ec4 und B die [direkte Spiegelung](../dctmirror/filterbank-expanded.s). Der [Build](../../tests/build-fixed.py) prüft beide Maschinencodeblöcke gegen die jeweiligen Objektdateien und gelinkten Bibliotheken. Alle 3.616 bzw. 3.600 Bytes müssen übereinstimmen.

| Musik | Codeadresse | A Median CCC | B Median CCC | Änderung B | B gewinnt |
|---|---|---:|---:|---:|---:|
| [MP2](mp2-0-5.txt) | $26a19fc0 | 115.880.038 | 115.621.526 | −0,223 % | 5/5 |
| [MP2](mp2-1-5.txt) | $26a1a000 | 115.568.614 | 115.287.530 | −0,243 % | 5/5 |
| [MP3](mp3-0-5.txt) | $26a19fc0 | 204.234.958 | 204.017.450 | −0,106 % | 4/5 |
| [MP3](mp3-1-5.txt) | $26a1a000 | 203.961.537 | 203.794.346 | −0,082 % | 4/5 |

**18 von 20 Paaren für B.** Ein MP3-Paar an der zweiten Position geht um nur 436 Takte verloren. Bei 50 Hz bleibt der Median innerhalb jedes Vergleichs gleich (MP2 58 und MP3 103 Ticks). Der [einzelne Probelauf](mp2-0-1.txt) ist in der Tabelle nicht enthalten.

## Was konstant bleibt

- Eine private Testbibliothek bedient genau einen aktiven Stream. [Der Testvektor](../../tests/fixed-slot.h) wählt zwischen zwei eingebetteten, positionsunabhängigen Fassungen. Er kopiert nur bei geschlossenem Stream in den eigenen, auf 64 Byte ausgerichteten Bereich, vergleicht die Bytes und ruft CacheClearU auf. Die zweite Lage beginnt 64 Byte später. Die 16 Füllbytes von B liegen hinter den Konstanten.
- Die Zeilen `warm` enthalten Paar, Variante und die vier Adressen für Code, Stream, Ring und linken PCM-Puffer in Hexadezimaldarstellung. Der Ring folgt aus dem Offset von V_delay im eingebetteten Stream. Beim Öffnen jedes Streams prüft der Treiber zusätzlich die Handle-Adresse. Die Auswertung verwirft innerhalb einer Datei jeden Wechsel. Zwischen Aufrufen kann sich der PCM-Puffer verschieben.
- Nach dem Referenzlauf A folgen pro Position fünf Paare mit wechselnder Reihenfolge. Position 0 beginnt mit AB, Position 1 mit BA. Jeder Wechsel hat einen eigenen vollständigen Warmup mit PCM-Vergleich und Schutzwörtern. Die 1.149 Stereo-Frames zu 1.152 Samples pro Kanal belegen 5.294.592 Byte. Beide Clips kommen mit 44,1 kHz aus RAM, MP2 mit 192 und MP3 mit 128 kbit/s.
- Pro Variante und Paar folgen drei vollständige Zeitmessungen. Die `run`-Zeilen enthalten Paar, Variante, Durchgang, Ticks, CCC, IEP1/2/3, BPC, BPW, DCH und DCM. Die Tabelle verwendet je 15 Zeitmessungen pro Variante. Ein Paar zählt nach dem Median der jeweiligen drei Läufe. Die [Auswertung](summary.txt) enthält IPC und die Anteile von Anton, Bruno und Cesar. Die Nullwerte von Cache- und Sprungzählern schließen Wartezeiten nicht aus.

Der Test misst die vollständige Dekodierung mit einem indirekten Filterbankaufruf und einem statischen Stream. Die ausgelieferte Library verwendet einen direkten Aufruf und dynamischen Speicher. Die Messung belegt den Effekt unter den hier geprüften Bedingungen. Sie begründet keinen neuen absoluten Echtzeitrekord.

## Gegenprobe mit identischem Code

Der [A/A-Build](../../tests/build-fixed-control.py) setzt in beide Plätze das vollständige Binärabbild von A ein. Die Programme bleiben gleich groß. Die [Auswertung](control/summary.txt) ergibt bei [MP2](control/mp2-0-5.txt) +0,042 % und bei [MP3](control/mp3-1-5.txt) +0,072 % für den zweiten Testplatz. Die Einzelpaare reichen von −0,045 bis +0,125 % bei MP2 und von −0,015 bis +0,085 % bei MP3. Die Gegenprobe ist eine eigene Messung an anderen absoluten Adressen. Sie liefert keine feste Fehlergrenze und wird nicht vom A/B-Wert abgezogen.

Die DCT32 spart rechnerisch 2,61–2,84 ms bei MP2 und 1,69–2,20 ms bei MP3 für rund 30 Sekunden Musik (Differenz der CCC-Mediane geteilt durch 99 MHz). Besonders bei MP3 ist der Unterschied klein gegenüber der beobachteten Streuung. Die [vorherige Prüfung mit separaten Libraries](../dctmirror/README.md) zeigte keinen stabilen Vorteil in beiden Ladereihenfolgen. Daher bleibt die ausgelieferte Filterbank unverändert.

## MP2 – ein 9-Bit-Zugriff für drei unabhängige Werte

Der [separate Testbuild](../../tests/build-fixed-u3.py) hält die Q16-Filterbank und den Entpackcode unverändert. Vor dem Öffnen des Streams wird für Quantisierungsklasse 3 entweder kein Tabellenzeiger gesetzt (drei einzelne Lesezugriffe) oder eine 2.048-Byte-Tabelle aktiviert (ein Zugriff auf neun Bits). Der zweite Fall nutzt den schon vorhandenen Tabellenpfad. Beide Seiten verwenden denselben Build mit derselben zusätzlichen Speicherbelegung.

| Musik | Codeadresse der Filterbank | A Median CCC | B Median CCC | Änderung B | B gewinnt |
|---|---|---:|---:|---:|---:|
| [MP2](u3/mp2-0-5.txt) | $26a100c0 | 116.833.411 | 114.619.516 | −1,895 % | 5/5 |
| [MP2](u3/mp2-1-5.txt) | $26a10100 | 116.777.510 | 114.566.545 | −1,893 % | 5/5 |

Die [beiden Reihen](u3/summary.txt) zeigen jeweils 59 auf 58 Ticks und rund 22,3 ms weniger Rechenzeit für 30 Sekunden Musik. Das entspricht rund 0,075 Prozentpunkten CPU-Zeit bei einfacher Echtzeitwiedergabe ohne Ausgabetreiber. Die [Bitbreiten](../bands/triplets.txt) unterscheiden sich je nach Eingabe. Das Ergebnis gilt für den getesteten Musikclip. Die frühere Messung mit zwei separaten Bibliotheken fiel uneinheitlich aus. Der Kandidat bleibt als Patch verfügbar.

## Reproduktion

Die Cross-Toolchain aus dem Makefile, die Git-Historie ab 5358ec4 und die lokalen Testclips werden benötigt.

```sh
bash tests/build-dct.sh
bash tests/build-u3.sh
python3 tests/build-fixed.py
python3 tests/build-fixed-control.py
python3 tests/build-fixed-u3.py
python3 tests/fixed.py
python3 tests/fixed.py measurements/fixed/control
python3 tests/fixed.py measurements/fixed/u3
```

Die letzten drei Befehle lesen die Protokolle. Für Hardwareläufe mit der amiagent-Konfiguration aus tests/run.py nacheinander `python3 tests/run-fixed.py fixed build/repeat/fixed` und entsprechend `control` und `u3` mit neuen gleichnamigen Zielordnern ausführen. Die Testbibliotheken gehören ausschließlich ins RAM. Der Runner prüft den Core, bestehende Dateinamen und die übertragenen Bytes. Er entfernt seine Testdateien am Ende.

[SHA-256 der Testprogramme](sha256.txt) · [Hardware-Runner](../../tests/run-fixed.py)
