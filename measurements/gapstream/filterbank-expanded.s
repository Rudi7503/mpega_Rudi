; Lesefassung zur Messung, mit der Objektdatei des Decoders verglichen.
; d0 = Byteposition, d3 = naechste Sample-Adresse relativ zu a2.
; d1/d2 = alternierende Schritte 192/64, d5 = Ringmaske 2047.
; e8..e15 halten im Fenster 8 x 4 Ausgabewerte. PMULH nimmt je
; das hohe Wort eines vorzeichenbehafteten Produkts.
; mp3_dct32_ammx.s
; Apollo 68080 100%-AMMX 18-Step Polyphase Filterbank (4-wide AMMX DCT32 + 8-Chunk AMMX Windowing)
; vasmm68k_mot -Fhunk -m68080 -opt-speed
;
; Planar library path: signed high products, 16-bit wrapping sums.
; a5/a6 = input/output, d7 = time counter, d3/d5 = ring offset/mask.
; DCT: e0..3 odd inputs, e4..7 scratch, e8..15 independent sums.
; Window: e0..7 scratch, e8..15 sums, e16..23 = Vcur[0..31] until tap 0.
; a0 = coefficient cursor in DCT, sample cursor in window. a4 = window cursor.

            section code,code

            xdef    _mp3_filterbank_18_ammx

; void mp3_filterbank_18_ammx(const int16_t time_samples_q12[18][32],
;                             int16_t V[1024],
;                             int *v_pos_ptr,
;                             const int16_t *packed_window,
;                             int16_t *pcm_dst,
;                             int channels,
;                             const int16_t *dct32_ammx_q15);
_mp3_filterbank_18_ammx:
            movea.l 4(sp),a0
            movea.l 20(sp),a1
            movem.l d2-d7/a2-a6,-(sp)
            suba.w  #216,sp
            ; 0..63(sp): scratch64 (32x int16_t fuer DCT32-Out & pcm32)
            ; 64(sp)=vp in Bytes (nur bei Stride), 68(sp)=in_ptr, 72(sp)=pcm_dst, 76(sp)=t_rem
            ; 80(sp)=pcm_stride, 84(sp)=stride_bytes
            ; 88..151(sp) fuer ungerades d7, 152..215(sp) fuer gerades d7.
            ; args at 44 + 216 + 4 = 264(sp)
            movea.l a0,a5
            movea.l 272(sp),a0          ; v_pos_ptr
            movea.l a1,a6          ; a6 = pcm_dst (register-resident!)
            moveq   #17,d7              ; d7 = t_rem (register-resident!)
            move.l  284(sp),d0          ; channels
            add.l   d0,d0
            move.l  d0,84(sp)          ; stride_bytes = channels * 2
            lsl.l   #5,d0
            move.l  d0,80(sp)          ; pcm_stride = channels * 64

            ; Konstanten pro Aufruf. a2/a3 und d2/d5 bleiben auch
            ; beim Ausgabepfad mit Abstand erhalten.
            movea.l 268(sp),a2          ; V_base
            lea     .fa_guard(pc),a3
            move.l  #$000007FF,d5
            move.l  (a0),d0             ; d0 bleibt Ringposition in Bytes
            add.l   d0,d0
            move.l  84(sp),d6           ; Stride bleibt konstant
            moveq   #64,d2
.fa18_loop:
            ; Butterfly. Keep odd vectors live until the second pass.
            load    0(a5),e8
            subi.l  #128,d0             ; eine Zeile zurueck
            load    56(a5),e9
            and.l   d5,d0
            vperm   #$67452301,e9,e9,e9
            paddw   e9,e8,e4
            lea     (a2,d0.l),a4        ; Vcur
            psubw   e9,e8,e0
            load    8(a5),e8
            move.l  d0,d3
            load    48(a5),e9
            addi.l  #768,d3             ; Start bei Tap 6
            vperm   #$67452301,e9,e9,e9
            paddw   e9,e8,e5
            and.l   d5,d3
            psubw   e9,e8,e1
            load    16(a5),e8
            move.l  #192,d1
            load    40(a5),e9
            vperm   #$67452301,e9,e9,e9
            paddw   e9,e8,e6
            psubw   e9,e8,e2
            load    24(a5),e8
            load    32(a5),e9
            vperm   #$67452301,e9,e9,e9
            paddw   e9,e8,e7
            psubw   e9,e8,e3
            vperm   #$67452301,e7,e7,e7
            paddw   e7,e4,e12           ; ev_e[0..3] in e12!
            psubw   e7,e4,e14           ; ev_o[0..3] in e14!

            vperm   #$67452301,e6,e6,e6
            paddw   e6,e5,e13           ; ev_e[4..7] in e13!
            psubw   e6,e5,e15           ; ev_o[4..7] in e15!

            movea.l 288(sp),a0
            ; even DCT rows
            vperm   #$01010101,e12,e12,e4
            pmulh   (a0)+,e4,e8
            pmulh   (a0)+,e4,e9
            ; Wort 1 aus e12 vervierfachen.
            vperm   #$23232323,e12,e12,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            psubw      e5,e9,e9
            ; Wort 2 aus e12 vervierfachen.
            vperm   #$45454545,e12,e12,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            paddw      e5,e9,e9
            ; Wort 3 aus e12 vervierfachen.
            vperm   #$67676767,e12,e12,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            psubw      e5,e9,e9
            ; Wort 0 aus e13 vervierfachen.
            vperm   #$01010101,e13,e13,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            paddw      e5,e9,e9
            ; Wort 1 aus e13 vervierfachen.
            vperm   #$23232323,e13,e13,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            psubw      e5,e9,e9
            ; Wort 2 aus e13 vervierfachen.
            vperm   #$45454545,e13,e13,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            paddw      e5,e9,e9
            ; Wort 3 aus e13 vervierfachen.
            vperm   #$67676767,e13,e13,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e8,e8
            pmulh   (a0)+,e4,e5
            psubw      e5,e9,e9
            vperm   #$01010101,e14,e14,e4
            pmulh   (a0)+,e4,e10
            pmulh   (a0)+,e4,e11
            ; Wort 1 aus e14 vervierfachen.
            vperm   #$23232323,e14,e14,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            psubw      e5,e11,e11
            ; Wort 2 aus e14 vervierfachen.
            vperm   #$45454545,e14,e14,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            paddw      e5,e11,e11
            ; Wort 3 aus e14 vervierfachen.
            vperm   #$67676767,e14,e14,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            psubw      e5,e11,e11
            ; Wort 0 aus e15 vervierfachen.
            vperm   #$01010101,e15,e15,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            paddw      e5,e11,e11
            ; Wort 1 aus e15 vervierfachen.
            vperm   #$23232323,e15,e15,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            psubw      e5,e11,e11
            ; Wort 2 aus e15 vervierfachen.
            vperm   #$45454545,e15,e15,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            paddw      e5,e11,e11
            ; Wort 3 aus e15 vervierfachen.
            vperm   #$67676767,e15,e15,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e10,e10
            pmulh   (a0)+,e4,e5
            psubw      e5,e11,e11
            ; odd DCT rows
            vperm   #$01010101,e0,e0,e4
            pmulh   (a0)+,e4,e12
            pmulh   (a0)+,e4,e13
            pmulh   (a0)+,e4,e14
            pmulh   (a0)+,e4,e15
            ; Wort 1 aus e0 vervierfachen.
            vperm   #$23232323,e0,e0,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 2 aus e0 vervierfachen.
            vperm   #$45454545,e0,e0,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 3 aus e0 vervierfachen.
            vperm   #$67676767,e0,e0,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 0 aus e1 vervierfachen.
            vperm   #$01010101,e1,e1,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 1 aus e1 vervierfachen.
            vperm   #$23232323,e1,e1,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 2 aus e1 vervierfachen.
            vperm   #$45454545,e1,e1,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 3 aus e1 vervierfachen.
            vperm   #$67676767,e1,e1,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 0 aus e2 vervierfachen.
            vperm   #$01010101,e2,e2,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 1 aus e2 vervierfachen.
            vperm   #$23232323,e2,e2,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 2 aus e2 vervierfachen.
            vperm   #$45454545,e2,e2,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 3 aus e2 vervierfachen.
            vperm   #$67676767,e2,e2,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 0 aus e3 vervierfachen.
            vperm   #$01010101,e3,e3,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 1 aus e3 vervierfachen.
            vperm   #$23232323,e3,e3,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15
            ; Wort 2 aus e3 vervierfachen.
            vperm   #$45454545,e3,e3,e4
            pmulh   (a0)+,e4,e5
            paddw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            paddw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            paddw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            paddw      e5,e15,e15
            ; Wort 3 aus e3 vervierfachen.
            vperm   #$67676767,e3,e3,e4
            pmulh   (a0)+,e4,e5
            psubw      e5,e12,e12
            pmulh   (a0)+,e4,e5
            psubw      e5,e13,e13
            pmulh   (a0)+,e4,e5
            psubw      e5,e14,e14
            pmulh   (a0)+,e4,e5
            psubw      e5,e15,e15

            ; --- 3b. Pure-AMMX Vcur[0..63] Distribution via VPERM + PSUBW ---
            ; Vcur[0..15]  (0..31(a4)):   [ee_hi, odd_hi_even, eo_hi, odd_hi_odd]
            vperm   #$018923ab,e9,e11,e0
            vperm   #$45cd67ef,e9,e11,e1
            vperm   #$018923ab,e0,e14,e16    ; Q0 = Vcur[0..3]
            vperm   #$45cd67ef,e0,e14,e17    ; Q1 = Vcur[4..7]
            vperm   #$018923ab,e1,e15,e18    ; Q2 = Vcur[8..11]
            vperm   #$45cd67ef,e1,e15,e19    ; Q3 = Vcur[12..15]
            store   e16,(a4)
            store   e17,8(a4)
            store   e18,16(a4)
            store   e19,24(a4)

            ; Mitte in 8-Byte-Schritten schreiben. Q = Vcur[0..15].
            ; e6/e1/e2/e3 = -Q, e0 = Null, e20..23 = gespiegelte Worte.
            peor    e0,e0,e0
            psubw   e16,e0,e6
            psubw   e17,e0,e1
            psubw   e18,e0,e2
            psubw   e19,e0,e3
            vperm   #$01efcdab,e0,e3,e20   ; 0, -Q15, -Q14, -Q13
            store   e20,32(a4)
            vperm   #$01efcdab,e3,e2,e21   ; -Q12 bis -Q9
            store   e21,40(a4)
            vperm   #$01efcdab,e2,e1,e22   ; -Q8 bis -Q5
            store   e22,48(a4)
            vperm   #$01efcdab,e1,e6,e23   ; -Q4 bis -Q1
            store   e23,56(a4)
            ; -Q0 bleibt in e6 bis P15 bereitsteht.

            ; P = Vcur[48..63]
            vperm   #$018923ab,e8,e10,e0
            vperm   #$45cd67ef,e8,e10,e1
            vperm   #$018923ab,e0,e12,e2    ; P0 = Vcur[48..51]
            vperm   #$45cd67ef,e0,e12,e3    ; P1 = Vcur[52..55]
            vperm   #$018923ab,e1,e13,e4    ; P2 = Vcur[56..59]
            vperm   #$45cd67ef,e1,e13,e5    ; P3 = Vcur[60..63]
            store   e2,96(a4)
            store   e3,104(a4)
            store   e4,112(a4)
            store   e5,120(a4)

            vperm   #$01efcdab,e6,e5,e7   ; -Q0, P15, P14, P13
            store   e7,64(a4)
            vperm   #$01efcdab,e5,e4,e7   ; P12 bis P9
            store   e7,72(a4)
            vperm   #$01efcdab,e4,e3,e7   ; P8 bis P5
            store   e7,80(a4)
            vperm   #$01efcdab,e3,e2,e7   ; P4 bis P1
            store   e7,88(a4)

            ; --- 4. AMMX 512-tap Direct Window (24 E-Register e0..e23, 8 Chunks parallel) ---
            movea.l 276(sp),a4          ; packed_window
            ; Taps 6..9 zunaechst mit umgekehrtem Vorzeichen.
            ; Der Faktor -4 stellt das Vorzeichen beim Skalieren wieder her.
            lea     (a2,d3.l),a0
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e8
            pmulh   (a4)+,e1,e9
            pmulh   (a4)+,e2,e10
            pmulh   (a4)+,e3,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e12
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e13
            pmulh   (a4)+,e2,e14
            pmulh   (a4)+,e3,e15

            ; Tap 7, Q14. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Tap 8, Q14. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 9, Q14. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15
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


            ; Q16: Taps mit Abstand zwei. d7 zaehlt 17..0.
            ; Paare (0,2), (1,3), (4,6), (5,7) usw. Rest 16,17 einzeln.
            cmpi.l  #2,d7
            blo.w   .single
            btst    #1,d7
            bne.w   .consume
            ; Tap 0 ist bereits in Registern. Tap 2 hat negatives
            ; Vorzeichen. Sein Produkt initialisiert die negative Summe.
            ; a1 = zweiter Koeffizientenzeiger, nachher PCM-Grenzen.
            lea     512(a4),a1
            lea     384(a4),a4
            pmulh   (a4)+,e16,e0
            pmulh   (a1)+,e16,e16
            pmulh   (a4)+,e17,e1
            pmulh   (a1)+,e17,e17
            pmulh   (a4)+,e18,e2
            pmulh   (a1)+,e18,e18
            pmulh   (a4)+,e19,e3
            pmulh   (a1)+,e19,e19
            pmulh   (a4)+,e20,e4
            pmulh   (a1)+,e20,e20
            pmulh   (a4)+,e21,e5
            pmulh   (a1)+,e21,e21
            pmulh   (a4)+,e22,e6
            pmulh   (a1)+,e22,e22
            pmulh   (a4)+,e23,e7
            pmulh   (a1)+,e23,e23
            paddw   e0,e8,e8
            lea     -448(a4),a4
            paddw   e1,e9,e9
            paddw   e2,e10,e10
            lea     128(a4),a1
            paddw   e3,e11,e11
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; e16..23 sammeln den negativen Beitrag fuer Tap 12 in t+2.

            ; Tap 10, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e8,e8
            psubw   e4,e16,e16
            psubw   e1,e9,e9
            psubw   e5,e17,e17
            psubw   e2,e10,e10
            psubw   e6,e18,e18
            psubw   e3,e11,e11
            psubw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e12,e12
            psubw   e4,e20,e20
            psubw   e1,e13,e13
            psubw   e5,e21,e21
            psubw   e2,e14,e14
            psubw   e6,e22,e22
            psubw   e3,e15,e15
            psubw   e7,e23,e23

            ; e16..23 sammeln den negativen Beitrag fuer Tap 13 in t+2.

            ; Tap 11, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e8,e8
            psubw   e4,e16,e16
            psubw   e1,e9,e9
            psubw   e5,e17,e17
            psubw   e2,e10,e10
            psubw   e6,e18,e18
            psubw   e3,e11,e11
            psubw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e12,e12
            psubw   e4,e20,e20
            psubw   e1,e13,e13
            psubw   e5,e21,e21
            psubw   e2,e14,e14
            psubw   e6,e22,e22
            psubw   e3,e15,e15
            psubw   e7,e23,e23

            ; e16..23 sammeln den negativen Beitrag fuer Tap 14 in t+2.

            ; Tap 12, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            paddw   e0,e8,e8
            paddw   e4,e16,e16
            paddw   e1,e9,e9
            paddw   e5,e17,e17
            paddw   e2,e10,e10
            paddw   e6,e18,e18
            paddw   e3,e11,e11
            paddw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            paddw   e0,e12,e12
            paddw   e4,e20,e20
            paddw   e1,e13,e13
            paddw   e5,e21,e21
            paddw   e2,e14,e14
            paddw   e6,e22,e22
            paddw   e3,e15,e15
            paddw   e7,e23,e23

            ; e16..23 sammeln den negativen Beitrag fuer Tap 15 in t+2.

            ; Tap 13, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            paddw   e0,e8,e8
            paddw   e4,e16,e16
            paddw   e1,e9,e9
            paddw   e5,e17,e17
            paddw   e2,e10,e10
            paddw   e6,e18,e18
            paddw   e3,e11,e11
            paddw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            paddw   e0,e12,e12
            paddw   e4,e20,e20
            paddw   e1,e13,e13
            paddw   e5,e21,e21
            paddw   e2,e14,e14
            paddw   e6,e22,e22
            paddw   e3,e15,e15
            paddw   e7,e23,e23

            ; Tap 14, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 15, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15
            lea     64(a4),a4           ; Tap 0 ist fertig
            lea     128(a4),a1          ; Tap 3
            move.l  d0,d3
            add.l   d1,d3
            and.l   d5,d3
            lea     (a2,d3.l),a0

            ; e16..23 sammeln den negativen Beitrag fuer Tap 3 in t+2.

            ; Tap 1, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            paddw   e0,e8,e8
            paddw   e4,e16,e16
            paddw   e1,e9,e9
            paddw   e5,e17,e17
            paddw   e2,e10,e10
            paddw   e6,e18,e18
            paddw   e3,e11,e11
            paddw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            paddw   e0,e12,e12
            paddw   e4,e20,e20
            paddw   e1,e13,e13
            paddw   e5,e21,e21
            paddw   e2,e14,e14
            paddw   e6,e22,e22
            paddw   e3,e15,e15
            paddw   e7,e23,e23

            ; e16..23 sammeln den negativen Beitrag fuer Tap 4 in t+2.

            ; Tap 2, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e8,e8
            psubw   e4,e16,e16
            psubw   e1,e9,e9
            psubw   e5,e17,e17
            psubw   e2,e10,e10
            psubw   e6,e18,e18
            psubw   e3,e11,e11
            psubw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e12,e12
            psubw   e4,e20,e20
            psubw   e1,e13,e13
            psubw   e5,e21,e21
            psubw   e2,e14,e14
            psubw   e6,e22,e22
            psubw   e3,e15,e15
            psubw   e7,e23,e23

            ; e16..23 sammeln den negativen Beitrag fuer Tap 5 in t+2.

            ; Tap 3, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e8,e8
            psubw   e4,e16,e16
            psubw   e1,e9,e9
            psubw   e5,e17,e17
            psubw   e2,e10,e10
            psubw   e6,e18,e18
            psubw   e3,e11,e11
            psubw   e7,e19,e19
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a1)+,e0,e4
            pmulh   (a4)+,e0,e0
            lea     (a2,d3.l),a0
            pmulh   (a1)+,e1,e5
            pmulh   (a4)+,e1,e1
            pmulh   (a1)+,e2,e6
            pmulh   (a4)+,e2,e2
            pmulh   (a1)+,e3,e7
            pmulh   (a4)+,e3,e3
            psubw   e0,e12,e12
            psubw   e4,e20,e20
            psubw   e1,e13,e13
            psubw   e5,e21,e21
            psubw   e2,e14,e14
            psubw   e6,e22,e22
            psubw   e3,e15,e15
            psubw   e7,e23,e23

            ; Tap 4, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Tap 5, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15
            lea     24(a3),a1           ; PCM-Grenzen wiederherstellen
            lea     88(sp),a0
            btst    #0,d7
            bne.s   .save_two
            lea     64(a0),a0
.save_two:
            store   e16,(a0)+
            store   e17,(a0)+
            store   e18,(a0)+
            store   e19,(a0)+
            store   e20,(a0)+
            store   e21,(a0)+
            store   e22,(a0)+
            store   e23,(a0)+
            bra.w   .emit
.consume:
            ; Nur 10,11,0,1 fehlen. Die Ringzeilen fuer 0 und 1 sind neu.

            ; Tap 10, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 11, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15
            lea     256(a4),a4
            ; Tap 0: Vcur[0..31] liegt seit der Verteilung in e16..e23.
            ; Der Ring bleibt fuer spaetere Zeitschritte vollstaendig.
            ; Tap 1 beginnt bei Vcur + 192 Bytes modulo 2048.
            pmulh   (a4)+,e16,e0
            move.l  d0,d3
            pmulh   (a4)+,e17,e1
            add.l   d1,d3
            pmulh   (a4)+,e18,e2
            and.l   d5,d3
            pmulh   (a4)+,e19,e3
            lea     (a2,d3.l),a0
            paddw   e0,e8,e8
            paddw   e1,e9,e9
            paddw   e2,e10,e10
            paddw   e3,e11,e11
            pmulh   (a4)+,e20,e0
            pmulh   (a4)+,e21,e1
            pmulh   (a4)+,e22,e2
            pmulh   (a4)+,e23,e3
            paddw   e0,e12,e12
            paddw   e1,e13,e13
            paddw   e2,e14,e14
            paddw   e3,e15,e15


            ; Tap 1, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15
            lea     88(sp),a0
            btst    #0,d7
            bne.s   .subtract_two
            lea     64(a0),a0
.subtract_two:
            psubw   (a0)+,e8,e8
            psubw   (a0)+,e9,e9
            psubw   (a0)+,e10,e10
            psubw   (a0)+,e11,e11
            psubw   (a0)+,e12,e12
            psubw   (a0)+,e13,e13
            psubw   (a0)+,e14,e14
            psubw   (a0)+,e15,e15
            bra.w   .emit
.single:
            ; Q16: Taps 10..15 und 0..5. Der Ring springt 15 -> 0.

            ; Tap 10, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 11, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 12, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Tap 13, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Tap 14, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 15, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 0: Vcur[0..31] liegt seit der Verteilung in e16..e23.
            ; Der Ring bleibt fuer spaetere Zeitschritte vollstaendig.
            ; Tap 1 beginnt bei Vcur + 192 Bytes modulo 2048.
            pmulh   (a4)+,e16,e0
            move.l  d0,d3
            pmulh   (a4)+,e17,e1
            add.l   d1,d3
            pmulh   (a4)+,e18,e2
            and.l   d5,d3
            pmulh   (a4)+,e19,e3
            lea     (a2,d3.l),a0
            paddw   e0,e8,e8
            paddw   e1,e9,e9
            paddw   e2,e10,e10
            paddw   e3,e11,e11
            pmulh   (a4)+,e20,e0
            pmulh   (a4)+,e21,e1
            pmulh   (a4)+,e22,e2
            pmulh   (a4)+,e23,e3
            paddw   e0,e12,e12
            paddw   e1,e13,e13
            paddw   e2,e14,e14
            paddw   e3,e15,e15


            ; Tap 1, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Tap 2, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 3, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d2,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Tap 4, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            add.l   d1,d3
            load    (a0)+,e1
            load    (a0)+,e2
            and.l   d5,d3
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            lea     (a2,d3.l),a0
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Tap 5, Q16. Erst Samples 0..15, dann 16..31.
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    (a0)+,e0
            load    (a0)+,e1
            load    (a0)+,e2
            load    (a0)+,e3
            pmulh   (a4)+,e0,e4
            pmulh   (a4)+,e1,e5
            pmulh   (a4)+,e2,e6
            pmulh   (a4)+,e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

.emit:
            ; --- 5. Shift << 4, Clamp, Store ---
            movea.l a6,a0               ; pcm_dst
            adda.l  80(sp),a6          ; pcm_dst += pcm_stride
            lea     64(a5),a5           ; in_ptr += 64
            cmpi.l  #2,d6
            bne.w   .fa_out_strided

.fa_out_mono:
            ; a1 steht seit der Skalierung auf den PCM-Grenzen.
            load    (a1)+,e1            ; [2047 x4]
            load    (a1)+,e2            ; [-2048 x4]
            load    (a1),e3             ; [16 x4]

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

            ; << 4 via 8x AMMX MULLW (* 16)
            dc.w    $fecb,$001b         ; mullw e3,e8,e8
            dc.w    $fecb,$111b         ; mullw e3,e9,e9
            dc.w    $fecb,$221b         ; mullw e3,e10,e10
            dc.w    $fecb,$331b         ; mullw e3,e11,e11
            dc.w    $fecb,$441b         ; mullw e3,e12,e12
            dc.w    $fecb,$551b         ; mullw e3,e13,e13
            dc.w    $fecb,$661b         ; mullw e3,e14,e14
            dc.w    $fecb,$771b         ; mullw e3,e15,e15

            store   e8,(a0)+
            store   e9,(a0)+
            store   e10,(a0)+
            store   e11,(a0)+
            store   e12,(a0)+
            store   e13,(a0)+
            store   e14,(a0)+
            store   e15,(a0)+
            bra.w   .fa_next_t

.fa_out_strided:
            move.l  d0,64(sp)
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
            moveq   #7,d1

.fa_out:
            move.w  (a1)+,d0
            ext.l   d0
            asl.l   #4,d0
            cmp.l   d7,d0
            ble.s   .faoh0
            move.l  d7,d0
.faoh0:     cmp.l   a5,d0
            bge.s   .faol0
            move.l  a5,d0
.faol0:     move.w  d0,(a0)
            adda.l  d6,a0
            move.w  (a1)+,d0
            ext.l   d0
            asl.l   #4,d0
            cmp.l   d7,d0
            ble.s   .faoh1
            move.l  d7,d0
.faoh1:     cmp.l   a5,d0
            bge.s   .faol1
            move.l  a5,d0
.faol1:     move.w  d0,(a0)
            adda.l  d6,a0
            move.w  (a1)+,d0
            ext.l   d0
            asl.l   #4,d0
            cmp.l   d7,d0
            ble.s   .faoh2
            move.l  d7,d0
.faoh2:     cmp.l   a5,d0
            bge.s   .faol2
            move.l  a5,d0
.faol2:     move.w  d0,(a0)
            adda.l  d6,a0
            move.w  (a1)+,d0
            ext.l   d0
            asl.l   #4,d0
            cmp.l   d7,d0
            ble.s   .faoh3
            move.l  d7,d0
.faoh3:     cmp.l   a5,d0
            bge.s   .faol3
            move.l  a5,d0
.faol3:     move.w  d0,(a0)
            adda.l  d6,a0
            dbra.l  d1,.fa_out
            move.l  64(sp),d0
            move.l  76(sp),d7
            movea.l 68(sp),a5
            movea.l 72(sp),a6

.fa_next_t:
            dbra.l  d7,.fa18_loop

            movea.l 272(sp),a0
            lsr.l   #1,d0               ; zurueck zur Wortposition
            move.l  d0,(a0)

            adda.w  #216,sp
            movem.l (sp)+,d2-d7/a2-a6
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
