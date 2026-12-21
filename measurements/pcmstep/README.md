# Q16 – PCM-Zeiger, Tap 1 und benachbarte Fenster

A6000, Core 12900 mit 99 MHz. Alle Varianten werden einzeln gegen 5358ec4 mit internem Namen audbase.library getestet. Die Patchdateien beziehen sich jeweils auf denselben Commit. Der [Build](../../tests/build-pcmstep.sh) erzeugt die Kandidaten getrennt von den ausgelieferten Dateien.

## 3. Adressen während des letzten Taps

Die [erste Variante](pcmstep.patch) erhöht a5 nach dem ersten LOAD. a0 darf erst nach dem achten LOAD auf den PCM-Puffer zeigen. Die Fortschaltung von a6 erfolgt zwischen zwei PADDW. Die [ausgeschriebene Fassung](filterbank-expanded.s) erzeugt denselben Objektcode wie die Makros.

Der [vollständige Test](summary.txt) enthält 24 bitgleiche PCM-Vergleiche, 512 Filterbankfälle mit 819.200 geprüften Wörtern und 162.880 Huffman-Symbole. Je Format und Ladereihenfolge liefen fünf Paare mit je drei Durchgängen nach vollständigem PCM-Warmup. Die Aufrufe enthalten 2 + 2 + 1 Paare. MP2 spart in beiden Reihenfolgen 0,17 % Zyklen und gewinnt 10/10. MP3 benötigt 0,11 bzw. 0,02 % mehr Zyklen und gewinnt 2/10. Es gibt keinen gemeinsamen Vorteil.

Die [zweite Variante](postpcm.patch) lässt die acht STORE den Zeiger a6 direkt um 64 Bytes erhöhen. Nur die Ausgabe mit Abstand berechnet die nächste Adresse explizit.

## 2. Tap 1 über die DCT erhalten

[Carry](carry.patch) übernimmt die ersten 16 von 32 Wörtern von Tap 1 aus der vorherigen Ringzeile. E16 bis E19 bleiben über die DCT erhalten. Zu Beginn des 18er-Blocks werden diese vier Register einmal aus dem Ring geladen. Vor der Verteilung der nächsten Zeile werden die separat gerundeten ersten vier Vektoren von Tap 0 und Tap 1 addiert. Die vier anderen Vektoren von Tap 0 liegen in E4 bis E7, deshalb benötigt die Fensterrechnung andere temporäre Register. Pro Aufruf entfallen netto 68 LOAD. Das spart im isolierten Ausschnitt acht Takte. Der vollständige Decoder benötigt trotzdem mehr Zyklen. Ein vollständiger Registerübertrag aller acht Vektoren wurde nicht gemessen.

## 1. Zwei aufeinanderfolgende Fenster

[Twostep](twostep.patch) nutzt die Ringposition p in Wörtern. Für gerades i beginnt Tap i bei p + 64i. Im nächsten Zeitschritt beginnt Tap i + 1 bei p − 64 + 64(i + 1) + 32, also 32 Wörter später. Die beiden Vektorsätze füllen zusammen eine Ringzeile. Sie überlappen sich nicht. Für die sechs geraden äußeren Taps werden die ungeraden Beiträge des nächsten Fensters vorab in E16 bis E23 mit umgekehrtem Vorzeichen akkumuliert. Die nächste DCT überschreibt keine dieser sechs Zeilen. Der Preis ist der Verlust der bisherigen Register für Tap 0, zusätzliche Adressarbeit und ein zweiter Ausführungspfad.

## Kurze Vergleichsläufe

Die drei [Kurztests](trials.txt) umfassen jeweils einen Aufruf mit zwei Paaren AB und BA je Format, A zuerst geladen. Die Tabelle zeigt beide relativen Änderungen der Zyklusmediane gegenüber A. Positive Werte bedeuten Mehrarbeit. Die Tests dienen zur Auswahl der Kandidaten und liefern keine allgemeine Leistungsgrenze.

| Variante | MP2 AB / BA | MP3 AB / BA |
|---|---|---|
| Postinkrement | +0,754 / +0,631 % | +0,937 / +0,978 % |
| Halber Tap 1 | +0,432 / +0,316 % | +0,751 / +0,833 % |
| Zwei Fenster | +3,762 / +3,706 % | +2,786 / +2,691 % |

Alle drei Varianten bestanden erneut die 512 C-Referenzfälle und vor jeder Messung den vollständigen PCM-Vergleich für den jeweiligen Musikclip. Beide Musikclips haben 1.149 Frames mit 44,1 kHz Stereo. Die Rohprotokolle enthalten CCC, IEP1/2/3, BPC, BPW, DCH und DCM. Die Zusammenfassung zeigt IPC und die Anteile Anton/Bruno/Cesar. Bei Carry führt Bruno mehr Befehle aus, der höhere Anteil gleicht die zusätzlichen Kosten nicht aus. BPC, BPW, DCH, DCM und Cesar zeigten null.

## Wiederholung

1. Im Decoderverzeichnis `bash tests/build-pcmstep.sh` aufrufen. Alle fünf Bibliotheken wurden nach dem Test bytegleich nachgebaut. Aus build/pcmstep/prev die Bibliothek als RAM:audbase.library, die Testvariante als RAM:mpega.library laden. Zuerst das jeweilige build/audbank aus dem Variantenverzeichnis ausführen.
2. Für den Kurztest je Clip `RAM:audrelease RAM:audsong.mp2 1149 0 2` bzw. MP3 verwenden. Für die lange Serie zweimal zwei und einmal ein Paar, danach mit audreverse wiederholen. Die Aufnahmen liegen lokal. Zwischen Varianten die Testbibliotheken entladen.
3. `python tests/dual.py measurements/pcmstep` und `python tests/pcmstep.py` prüfen die Serien. Die ausgelieferte Bibliothek bleibt bei 5358ec4.
