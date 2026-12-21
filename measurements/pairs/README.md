# A6000 – MP3-IMDCT36 mit Paarzähler

Core 12900, 99 MHz. A ist 2f2ddf9 mit dem internen Namen audbase.library. B ändert nur [mp3_imdct_ammx.s](../../src/mp3_imdct_ammx.s). Beide Bibliotheken wurden aus RAM geladen. SHA-256 der beiden ausgelieferten Kopien von B ist `684e7b3886d8dbd3aabb0f2aaaef04402cbc995d95aa102a985adcac07eca5ec`.

## Warum die Rechnung gleich bleibt

Für das erste Eingangswort schreibt PMULH die fünf Vektoren direkt in e8 bis e12. Jede bisherige Addition zu null ergab dasselbe 16-Bit-Wort. Ab dem zweiten Eingangswort bleiben Reihenfolge und Vorzeichen erhalten. Das ist für die Rundung bei negierten Tabellenwerten wichtig.

Der Zähler d2 startet mit 2, 5 oder 8. SUBQ nach dem ersten Paar beendet die Berechnung bei negativem Ergebnis. DBRA nach dem zweiten Paar dekrementiert das untere Wort und springt nur bei weiteren Paaren zurück. So verarbeitet die Schleife genau 6, 12 oder 18 Wörter. Der letzte LOAD darf weiter zwei gepolsterte Wörter lesen. Deren zehn Produkte und zehn Additionen bzw. Subtraktionen entfallen. Stack, Registererhalt und Fensterung bleiben gleich.

## Musikmessung

1.149 Frames MP3, 44,1 kHz Stereo. Die beiden Ladereihenfolgen liefern jeweils fünf Paare AB/BA/AB/BA/AB mit je drei Durchgängen pro Variante. Die Aufteilung auf 2 + 2 + 1 Paare hält die Aufrufe kurz. Jeder beginnt mit einem vollständigen PCM-Vergleich als Warmup. Der Zeitvergleich verwendet die Bibliotheken ohne Profilcode.

| zuerst geladen | Ticks Min/Median/Max A → B | Median CCC A → B | Änderung | Echtzeit A → B |
|---|---|---|---:|---|
| A | 94/94/95 → 92/93/93 | 187128752 → 184568963 | −1,37 % | 15,965× → 16,137× |
| B | 94/94/95 → 92/93/93 | 186940241 → 184437012 | −1,34 % | 15,965× → 16,137× |

B gewinnt alle zehn Vergleiche der CCC-Dreiermediane. Der IPC steigt von 1,058 auf 1,067 bei A zuerst und von 1,059 auf 1,068 bei B zuerst. Anton/Bruno verschieben sich in beiden Fällen von 83,26/16,74 auf 83,14/16,86 %. Die Zahl der auf Anton ausgeführten Befehle sinkt. Cesar, BPC, BPW, DCH und DCM zeigen null. Der Durchsatz gilt für diesen Clip und diese Hardware.

## Kontrolle und Wiederholung

1. Mit `bash tests/build-pairs.sh` bauen. build/pairs/prev/mpega.library als RAM:audbase.library, build/pairs/alt/mpega.library als RAM:mpega.library ablegen. Testprogramme und lokale Eingaben in RAM kopieren.
2. `RAM:audimdct`, `RAM:audbank` und `RAM:audhuff` prüfen IMDCT36, Filterbank und Huffman. Der [C-Vergleich](../../tests/imdct.c) erfasst Ausgaben und Überlappungswerte. Für den PCM-Vergleich z. B. `RAM:audrelease RAM:audpulse.mp3 78 0 0` verwenden. Das vorletzte Argument 1 erzwingt Mono.
3. `RAM:audrelease RAM:audsong.mp3 1149 0 2` zweimal, dann mit einem Paar ausführen und mit audreverse wiederholen. Die [Auswertung](summary.txt) entsteht mit `python tests/dual.py measurements/pairs`. Je Zeile stehen nach den Ticks und CCC die Echtzeit, IEP1/2/3, IPC, Pipelineanteile und vier weitere Zähler. Die vollständigen Zähler stehen in den sechs .log.txt-Dateien.
4. Die 24 direkten PCM-Vergleiche decken MP2 und MP3 ab. Zehn zusätzliche PCM-Ausgaben stimmen über 12.918.528 Bytes mit den [gesicherten Fensteraufnahmen](../window16/README.md) überein. Das schließt den [MP3-Impuls](pcm-audpulse.mp3.txt) ein. Bestehende Unterschiede zu FFmpeg bleiben erhalten. Nur MP3 wurde erneut auf Durchsatz gemessen.

## Profil nach der Änderung

Das [separate Profil](after/summary.txt) zeigt 22,94 % IMDCT und 36,95 % Synthese. Innerhalb der Filterbank kosten die äußeren Q16-Taps 41,08 %, die DCT32 30,91 %. Die unterschiedlichen Nenner verhindern eine direkte Addition dieser Anteile. Das Profil enthält Messcode und dient nur zur Lokalisierung der Rechenzeit.
