> Historische Übergabe. Den aktuellen Stand der Library und der Messungen zeigt die [Projektübersicht](README.md).

# MP3-Übergabe für den A6000

Stand 13. Dezember 2026. Aktives Projekt ist `D:/programmier_ordner/Apollocrossdev_windows/mp3_decoder`. Die vorhandene HANDOVER.md dokumentiert den älteren Stand auf der Vampire V4. Dieses Dokument ergänzt den neuen Zielrechner. Hurrican dient als Hardware- und Messreferenz.

## A6000 und amiagent

- Zieladresse `192.168.178.51`, amiagent auf TCP `7846`. Die Adresse `.50` gehört zur früheren V4-Umgebung.
- Aktiver Autostart laut zuletzt geprüftem Stand über `Execute S:A6000-AmiAgent` in der Startup-Sequence. Der Wert nach `TOKEN` im Startskript ist der Clientwert für `AMIGA_TOKEN`. Die lokale Kopie liegt unter `%TEMP%/apollo-a6000-update/mcp/A6000-AmiAgent`. Der bestehende Client `C:/Users/Papa/Documents/Codex/2026-12-11/k/work/maggie-12900/stage.py` liest aus genau dieser Datei und benutzt `.51:7846`. Falls die temporäre Kopie fehlt oder die Authentifizierung fehlschlägt, das aktive Skript `S:A6000-AmiAgent` über den bereits eingerichteten ApolloExplorer lokal abrufen. Den Wert weder ins Git noch in Protokolle übernehmen.
- Für den Windows-Aufruf aus PowerShell. Den Token nur für die Sitzung setzen und nach dem Test entfernen.

```powershell
$startFile = Join-Path $env:TEMP 'apollo-a6000-update/mcp/A6000-AmiAgent'
$tokenMatch = [regex]::Match((Get-Content -Raw -LiteralPath $startFile), '(?im)\bTOKEN\s*(?:=\s*|\s+)(?:"([^"]+)"|(\S+))')
if (-not $tokenMatch.Success) { throw 'TOKEN fehlt im lokalen Startskript' }
$env:AMIGA_TOKEN = $tokenMatch.Groups[1].Value + $tokenMatch.Groups[2].Value
$env:AMIGA_HOST = '192.168.178.51'
$env:AMIGA_PORT = '7846'
try {
    python 'D:/programmier_ordner/my_crossdev/Tools/amiga_tool.py' shell Status
} finally {
    Remove-Item Env:AMIGA_TOKEN
}
```

Der A6000 war zuletzt über das USB-Relais ausgeschaltet und antwortete nicht mehr auf Ping. Für den nächsten Hardwarelauf `python C:/Users/Papa/Documents/Codex/a6000-relay.py on` verwenden. Das Relais hängt an COM4 (CH340, 9600 Baud, NC-Kontakt). Anschließend Ping und authentifizierten Status prüfen. Für saubere Folgeläufe `C:Reboot` verwenden. Core 12900 war der zuletzt für Hurrican geprüfte Core. Vor dem MP3-Lauf Core und Audiosystem erfassen. Weitere Betriebsdetails stehen unter `C:/Users/Papa/Documents/Codex/2026-12-11/k/outputs/A6000-Wiederherstellung.md`.

## MP3 als Nächstes

1. HANDOVER.md und die tatsächlichen Quellen lesen. `src/mp3_testbench.c` ist der CLI-Einstieg. `src/mp3_synth.c` und `src/mp3_synth_ammx.s` enthalten den teuren Syntheseschritt. `src/audio_arne.c` steuert den SAGA-Arne-Treiber mit AUD4/AUD5. Die zusätzlichen Assemblerdateien sind nur dann Teil des Builds, wenn das Makefile sie einbindet.
2. In einem frischen Buildordner kompilieren. Das alte Makefile verwendet für C noch `-O2 -m68080`. Wegen des dokumentierten GCC-6.5-Problems C für den Hardwaretest mit `-O2 -m68020 -m68881 -ffast-math -fomit-frame-pointer -noixemul -Isrc` bauen. Assembler weiter mit vasm `-m68080`. Vor Hardwareausführung Stack, Callee-Saved-Register, Sprungziele und Compilerflags prüfen. Die geänderten C-Flags können PCM-Rundung verändern. Deshalb die PCM-Referenz erneut prüfen.
3. Auf dem A6000 prüfen, ob `Personal:Audio/Apollo.mp3` vorhanden und dieselbe Testdatei wie auf der V4 ist. Dann `mp3_testbench` nach RAM: übertragen und zunächst `RAM:mp3_testbench Personal:Audio/Apollo.mp3 --max-frames 800 --benchmark` ausführen. Framezahl, Samples, CRC und Laufzeit protokollieren. Erst danach mit `--play-arne` wiederholen. Die Hörprüfung auf Knacken und Unterbrechungen ist offen. Einen ersten kurzen Audiotest durchführen und gewollte Lautstärke mit dem Nutzer abstimmen. Temporäre Binaries nach der Prüfung aus RAM: löschen.
4. Historische V4-Referenz aus HANDOVER.md. 800 Frames, 921600 PCM-Samples, CRC32 `0x1E0C0F9A`, 85,42 MP3-Frames/s, davon etwa 8,07 ms pro Frame für Synthese. Das sind keine A6000-Messwerte. Bitgenauigkeit bei identischem Referenzpfad getrennt von der numerischen Abweichung gegenüber minimp3 prüfen. Für jede Assembleroptimierung C-Referenz und Warmup mit CCC, IEP1/2/3, DCH/DCM und BPC/BPW dokumentieren. Bestätigte Optimierungen gemäß AGENTS.md in die 68080-Datenbank aufnehmen. Hier ist noch kein neuer MP3-Hardwarelauf erfolgt.

## Relevanter Hurrican-Stand

- W6 wurde auf dem A6000 mit Core 12900 geprüft. Die Wasserzeit in Temple lag im direkten Vergleich bei 6,178 ms nach 6,483 ms in W5a. 3072 Rechtecke gegen C und 128 Bildpuffer gegen W5a ohne Abweichung. TOUCH und die zeilenweise Variante waren in dieser Szene langsamer. Diese Grafikmessungen sind keine Vorhersage für MP3.
- Aus den Messungen übernehmen: gleiche Hardware und Eingabedaten, Neustart, Warmup, Rohdaten und Gegenlauf. IEP3 und mehrere Cache- und Branch-Zähler lieferten in den Hurrican-Läufen null. Daraus keine Cachequote ableiten. AMMX64-Arithmetik und 128-Bit-Transfers getrennt bewerten.
- W6-Übergabe und Endboss-Messbericht stehen in `C:/Users/Papa/Documents/Codex/2026-12-11/k/outputs/`. Der separate Trainerbuild `PERSONAL:Hurrican12900Profile/hurrican-w6-wall-play` liegt auf der Platte. Er war vor dem Ausschalten gestartet. Die Projektarbeit ab hier gilt dem MP3-Decoder.
