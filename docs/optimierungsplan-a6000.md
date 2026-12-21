# A6000 – nächste Optimierungsrunde für MP2 und MP3

Stand 21.12.2026 · UniCorn, Core 12900, 99 MHz · [Decoder ed86bf8](https://github.com/Rudi7503/mpega_Rudi/commit/ed86bf8)

## Messstand der ersten Runde

[Stufenprofil](../measurements/parts/README.md) und [Vergleich der ersten Kandidaten](../measurements/dual/README.md). Die folgende Messlatte beschreibt die Ausgangsversion.

## Ziel und Messlatte

Mehr vollständige Musikframes pro Sekunde bei unveränderter PCM-Ausgabe. Die [16er-Schrittweite](../measurements/window16/README.md) bleibt erhalten. Der folgende Plan beschreibt Versuche. Die Zielwerte sind noch keine Messergebnisse.

| Stereo, 44,1 kHz, 1.149 Frames | Median CCC | Ticks | Echtzeit | Erste Zielmarke |
|---|---:|---:|---:|---|
| [MP3, 128 kbit/s](../measurements/window16/timing-mp3.txt) | 193.418.673 | 97 | 15,47× | mindestens 16×, höchstens 93 Ticks |
| [MP2, 192 kbit/s](../measurements/window16/timing-mp2.txt) | 132.004.453 | 66 | 22,74× | mindestens 23×, höchstens 65 Ticks |

Die Zielmarken beziehen sich auf den bisherigen Musikclip. Eine Übernahme entscheidet sich immer im direkten Vergleich innerhalb derselben Messreihe. Für MP2 zuerst die zuletzt gemessenen 1,33 % zusätzlichen Zyklen zurückgewinnen. Die Schwankung zwischen Messreihen ist dafür zu groß, um nur historische Werte zu vergleichen.

## Reihenfolge der Versuche

1. **Neues Profil erstellen.** [Stufenmessung](../tests/profile.py) mit ed86bf8 und Musik, Sweep, Impulsen und VBR wiederholen. Die [älteren Anteile](../measurements/speed/README.md) von 41,35 % bei MP3 und 49,93 % bei MP2 für die Synthese sind nur ein Ausgangspunkt. DCT32, Ringzugriffe, vier innere Taps, Skalierung, zwölf äußere Taps und PCM-Ausgabe in getrennten Messfassungen untersuchen. Kosten der Zähler mit einer leeren Messung bestimmen. Die unveränderte Library dient zur Zeitmessung des gesamten Decoders.
2. **Gemeinsames Synthesefenster zuerst testen.** In der [ausgeschriebenen Routine](mp3_filterbank_18_ammx.s) die unabhängigen Befehle zwischen Tap 9 und 10 umordnen. Versuch A zieht die ersten Ringzugriffe vor, sobald die benötigten Register frei sind. Versuch B verteilt die skalaren Adressberechnungen auf die AMMX-Gruppen. Den Schutz vor Überlauf beibehalten. Als Vergleich dienen die 29 Takte der isolierten Skalierung in MEM-944 und die Zeit des gesamten Fensters. Bei jedem Versuch den vollständigen Ringzustand prüfen.
3. **DCT32 und Ausgabe.** Zwei unabhängige Produktgruppen abwechselnd berechnen und mit der aktuellen Reihenfolge vergleichen. Danach für den planaren Library-Pfad die Abfrage des Ausgabeabstands aus der Schleife mit 18 Durchläufen ziehen. Den Pfad mit Abstand separat testen. Codegröße und zusätzliche Registerzugriffe protokollieren. Die abwechselnde Rundung der Taps bleibt exakt erhalten.
4. **MP2-Entpacken.** In [mp2_decode.c](../src/mp2_decode.c) zunächst die Anteile gruppierter und ungruppierter Tripel sowie gemeinsamer Stereobänder zählen. Beim häufigsten Fall die innere Kanalschleife durch einen direkten Pfad für ein Ausgabeband ersetzen. Die Reihenfolge der Bitstromzugriffe und die Rundung beim Mono-Mix erhalten. MP2 mit 22,05 kHz und Joint Stereo getrennt prüfen.
5. **MP3 nach neuem Profil priorisieren.** Für Huffman direkte Präfixtreffer, Untertabellen, Escape-Werte und Restbits getrennt zählen. Danach nur die häufigsten Rückfälle optimieren. Für die Dequantisierung Nullwerte und ±1 messen, bevor eine Sonderbehandlung eingebaut wird. In der [IMDCT36](../src/mp3_imdct_ammx.s) prüfen, ob sich die Suche nach dem letzten aktiven Sechserblock mit der Bestimmung der Schiebweite verbinden lässt. Start-, Stopp-, kurze und gemischte Blöcke sowie den Überhang zum nächsten Frame prüfen.
6. **Kombination und Dauerlauf.** Erfolgreiche Einzeländerungen gemeinsam gegen ed86bf8 antreten lassen. Beide Ladereihenfolgen und wechselnde Speicherlagen prüfen. Danach je Codec 30 Minuten Musik über Arne bei Lautstärke 128 pro Kanal. Aussetzer, verlorene Frames und Speicherverbrauch vor und nach dem Lauf dokumentieren. RAM-Testdateien entfernen. Die installierte Systembibliothek bleibt unverändert.

Nach Schritt 1 die Reihenfolge anhand des gemessenen Anteils an der Gesamtlaufzeit aktualisieren. Verbraucht ein Abschnitt 40 % der Zyklen, spart eine Senkung seiner Zyklen um 10 % rechnerisch 4 % im gesamten Decoder. Die Einsparung anschließend tatsächlich messen.

## Entscheidung je Variante

- **Korrektheit.** C-Referenz und Assembler müssen bitgleich sein. [Fenstertabelle und Grenzen](../tests/window.py), [204.800 Filterbankwerte](../tests/filterbank.c), [IMDCT](../tests/imdct.c), Huffman, alle 22 PCM-Vergleiche mit gleicher Rundung und Schutzbereiche prüfen. Gegen FFmpeg alle zehn Signale erneut auswerten. MP3-Impulse derzeit RMS 31,74 und Spitze 305, MP2-Impulse RMS 14,87 und Spitze 254. Stille muss exakt null bleiben. Bei Abweichung ersten Frame, Kanal und Sample sichern.
- **Hardware.** Vor dem Upload Stack, ABI, Schleifenzähler, Registerbelegung und Opcodes kontrollieren. Neue Kernsequenzen ab der nächsten freien MEM-ID in Harness v5 messen. Je fünf Serien mit 100 Warmups und 100 Messungen unter Forbid(). CCC, IEP1/2/3, BPC, BPW, DCH und DCM sowie IPC und Anton/Bruno/Cesar-Anteile dokumentieren. Nullstände bei Cache- oder Sprungzählern erlauben keine Aussage über die Abwesenheit von Wartezeiten.
- **Durchsatz.** Nach vollständigem Warmup fünf wechselnde AB/BA-Paare mit je drei Läufen pro Variante. Pro Paar die drei CCC-Werte je Variante zum Median zusammenfassen. Für eine belastbare Verbesserung als Arbeitskriterium mindestens vier gewonnene Paare und einen niedrigeren Gesamtmedian auch bei umgekehrter Ladereihenfolge verlangen. Bei unklaren Unterschieden erneut messen. Keine reproduzierbare Verlangsamung beim zweiten Codec übernehmen.
- **Dokumentation.** Binärprüfsummen, Rohprotokolle, verworfene Versuche und kommentierten Assembler mit expandierten Makros sichern. Maschinencode beider Assemblerfassungen vergleichen. Erfolgreiche Ergebnisse in die [68080-Datenbank](https://github.com/Rudi7503/my_crossdev/blob/main/68080-db/46-a6000-audio.md) übernehmen. Einen englischen Beitrag für die [ApolloKnowledgeBase](https://github.com/ApolloTeam-dev/ApolloKnowledgeBase) lokal vorbereiten und erst später veröffentlichen.

## Bereits untersuchte Alternativen

Die Zeigertabelle aus MEM-945 spart gegenüber MEM-938 keine Takte und war im Decoder langsamer. Das Mischen von MACL mit PMULH oder PADDW kostete in MEM-931 und MEM-932 jeweils 43 Takte für 16 Paare. Diese Varianten erst bei einer konkreten neuen Befehlsfolge erneut prüfen. Eine Änderung der Rundung oder Bitbreite erhält eine eigene Qualitätsmessung außerhalb der bitgenauen Geschwindigkeitsrunde.
