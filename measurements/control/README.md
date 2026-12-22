# A/A-Kontrolle mit identischem Decoder

21.12.2026 · A6000 UniCorn, Core 12900 bei 99 MHz · [Zähler und IPC](summary.txt)

Der [Build](../../tests/build-control.py) erzeugt aus derselben Binärdatei von 5358ec4 zwei Testbibliotheken. Nur der Name unterscheidet sich (samea.library bzw. sameb.library). Der Treiber prüft die Namen und die PCM-Ausgabe, nutzt denselben PCM-Zielpuffer in der Zeitmessung und protokolliert nach jeder Zeitmessung die Adressen. Die Ringadresse wird aus dem Handle und dem Struktur-Offset dieses Builds berechnet. Die Library-Basis ist nicht die Adresse des Filterbankcodes.

| 1.149 Stereo-Frames | Ladereihenfolge | A CCC | B CCC | B gegenüber A |
|---|---|---:|---:|---:|
| [MP2](aanormal-audsong.mp2-0.log.txt) | normal | 116.037.974 | 116.121.812 | +0,072 % |
| [MP2](aareverse-audsong.mp2-0.log.txt) | umgekehrt | 116.536.397 | 115.594.134 | −0,809 % |
| [MP3](aanormal-audsong.mp3-0.log.txt) | normal | 184.777.443 | 183.631.885 | −0,620 % |
| [MP3](aareverse-audsong.mp3-0.log.txt) | umgekehrt | 183.834.731 | 184.656.215 | +0,447 % |

Pro Zeile ein Paar A/B nach vollständigem PCM-Warmup mit je drei Durchgängen, Median der CCC. Die Reihenfolge der Messungen bleibt A vor B. Nur die Ladereihenfolge wechselt. Der PCM-Puffer liegt immer bei $2677d62e. Beim ersten Durchgang liegen die Ringe normal bei $26a9f038 und umgekehrt bei $26a9f030. DCH, DCM, BPC, BPW und Cesar sind null.

Die Stichprobe zeigt Unterschiede trotz identischen Decodercodes. Die beobachteten 0,809 % sind keine feste Fehlerschranke. Die größeren Schwankungen der [DCT32](../dctmirror/README.md) und des [MP2-Versuchs](../bands/README.md) lassen sich damit noch nicht erklären. Die [Wiederholung mit aufgezeichneter Codeadresse](../fixed/README.md) verwendet wechselnde Messreihenfolgen und einen festen Stream innerhalb jeder Serie.

Nach `bash tests/build-dct.sh`, `python3 tests/build-balanced.py` und `python3 tests/build-control.py` beide same-Bibliotheken aus build/dct-test, build/aanormal, build/aareverse und die lokalen Musikclips ins RAM laden. Vor jedem Aufruf `Avail FLUSH` ausführen. Beispiel für den ersten Lauf ist `RAM:aanormal RAM:audsong.mp2 1149 0 1`. Die [Auswertung](../../tests/control.py) liest die vier gespeicherten Logs.
