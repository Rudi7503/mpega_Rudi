# MP2 – Häufigkeit aktiver Tripel

[Zählung](triplets.txt) im Host-Build vom 21.12.2026 mit nativer Kanalzahl. Der [Test](../../tests/count-bands.py) instrumentiert eine Kopie von mp2_decode.c. Er zählt einmal je aktivem Band und Tripel. Gemeinsame Stereobänder lesen einen Code für zwei Kanäle. Der zweite Aufruf für erzwungenes Mono bleibt ungezählt. Die Werte sind Häufigkeiten, keine Zyklusanteile.

Im Musikclip finden sich 479.892 unabhängige Tripel, davon 265.800 ungruppierte (55,39 %) und 214.092 gruppierte (44,61 %). Gemeinsame Bänder fehlen hier. Die Joint-Stereo-Datei enthält 768 gemeinsame Tripel und bleibt als separate Kontrolle wichtig.

- **g10** kommt 175.380-mal vor. Hier liefert bereits ein einzelner zehn Bit breiter Tabellenindex drei Werte.
- **u3** kommt 151.488-mal vor. Pro Tripel werden drei Werte zu je drei Bit gelesen. Der [Kandidat](u3.patch) liest die neun Bits gemeinsam und verwendet eine zusätzliche Tabelle.
- Für u4 und u5 passen ebenfalls drei Werte in 16 Bit. Für u7 braucht ein Tripel 21 Bit. Der Leser füllt je Aufruf höchstens 16 Bit nach.

Mit lokalen Testclips im Decoderverzeichnis zuerst `bash tests/check-bands.sh` und dann `python3 tests/count-bands.py` ausführen. Die Host-Gegenprobe der bisherigen Implementierung gegen ed86bf8 ergab 17.616.384 identische Bytes am Filterbankeingang. Die Quantisierungsprüfung meldete 8.615.424 Produkte und 101.376 Leseprüfungen mit diff=0.

## Ein Lesezugriff für drei unabhängige 3-Bit-Werte

Der Versuchsstand geht direkt von 5358ec4 aus und lässt die DCT32 unverändert. Die 512 Einträge zu vier Byte kosten 2.048 Byte zusätzlich. Im Unterschied zu den gruppierten Codes stehen die drei Felder mit dem ersten Wert im höchstwertigen Teil. Der reservierte Wert 7 bleibt nach Abzug der Mitte als +4 erhalten. Die vorhandene innere Schleife wählt wie bei gruppierten Codes über den Tabellenzeiger den kurzen Pfad. Die Zuordnung zu neun Bits erfolgt schon beim Anlegen des aktiven Bandes.

Der [Grenztest](../../tests/u3.c) vergleicht alle 512 Muster bei 16 Bitpositionen und Eingabelängen von null bis vier Bytes mit den drei einzelnen Zugriffen. In allen 40.960 Fällen stimmen Werte, Folgezeiger, Pufferinhalt und Restbitzahl überein. Für die sieben MP2-Dateien bleiben die 17.616.384 Bytes am Filterbankeingang unverändert. SHA-256 der Versuchs-Library vor Umbenennung ist `0160162b90501e1d0fabd2bb71deb677a8ddcdb31307b53686fea91f638e6a07`.

## Hardwareergebnis

[Auswertung](summary.txt) auf dem A6000 UniCorn, Core 12900 bei 99 MHz. Aufbau wie bei der [DCT32-Kontrollreihe](../dctmirror/README.md) mit identischem PCM-Zielpuffer während der Zeitmessung und gleich langen Testnamen. Jeweils fünf AB/BA-Paare zu drei Läufen je Variante, 1.149 Stereo-Frames aus RAM, 44,1 kHz. Vollständiger PCM-Warmup vor jedem Aufruf. [Filterbank](reference.txt), [Huffman](huffman.txt) und alle 24 PCM-Vergleiche bestanden.

| Musik | Ladereihenfolge | A CCC | B CCC | Änderung | Siege B | Ticks A / B |
|---|---|---:|---:|---:|---:|---:|
| MP2 | normal | 115.317.855 | 114.802.848 | −0,45 % | 3/5 | 58 / 58 |
| MP2 | umgekehrt | 117.015.230 | 113.674.186 | −2,86 % | 5/5 | 59 / 57 |
| MP3 | normal | 184.258.866 | 178.831.331 | −2,95 % | 4/5 | 93 / 90 |
| MP3 | umgekehrt | 183.972.038 | 184.418.818 | +0,24 % | 0/5 | 93 / 93 |

**Keine Übernahme.** MP2 verfehlt normal die Schwelle von vier Siegen. Die Schwankung des unveränderten MP3-Algorithmus zeigt, dass sich die Unterschiede nicht allein der MP2-Tabelle zuschreiben lassen. 57 bzw. 90 Ticks sind Ergebnisse einer einzelnen Anordnung. Im [Harness v5](https://github.com/Rudi7503/my_crossdev/blob/main/68080-db/46-a6000-audio.md) sinkt der isolierte Aufwand mit einer bereits warmen Tabellenzeile von 14 auf 13 Takte. Das Modell erfasst keine Bitpuffer-Nachfüllung und keine wechselnden Tabellenzeilen.

Der [Folgetest mit fester Speicherbelegung](../fixed/README.md) prüft den Leseweg innerhalb einer einzelnen Library. Dort bleiben die Filterbank und die innere Entpackschleife identisch.

## Wiederholen

```sh
bash tests/build-dct.sh
bash tests/build-u3.sh
python3 tests/build-balanced.py u3
python3 tests/dual.py measurements/bands
```

Der letzte Befehl prüft die gespeicherten Testreihen. Für neue Messungen mit den lokalen Clips und konfiguriertem amiagent nach dem Build `python3 tests/run-balanced.py u3 build/repeat/bands` ausführen. Der Zielordner muss neu sein. Danach `python3 tests/dual.py build/repeat/bands` auswerten. Während der Messung keine weiteren RAM-Tests starten.
