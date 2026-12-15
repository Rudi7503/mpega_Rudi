; mp3_dct32_ammx.s
; Apollo 68080 100%-AMMX 18-Step Polyphase Filterbank (4-wide AMMX DCT32 + 8-Chunk AMMX Windowing)
; vasmm68k_mot -Fhunk -m68080 -opt-speed
;
; Ersetzt die 384 skalaren MACL-Befehle der DCT32 durch 4-fach parallele AMMX-Vektoren:
;   1. Butterfly-Stufe: in_q16[0..31] -> ev_e[0..7], ev_o[0..7], od[0..15] in Q12 (>> 4)
;      als 4x replizierte 64-Bit-Quadwords auf dem Stack.
;   2. 4-wide AMMX-DCT32 (pmulh + paddw mit Q15-Koeffizienten -> Q11):
;      - Pass 1a (ee):  8 Taps -> e8 (lo), e9 (hi)
;      - Pass 1b (eo):  8 Taps -> e10 (lo), e11 (hi)
;      - Pass 2  (odd): 16 Taps -> e12/e13 (lo), e14/e15 (hi)
;      Summe: 96 pmulh + 96 paddw statt 384 MACL + 32 MOVEC + 32 Clamps!
;   3. 8-Chunk AMMX 512-Tap Windowing (16 E-Register e0..e15) + 1-Branch .fb_out_mono.

            section code,code

            xdef    _mp3_filterbank_18_ammx

; void mp3_filterbank_18_ammx(const int32_t time_samples_q16[18][32],
;                             int16_t V[1024],
;                             int *v_pos_ptr,
;                             const int16_t *d_q14,
;                             int16_t *pcm_dst,
;                             int channels,
;                             const int16_t *dct32_ammx_q15);
_mp3_filterbank_18_ammx:
            movem.l d2-d7/a2-a6,-(sp)
            suba.w  #344,sp
            ; 0..63(sp)   : ev_e[8] (je 4x int16_t Q12)
            ; 64..127(sp) : ev_o[8] (je 4x int16_t Q12)
            ; 128..255(sp): od[16]  (je 4x int16_t Q12)
            ; 256..319(sp): scratch64 (32x int16_t fuer DCT32-Out & pcm32)
            ; 320(sp)=vp, 324(sp)=in_ptr, 328(sp)=pcm_dst, 332(sp)=t_rem
            ; 336(sp)=pcm_stride, 340(sp)=stride_bytes
            ; args at 44 + 344 + 4 = 392(sp)
            movea.l 400(sp),a0          ; v_pos_ptr
            move.l  (a0),320(sp)        ; vp
            move.l  392(sp),324(sp)     ; in_ptr
            move.l  408(sp),328(sp)     ; pcm_dst
            moveq   #17,d0
            move.l  d0,332(sp)          ; t_rem = 17..0
            move.l  412(sp),d0          ; channels
            add.l   d0,d0
            move.l  d0,340(sp)          ; stride_bytes = channels * 2
            lsl.l   #5,d0
            move.l  d0,336(sp)          ; pcm_stride = channels * 64

.fa18_loop:
            ; --- 1. Ringbuffer vp = (vp - 64) & 1023 ---
            move.l  320(sp),d0
            subi.l  #64,d0
            andi.l  #1023,d0
            move.l  d0,320(sp)
            add.l   d0,d0
            movea.l 396(sp),a4          ; V_base
            adda.l  d0,a4               ; a4 = Vcur

            ; --- 2. Butterfly 1: in[0..31] -> ev[0..15] in 256(sp) (32-bit), od[0..15] als int16_t Q12 in 32(sp) ---
            movea.l 324(sp),a0          ; in_ptr
            lea     128(a0),a1
            lea     256(sp),a2          ; temp ev[0..15] (64 Bytes)
            lea     32(sp),a3           ; od[0..15] (32 Bytes, 16x int16_t)
            moveq   #15,d0
.fa_bfly1:
            move.l  (a0)+,d1
            move.l  -(a1),d2
            move.l  d1,d3               ; Fusing-Paar: move.l + sub.l
            sub.l   d2,d3               ; od_q16
            add.l   d2,d1               ; ev_q16
            move.l  d1,(a2)+
            asr.l   #4,d3               ; od_q12
            move.w  d3,(a3)+
            dbra.l  d0,.fa_bfly1

            ; --- Butterfly 2: ev[0..15] -> ev_e[0..7] in 0(sp), ev_o[0..7] in 16(sp) (je 16 Bytes) ---
            lea     256(sp),a0          ; &ev[0]
            lea     320(sp),a1          ; &ev[16]
            movea.l sp,a2               ; &ev_e[0]
            lea     16(sp),a3           ; &ev_o[0]
            moveq   #7,d0
.fa_bfly2:
            move.l  (a0)+,d1
            move.l  -(a1),d2
            move.l  d1,d3               ; Fusing-Paar
            sub.l   d2,d3               ; ev_o_q16
            add.l   d2,d1               ; ev_e_q16
            asr.l   #4,d1
            move.w  d1,(a2)+
            asr.l   #4,d3
            move.w  d3,(a3)+
            dbra.l  d0,.fa_bfly2

            ; --- 3. 4-wide AMMX DCT32 (mit vperm-Splatting: 8 statt 32 Schleifendurchlaeufe) ---
            movea.l 416(sp),a0          ; dct32_ammx_q15
            movea.l sp,a1               ; ev_e[0..7]
            peor    e8,e8,e8            ; ee_lo
            peor    e9,e9,e9            ; ee_hi
            moveq   #1,d0
.fa_ee:
            load    (a1)+,e0
            vperm   #$01010101,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e8,e8
            pmulh   (a0)+,e1,e3
            paddw   e3,e9,e9
            vperm   #$23232323,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e8,e8
            pmulh   (a0)+,e1,e3
            paddw   e3,e9,e9
            vperm   #$45454545,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e8,e8
            pmulh   (a0)+,e1,e3
            paddw   e3,e9,e9
            vperm   #$67676767,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e8,e8
            pmulh   (a0)+,e1,e3
            paddw   e3,e9,e9
            dbra.l  d0,.fa_ee

            ; Pass 1b: ev_o[0..7] (a1 zeigt bereits auf 16(sp)!)
            peor    e10,e10,e10         ; eo_lo
            peor    e11,e11,e11         ; eo_hi
            moveq   #1,d0
.fa_eo:
            load    (a1)+,e0
            vperm   #$01010101,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e10,e10
            pmulh   (a0)+,e1,e3
            paddw   e3,e11,e11
            vperm   #$23232323,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e10,e10
            pmulh   (a0)+,e1,e3
            paddw   e3,e11,e11
            vperm   #$45454545,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e10,e10
            pmulh   (a0)+,e1,e3
            paddw   e3,e11,e11
            vperm   #$67676767,e0,e0,e1
            pmulh   (a0)+,e1,e2
            paddw   e2,e10,e10
            pmulh   (a0)+,e1,e3
            paddw   e3,e11,e11
            dbra.l  d0,.fa_eo

            ; Pass 2: od[0..15] (a1 zeigt bereits auf 32(sp)!)
            peor    e12,e12,e12         ; odd_lo0
            peor    e13,e13,e13         ; odd_lo1
            peor    e14,e14,e14         ; odd_hi0
            peor    e15,e15,e15         ; odd_hi1
            moveq   #3,d0
.fa_odd:
            load    (a1)+,e0
            vperm   #$01010101,e0,e0,e5
            pmulh   (a0)+,e5,e1
            paddw   e1,e12,e12
            pmulh   (a0)+,e5,e2
            paddw   e2,e13,e13
            pmulh   (a0)+,e5,e3
            paddw   e3,e14,e14
            pmulh   (a0)+,e5,e4
            paddw   e4,e15,e15

            vperm   #$23232323,e0,e0,e5
            pmulh   (a0)+,e5,e1
            paddw   e1,e12,e12
            pmulh   (a0)+,e5,e2
            paddw   e2,e13,e13
            pmulh   (a0)+,e5,e3
            paddw   e3,e14,e14
            pmulh   (a0)+,e5,e4
            paddw   e4,e15,e15

            vperm   #$45454545,e0,e0,e5
            pmulh   (a0)+,e5,e1
            paddw   e1,e12,e12
            pmulh   (a0)+,e5,e2
            paddw   e2,e13,e13
            pmulh   (a0)+,e5,e3
            paddw   e3,e14,e14
            pmulh   (a0)+,e5,e4
            paddw   e4,e15,e15

            vperm   #$67676767,e0,e0,e5
            pmulh   (a0)+,e5,e1
            paddw   e1,e12,e12
            pmulh   (a0)+,e5,e2
            paddw   e2,e13,e13
            pmulh   (a0)+,e5,e3
            paddw   e3,e14,e14
            pmulh   (a0)+,e5,e4
            paddw   e4,e15,e15
            dbra.l  d0,.fa_odd

            ; --- 3b. Pure-AMMX Vcur[0..63] Distribution via VPERM + PSUBW ---
            ; Vcur[0..15]  (0..31(a4)):   [ee_hi, odd_hi_even, eo_hi, odd_hi_odd]
            vperm   #$018923ab,e9,e11,e0
            vperm   #$45cd67ef,e9,e11,e1
            vperm   #$018923ab,e0,e14,e2    ; Q0 = Vcur[0..3]
            vperm   #$45cd67ef,e0,e14,e3    ; Q1 = Vcur[4..7]
            vperm   #$018923ab,e1,e15,e4    ; Q2 = Vcur[8..11]
            vperm   #$45cd67ef,e1,e15,e5    ; Q3 = Vcur[12..15]
            store   e2,(a4)
            store   e3,8(a4)
            store   e4,16(a4)
            store   e5,24(a4)

            ; Vcur[16]=0, Vcur[17..32] = -Vcur[15..0]
            clr.w   32(a4)
            peor    e6,e6,e6
            psubw   e2,e6,e0
            psubw   e3,e6,e1
            vperm   #$67452301,e0,e0,e0
            vperm   #$67452301,e1,e1,e1
            store   e0,58(a4)               ; Vcur[29..32]
            store   e1,50(a4)               ; Vcur[25..28]
            psubw   e4,e6,e0
            psubw   e5,e6,e1
            vperm   #$67452301,e0,e0,e0
            vperm   #$67452301,e1,e1,e1
            store   e0,42(a4)               ; Vcur[21..24]
            store   e1,34(a4)               ; Vcur[17..20]

            ; Vcur[48..63] (96..127(a4)) & Vcur[33..48] (66..97(a4))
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

            vperm   #$67452301,e2,e2,e2
            vperm   #$67452301,e3,e3,e3
            vperm   #$67452301,e4,e4,e4
            vperm   #$67452301,e5,e5,e5
            store   e2,90(a4)               ; Vcur[45..48]
            store   e3,82(a4)               ; Vcur[41..44]
            store   e4,74(a4)               ; Vcur[37..40]
            store   e5,66(a4)               ; Vcur[33..36]

            ; --- 4. AMMX 512-tap Direct Window (16 E-Register e0..e15, 8 Chunks parallel) ---
            movea.l 396(sp),a2          ; V_base
            move.l  320(sp),d3          ; vp
            add.l   d3,d3               ; vp_bytes
            movea.l 404(sp),a4          ; d_q14
            move.l  #$000007FF,d5
            peor    e8,e8,e8
            peor    e9,e9,e9
            peor    e10,e10,e10
            peor    e11,e11,e11
            peor    e12,e12,e12
            peor    e13,e13,e13
            peor    e14,e14,e14
            peor    e15,e15,e15

            moveq   #3,d1
.fa_pair:
            ; Even tap 0 (add)
            and.l   d5,d3
            lea     (a2,d3.l),a0
            load    (a0),e0
            load    8(a0),e1
            load    16(a0),e2
            load    24(a0),e3
            pmulh   (a4),e0,e4
            pmulh   8(a4),e1,e5
            pmulh   16(a4),e2,e6
            pmulh   24(a4),e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    32(a0),e0
            load    40(a0),e1
            load    48(a0),e2
            load    56(a0),e3
            pmulh   32(a4),e0,e4
            pmulh   40(a4),e1,e5
            pmulh   48(a4),e2,e6
            pmulh   56(a4),e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Even tap 1 (add)
            addi.l  #192,d3
            and.l   d5,d3
            lea     (a2,d3.l),a0
            lea     64(a4),a4
            load    (a0),e0
            load    8(a0),e1
            load    16(a0),e2
            load    24(a0),e3
            pmulh   (a4),e0,e4
            pmulh   8(a4),e1,e5
            pmulh   16(a4),e2,e6
            pmulh   24(a4),e3,e7
            paddw   e4,e8,e8
            paddw   e5,e9,e9
            paddw   e6,e10,e10
            paddw   e7,e11,e11
            load    32(a0),e0
            load    40(a0),e1
            load    48(a0),e2
            load    56(a0),e3
            pmulh   32(a4),e0,e4
            pmulh   40(a4),e1,e5
            pmulh   48(a4),e2,e6
            pmulh   56(a4),e3,e7
            paddw   e4,e12,e12
            paddw   e5,e13,e13
            paddw   e6,e14,e14
            paddw   e7,e15,e15

            ; Odd tap 0 (sub)
            addi.l  #64,d3
            and.l   d5,d3
            lea     (a2,d3.l),a0
            lea     64(a4),a4
            load    (a0),e0
            load    8(a0),e1
            load    16(a0),e2
            load    24(a0),e3
            pmulh   (a4),e0,e4
            pmulh   8(a4),e1,e5
            pmulh   16(a4),e2,e6
            pmulh   24(a4),e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    32(a0),e0
            load    40(a0),e1
            load    48(a0),e2
            load    56(a0),e3
            pmulh   32(a4),e0,e4
            pmulh   40(a4),e1,e5
            pmulh   48(a4),e2,e6
            pmulh   56(a4),e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            ; Odd tap 1 (sub)
            addi.l  #192,d3
            and.l   d5,d3
            lea     (a2,d3.l),a0
            lea     64(a4),a4
            load    (a0),e0
            load    8(a0),e1
            load    16(a0),e2
            load    24(a0),e3
            pmulh   (a4),e0,e4
            pmulh   8(a4),e1,e5
            pmulh   16(a4),e2,e6
            pmulh   24(a4),e3,e7
            psubw   e4,e8,e8
            psubw   e5,e9,e9
            psubw   e6,e10,e10
            psubw   e7,e11,e11
            load    32(a0),e0
            load    40(a0),e1
            load    48(a0),e2
            load    56(a0),e3
            pmulh   32(a4),e0,e4
            pmulh   40(a4),e1,e5
            pmulh   48(a4),e2,e6
            pmulh   56(a4),e3,e7
            psubw   e4,e12,e12
            psubw   e5,e13,e13
            psubw   e6,e14,e14
            psubw   e7,e15,e15

            addi.l  #64,d3
            lea     64(a4),a4
            dbra.l  d1,.fa_pair

            ; --- 5. Shift << 6, Clamp, Store ---
            movea.l 328(sp),a0
            move.l  336(sp),d0
            add.l   d0,328(sp)
            addi.l  #128,324(sp)
            move.l  340(sp),d6
            cmpi.l  #2,d6
            bne.w   .fa_out_strided

.fa_out_mono:
            lea     .fa_clamp_consts(pc),a1
            load    (a1)+,e1            ; [511, 511, 511, 511]
            load    (a1),e2             ; [-512, -512, -512, -512]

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

            ; << 6 via 6x paddw (Werte sind nach pminsw/pmaxsw sicher in [-512..511])
            paddw   e8,e8,e8
            paddw   e9,e9,e9
            paddw   e10,e10,e10
            paddw   e11,e11,e11
            paddw   e12,e12,e12
            paddw   e13,e13,e13
            paddw   e14,e14,e14
            paddw   e15,e15,e15

            paddw   e8,e8,e8
            paddw   e9,e9,e9
            paddw   e10,e10,e10
            paddw   e11,e11,e11
            paddw   e12,e12,e12
            paddw   e13,e13,e13
            paddw   e14,e14,e14
            paddw   e15,e15,e15

            paddw   e8,e8,e8
            paddw   e9,e9,e9
            paddw   e10,e10,e10
            paddw   e11,e11,e11
            paddw   e12,e12,e12
            paddw   e13,e13,e13
            paddw   e14,e14,e14
            paddw   e15,e15,e15

            paddw   e8,e8,e8
            paddw   e9,e9,e9
            paddw   e10,e10,e10
            paddw   e11,e11,e11
            paddw   e12,e12,e12
            paddw   e13,e13,e13
            paddw   e14,e14,e14
            paddw   e15,e15,e15

            paddw   e8,e8,e8
            paddw   e9,e9,e9
            paddw   e10,e10,e10
            paddw   e11,e11,e11
            paddw   e12,e12,e12
            paddw   e13,e13,e13
            paddw   e14,e14,e14
            paddw   e15,e15,e15

            paddw   e8,e8,e8
            paddw   e9,e9,e9
            paddw   e10,e10,e10
            paddw   e11,e11,e11
            paddw   e12,e12,e12
            paddw   e13,e13,e13
            paddw   e14,e14,e14
            paddw   e15,e15,e15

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
            lea     256(sp),a1
            store   e8,(a1)+
            store   e9,(a1)+
            store   e10,(a1)+
            store   e11,(a1)+
            store   e12,(a1)+
            store   e13,(a1)+
            store   e14,(a1)+
            store   e15,(a1)+
            lea     256(sp),a1
            move.l  #32767,d7
            movea.l #-32768,a5
            moveq   #7,d1

.fa_out:
            move.w  (a1)+,d0
            ext.l   d0
            asl.l   #6,d0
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
            asl.l   #6,d0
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
            asl.l   #6,d0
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
            asl.l   #6,d0
            cmp.l   d7,d0
            ble.s   .faoh3
            move.l  d7,d0
.faoh3:     cmp.l   a5,d0
            bge.s   .faol3
            move.l  a5,d0
.faol3:     move.w  d0,(a0)
            adda.l  d6,a0
            dbra.l  d1,.fa_out

.fa_next_t:
            subq.l  #1,332(sp)
            bge.w   .fa18_loop

            movea.l 400(sp),a0
            move.l  320(sp),(a0)        ; *v_pos_ptr = vp

            adda.w  #344,sp
            movem.l (sp)+,d2-d7/a2-a6
            rts

            cnop    0,8
.fa_clamp_consts:
            dc.w    511,511,511,511
            dc.w    -512,-512,-512,-512
            end
