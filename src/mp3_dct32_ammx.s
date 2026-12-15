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

            ; --- 2. Butterfly 1: in[0..31] -> ev[0..15] in 256(sp) (32-bit), od[0..15] als 64-bit Q12 in 128(sp) ---
            movea.l 324(sp),a0          ; in_ptr
            lea     128(a0),a1
            lea     256(sp),a2          ; temp ev[0..15] (64 Bytes)
            lea     128(sp),a3          ; od[0..15] (128 Bytes, 4x int16_t)
            moveq   #15,d0
.fa_bfly1:
            move.l  (a0)+,d1
            move.l  -(a1),d2
            move.l  d1,d3               ; Fusing-Paar: move.l + sub.l
            sub.l   d2,d3               ; od_q16
            add.l   d2,d1               ; ev_q16
            move.l  d1,(a2)+
            asr.l   #4,d3               ; od_q12
            move.w  d3,d2
            swap    d3
            move.w  d2,d3
            move.l  d3,(a3)+
            move.l  d3,(a3)+
            dbra.l  d0,.fa_bfly1

            ; --- Butterfly 2: ev[0..15] -> ev_e[0..7] in 0(sp), ev_o[0..7] in 64(sp) (vorwaerts!) ---
            lea     256(sp),a0          ; &ev[0]
            lea     320(sp),a1          ; &ev[16]
            movea.l sp,a2               ; &ev_e[0]
            lea     64(sp),a3           ; &ev_o[0]
            moveq   #7,d0
.fa_bfly2:
            move.l  (a0)+,d1
            move.l  -(a1),d2
            move.l  d1,d3               ; Fusing-Paar
            sub.l   d2,d3               ; ev_o_q16
            add.l   d2,d1               ; ev_e_q16
            asr.l   #4,d1
            move.w  d1,d2
            swap    d1
            move.w  d2,d1
            move.l  d1,(a2)+
            move.l  d1,(a2)+
            asr.l   #4,d3
            move.w  d3,d2
            swap    d3
            move.w  d2,d3
            move.l  d3,(a3)+
            move.l  d3,(a3)+
            dbra.l  d0,.fa_bfly2

            ; --- 3. 4-wide AMMX DCT32 (96 pmulh + 96 paddw) ---
            movea.l 416(sp),a0          ; dct32_ammx_q15
            movea.l sp,a1               ; ev_e[0..7]
            peor    e8,e8,e8            ; ee_lo
            peor    e9,e9,e9            ; ee_hi
            moveq   #7,d0
.fa_ee:
            load    (a1)+,e0
            pmulh   (a0)+,e0,e1
            paddw   e1,e8,e8
            pmulh   (a0)+,e0,e2
            paddw   e2,e9,e9
            dbra.l  d0,.fa_ee

            ; Pass 1b: ev_o[0..7] (a1 zeigt bereits auf 64(sp)!)
            peor    e10,e10,e10         ; eo_lo
            peor    e11,e11,e11         ; eo_hi
            moveq   #7,d0
.fa_eo:
            load    (a1)+,e0
            pmulh   (a0)+,e0,e1
            paddw   e1,e10,e10
            pmulh   (a0)+,e0,e2
            paddw   e2,e11,e11
            dbra.l  d0,.fa_eo

            ; Pass 2: od[0..15] (a1 zeigt bereits auf 128(sp)!)
            peor    e12,e12,e12         ; odd_lo0
            peor    e13,e13,e13         ; odd_lo1
            peor    e14,e14,e14         ; odd_hi0
            peor    e15,e15,e15         ; odd_hi1
            moveq   #15,d0
.fa_odd:
            load    (a1)+,e0
            pmulh   (a0)+,e0,e1
            paddw   e1,e12,e12
            pmulh   (a0)+,e0,e2
            paddw   e2,e13,e13
            pmulh   (a0)+,e0,e3
            paddw   e3,e14,e14
            pmulh   (a0)+,e0,e4
            paddw   e4,e15,e15
            dbra.l  d0,.fa_odd

            ; Speichere die 32 fertigen Vcur-Komponenten nach 256..319(sp)
            lea     256(sp),a0
            store   e8,(a0)+            ; 256..263: ee_lo (off 0,8,16,24)
            store   e9,(a0)+            ; 264..271: ee_hi (off 0,8,16,24)
            store   e10,(a0)+           ; 272..279: eo_lo (off 4,12,20,28)
            store   e11,(a0)+           ; 280..287: eo_hi (off 4,12,20,28)
            store   e12,(a0)+           ; 288..295: odd_lo0 (off 2,6,10,14)
            store   e13,(a0)+           ; 296..303: odd_lo1 (off 18,22,26,30)
            store   e14,(a0)+           ; 304..311: odd_hi0 (off 2,6,10,14)
            store   e15,(a0)+           ; 312..319: odd_hi1 (off 18,22,26,30)

            ; Verteile 32 Werte in Vcur[0..63] (a4 = Vcur)
            lea     96(a4),a5           ; &Vcur[48]
            lea     64(a4),a6           ; &Vcur[32]
            clr.w   32(a4)              ; Vcur[16] = 0

            ; ee_lo & ee_hi (4 Paare, off = 0,8,16,24)
            lea     256(sp),a0
            lea     264(sp),a1
            moveq   #0,d4
            moveq   #3,d0
.fa_dist_ee:
            move.w  (a0)+,d1
            move.l  d4,d2
            neg.l   d2
            move.w  d1,(a5,d4.l)
            move.w  d1,(a5,d2.l)
            move.w  (a1)+,d1
            move.w  d1,(a4,d4.l)
            neg.w   d1
            move.w  d1,(a6,d2.l)
            addq.l  #8,d4
            dbra.l  d0,.fa_dist_ee

            ; eo_lo & eo_hi (4 Paare, off = 4,12,20,28)
            lea     272(sp),a0
            lea     280(sp),a1
            moveq   #4,d4
            moveq   #3,d0
.fa_dist_eo:
            move.w  (a0)+,d1
            move.l  d4,d2
            neg.l   d2
            move.w  d1,(a5,d4.l)
            move.w  d1,(a5,d2.l)
            move.w  (a1)+,d1
            move.w  d1,(a4,d4.l)
            neg.w   d1
            move.w  d1,(a6,d2.l)
            addq.l  #8,d4
            dbra.l  d0,.fa_dist_eo

            ; odd_lo & odd_hi (8 Paare, off = 2,6,10..30)
            lea     288(sp),a0
            lea     304(sp),a1
            moveq   #2,d4
            moveq   #7,d0
.fa_dist_odd:
            move.w  (a0)+,d1
            move.l  d4,d2
            neg.l   d2
            move.w  d1,(a5,d4.l)
            move.w  d1,(a5,d2.l)
            move.w  (a1)+,d1
            move.w  d1,(a4,d4.l)
            neg.w   d1
            move.w  d1,(a6,d2.l)
            addq.l  #4,d4
            dbra.l  d0,.fa_dist_odd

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

            lea     256(sp),a1
            store   e8,(a1)+
            store   e9,(a1)+
            store   e10,(a1)+
            store   e11,(a1)+
            store   e12,(a1)+
            store   e13,(a1)+
            store   e14,(a1)+
            store   e15,(a1)+

            ; --- 5. Shift << 6, Clamp, Scatter Store ---
            movea.l 328(sp),a0
            move.l  336(sp),d0
            add.l   d0,328(sp)
            addi.l  #128,324(sp)
            lea     256(sp),a1
            move.l  340(sp),d6
            move.l  #32767,d7
            movea.l #-32768,a5
            moveq   #7,d1
            cmpi.l  #2,d6
            bne.s   .fa_out
.fa_out_mono:
            move.w  (a1)+,d0
            move.w  d0,d2
            addi.w  #512,d2
            cmpi.w  #1023,d2
            bhi.s   .fam_c0
            asl.w   #6,d0
.fam_s0:    move.w  d0,(a0)+

            move.w  (a1)+,d0
            move.w  d0,d2
            addi.w  #512,d2
            cmpi.w  #1023,d2
            bhi.s   .fam_c1
            asl.w   #6,d0
.fam_s1:    move.w  d0,(a0)+

            move.w  (a1)+,d0
            move.w  d0,d2
            addi.w  #512,d2
            cmpi.w  #1023,d2
            bhi.s   .fam_c2
            asl.w   #6,d0
.fam_s2:    move.w  d0,(a0)+

            move.w  (a1)+,d0
            move.w  d0,d2
            addi.w  #512,d2
            cmpi.w  #1023,d2
            bhi.s   .fam_c3
            asl.w   #6,d0
.fam_s3:    move.w  d0,(a0)+
            dbra.l  d1,.fa_out_mono
            bra.w   .fa_next_t

.fam_c0:    tst.w   d0
            spl     d2
            move.w  d7,d0
            tst.b   d2
            bne.s   .fam_s0
            move.w  a5,d0
            bra.s   .fam_s0
.fam_c1:    tst.w   d0
            spl     d2
            move.w  d7,d0
            tst.b   d2
            bne.s   .fam_s1
            move.w  a5,d0
            bra.s   .fam_s1
.fam_c2:    tst.w   d0
            spl     d2
            move.w  d7,d0
            tst.b   d2
            bne.s   .fam_s2
            move.w  a5,d0
            bra.s   .fam_s2
.fam_c3:    tst.w   d0
            spl     d2
            move.w  d7,d0
            tst.b   d2
            bne.s   .fam_s3
            move.w  a5,d0
            bra.s   .fam_s3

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
            end
