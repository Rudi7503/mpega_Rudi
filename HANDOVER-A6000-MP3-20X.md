> Historische Übergabe. Den aktuellen Stand der Library und der Messungen zeigt die [Projektübersicht](README.md).

# Übergabe-Protokoll: `mpega.library` / `mpega_Rudi.library` auf Apollo A6000 (68080 MAC+AMMX)

**Stand:** 2026-12-15 · **Git-Branch:** `main` (Commit `07f84bb`) · **Projektpfad:** `D:\programmier_ordner\Apollocrossdev_windows\mp3_decoder`

---

## 1. Aktueller Messstand (verifiziert auf realem Apollo A6000, Core 12900 @ 99 MHz)

### MP3 (`RAM:bench_test.mp3`, 1580 Frames / 41.273 s, 128 kbps, 44.1 kHz Stereo)
- **Original `LIBS:mpega.library 2.4` (13.9.99, `68020/30`):** `7860 ms` (`393 ticks`, `5.25x`, `201.02 FPS`)
- **`mpega_Rudi.library` (`68080 MAC+AMMX`, aktuell):**
  - `mpegabench RAM:bench_test.mp3 3`: **`95 / 94 / 95 ticks`** → **`1880 ms`** (`best of 3`, `1%` Spread)
  - Echtzeit-Faktor: **`21.95x`** (`840.43 FPS`, **4.18× schneller** als `mpega.library 2.4`)
- **PCM-Qualität (`test_mpega_wav RAM:bench_test.mp3 RAM:lib_out.wav 200` vs. Float-C-Referenz `ref.wav`):**
  - `Corr`: **`0.999386`**
  - `RMSDiff`: **`108.91`** (von 32767)
  - `MaxDiff`: **`493`**

### MP2 (`RAM:bench_test.mp2`, 1000 Frames / 26.122 s, 192 kbps, 44.1 kHz Stereo)
- Vor dem Umbau von `time_samples` auf `int16_t Q12` gemessen: **`2020 ms`** (`101 ticks`, `12.93x`, `495.05 FPS`, `Corr: 0.999344`).
- **Offener Check:** Nach dem `Q12`-Umbau in `mp3_synth_filterbank_18_ctx` (`src/mp3_synth.c`) wurde MP2 noch nicht erneut auf dem A6000 gegengeprüft — bitte beim nächsten Hardware-Lauf kurz verifizieren.

---

## 2. Build-, Hardware- & Test-Workflow

- **Cross-Build (WSL):**
  ```bash
  cd /mnt/d/programmier_ordner/Apollocrossdev_windows/mp3_decoder && make mpega.library && cp mpega.library mpega_Rudi.library
  ```
  - C-Flags: `-O2 -m68020 -m68881 -ffast-math -fomit-frame-pointer -noixemul -Isrc -nostartfiles -fno-defer-pop -fno-builtin -DMPEGA_LIBRARY_BUILD`
  - ASM-Flags: `vasmm68k_mot -Fhunk -m68080 -opt-speed`
- **A6000-Steuerung:**
  - USB-Relais: `python C:/Users/Papa/Documents/Codex/a6000-relay.py on` / `off`
  - Client: `python D:\programmier_ordner\my_crossdev\Tools\amiga_tool.py <subcommand>` (`probe`, `shell`, `write`, `read`)
  - Umgebungsvariablen: `AMIGA_HOST=192.168.178.51`, `AMIGA_PORT=7846`, `AMIGA_TOKEN` aus `%TEMP%\apollo-a6000-update\mcp\A6000-AmiAgent` (Zeile `TOKEN=...`, **Token niemals ausgeben!**).
- **Pflichtablauf bei jedem Hardware-Test:**
  1. `LIBS:mpega.library` nach `RAM:mpega.library.orig` sichern, neue `mpega.library` nach `LIBS:mpega.library` kopieren, `Avail FLUSH`.
  2. `RAM:mpegabench RAM:bench_test.mp3 3` (immer **3 Passes** wegen 20-ms-Tick-Granularität!) und `RAM:test_mpega_wav RAM:bench_test.mp3 RAM:lib_out.wav 200`.
  3. **Immer** `LIBS:mpega.library` aus `RAM:mpega.library.orig` wiederherstellen, `Avail FLUSH`, `LIBS:mpega_Rudi.library` aktualisieren und `RAM:` aufräumen.
  4. `lib_out.wav` binär über `amiga_tool.py read` holen und gegen `ref.wav` (`Corr >= 0.999`) prüfen.
  5. Nach Abschluss A6000 per `a6000-relay.py off` ausschalten (außer der User bittet explizit darum, ihn anzulassen).
- **Hinweis Git:** Lokal auf `main` in `mp3_decoder` committen. **Niemals** auf `WDrijver/ApolloCrossDev` pushen. `gh` CLI (`Rudi7503`) hatte zuletzt `HTTP 401` (Token abgelaufen).

---

## 3. Was funktioniert hat (bewährte Optimierungen)

1. **100%-AMMX Polyphase-Filterbank (`src/mp3_dct32_ammx.s`, `src/mp3_synth.c`):**
   - `time_samples` als gepacktes `int16_t` `Q12` (`1152` statt `2304` Bytes) → halbiert AMMX-Zeroing (`36` 32B-Blöcke) und spart `3,64 Mio.` `asr.l #4`-Shifts.
   - **100%-AMMX-Butterfly 1+2 mit Hardware-`BFLYw`:** `load`/`vperm`/`BFLYw` (`dc.w $fe09,$8c1d` etc.) ohne `asr.l`, ohne `dbra.l`, ohne Stack-Roundtrip (`ev_e`/`ev_o` bleiben direkt in `e12..e15`; `-60 ms` gegenüber `paddw`+`psubw`).
   - **4-wide AMMX-DCT32 mit `vperm`-Splatting (`#$01010101`, `#$23232323`, `#$45454545`, `#$67676767`):** Ersetzt `384 MACL + 32 MOVEC` durch `pmulh` + `paddw`.
   - **Pure-AMMX `Vcur[0..63]`-Verteilung:** `vperm` + `psubw` + `store` statt 16 skalarer Schleifen.
   - **8-Chunk-512-Tap-AMMX-Windowing (`e0..e15`):** Alle 16 64-Bit-Register parallel.
   - **Branchfreie 32-Sample-Ausgabe (`channels == 1`):** `pminsw` (`511`) + `pmaxsw` (`-512`) + `8× MULLW (* 64)` (`dc.w $fecb,$001b..$771b`) + `store` direkt aus `e8..e15` ohne Stack-Umweg (`-100 ms` gegenüber `6× paddw`).
   - **Register-residente Schleifenzustände:** `d7 = t_rem` (`dbra.l d7`), `a5 = in_ptr`, `a6 = pcm_dst`.
2. **4-wide AMMX `IMDCT36` (`src/mp3_imdct_ammx.s`):**
   - Alle 32 Subbänder einer Granule in einem ASM-Aufruf; `6/12/18`-Tap-Zero-Tail-Skip; `ov_nonzero_mask`.
   - Branchfreie Auto-Skalierung (`eor.l` + `or.l`, `sh_in = 4/6/8`).
   - `vperm`-Splatting (`2/3/5` Durchläufe statt `6/12/18`).
   - Branchfreie `even`- und 2×-entrollte `odd`-Windowing-Schleife mit 32-Bit-`MACL` (`win_q31`) und direkter `int16_t`-`Q12`-Ausgabe.
3. **Gezielte 68080-EMAC-Befehle (`src/mp3_imdct_mac.s`):**
   - `MAAAC` / `MASAC` in `_mp3_ms_stereo_mac`, `MAAC` / `MSAC` in `_mp3_antialias_mac`, `MAAC` in `_mp3_imdct12_mac`.
4. **Huffman, Dequant & Memory (`src/mp3_huffman_asm.s`, `src/mp3_huffman.c`, `src/mp3_dequant_asm.s`, `src/mp3_mem_asm.s`, `src/mpega_lib.c`):**
   - 6-Bit-Packed-LUT + ASM Fast-Paths (`_mp3_huff_big_fast_asm`, `_mp3_huff_c1_fast_asm`).
   - Gehoistete `scalefac_l`/`scalefac_s`-Schleife (`while` → `if`, `mask` & `scfsi`-Checks vorgezogen).
   - 100% Integer-Dequantisierung (`_mp3_dequant_long_all_asm` mit `mulu.l` gegen `pow43_q12`) + 64-Byte-AMMX-Zeroing (`_mp3_zero_ammx`).
   - `MOVE16 (a0)+,(a1)+` (`dc.w $0ed8,$5419`) mit `dbra.l` für `memcpy`/`memmove`/`memset`; 8-KB-Sliding-Reservoir; Zero-Copy-Frame-Read; `FAST_BITS` Side-Info-Parser.

---

## 4. Was NICHT funktioniert hat (und Fallstricke)

1. **`vasmm68k_mot -m68080` Mnemonic-Grenzen:**
   - `paddsw` (signed saturating add word) und `pmullw` werden von `vasm 2.0f` **nicht** akzeptiert (`unknown mnemonic`).
   - **Funktionierende Alternative:** `pminsw` + `pmaxsw` + `6× paddw`.
   - `vperm`, `pmulh`, `paddw`, `psubw`, `peor`, `load`, `store`, `dbra.l` funktionieren einwandfrei.
2. **16-Bit-AMMX-Windowing in `mp3_imdct_ammx.s` (`9× pmulh` mit `win_q15`):**
   - War sowohl **langsamer** (`2320 ms` statt `2140 ms` im 1-Pass-Test) durch Stack-Store/Reload/`ext.l`/`asl.l` als auch **ungenauer** (`Corr = 0.547` wegen Skalierungs-/Index-Empfindlichkeit).
   - 32-Bit-`MACL` mit `win_q31` + branchfreier `even`/`odd`-Schleife ist hier die bessere Wahl (`Corr = 0.999386`).
3. **Rollender 32-Bit-Bitcache in `mp3_huffman_asm.s` (`.big_loop`):**
   - `cmpi.w #25,d6 / bge.s` erzeugte Branch-Mispredictions bei kurzen Huffman-Codes und war **langsamer** (`2320 ms` vs. `2140 ms` im 1-Pass-Test) als direkte L1-gecachte `(a0,d0.l)`-Loads.
4. **`Q11` statt `Q12` in `time_samples`:**
   - War **`40 ms` langsamer** (`2100 ms` vs. `2060 ms`, weil `7× paddw` statt `6× paddw` nötig war) und senkte `Corr` auf `0.997987`. `Q12` ist in Speed **und** Qualität (`0.999386`) überlegen.
5. **1-Pass- vs. 3-Pass-Benchmarks:**
   - `mpegabench ... 1` zeigte direkt nach Reboot einmalig Cold-Timer-Ausreißer (`107 ticks`); immer **`mpegabench ... 3`** verwenden und auf `spread: 0%` achten.
6. **Code-Unrolling:**
   - Starkes Unrolling kleiner tight MAC/AMMX-Schleifen bremst auf dem 68080 (`dbra.l` + Fusing ist i. d. R. schneller).

---

## 5. Realistische nächste Ziele (`21x–22x` bei voller Qualität, oder `25x+` mit Quality-Modes)

1. **`GranuleInfo`-Struct-Kopie in `mpega_lib.c` eliminieren:**
   - `LIB_MPEGA_decode_frame` kopiert 4× pro Frame ~20 Felder von `MP3GranuleSideInfo` in ein Stack-`GranuleInfo` plus `memcpy(ist->scalefac_l[ch], ...)`. Direkte Übergabe eines Pointers auf `MP3GranuleSideInfo` + `scalefac_l[ch]` spart Stack-Kopien und Aufruf-Overhead.
2. **Huffman C-Reste & 3×-Aufruf (`src/mp3_huffman.c`, `src/mp3_huffman_asm.s`):**
   - `mp3_huff_big_fast_asm` wird 3× pro Granule (`18.960×`) mit jeweils `movem.l d2-d7/a2-a6` aufgerufen; zudem laufen die letzten `20/32` Bits jeder Region + `count1`-Rest in C. Ein vereinigter ASM-Dispatch über die 3 Regionen + `scalefac_l` in ASM spart weiteren C-Overhead.
3. **Dequantisierung (`src/mp3_dequant_asm.s`):**
   - Im `.dla_loop` prüfen, ob sich der `0 / +1 / -1`-Fastpath (`50–60%` aller Samples) mit weniger Branches (`subq.l #1` / `cmpi.l`) oder 2er-Paar-Checks beschleunigen lässt.
4. **MP2-Prüfung & -Optimierung (`src/mp2_decode.c`, `src/mp3_synth.c`):**
   - MP2-Qualität & -Speed nach dem `Q12`-Umbau auf dem A6000 testen; `mp2_decode.c` könnte direkt `int16_t Q12` statt `int32_t Q16` in `mp3_synth_filterbank_18_ctx` liefern (spart die C-Konvertierungsschleife `18 × 32`).
5. **`mpega.library`-Qualitätsmodi (`quality = 0/1`, `force_mono`):**
   - Falls `25x–35x+` gefragt ist: über `dec_quality < 2` ließe sich ein expliziter Fast-Mode (z. B. 256-Tap- oder Half-Band-Synthese) ergänzen, ohne den Full-Quality-Pfad (`Corr ~ 0.9994`) anzutasten.
