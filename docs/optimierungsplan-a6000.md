# A6000 – Optimierungsplan für MP2 und MP3

Stand 21.12.2026 · UniCorn, Core 12900, 99 MHz · [Direktvergleich und Messhistorie](../measurements/README.md)

## Zielerreichung

| Musikclip mit 1.149 Frames | Ausgangspunkt [ed86bf8](../measurements/window16/README.md) | Erstes Ziel | [Q16-Stand](../measurements/q16/README.md) |
|---|---|---|---|
| MP2 | 22,74× in 66 Ticks | ≥ 23× und ≤ 65 Ticks | 25,875× in 58 Ticks |
| MP3 | 15,47× in 97 Ticks | ≥ 16× und ≤ 93 Ticks | 16,312× in 92 Ticks |

Beide Ziele sind erreicht. Die historischen Werte ersetzen keinen direkten A/B-Lauf. Ein absolutes Geschwindigkeitsmaximum ist damit nicht belegt.

## Abgeschlossen

- [x] [Stufenprofil](../measurements/parts/README.md) und [Musikprofil nach Tap 0](../measurements/q16/after/summary.txt) mit Abzug der Leermessung auswerten.
- [x] MP2-Entpacken, MP3-IMDCT, Ringadressierung und Q16-Fenster optimieren. [Ausgeschriebene Filterbank](mp3_filterbank_18_ammx.s) mit der Makrofassung abgleichen.
- [x] PCM-Reihenfolge, Zeitschritte mit [Abstand zwei](../measurements/gap2/README.md) und [kompakte Fassungen](../measurements/compact/README.md) prüfen und verwerfen.
- [x] [DCT32 mit direkt gespiegelten Operanden](../measurements/dctmirror/README.md) testen. MEM-974/975 verbessern sich von 18 auf 15 Takte. Im vollständigen Decoder kehrt sich der Effekt mit der Ladereihenfolge um. Keine Übernahme.
- [x] [MP2-Tripel](../measurements/bands/README.md) getrennt nach Lesepfad und Kanalzuordnung zählen. Einen 9-Bit-Zugriff für drei unabhängige 3-Bit-Werte prüfen.

## Nächste Schritte in Prioritätsreihenfolge

1. **Messbedingungen kontrollieren.** Gleiche Namenslänge und den gemeinsamen Zielpuffer für Zeitmessungen beibehalten. In jedem Lauf zusätzlich Library-Basis, Stream-, Ring- und PCM-Adressen außerhalb des Zeitintervalls protokollieren. Die [erste A/A-Kontrolle](../measurements/control/README.md) ergab bis zu 0,809 % Differenz. Sie mit wechselnder Messreihenfolge und tatsächlichen Codeadressen wiederholen. Erst danach kleine Unterschiede erneut prüfen.
2. **MP2-Entpacken.** Den Neun-Bit-Zugriff mit drei direkten Extraktionen ohne Zusatztabelle testen. Die vorhandenen 40.960 Grenzfälle und den Vergleich der Subbanddaten wiederholen. Mono, Joint Stereo und 22,05 kHz einbeziehen.
3. **MP3.** In der [IMDCT36](../src/mp3_imdct_ammx.s) die gemeinsame Suche nach Schiebweite und letztem aktiven Sechserblock prüfen. Überhang, Start-, Stopp-, kurze und gemischte Blöcke testen. Vor weiteren Spezialpfaden Huffman-Rückfälle, Escape-Werte, Nullen und ±1 bei der Dequantisierung zählen.
4. **Gesamtvergleich.** Die kombinierte Library gegen ed86bf8 in wechselnden Speicherlagen und beiden Ladereihenfolgen messen. Für jede weitere Einzeländerung den aktuellen Q16-Stand als Kontrolle mitführen.
5. **Arne.** Pro Codec 30 Minuten Musik bei Lautstärke 128 pro Kanal. Aussetzer, verlorene Frames und Speicherverbrauch vorher und nachher dokumentieren. RAM-Testdateien entfernen. Die installierte Systembibliothek bleibt unverändert.

## Entscheidung je Variante

- **Korrektheit.** C-Referenz und Assembler müssen bitgleich sein. [Fenstertabelle und Grenzen](../tests/window.py), [819.200 geprüfte Wörter](../tests/filterbank.c), [IMDCT](../tests/imdct.c), Huffman, alle 24 PCM-Vergleiche mit gleicher Rundung und Schutzbereiche prüfen. Gegen FFmpeg alle zehn Signale erneut auswerten. Referenz aus der [Fensterreihe](../measurements/window16/ffmpeg.txt) für MP3-Impulse RMS 31,74 und Spitze 305, MP2-Impulse RMS 14,87 und Spitze 254. Stille muss exakt null bleiben. Bei Abweichung ersten Frame, Kanal und Sample sichern.
- **Hardware.** Vor dem Upload Stack, ABI, Schleifenzähler, Registerbelegung und Opcodes kontrollieren. Neue Kernsequenzen ab der nächsten freien MEM-ID in Harness v5 messen. Je fünf Serien mit 100 Warmups und 100 Messungen unter Forbid(). CCC, IEP1/2/3, BPC, BPW, DCH und DCM sowie IPC und Anton/Bruno/Cesar-Anteile dokumentieren. Nullstände bei Cache- oder Sprungzählern erlauben keine Aussage über die Abwesenheit von Wartezeiten.
- **Durchsatz.** Nach vollständigem Warmup fünf wechselnde AB/BA-Paare mit je drei Läufen pro Variante. Pro Paar die drei CCC-Werte je Variante zum Median zusammenfassen. Für eine belastbare Verbesserung als Arbeitskriterium mindestens vier gewonnene Paare und einen niedrigeren Gesamtmedian auch bei umgekehrter Ladereihenfolge verlangen. Bei unklaren Unterschieden erneut messen. Keine reproduzierbare Verlangsamung beim zweiten Codec übernehmen.
- **Dokumentation.** Binärprüfsummen, Rohprotokolle, verworfene Versuche und kommentierten Assembler mit expandierten Makros sichern. Maschinencode beider Assemblerfassungen vergleichen. Erfolgreiche Ergebnisse in die [68080-Datenbank](https://github.com/Rudi7503/my_crossdev/blob/main/68080-db/46-a6000-audio.md) übernehmen. Einen englischen Beitrag für die [ApolloKnowledgeBase](https://github.com/ApolloTeam-dev/ApolloKnowledgeBase) lokal vorbereiten und erst später veröffentlichen.

## Bereits untersuchte Alternativen

Die Zeigertabelle aus MEM-945 spart gegenüber MEM-938 keine Takte und war im Decoder langsamer. Das Mischen von MACL mit PMULH oder PADDW kostete in MEM-931 und MEM-932 jeweils 43 Takte für 16 Paare. Diese Varianten erst bei einer konkreten neuen Befehlsfolge erneut prüfen. Eine Änderung der Rundung oder Bitbreite erhält eine eigene Qualitätsmessung außerhalb der bitgenauen Geschwindigkeitsrunde.
