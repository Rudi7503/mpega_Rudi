> Historische Übergabe. Den aktuellen Stand der Library und der Messungen zeigt die [Projektübersicht](README.md).

# Übergabeprotokoll – Apollo 68080 / AMMX MP3-Decoder (`mp3_decoder`)

**Stand:** 21.11.2026, 21:48 Uhr  
**Status:** Projekt pausiert – Code kompiliert sauber, mathematisch verifiziert, Echtzeit-Performance auf Vampire V4 erreicht, Dual-Channel Ping-Pong (`AUD4` ↔ `AUD5`) implementiert und im 800-Frame-Test verifiziert. Abschließende Hör-Bewertung des Ping-Pong-Treibers steht noch aus.

---

## 1. Projektziel & Zusammenfassung

Ziel des Projekts ist ein sauberer, echtzeitfähiger MPEG-1 Layer III (MP3) Decoder in ANSI-C + 68080 AMMX-Assembler für die **Vampire V4** mit direkter Ausgabe über **SAGA Arne Audio** (`mp3_testbench`).

### Erreichte Meilensteine
1. **Dekoder-Korrektheit (`corr = +0.9997` bis `+1.0000` gegen `minimp3_ref.h`):**
   - Header-Sync-Bug behoben (`src/mp3_reader.c`: `hdr->version == 3` statt `!= 3`).
   - ISO MPEG-1 `sfBandIndex_l`, `part2` Scalefactor-Reader (`slen1`/`slen2`), `start_bit + part2_3_length` Tracking und korrekte ISO-Bitreihenfolge (`linbits(x) -> sign(x) -> linbits(y) -> sign(y)`) in `src/mp3_huffman.c` & `src/mp3_def.h` (Clipping `32768` eliminiert, Max-Amplitude `19595` vs. `minimp3` `19596`).
   - Short-Block-Reordering, `max_sfb = 21`, Antialiasing (`sb_end = mixed_block_flag ? 1 : 31`), `scfsi`-Persistenz über Granules, MS-Stereo (`0.70710678f`) und 8 KB Bit-Reservoir (`g_reservoir`) implementiert.
   - Glatte ISO `D_table[512]` in `src/mp3_synth.c`, `block_type` 0/1/2/3 IMDCT + `mixed_block_flag`, korrigiertes `U`-Vorzeichen und Frequenz-Inversion nach Overlap-Add.
2. **Echtzeit-Performance auf Vampire V4 (`22.29 FPS` → `85.42–88.39 FPS`):**
   - **68080 AMMX-Kernel (`src/mp3_synth_ammx.s`):** `_mp3_synth_window_ammx` nutzt `PMULH` + `PADDW` auf `e0..e2`.
   - **Q11 Ringbuffer (`src/mp3_synth.c`):** `V_delay` als `int16_t` in Q11 (`* 2048.0f`, `<< 6` Ausgabe) verhindert `PADDW`-Überläufe bis `|V| = 16`.
   - **Schnelle 32-Punkt-DCT-II (`src/mp3_dct32.h`):** 5-stufige Lee-DCT ohne `cos()`-Aufrufe (`max_err = 1.388788e-05`).
   - **Schnelles Huffman-Decoding (`src/mp3_huff_lut.h`):** 6-Bit Prefix-LUT (`g_huff_lut[34][64]`) + `load_be32_at()`.
3. **SAGA Arne Audio-Treiber (`src/audio_arne.c`):**
   - Umstellung von Single-Channel One-Shot (`AUD4` Reset alle 209 ms, verursachte leises Knacken) auf **Dual-Channel Ping-Pong (`AUD4` `$DFF440` ↔ `AUD5` `$DFF450`, `CHUNK_FRAMES = 16`, One-Shot `0x0007`)** mit `SIGBREAKF_CTRL_C` (`0x1000`) Abbruchprüfung.

---

## 2. Verifizierte Testergebnisse & Benchmarks

### Letzter Test auf Vampire V4 (`21.11.2026`, `task-12017`)
Kommando:
```sh
RAM:mp3_testbench Personal:Audio/Apollo.mp3 --max-frames 800 --benchmark --play-arne
```
Ergebnis (`returncode 0`):
- **Processed Frames:** `800`
- **Decoded PCM Samples:** `921600`
- **Stream PCM CRC32:** `0x1E0C0F9A`
- **Total Decode Time:** `9.3650 sec`
- **Avg Time / Frame:** `11.7062 ms` (`Min: 11.0000 ms`, `Max: 22.0000 ms`)
- **Frames Per Second:** `85.42 FPS` (Echtzeit-Bedarf für 44.1 kHz MP3: `38.28 FPS`)
- **Stage Breakdown:** `Huffman=1.26 ms/fr | Dequant=1.77 ms/fr | Synth=8.07 ms/fr`

### Voller Song-Durchlauf (`Personal:Audio/Apollo.mp3`, `task-11950`, Stand vor Ping-Pong-Update)
- **Processed Frames:** `13783`
- **Decoded PCM Samples:** `15878016`
- **Stream PCM CRC32:** `0xCD820394`
- **Total Decode Time:** `155.9270 sec` (`88.39 FPS`)
- **Stage Breakdown:** `Huffman=1.07 ms/fr | Dequant=1.55 ms/fr | Synth=8.04 ms/fr`, `Max=22.00 ms`

---

## 3. Projektstruktur (`D:\programmier_ordner\Apollocrossdev_windows\mp3_decoder\`)

| Datei | Zweck |
|---|---|
| `Makefile` | Build-Konfiguration (`m68k-amigaos-gcc -O2 -m68080 -m68881 -noixemul -fomit-frame-pointer -Isrc`, `vasmm68k_mot -Fhunk -m68080 -opt-speed`, `-lm`) |
| `mp3_testbench` | Kompiliertes AmigaOS-Binary (`74.176` Bytes, aktueller Stand vom 21.11.2026) |
| `src/mp3_def.h` | Zentrale Structs (`MP3Header`, `MP3SideInfo`, `BitReader`, `GranuleInfo`) und Prototypen |
| `src/mp3_reader.c` | MPEG-1 Header- und Side-Info-Parser |
| `src/mp3_huffman.c` | Scalefactors (`part2`) und Huffman-Decoder mit Prefix-LUT |
| `src/mp3_huff_lut.h` | `init_huff_fast_lut()` und `load_be32_at()` |
| `src/mp3_huff_t1_10.c`, `t11_20.c`, `t21_33.c` | Generierte ISO Huffman-Tabellen (via `gen_iso_huffman.py`) |
| `src/mp3_huffman_tables.h` | Tabellen-Header |
| `src/mp3_huffman_dequant.c` | Dequantisierung, Short-Block-Reordering, Antialiasing |
| `src/mp3_pow43.c` | `pow(x, 4/3)` Lookup-Tabelle |
| `src/mp3_synth.c` | IMDCT (`block_type` 0/1/2/3), Q11 `V_delay`-Ringbuffer, Polyphase-Filterbank |
| `src/mp3_dct32.h` | 5-stufige Lee 32-Punkt-DCT-II |
| `src/mp3_synth_ammx.s` | 68080 AMMX-Kernel `_mp3_synth_window_ammx` |
| `src/audio_arne.c` | SAGA Arne Dual-Channel Ping-Pong Treiber (`AUD4` ↔ `AUD5`) |
| `src/mp3_testbench.c` | CLI-Testbench, 8 KB Bit-Reservoir, MS-Stereo, Benchmark-Timer |
| `minimp3_ref.h` | Referenz-Decoder für Offline-Korrektheitsvergleich |
| `subagent_runner.py`, `monitor.py`, `agent_logger.py`, `run_*.py` | Hilfsskripte für Subagenten-Codegenerierung & Logging |

---

## 4. Vampire V4 Umgebung & Betriebshinweise

- **Statische IP:** `192.168.178.50` (konfiguriert in `BOOT:System/Network/AROSTCP/db/{interfaces,static-routes,netdb-myhost}`).
- **Autostart (`SYS:S/Startup-Sequence` & `BOOT:S/ApolloNetwork`):** Startet `S:ApolloNTP`, `C:ApolloExplorerSrv` und `C:amiagent.020`.
- **Remote-Zugriff:**
  - `ash.exe 192.168.178.50 "<befehl>"` (Hinweis: `ash.exe` erlaubt nur eine gleichzeitige Session).
  - Für längere Läufe >120 s direkt `ash.exe` nutzen; für Standard-Kommandos `amiga_tool.py shell`.
- **Reboot / Power:** Immer zuerst `C:Reboot` per Shell versuchen; `C:\Users\Papa\relay.py` nur für Power On/Off oder falls V4 komplett eingefroren ist.
- **Aktueller Stand auf V4:** `RAM:mp3_testbench` liegt temporär in der RAM-Disk (nach Ausschalten/Reboot weg; Binary liegt gesichert unter `D:\programmier_ordner\Apollocrossdev_windows\mp3_decoder\mp3_testbench`).

---

## 5. Bekannte technische Details & Fallstricke

- **Arne Loop-Mode (`0x0005` + `INTREQ2R`):** Hängt, wenn `INTENA2` nicht aktiviert wird, da `SAGA_INTREQ2R` im Loop-Mode sonst nicht auf `1` wechselt. Deshalb wurde in `src/audio_arne.c` auf Dual-Channel Ping-Pong (`AUD4` ↔ `AUD5` im One-Shot-Mode `0x0007`) gewechselt, der direkt `SAGA_DMACON2R & (1 << active_ch)` pollt.
- **Alte/ungenaue Dateien in `src/`:** Im Ordner `src/` liegen noch ältere Zwischenstände/Experimente (z. B. `*.reviewed.c`, `mp3_imdct_ammx.s`, `mp3_sync_ammx.s`, `mp3_synth_window_ammx.s`), die vom `Makefile` **nicht** kompiliert werden.

---

## 6. Nächste Schritte bei Wiederaufnahme

1. **Hörprobe auswerten:** Prüfen, ob mit dem Dual-Channel Ping-Pong (`AUD4` ↔ `AUD5`) das leise Knacken an den Chunk-Übergängen komplett verschwunden ist.
2. **Falls noch ein Übergangs-Klick hörbar ist:**
   - Entweder `CHUNK_FRAMES` vergrößern oder einen echten Interrupt-basierten Arne-Double-Buffer mit `INTENA2` + Loop-Mode (`0x0005`) implementieren, damit kein Kanalwechsel nötig ist.
3. **Finalisierung:**
   - Gesamten Song `Personal:Audio/Apollo.mp3` auf V4 durchhören:
     `ash.exe 192.168.178.50 "RAM:mp3_testbench Personal:Audio/Apollo.mp3 --benchmark --play-arne"`
   - `mp3_testbench` dauerhaft auf der V4 installieren (z. B. nach `C:` oder `Programs:`).
   - Optional: Cleanup der alten `*.reviewed.c` / ungenutzten `.s`-Dateien und Git-Commit auf einem eigenen Feature-Branch.
