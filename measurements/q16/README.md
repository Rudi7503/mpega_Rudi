# Q16-Fenster der MP2/MP3-Filterbank auf dem A6000

Core 12900, 99 MHz. A ist 64a20dd mit dem internen Namen audbase.library. B ändert nur die [AMMX-Filterbank](../../src/mp3_dct32_ammx.s). Die [kommentierte Fassung mit ausgeschriebenen Makros](filterbank-expanded.s) erzeugt dieselbe Objektdatei wie B. SHA-256 der ausgelieferten Bibliothek ist `0c9aa2e4ec108b2db1dfb080cc44358777d42af88bd00ae7dbdddbfad09d1e83`.

## Wegfall von acht Lesezugriffen

Die [C-Referenz](../../tests/filterbank.c) liest für Tap i und Ausgang j das Ringwort `(pos + 64*i + 32*(i&1) + j) & 1023`. Für i = 0 sind das genau die 32 gerade erzeugten Wörter. Die VPERM-Befehle schreiben sie direkt in E16 bis E23. Die Stores bleiben erhalten, weil spätere Zeitschritte dieselben Wörter benötigen. Bis einschließlich Tap 15 ändern DCT-Verteilung und Fensterung diese acht Register nach ihrer jeweiligen Belegung nicht mehr.

Tap 15 braucht keinen Folgezeiger. Bei Tap 0 nehmen acht PMULH die Daten aus den Registern. Parallel dazu berechnet die CPU aus d0 den Offset für Tap 1 mit `(d0 + 192) & 2047` in Bytes. Der Koeffizientenzeiger läuft unverändert weiter. Produktreihenfolge, Rundung, Skalierung und Sättigung bleiben gleich. Bei 1.149 Frames mit 36 Zeitschritten und zwei Kanälen entfallen rechnerisch 661.824 LOAD-Befehle. Die tatsächliche Zahl der Buszugriffe lässt sich daraus nicht ableiten.

## Uninstrumentierte Musikmessung

1.149 Frames, 44,1 kHz Stereo aus RAM. Je Ladereihenfolge fünf Paare AB/BA/AB/BA/AB mit je drei Durchgängen pro Variante. Drei Aufrufe mit 2 + 2 + 1 Paaren beginnen jeweils mit einem vollständigen PCM-Vergleich als Warmup. Die [Auswertung](summary.txt) enthält Mediane und paarweise Änderungen. Bei 50 Hz entspricht ein Tick 20 ms. Für kleine Unterschiede sind die CPU-Zyklen aussagekräftiger.

| Format, zuerst geladen | Ticks Min/Median/Max A → B | Median CCC A → B | Änderung | Echtzeit A → B |
|---|---|---|---:|---|
| MP2 A | 58/58/59 → 58/58/58 | 116009492 → 115449054 | −0,48% | 25,875× → 25,875× |
| MP2 B | 58/58/59 → 58/58/59 | 116004420 → 115399431 | −0,52% | 25,875× → 25,875× |
| MP3 A | 92/93/93 → 92/92/93 | 184123348 → 183462523 | −0,36% | 16,137× → 16,312× |
| MP3 B | 92/93/93 → 92/92/93 | 184057087 → 183485343 | −0,31% | 16,137× → 16,312× |

B gewinnt alle 20 Vergleiche der Zyklusmediane. Die 24 direkten PCM-Vergleiche mit A waren bitgleich. MP2 bleibt bei 58 Ticks, MP3 sinkt von 93 auf 92. Der IPC liegt bei MP2 jeweils bei 1,032 und bei MP3 zwischen 1,064 und 1,065. Der Bruno-Anteil sinkt bei MP2 von 13,78 auf 13,58 % und bei MP3 von 16,97 auf 16,88 %. Cesar, BPC, BPW, DCH und DCM zeigten null. Die zwölf .log.txt-Dateien enthalten die Rohdaten.

## Zwölf Q16-Taps im Decoder

| Format | Median CCC A → B | Änderung | IPC A → B | Anton/Bruno/Cesar in % A → B |
|---|---|---|---|---|
| MP2 | 26.788.064 → 26.449.290 | −1,26 % | 0,996 → 0,982 | 93,18/6,82/0 → 94,28/5,72/0 |
| MP3 | 27.687.940 → 27.312.142 | −1,36 % | 0,963 → 0,952 | 93,25/6,75/0 → 94,28/5,72/0 |

Der Q16-Abschnitt gewinnt alle sechs Profilpaare. Beide aktiven Pipelines führen weniger Befehle aus. Der niedrigere IPC geht mit einer kürzeren Laufzeit einher. Der separate Anteilstest ordnet Q16 noch 40,90 % der Filterbankzeit bei MP2 und 41,77 % bei MP3 zu.

## Wiederholen

1. Im Decoderverzeichnis `bash tests/build-q16.sh --profiles` ausführen. Der Build vergleicht auch die beiden Assemblerobjekte. Ohne `--profiles` werden nur die Vergleichsbibliotheken und Testprogramme gebaut.
2. build/q16/prev/mpega.library als RAM:audbase.library, build/q16/alt/mpega.library als RAM:mpega.library verwenden. RAM:audbank und RAM:audhuff prüfen die [Filterbank](reference.txt) und [Huffman](huffman.txt). Die Filterbankprüfung umfasst alle geraden Adressen modulo acht, 16 Ringpositionen, zwei Ausgabeabstände und Schutzwörter.
3. Pro Eingabe z. B. `RAM:audrelease RAM:audpulse.mp3 78 0 0` mit passender Framezahl und Mono-Flag starten. Für den Durchsatz `RAM:audrelease RAM:audsong.mp2 1149 0 2` zweimal, dann mit einem Paar. Mit audreverse und MP3 wiederholen. Die Aufnahmen liegen lokal. `python tests/dual.py measurements/q16` prüft die Protokolle.
4. Für das [Q16-Profil](parts/summary.txt) die jeweilige build/q16/{prev,alt}/build/audparts.library als RAM:audparts.library mit RAM:audstages verwenden. Jeweils `RAM:audstages RAM:audsong.mp2 parts` und entsprechend MP3 starten. Zwischen den Versionen die Bibliothek freigeben. Die Folge AB/BA/AB ergibt drei Messwerte je Variante nach je einem vollständigen Warmup. `python tests/q16.py` zieht von Zeile 4 jeweils die leere Messklammer aus Zeile 6 ab. Die [Stufenanteile](after/summary.txt) stammen aus einem weiteren Lauf mit B. Die Messinstrumentierung beeinflusst das Timing, daher entscheiden die obigen Durchsatzmessungen ohne Profilcode.
