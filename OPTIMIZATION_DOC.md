# `mpega_Rudi.library` – Optimierungs-Dokumentation (Apollo 68080 MAC + AMMX)

Dieses Dokument beschreibt die Architektur, die eingesetzten **68080-EMAC- und AMMX-Optimierungen**, die Implementierung als **AmigaOS Shared Library (`mpega.library` / `mpega_Rudi.library`)** sowie die auf dem **Apollo A6000 (Core 12900 @ 99 MHz)** gemessenen Geschwindigkeits- und Qualitätswerte.

---

## 1. Übersicht der Optimierungen nach Pipeline-Stufe

### 1.1 Polyphase-Synthesefilterbank & 100%-AMMX-DCT32 (`src/mp3_dct32_ammx.s`, `src/mp3_dct32_mac.s`)
Die Polyphase-Synthesefilterbank ist der rechenintensivste Teil sowohl von **MP3 (Layer III)** als auch von **MP2 (Layer II)**.
- **Fused 18-Step-Loop (`_mp3_filterbank_18_ammx`):**
  Alle 18 Zeitschritte einer Granule (bzw. eines MP2-Halbrahmens) laufen in einer einzigen Assembler-Schleife ohne Funktionsaufruf-Overhead.
- **100%-AMMX-Butterfly + `vperm`-Splatting + `pminsw`/`pmaxsw`-Output (`src/mp3_dct32_ammx.s`, `src/mp3_synth.c`):**
  `time_samples` wird direkt als gepacktes `int16_t` `Q12` (`1152` statt `2304` Bytes) übergeben. Dadurch läuft bereits der komplette Butterfly 1+2 zu 100 % in AMMX über **Hardware-`BFLYw`** (`dc.w $fe09,$8c1d` etc. ohne `asr.l`, ohne `dbra.l` und ohne Stack-Roundtrip), `ev_e`/`ev_o` bleiben direkt in `e12..e15`, und die 32-Sample-Ausgabe (`channels == 1`) nutzt direkt `pminsw`/`pmaxsw` + `8× MULLW (* 64)` (`dc.w $fecb,$001b..$771b`) + `store` ohne Stack-Umweg.
- **16-E-Register-Parallel-Windowing (AMMX):**
  Das 512-Tap-Polyphase-Fenster (`D_q14` × Ringpuffer `V_delay`) wird direkt über **16 AMMX-64-Bit-Register (`e0..e15`)** in 8 parallelen Chunks verarbeitet. Dadurch entfallen Zwischenkopien (`U[512]`) und der Durchsatz der gesamten Filterbank steigt massiv.
- **Zero-Copy-Ringpuffer (`V_delay`):**
  `V_pos` wird rückwärts um 64 Positionen (`(vp - 64) & 1023`) weitergeschaltet, statt Speicher zu verschieben.

### 1.2 IMDCT, Stereo & Antialiasing (`src/mp3_imdct_ammx.s`, `src/mp3_imdct_mac.s`)
- **`_mp3_imdct36_all_ammx` (4-wide AMMX `IMDCT36` mit `vperm`-Splatting & branchfreiem Windowing):**
  Verarbeitet alle aktiven Subbänder einer Granule in einem einzigen ASM-Aufruf mit 6/12/18-Tap-Zero-Tail-Skip und branchfreier Auto-Skalierung (`eor.l` + `or.l`, `sh_in = 4/6/8`). Die Kosinus-Matrix-Multiplikation läuft 4-fach parallel über `vperm`-Splatting (2/3/5 Durchläufe statt 6/12/18) + AMMX `pmulh` + `paddw` in `e8..e12`, gefolgt von branchfreiem 32-Bit-`MACL`-Windowing (getrennte `even`/`odd`-Schleifen) und direkter `int16_t`-`Q12`-Ausgabe.
- **`_mp3_imdct12_mac`:**
  68080-MAC-beschleunigte 12-Punkt-IMDCT für Short Blocks (`block_type == 2`).
- **`_mp3_ms_stereo_mac` & `_mp3_antialias_mac`:**
  68080-MAC-Routinen für Mid/Side-Stereo-Rekonstruktion und Butterfly-Antialiasing zwischen benachbarten Subbändern.

### 1.3 Huffman-Dekodierung (`src/mp3_huffman_asm.s`, `src/mp3_huff_lut.h`)
- **Gepackte 16-Bit-Lookup-Tabelle (`g_huff_packed_lut`):**
  Kompakte Cache-freundliche LUT für schnelle `big_values`- und `count1`-Dekodierung ohne tiefe Baum-Traversierung im Hot-Path.
- **Assembler-Fast-Paths (`_mp3_huff_big_fast_asm`, `_mp3_huff_c1_fast_asm`):**
  Direkter Bitstream-Reader in 68k-Registern zur Minimierung von Speicherzugriffen und Verzweigungen.

### 1.4 Dequantisierung ohne `libm`/FPU-Abhängigkeit (`src/mp3_dequant_asm.s`, `src/mp3_pow43_q12.c`, `src/mp3_huffman_dequant.c`)
- **100 % Integer-Dequantisierung in 68080-ASM (`_mp3_dequant_long_all_asm`):**
  Verarbeitet alle 22 Scalefactor-Bänder eines Long-Blocks in einem einzigen ASM-Aufruf per `mulu.l` (32×32→64 Bit) gegen die vorberechnete `32 KB`-Tabelle `mp3_pow43_q12[8192]` (`v^(4/3)` in Q12) — komplett ohne `68881`-FPU-Divisionen, ohne `float`-Casts und ohne vorheriges `memset`. Short-/Mixed-Blocks nutzen `dequant_val_q18_int` ohne Division/Modulo (`freq_idx / 6`, `% 6`).

### 1.5 AMMX-Speicherroutinen & Zero-Copy-Bitstream (`src/mp3_mem_asm.s`, `src/mpega_lib.c`, `src/mp3_reader.c`)
- **68080 AMMX `memcpy` / `memmove` / `memset` (`src/mp3_mem_asm.s`):**
  Ersetzt die Byte-für-Byte-C-Schleifen durch 64-Bit-AMMX-`load`/`store` (32 Bytes pro Iteration) plus `move.l`-Restverarbeitung.
- **Zero-Copy-Frame-Read & `FAST_BITS`:**
  `read_next_frame_ptr` in `src/mpega_lib.c` liest direkt aus `in_buf` ohne `memcpy(frame_buf, ...)` im Normalfall; `scalefac_l` wird zwischen `gr=0` und `gr=1` nur kopiert, wenn `scfsi != 0`. `mp3_parse_side_info` in `src/mp3_reader.c` nutzt einen lokalen 32-Bit-Register-Bitreader (`FAST_BITS`) statt ~45 `get_bits()`-Aufrufen pro Frame.
- **1-Branch-`.fb_out_mono` (`src/mp3_dct32_mac.s`):**
  Unsignierter 16-Bit-Range-Check (`(val + 512) > 1023`) mit `asl.w #6` und `(a0)+`-Ausgabe ohne `ext.l` und ohne `adda.l`-Stride-Addition.
- **AMMX-Zeroing (`_mp3_zero_ammx`):**
  Nullt `time_samples_q16` (2304 Bytes) in `src/mp3_synth.c` über `store e0,(a0)+`.

### 1.6 MPEG-1/2 Layer II (MP2) (`src/mp2_decode.c`, `src/mp2_tables.h`, `src/mp3_reader.c`)
- **Vollständiger ISO/IEC 11172-3 & 13818-3 Layer-II-Decoder:**
  Unterstützt alle 5 Standard-Bit-Allocation-Tabellen (MPEG-1 B.2a–d und MPEG-2 LSF B.1), `scfsi`, `scalefactor`, grouped (3/5/9-Level) und ungrouped Samples, Joint Stereo Intensity sowie Mono-Downmix.
- **Direkte Anbindung an die Filterbank:**
  Die 36 dequantisierten Subband-Samples in Q16 (`MP3SynthState.mp2_subband`, ohne Belastung des AmigaOS-Task-Stacks allokiert) werden direkt als 2×18 Zeitschritte an `mp3_synth_filterbank_18_ctx` → `_mp3_filterbank_18_asm` übergeben.

### 1.6 AmigaOS Shared Library & Audio (`src/mpega_lib.c`, `src/audio_arne.c`)
- **Stand-Alone `mpega.library` (`-nostartfiles -fno-defer-pop -fno-builtin`):**
  Reine Exec-Library ohne `libnix`/`ixemul`-Startup (`RomTag`, `LibVectors`, `AllocVec` für `InternalStream`, eigene `lib_memmove` sowie Unterstützung für `bs_access`-Hooks und `dos.library`-I/O). Kompatibel zu `mpega.library 2.4` (u. a. für **AmigaAMP**, **VaMP3** und **RiVA AMMX**).
- **Interrupt-getriebene ARNE-16-Bit-Audioausgabe (`src/audio_arne.c`):**
  Für den Standalone-Testbench (`mp3_testbench`) synchronisiert über `AddIntServer` + `Wait` (Interrupt-Level `0x0004`) für knackfreie Wiedergabe.

---

## 2. Build-Einstellungen (`Makefile`)

- **C-Compiler (`m68k-amigaos-gcc` 6.50):**  
  `-O2 -m68020 -m68881 -ffast-math -fomit-frame-pointer -noixemul -Isrc`  
  *(Für `mpega.library` zusätzlich: `-nostartfiles -fno-defer-pop -fno-builtin -DMPEGA_LIBRARY_BUILD`)*
- **Assembler (`vasmm68k_mot`):**  
  `-Fhunk -m68080 -opt-speed`

---

## 3. Gemessene Ergebnisse auf dem Apollo A6000 (Core 12900 @ 99 MHz)

### MP3 (`RAM:bench_test.mp3`, 1580 Frames / 41.273 s, 128 kbps, 44.1 kHz Stereo)
| Decoder | Laufzeit (`mpegabench`) | Echtzeit-Faktor | FPS |
| :--- | :--- | :--- | :--- |
| `LIBS:mpega.library 2.4` (13.9.99, `68020/30`) | `7860 ms` (`393 ticks`) | `5.25x` | `201.02 FPS` |
| **`mpega_Rudi.library` (`68080 MAC+AMMX`)** | **`1880 ms` (`94 ticks`, best of 3)** | **`21.95x`** | **`840.43 FPS`** |

- **PCM-Qualität (200 Frames vs. Host-Float-C-Referenz `ref.wav`):**
  - `Corr`: **`0.999386`**
  - `RMSDiff`: **`108.91`** (von 32767)
  - `MaxDiff`: **`493`**

### MP2 (`RAM:bench_test.mp2`, 1000 Frames / 26.122 s, 192 kbps, 44.1 kHz Stereo)
| Decoder | Laufzeit (`mpegabench`) | Echtzeit-Faktor | FPS |
| :--- | :--- | :--- | :--- |
| `LIBS:mpega.library 2.4` (13.9.99, `68020/30`) | `3360 ms` (`168 ticks`) | `7.77x` | `297.62 FPS` |
| **`mpega_Rudi.library` (`68080 MAC+AMMX`)** | **`2020 ms` (`101 ticks`)** | **`12.93x`** | **`495.05 FPS`** |

- **PCM-Qualität (200 Frames vs. Host-Float-C-Referenz `host_mp2.wav`):**
  - `Corr`: **`0.999344`**
  - `RMSDiff`: **`93.82`** (von 32767)
  - `MaxDiff`: **`398`**
