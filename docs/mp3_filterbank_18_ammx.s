; MP2 / MP3   |   Apollo 68080   |   Synthesefilterbank eines Kanals
; Lesefassung von src/mp3_dct32_ammx.s. Separat assemblieren.
; Die 18 Zeitschritte laufen auf der CPU. Alle DCT- und Fensterbefehle
; sind hier so ausgeschrieben, wie der Assembler sie hintereinander ablegt.
;
; Pro Zeitschritt entstehen aus 32 Subbandwerten 32 PCM-Werte.
; Ein E-Register enthaelt vier 16-Bit-Werte. LOAD und STORE bewegen 8 Byte.
; PMULH bildet pro Spur das obere Wort des vorzeichenbehafteten Produkts.
; PADDW und PSUBW rechnen modulo 65536. PSUBW A,B,C ergibt C = B - A.
;
; a5 = Eingabe, a6 = Ausgabe, d7 = Zaehler fuer die 18 Zeitschritte.
; DCT: a0 = Koeffizienten, e0..e3 = Differenzen, e8..e15 = Ergebnisse.
; Fenster: a2 = Ringbasis, a3 = Konstanten, d3 = Byteoffset, d5 = Maske, a0 = Lesezeiger,
;          a4 = Fensterkoeffizienten, e8..e15 = 32 parallele Teilsummen.
; Stack nach dem Sichern: 0..63 PCM-Puffer, 64 Ringposition in Woertern,
; 68/72/76 Sicherung a5/a6/d7, 80/84 Ausgabeschritte in Byte je Block/Wert.

            section code,code
            xdef    _mp3_filterbank_18_ammx

; void mp3_filterbank_18_ammx(const int16_t time_samples_q12[18][32],
;                             int16_t V[1024],
;                             int *v_pos_ptr,
;                             const int16_t *packed_window,
;                             int16_t *pcm_dst,
;                             int channels,
;                             const int16_t *dct32_ammx_q15);

; 1   Eintritt und Stackrahmen
_mp3_filterbank_18_ammx:
            movea.l 4(sp),a0               ; Eingabe vor dem Sichern der Register lesen
            movea.l 20(sp),a1              ; Zieladresse des ersten PCM-Werts
            movem.l d2-d7/a2-a6,-(sp)      ; C-Aufrufer erwartet diese Register unveraendert
            suba.w  #88,sp                 ; Fester lokaler Speicher
            movea.l a0,a5                  ; Erste Zeile mit 32 Subbandwerten
            movea.l 144(sp),a0             ; Adresse der Ringposition
            move.l  (a0),64(sp)            ; Position lokal weiterfuehren
            movea.l a1,a6                  ; PCM-Ziel
            moveq   #17,d7                 ; DBRA zaehlt von 17 bis 0
            move.l  156(sp),d0             ; Abstand zweier PCM-Werte in Woertern
            add.l   d0,d0                  ; In Byte umrechnen
            move.l  d0,84(sp)              ; Schritt je PCM-Wert
            lsl.l   #5,d0                  ; 32 Werte je Block
            move.l  d0,80(sp)              ; Schritt je Block

            ; Konstanten pro Aufruf. a2/a3 und d2/d5 bleiben auch
            ; beim Ausgabepfad mit Abstand erhalten.
            movea.l 140(sp),a2          ; V_base
            lea     .fa_guard(pc),a3
            move.l  #$000007FF,d5
            moveq   #64,d2

; 2   Hauptschleife fuer einen Zeitschritt
.fa18_loop:
            move.l  64(sp),d0              ; Ringposition in Woertern
            subi.l  #64,d0                 ; Platz fuer 64 neue Werte
            andi.l  #1023,d0               ; Modulo 1024 Woerter
            move.l  d0,64(sp)              ; Start des neuen Ringblocks

; 3   Spiegelpaare mit x[i] und x[31-i] bilden.
; Die Differenzen bleiben bis zur ungeraden DCT in e0..e3.
            load    0(a5),e8               ; x[0..3]
            load    56(a5),e9              ; x[28..31]
            vperm   #$67452301,e9,e9,e9    ; Wortreihenfolge umkehren
            paddw   e9,e8,e4               ; Summe der vier Spiegelpaare
            psubw   e9,e8,e0               ; Differenz links minus rechts
            load    8(a5),e8               ; x[4..7]
            load    48(a5),e9              ; x[24..27]
            vperm   #$67452301,e9,e9,e9    ; Wortreihenfolge umkehren
            paddw   e9,e8,e5               ; Summe der vier Spiegelpaare
            psubw   e9,e8,e1               ; Differenz links minus rechts
            load    16(a5),e8              ; x[8..11]
            load    40(a5),e9              ; x[20..23]
            vperm   #$67452301,e9,e9,e9    ; Wortreihenfolge umkehren
            paddw   e9,e8,e6               ; Summe der vier Spiegelpaare
            psubw   e9,e8,e2               ; Differenz links minus rechts
            load    24(a5),e8              ; x[12..15]
            load    32(a5),e9              ; x[16..19]
            vperm   #$67452301,e9,e9,e9    ; Wortreihenfolge umkehren
            paddw   e9,e8,e7               ; Summe der vier Spiegelpaare
            psubw   e9,e8,e3               ; Differenz links minus rechts
            vperm   #$67452301,e7,e7,e7    ; Zweite Stufe: Summen spiegeln
            paddw   e7,e4,e12              ; EE[0..3]
            psubw   e7,e4,e14              ; EO[0..3]

            vperm   #$67452301,e6,e6,e6
            paddw   e6,e5,e13              ; EE[4..7]
            psubw   e6,e5,e15              ; EO[4..7]

; 4   DCT32. Y bezeichnet die 32 Ausgabewerte vor der Spiegelung.
; Ungerade DCT-Taps: K ist negiert. PSUBW erzeugt Aufrundung.
; Gerade DCT-Taps runden mit PMULH und PADDW ab.
; Jedes VPERM verteilt ein Eingabewort auf alle vier Spuren.
; Das erste Produkt jeder Gruppe ersetzt das Nullsetzen und die erste Addition.
            movea.l 160(sp),a0             ; Anfang der 384 DCT-Koeffizienten

; DCT   EE[0]   |   Koeffizienten ab Wort 0
            vperm   #$01010101,e12,e12,e4  ; EE[0] viermal in e4
            pmulh   (a0)+,e4,e8            ; Startwerte fuer Y[0,4,8,12]
            pmulh   (a0)+,e4,e9            ; Startwerte fuer Y[16,20,24,28]

; DCT   EE[1]   |   Koeffizienten ab Wort 8
            vperm   #$23232323,e12,e12,e4  ; EE[1] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[8..11] mal e4, obere Woerter
            psubw   e5,e8,e8               ; Negiertes Produkt abziehen von Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[12..15] mal e4, obere Woerter
            psubw   e5,e9,e9               ; Negiertes Produkt abziehen von Y[16,20,24,28]

; DCT   EE[2]   |   Koeffizienten ab Wort 16
            vperm   #$45454545,e12,e12,e4  ; EE[2] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[16..19] mal e4, obere Woerter
            paddw   e5,e8,e8               ; Addieren zu Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[20..23] mal e4, obere Woerter
            paddw   e5,e9,e9               ; Addieren zu Y[16,20,24,28]

; DCT   EE[3]   |   Koeffizienten ab Wort 24
            vperm   #$67676767,e12,e12,e4  ; EE[3] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[24..27] mal e4, obere Woerter
            psubw   e5,e8,e8               ; Negiertes Produkt abziehen von Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[28..31] mal e4, obere Woerter
            psubw   e5,e9,e9               ; Negiertes Produkt abziehen von Y[16,20,24,28]

; DCT   EE[4]   |   Koeffizienten ab Wort 32
            vperm   #$01010101,e13,e13,e4  ; EE[4] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[32..35] mal e4, obere Woerter
            paddw   e5,e8,e8               ; Addieren zu Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[36..39] mal e4, obere Woerter
            paddw   e5,e9,e9               ; Addieren zu Y[16,20,24,28]

; DCT   EE[5]   |   Koeffizienten ab Wort 40
            vperm   #$23232323,e13,e13,e4  ; EE[5] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[40..43] mal e4, obere Woerter
            psubw   e5,e8,e8               ; Negiertes Produkt abziehen von Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[44..47] mal e4, obere Woerter
            psubw   e5,e9,e9               ; Negiertes Produkt abziehen von Y[16,20,24,28]

; DCT   EE[6]   |   Koeffizienten ab Wort 48
            vperm   #$45454545,e13,e13,e4  ; EE[6] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[48..51] mal e4, obere Woerter
            paddw   e5,e8,e8               ; Addieren zu Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[52..55] mal e4, obere Woerter
            paddw   e5,e9,e9               ; Addieren zu Y[16,20,24,28]

; DCT   EE[7]   |   Koeffizienten ab Wort 56
            vperm   #$67676767,e13,e13,e4  ; EE[7] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[56..59] mal e4, obere Woerter
            psubw   e5,e8,e8               ; Negiertes Produkt abziehen von Y[0,4,8,12]
            pmulh   (a0)+,e4,e5            ; K[60..63] mal e4, obere Woerter
            psubw   e5,e9,e9               ; Negiertes Produkt abziehen von Y[16,20,24,28]

; DCT   EO[0]   |   Koeffizienten ab Wort 64
            vperm   #$01010101,e14,e14,e4  ; EO[0] viermal in e4
            pmulh   (a0)+,e4,e10           ; Startwerte fuer Y[2,6,10,14]
            pmulh   (a0)+,e4,e11           ; Startwerte fuer Y[18,22,26,30]

; DCT   EO[1]   |   Koeffizienten ab Wort 72
            vperm   #$23232323,e14,e14,e4  ; EO[1] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[72..75] mal e4, obere Woerter
            psubw   e5,e10,e10             ; Negiertes Produkt abziehen von Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[76..79] mal e4, obere Woerter
            psubw   e5,e11,e11             ; Negiertes Produkt abziehen von Y[18,22,26,30]

; DCT   EO[2]   |   Koeffizienten ab Wort 80
            vperm   #$45454545,e14,e14,e4  ; EO[2] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[80..83] mal e4, obere Woerter
            paddw   e5,e10,e10             ; Addieren zu Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[84..87] mal e4, obere Woerter
            paddw   e5,e11,e11             ; Addieren zu Y[18,22,26,30]

; DCT   EO[3]   |   Koeffizienten ab Wort 88
            vperm   #$67676767,e14,e14,e4  ; EO[3] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[88..91] mal e4, obere Woerter
            psubw   e5,e10,e10             ; Negiertes Produkt abziehen von Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[92..95] mal e4, obere Woerter
            psubw   e5,e11,e11             ; Negiertes Produkt abziehen von Y[18,22,26,30]

; DCT   EO[4]   |   Koeffizienten ab Wort 96
            vperm   #$01010101,e15,e15,e4  ; EO[4] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[96..99] mal e4, obere Woerter
            paddw   e5,e10,e10             ; Addieren zu Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[100..103] mal e4, obere Woerter
            paddw   e5,e11,e11             ; Addieren zu Y[18,22,26,30]

; DCT   EO[5]   |   Koeffizienten ab Wort 104
            vperm   #$23232323,e15,e15,e4  ; EO[5] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[104..107] mal e4, obere Woerter
            psubw   e5,e10,e10             ; Negiertes Produkt abziehen von Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[108..111] mal e4, obere Woerter
            psubw   e5,e11,e11             ; Negiertes Produkt abziehen von Y[18,22,26,30]

; DCT   EO[6]   |   Koeffizienten ab Wort 112
            vperm   #$45454545,e15,e15,e4  ; EO[6] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[112..115] mal e4, obere Woerter
            paddw   e5,e10,e10             ; Addieren zu Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[116..119] mal e4, obere Woerter
            paddw   e5,e11,e11             ; Addieren zu Y[18,22,26,30]

; DCT   EO[7]   |   Koeffizienten ab Wort 120
            vperm   #$67676767,e15,e15,e4  ; EO[7] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[120..123] mal e4, obere Woerter
            psubw   e5,e10,e10             ; Negiertes Produkt abziehen von Y[2,6,10,14]
            pmulh   (a0)+,e4,e5            ; K[124..127] mal e4, obere Woerter
            psubw   e5,e11,e11             ; Negiertes Produkt abziehen von Y[18,22,26,30]

; DCT   Differenz[0]   |   Koeffizienten ab Wort 128
            vperm   #$01010101,e0,e0,e4    ; Differenz[0] viermal in e4
            pmulh   (a0)+,e4,e12           ; Startwerte fuer Y[1,3,5,7]
            pmulh   (a0)+,e4,e13           ; Startwerte fuer Y[9,11,13,15]
            pmulh   (a0)+,e4,e14           ; Startwerte fuer Y[17,19,21,23]
            pmulh   (a0)+,e4,e15           ; Startwerte fuer Y[25,27,29,31]

; DCT   Differenz[1]   |   Koeffizienten ab Wort 144
            vperm   #$23232323,e0,e0,e4    ; Differenz[1] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[144..147] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[148..151] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[152..155] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[156..159] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[2]   |   Koeffizienten ab Wort 160
            vperm   #$45454545,e0,e0,e4    ; Differenz[2] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[160..163] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[164..167] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[168..171] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[172..175] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[3]   |   Koeffizienten ab Wort 176
            vperm   #$67676767,e0,e0,e4    ; Differenz[3] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[176..179] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[180..183] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[184..187] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[188..191] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[4]   |   Koeffizienten ab Wort 192
            vperm   #$01010101,e1,e1,e4    ; Differenz[4] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[192..195] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[196..199] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[200..203] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[204..207] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[5]   |   Koeffizienten ab Wort 208
            vperm   #$23232323,e1,e1,e4    ; Differenz[5] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[208..211] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[212..215] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[216..219] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[220..223] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[6]   |   Koeffizienten ab Wort 224
            vperm   #$45454545,e1,e1,e4    ; Differenz[6] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[224..227] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[228..231] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[232..235] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[236..239] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[7]   |   Koeffizienten ab Wort 240
            vperm   #$67676767,e1,e1,e4    ; Differenz[7] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[240..243] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[244..247] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[248..251] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[252..255] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[8]   |   Koeffizienten ab Wort 256
            vperm   #$01010101,e2,e2,e4    ; Differenz[8] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[256..259] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[260..263] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[264..267] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[268..271] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[9]   |   Koeffizienten ab Wort 272
            vperm   #$23232323,e2,e2,e4    ; Differenz[9] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[272..275] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[276..279] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[280..283] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[284..287] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[10]   |   Koeffizienten ab Wort 288
            vperm   #$45454545,e2,e2,e4    ; Differenz[10] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[288..291] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[292..295] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[296..299] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[300..303] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[11]   |   Koeffizienten ab Wort 304
            vperm   #$67676767,e2,e2,e4    ; Differenz[11] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[304..307] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[308..311] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[312..315] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[316..319] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[12]   |   Koeffizienten ab Wort 320
            vperm   #$01010101,e3,e3,e4    ; Differenz[12] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[320..323] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[324..327] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[328..331] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[332..335] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[13]   |   Koeffizienten ab Wort 336
            vperm   #$23232323,e3,e3,e4    ; Differenz[13] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[336..339] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[340..343] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[344..347] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[348..351] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; DCT   Differenz[14]   |   Koeffizienten ab Wort 352
            vperm   #$45454545,e3,e3,e4    ; Differenz[14] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[352..355] mal e4, obere Woerter
            paddw   e5,e12,e12             ; Addieren zu Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[356..359] mal e4, obere Woerter
            paddw   e5,e13,e13             ; Addieren zu Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[360..363] mal e4, obere Woerter
            paddw   e5,e14,e14             ; Addieren zu Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[364..367] mal e4, obere Woerter
            paddw   e5,e15,e15             ; Addieren zu Y[25,27,29,31]

; DCT   Differenz[15]   |   Koeffizienten ab Wort 368
            vperm   #$67676767,e3,e3,e4    ; Differenz[15] viermal in e4
            pmulh   (a0)+,e4,e5            ; K[368..371] mal e4, obere Woerter
            psubw   e5,e12,e12             ; Negiertes Produkt abziehen von Y[1,3,5,7]
            pmulh   (a0)+,e4,e5            ; K[372..375] mal e4, obere Woerter
            psubw   e5,e13,e13             ; Negiertes Produkt abziehen von Y[9,11,13,15]
            pmulh   (a0)+,e4,e5            ; K[376..379] mal e4, obere Woerter
            psubw   e5,e14,e14             ; Negiertes Produkt abziehen von Y[17,19,21,23]
            pmulh   (a0)+,e4,e5            ; K[380..383] mal e4, obere Woerter
            psubw   e5,e15,e15             ; Negiertes Produkt abziehen von Y[25,27,29,31]

; 5   DCT-Ergebnisse im Ring anordnen. R ist relativ zur aktuellen Position.
            move.l  64(sp),d0
            add.l   d0,d0                  ; Wortindex in Byteoffset umrechnen
            lea     (a2,d0.l),a4           ; Basis des aktuellen Ringblocks
            addi.l  #768,d0                ; 6 Bloecke zu je 128 Byte
            and.l   d5,d0                  ; Modulo 2048 Byte
            move.l  d0,d3                  ; Ringposition des ersten Fenstertaps

; R[0..15] = Y[16..31]. VPERM verschachtelt gerade und ungerade Werte.
            vperm   #$018923ab,e9,e11,e0
            vperm   #$45cd67ef,e9,e11,e1
            vperm   #$018923ab,e0,e14,e2   ; Q0 = R[0..3]
            vperm   #$45cd67ef,e0,e14,e3   ; Q1 = R[4..7]
            vperm   #$018923ab,e1,e15,e4   ; Q2 = R[8..11]
            vperm   #$45cd67ef,e1,e15,e5   ; Q3 = R[12..15]
            store   e2,(a4)
            store   e3,8(a4)
            store   e4,16(a4)
            store   e5,24(a4)

; R[16] = 0. Die Werte R[15..0] negiert nach R[17..32] spiegeln.
            clr.w   32(a4)
            peor    e6,e6,e6
            psubw   e2,e6,e0
            psubw   e3,e6,e1
            vperm   #$67452301,e0,e0,e0
            vperm   #$67452301,e1,e1,e1
            store   e0,58(a4)              ; R[29..32]
            store   e1,50(a4)              ; R[25..28]
            psubw   e4,e6,e0
            psubw   e5,e6,e1
            vperm   #$67452301,e0,e0,e0
            vperm   #$67452301,e1,e1,e1
            store   e0,42(a4)              ; R[21..24]
            store   e1,34(a4)              ; R[17..20]

            vperm   #$018923ab,e8,e10,e0

; R[48+j] und R[48-j] erhalten beide Y[j] fuer j = 0..15.
            vperm   #$45cd67ef,e8,e10,e1
            vperm   #$018923ab,e0,e12,e2   ; P0 = R[48..51]
            vperm   #$45cd67ef,e0,e12,e3   ; P1 = R[52..55]
            vperm   #$018923ab,e1,e13,e4   ; P2 = R[56..59]
            vperm   #$45cd67ef,e1,e13,e5   ; P3 = R[60..63]
            store   e2,96(a4)
            store   e3,104(a4)
            store   e4,112(a4)
            store   e5,120(a4)

            vperm   #$67452301,e2,e2,e2
            vperm   #$67452301,e3,e3,e3
            vperm   #$67452301,e4,e4,e4
            vperm   #$67452301,e5,e5,e5
            store   e2,90(a4)              ; R[45..48]
            store   e3,82(a4)              ; R[41..44]
            store   e4,74(a4)              ; R[37..40]
            store   e5,66(a4)              ; R[33..36]

; 6   Fensterung in der Reihenfolge 6..15, 0..5.
; Der Ring beginnt bei R, jede zweite Zeile nutzt die obere Haelfte.
; Die vier inneren Taps bilden zunaechst die NEGATIVE Summe in Q14.
; Danach stellen -4 und die Q16-Aussentaps die feinere Skala her.
            movea.l 148(sp),a4             ; Tabelle in Verarbeitungsreihenfolge
            move.l  #192,d1                ; gerade -> ungerade
            lea     (a2,d3.l),a0           ; Tap 6

; Tap 6 | R[384..415] | Q14 | Startwerte
            load    (a0)+,e0               ; R[384..387]
            add.l   d1,d3                  ; Offset fuer Tap 7
            load    (a0)+,e1               ; R[388..391]
            load    (a0)+,e2               ; R[392..395]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[396..399]
            pmulh   (a4)+,e0,e8            ; D[192..195] mal e0, obere Woerter
            pmulh   (a4)+,e1,e9            ; D[196..199] mal e1, obere Woerter
            pmulh   (a4)+,e2,e10           ; D[200..203] mal e2, obere Woerter
            pmulh   (a4)+,e3,e11           ; D[204..207] mal e3, obere Woerter
            load    (a0)+,e0               ; R[400..403]
            load    (a0)+,e1               ; R[404..407]
            load    (a0)+,e2               ; R[408..411]
            load    (a0)+,e3               ; R[412..415]
            pmulh   (a4)+,e0,e12           ; D[208..211] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e13           ; D[212..215] mal e1, obere Woerter
            pmulh   (a4)+,e2,e14           ; D[216..219] mal e2, obere Woerter
            pmulh   (a4)+,e3,e15           ; D[220..223] mal e3, obere Woerter

; Tap 7 | R[480..511] | Q14 | addieren
            load    (a0)+,e0               ; R[480..483]
            add.l   d2,d3                  ; Offset fuer Tap 8
            load    (a0)+,e1               ; R[484..487]
            load    (a0)+,e2               ; R[488..491]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[492..495]
            pmulh   (a4)+,e0,e4            ; D[224..227] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[228..231] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[232..235] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[236..239] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[496..499]
            load    (a0)+,e1               ; R[500..503]
            load    (a0)+,e2               ; R[504..507]
            load    (a0)+,e3               ; R[508..511]
            pmulh   (a4)+,e0,e4            ; D[240..243] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[244..247] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[248..251] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[252..255] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 8 | R[512..543] | Q14 | subtrahieren
            load    (a0)+,e0               ; R[512..515]
            add.l   d1,d3                  ; Offset fuer Tap 9
            load    (a0)+,e1               ; R[516..519]
            load    (a0)+,e2               ; R[520..523]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[524..527]
            pmulh   (a4)+,e0,e4            ; D[256..259] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[260..263] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[264..267] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[268..271] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[528..531]
            load    (a0)+,e1               ; R[532..535]
            load    (a0)+,e2               ; R[536..539]
            load    (a0)+,e3               ; R[540..543]
            pmulh   (a4)+,e0,e4            ; D[272..275] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[276..279] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[280..283] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[284..287] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 9 | R[608..639] | Q14 | subtrahieren
            load    (a0)+,e0               ; R[608..611]
            add.l   d2,d3                  ; Offset fuer Tap 10
            load    (a0)+,e1               ; R[612..615]
            load    (a0)+,e2               ; R[616..619]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[620..623]
            pmulh   (a4)+,e0,e4            ; D[288..291] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[292..295] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[296..299] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[300..303] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[624..627]
            load    (a0)+,e1               ; R[628..631]
            load    (a0)+,e2               ; R[632..635]
            load    (a0)+,e3               ; R[636..639]
            pmulh   (a4)+,e0,e4            ; D[304..307] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[308..311] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[312..315] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[316..319] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31
            ; Die aeusseren Taps koennen eine begrenzte Summe nicht
            ; mehr in den PCM-Bereich zurueckholen (tests/window.py).
            movea.l a3,a1
            load    (a1)+,e1            ; [4096 x4]
            load    (a1)+,e2            ; [-4096 x4]
            load    (a1)+,e3            ; [-4 x4], a1 zeigt jetzt auf .fa_clamp_consts

            pminsw  e1,e8,e8
            pminsw  e1,e9,e9
            pminsw  e1,e10,e10
            pminsw  e1,e11,e11
            pminsw  e1,e12,e12
            pminsw  e1,e13,e13
            pminsw  e1,e14,e14
            pminsw  e1,e15,e15

            pmaxsw  e2,e8,e8
            pmaxsw  e2,e9,e9
            pmaxsw  e2,e10,e10
            pmaxsw  e2,e11,e11
            pmaxsw  e2,e12,e12
            pmaxsw  e2,e13,e13
            pmaxsw  e2,e14,e14
            pmaxsw  e2,e15,e15

            ; Q14 -> Q16. Erst begrenzen, dann ohne Ueberlauf vervierfachen.
            dc.w    $fecb,$001b         ; mullw e3,e8,e8
            dc.w    $fecb,$111b         ; mullw e3,e9,e9
            dc.w    $fecb,$221b         ; mullw e3,e10,e10
            dc.w    $fecb,$331b         ; mullw e3,e11,e11
            dc.w    $fecb,$441b         ; mullw e3,e12,e12
            dc.w    $fecb,$551b         ; mullw e3,e13,e13
            dc.w    $fecb,$661b         ; mullw e3,e14,e14
            dc.w    $fecb,$771b         ; mullw e3,e15,e15

; Tap 10 | R[640..671] | Q16 | subtrahieren
            load    (a0)+,e0               ; R[640..643]
            add.l   d1,d3                  ; Offset fuer Tap 11
            load    (a0)+,e1               ; R[644..647]
            load    (a0)+,e2               ; R[648..651]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[652..655]
            pmulh   (a4)+,e0,e4            ; D[320..323] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[324..327] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[328..331] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[332..335] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[656..659]
            load    (a0)+,e1               ; R[660..663]
            load    (a0)+,e2               ; R[664..667]
            load    (a0)+,e3               ; R[668..671]
            pmulh   (a4)+,e0,e4            ; D[336..339] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[340..343] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[344..347] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[348..351] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 11 | R[736..767] | Q16 | subtrahieren
            load    (a0)+,e0               ; R[736..739]
            add.l   d2,d3                  ; Offset fuer Tap 12
            load    (a0)+,e1               ; R[740..743]
            load    (a0)+,e2               ; R[744..747]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[748..751]
            pmulh   (a4)+,e0,e4            ; D[352..355] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[356..359] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[360..363] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[364..367] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[752..755]
            load    (a0)+,e1               ; R[756..759]
            load    (a0)+,e2               ; R[760..763]
            load    (a0)+,e3               ; R[764..767]
            pmulh   (a4)+,e0,e4            ; D[368..371] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[372..375] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[376..379] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[380..383] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 12 | R[768..799] | Q16 | addieren
            load    (a0)+,e0               ; R[768..771]
            add.l   d1,d3                  ; Offset fuer Tap 13
            load    (a0)+,e1               ; R[772..775]
            load    (a0)+,e2               ; R[776..779]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[780..783]
            pmulh   (a4)+,e0,e4            ; D[384..387] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[388..391] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[392..395] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[396..399] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[784..787]
            load    (a0)+,e1               ; R[788..791]
            load    (a0)+,e2               ; R[792..795]
            load    (a0)+,e3               ; R[796..799]
            pmulh   (a4)+,e0,e4            ; D[400..403] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[404..407] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[408..411] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[412..415] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 13 | R[864..895] | Q16 | addieren
            load    (a0)+,e0               ; R[864..867]
            add.l   d2,d3                  ; Offset fuer Tap 14
            load    (a0)+,e1               ; R[868..871]
            load    (a0)+,e2               ; R[872..875]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[876..879]
            pmulh   (a4)+,e0,e4            ; D[416..419] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[420..423] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[424..427] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[428..431] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[880..883]
            load    (a0)+,e1               ; R[884..887]
            load    (a0)+,e2               ; R[888..891]
            load    (a0)+,e3               ; R[892..895]
            pmulh   (a4)+,e0,e4            ; D[432..435] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[436..439] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[440..443] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[444..447] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 14 | R[896..927] | Q16 | subtrahieren
            load    (a0)+,e0               ; R[896..899]
            add.l   d1,d3                  ; Offset fuer Tap 15
            load    (a0)+,e1               ; R[900..903]
            load    (a0)+,e2               ; R[904..907]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[908..911]
            pmulh   (a4)+,e0,e4            ; D[448..451] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[452..455] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[456..459] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[460..463] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[912..915]
            load    (a0)+,e1               ; R[916..919]
            load    (a0)+,e2               ; R[920..923]
            load    (a0)+,e3               ; R[924..927]
            pmulh   (a4)+,e0,e4            ; D[464..467] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[468..471] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[472..475] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[476..479] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 15 | R[992..1023] | Q16 | subtrahieren
            load    (a0)+,e0               ; R[992..995]
            add.l   d2,d3                  ; Offset fuer Tap 0
            load    (a0)+,e1               ; R[996..999]
            load    (a0)+,e2               ; R[1000..1003]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[1004..1007]
            pmulh   (a4)+,e0,e4            ; D[480..483] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[484..487] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[488..491] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[492..495] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[1008..1011]
            load    (a0)+,e1               ; R[1012..1015]
            load    (a0)+,e2               ; R[1016..1019]
            load    (a0)+,e3               ; R[1020..1023]
            pmulh   (a4)+,e0,e4            ; D[496..499] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[500..503] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[504..507] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[508..511] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 0 | R[0..31] | Q16 | addieren
            load    (a0)+,e0               ; R[0..3]
            add.l   d1,d3                  ; Offset fuer Tap 1
            load    (a0)+,e1               ; R[4..7]
            load    (a0)+,e2               ; R[8..11]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[12..15]
            pmulh   (a4)+,e0,e4            ; D[0..3] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[4..7] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[8..11] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[12..15] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[16..19]
            load    (a0)+,e1               ; R[20..23]
            load    (a0)+,e2               ; R[24..27]
            load    (a0)+,e3               ; R[28..31]
            pmulh   (a4)+,e0,e4            ; D[16..19] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[20..23] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[24..27] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[28..31] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 1 | R[96..127] | Q16 | addieren
            load    (a0)+,e0               ; R[96..99]
            add.l   d2,d3                  ; Offset fuer Tap 2
            load    (a0)+,e1               ; R[100..103]
            load    (a0)+,e2               ; R[104..107]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[108..111]
            pmulh   (a4)+,e0,e4            ; D[32..35] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[36..39] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[40..43] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[44..47] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[112..115]
            load    (a0)+,e1               ; R[116..119]
            load    (a0)+,e2               ; R[120..123]
            load    (a0)+,e3               ; R[124..127]
            pmulh   (a4)+,e0,e4            ; D[48..51] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[52..55] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[56..59] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[60..63] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 2 | R[128..159] | Q16 | subtrahieren
            load    (a0)+,e0               ; R[128..131]
            add.l   d1,d3                  ; Offset fuer Tap 3
            load    (a0)+,e1               ; R[132..135]
            load    (a0)+,e2               ; R[136..139]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[140..143]
            pmulh   (a4)+,e0,e4            ; D[64..67] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[68..71] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[72..75] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[76..79] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[144..147]
            load    (a0)+,e1               ; R[148..151]
            load    (a0)+,e2               ; R[152..155]
            load    (a0)+,e3               ; R[156..159]
            pmulh   (a4)+,e0,e4            ; D[80..83] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[84..87] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[88..91] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[92..95] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 3 | R[224..255] | Q16 | subtrahieren
            load    (a0)+,e0               ; R[224..227]
            add.l   d2,d3                  ; Offset fuer Tap 4
            load    (a0)+,e1               ; R[228..231]
            load    (a0)+,e2               ; R[232..235]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[236..239]
            pmulh   (a4)+,e0,e4            ; D[96..99] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[100..103] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[104..107] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[108..111] mal e3, obere Woerter
            psubw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            psubw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            psubw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            psubw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[240..243]
            load    (a0)+,e1               ; R[244..247]
            load    (a0)+,e2               ; R[248..251]
            load    (a0)+,e3               ; R[252..255]
            pmulh   (a4)+,e0,e4            ; D[112..115] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[116..119] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[120..123] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[124..127] mal e3, obere Woerter
            psubw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            psubw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            psubw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            psubw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 4 | R[256..287] | Q16 | addieren
            load    (a0)+,e0               ; R[256..259]
            add.l   d1,d3                  ; Offset fuer Tap 5
            load    (a0)+,e1               ; R[260..263]
            load    (a0)+,e2               ; R[264..267]
            and.l   d5,d3                  ; Umlauf bei 2048 Byte
            load    (a0)+,e3               ; R[268..271]
            pmulh   (a4)+,e0,e4            ; D[128..131] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[132..135] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[136..139] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[140..143] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[272..275]
            load    (a0)+,e1               ; R[276..279]
            load    (a0)+,e2               ; R[280..283]
            load    (a0)+,e3               ; R[284..287]
            pmulh   (a4)+,e0,e4            ; D[144..147] mal e0, obere Woerter
            lea     (a2,d3.l),a0           ; Startadresse des naechsten Taps
            pmulh   (a4)+,e1,e5            ; D[148..151] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[152..155] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[156..159] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; Tap 5 | R[352..383] | Q16 | addieren
            load    (a0)+,e0               ; R[352..355]
            load    (a0)+,e1               ; R[356..359]
            load    (a0)+,e2               ; R[360..363]
            load    (a0)+,e3               ; R[364..367]
            pmulh   (a4)+,e0,e4            ; D[160..163] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[164..167] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[168..171] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[172..175] mal e3, obere Woerter
            paddw   e4,e8,e8               ; Teilsumme der Spuren 0..3
            paddw   e5,e9,e9               ; Teilsumme der Spuren 4..7
            paddw   e6,e10,e10             ; Teilsumme der Spuren 8..11
            paddw   e7,e11,e11             ; Teilsumme der Spuren 12..15
            load    (a0)+,e0               ; R[368..371]
            load    (a0)+,e1               ; R[372..375]
            load    (a0)+,e2               ; R[376..379]
            load    (a0)+,e3               ; R[380..383]
            pmulh   (a4)+,e0,e4            ; D[176..179] mal e0, obere Woerter
            pmulh   (a4)+,e1,e5            ; D[180..183] mal e1, obere Woerter
            pmulh   (a4)+,e2,e6            ; D[184..187] mal e2, obere Woerter
            pmulh   (a4)+,e3,e7            ; D[188..191] mal e3, obere Woerter
            paddw   e4,e12,e12             ; Teilsumme der Spuren 16..19
            paddw   e5,e13,e13             ; Teilsumme der Spuren 20..23
            paddw   e6,e14,e14             ; Teilsumme der Spuren 24..27
            paddw   e7,e15,e15             ; Teilsumme der Spuren 28..31

; 7   PCM ausgeben. Die Library schreibt jeden Kanal in einen eigenen Puffer.
            movea.l a6,a0                  ; Schreibadresse dieses Blocks
            adda.l  80(sp),a6              ; Naechsten PCM-Block vorbereiten
            lea     64(a5),a5              ; Naechste 32 Eingabewerte
            move.l  84(sp),d6              ; Abstand zweier Ausgabewerte in Byte
            cmpi.l  #2,d6                  ; 2 Byte bedeutet direkt aufeinanderfolgende Werte
            bne.w   .fa_out_strided        ; Sonst einzeln mit Abstand schreiben

; 7a  Zusammenhaengende Ausgabe. Vor der Multiplikation auf -2048..2047 begrenzen.
; Nach dem Skalieren reicht dieser Pfad von -32768 bis +32752.
.fa_out_mono:
            ; a1 steht seit der Skalierung auf den PCM-Grenzen.
            load    (a1)+,e1               ; Obergrenze +2047
            load    (a1)+,e2               ; Untergrenze -2048
            load    (a1),e3                ; Faktor 16 je Spur

            pminsw  e1,e8,e8
            pminsw  e1,e9,e9
            pminsw  e1,e10,e10
            pminsw  e1,e11,e11
            pminsw  e1,e12,e12
            pminsw  e1,e13,e13
            pminsw  e1,e14,e14
            pminsw  e1,e15,e15

            pmaxsw  e2,e8,e8
            pmaxsw  e2,e9,e9
            pmaxsw  e2,e10,e10
            pmaxsw  e2,e11,e11
            pmaxsw  e2,e12,e12
            pmaxsw  e2,e13,e13
            pmaxsw  e2,e14,e14
            pmaxsw  e2,e15,e15

            dc.w    $fecb,$001b            ; mullw e3,e8,e8   (mal 16)
            dc.w    $fecb,$111b            ; mullw e3,e9,e9   (mal 16)
            dc.w    $fecb,$221b            ; mullw e3,e10,e10   (mal 16)
            dc.w    $fecb,$331b            ; mullw e3,e11,e11   (mal 16)
            dc.w    $fecb,$441b            ; mullw e3,e12,e12   (mal 16)
            dc.w    $fecb,$551b            ; mullw e3,e13,e13   (mal 16)
            dc.w    $fecb,$661b            ; mullw e3,e14,e14   (mal 16)
            dc.w    $fecb,$771b            ; mullw e3,e15,e15   (mal 16)

            store   e8,(a0)+               ; PCM[0..3] schreiben
            store   e9,(a0)+               ; PCM[4..7] schreiben
            store   e10,(a0)+              ; PCM[8..11] schreiben
            store   e11,(a0)+              ; PCM[12..15] schreiben
            store   e12,(a0)+              ; PCM[16..19] schreiben
            store   e13,(a0)+              ; PCM[20..23] schreiben
            store   e14,(a0)+              ; PCM[24..27] schreiben
            store   e15,(a0)+              ; PCM[28..31] schreiben
            bra.w   .fa_next_t

; 7b  Ausgabe mit Abstand. Den Block auf dem Stack zwischenspeichern.
; Hier wird erst skaliert und dann auf -32768..32767 begrenzt.
.fa_out_strided:
            move.l  d7,76(sp)
            move.l  a5,68(sp)
            move.l  a6,72(sp)
            lea     0(sp),a1
            store   e8,(a1)+
            store   e9,(a1)+
            store   e10,(a1)+
            store   e11,(a1)+
            store   e12,(a1)+
            store   e13,(a1)+
            store   e14,(a1)+
            store   e15,(a1)+
            lea     0(sp),a1
            move.l  #32767,d7
            movea.l #-32768,a5
            moveq   #7,d1                  ; Acht Gruppen mit je vier Werten

; Vier einzelne PCM-Werte skalieren, begrenzen und mit Schritt d6 speichern.
.fa_out:
            move.w  (a1)+,d0
            ext.l   d0                     ; Vorzeichen auf 32 Bit erweitern
            asl.l   #4,d0                  ; Mit 16 multiplizieren
            cmp.l   d7,d0
            ble.s   .faoh0                 ; Obergrenze eingehalten
            move.l  d7,d0
.faoh0:     cmp.l   a5,d0
            bge.s   .faol0                 ; Untergrenze eingehalten
            move.l  a5,d0
.faol0:     move.w  d0,(a0)
            adda.l  d6,a0                  ; Zum naechsten Wert dieses Kanals
            move.w  (a1)+,d0
            ext.l   d0                     ; Vorzeichen auf 32 Bit erweitern
            asl.l   #4,d0                  ; Mit 16 multiplizieren
            cmp.l   d7,d0
            ble.s   .faoh1                 ; Obergrenze eingehalten
            move.l  d7,d0
.faoh1:     cmp.l   a5,d0
            bge.s   .faol1                 ; Untergrenze eingehalten
            move.l  a5,d0
.faol1:     move.w  d0,(a0)
            adda.l  d6,a0                  ; Zum naechsten Wert dieses Kanals
            move.w  (a1)+,d0
            ext.l   d0                     ; Vorzeichen auf 32 Bit erweitern
            asl.l   #4,d0                  ; Mit 16 multiplizieren
            cmp.l   d7,d0
            ble.s   .faoh2                 ; Obergrenze eingehalten
            move.l  d7,d0
.faoh2:     cmp.l   a5,d0
            bge.s   .faol2                 ; Untergrenze eingehalten
            move.l  a5,d0
.faol2:     move.w  d0,(a0)
            adda.l  d6,a0                  ; Zum naechsten Wert dieses Kanals
            move.w  (a1)+,d0
            ext.l   d0                     ; Vorzeichen auf 32 Bit erweitern
            asl.l   #4,d0                  ; Mit 16 multiplizieren
            cmp.l   d7,d0
            ble.s   .faoh3                 ; Obergrenze eingehalten
            move.l  d7,d0
.faoh3:     cmp.l   a5,d0
            bge.s   .faol3                 ; Untergrenze eingehalten
            move.l  a5,d0
.faol3:     move.w  d0,(a0)
            adda.l  d6,a0                  ; Zum naechsten Wert dieses Kanals
            dbra.l  d1,.fa_out
            move.l  76(sp),d7
            movea.l 68(sp),a5
            movea.l 72(sp),a6

; 8   Schleifenende und Rueckkehr
.fa_next_t:
            dbra.l  d7,.fa18_loop          ; Weitere Zeitschritte bis alle 576 Werte vorliegen

            movea.l 144(sp),a0             ; Adresse der Ringposition zurueckholen
            move.l  64(sp),(a0)            ; Endposition fuer den naechsten Aufruf sichern

            adda.w  #88,sp                 ; Lokalen Speicher freigeben
            movem.l (sp)+,d2-d7/a2-a6      ; Register des Aufrufers wiederherstellen
            rts

            cnop    0,8
.fa_guard:
            dc.w    4096,4096,4096,4096
            dc.w    -4096,-4096,-4096,-4096
            dc.w    -4,-4,-4,-4
.fa_clamp_consts:
            dc.w    2047,2047,2047,2047
            dc.w    -2048,-2048,-2048,-2048
            dc.w    16,16,16,16
            end
